--[[
	LevelBuilder (edit-time tool; GameServer.CustomLevels also uses buildFromDef at runtime
	to build levels made in the Level Editor place)

	Turns the layouts in LevelLayouts into real tagged parts under Workspace.Levels.
	The 2D renderer draws whatever parts are in the level, so you can also add / move
	parts by hand in Studio. Run from the command bar:

		require(game.ServerStorage.LevelTools.LevelBuilder).rebuildAll()

	or one level:  .rebuildLevel(3)   (replaces that level, hand edits are lost)

	Cell legend (one cell = 4 studs, x to the right, y up, y = 0 is the floor row):
		#  solid           I  ice            B  bounce          ^  hazard
		~  water           C  crumble        >  conveyor right  <  conveyor left
		T  TNT             X  breakable      K  crate           O  teleporter (paired in order)
		=  cloud (one-way) l  laser          G  gem             S  contraband (secret)
		E  exit            P  player start   c  checkpoint
		_  plate (ch. A)   D  door (ch. A)   ,  plate (ch. B)   d  door (ch. B)
		.  empty (carves holes in the border, e.g. pits)
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Style = require(ReplicatedStorage.Goober.Style)
local Layouts = require(script.Parent.LevelLayouts)
local BC = Style.Blocks -- block palette lives in Goober.Style

local CELL = Config.CELL
local DEPTH = 8

local Builder = {}

local STYLE = {
	["#"] = { color = BC.solid, merge = "h" },
	I = { color = BC.ice, merge = "h", tag = "Ice" },
	B = { color = BC.bounce, merge = "h", tag = "Bounce", attrs = { Power = Config.BOUNCE_DEFAULT } },
	["^"] = { color = BC.hazard, merge = "h", tag = "Hazard" },
	["~"] = { color = BC.water, merge = "h", tag = "Water", transparency = 0.35, collide = false },
	C = { color = BC.crumble, tag = "Crumble", attrs = { Delay = 0.5, RespawnTime = 3 } },
	[">"] = { color = BC.conveyor, merge = "h", tag = "Conveyor", attrs = { Speed = 14 } },
	["<"] = { color = BC.conveyor, merge = "h", tag = "Conveyor", attrs = { Speed = -14 } },
	T = { color = BC.tnt, tag = "TNT", attrs = { Fuse = 1.2, Radius = 11, RespawnTime = 6 } },
	X = { color = BC.breakable, tag = "Breakable" },
	["="] = { color = BC.cloud, merge = "h", tag = "Cloud", thin = true },
	l = { color = BC.laser, merge = "v", tag = "Laser", laser = true, attrs = { OnTime = 1.5, OffTime = 1.5, Offset = 0 } },
	D = { color = BC.doorA, merge = "v", tag = "Door", channel = "A", attrs = { HoldTime = 0 } },
	d = { color = BC.doorB, merge = "v", tag = "Door", channel = "B", attrs = { HoldTime = 0 } },
}

local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		p[k] = v
	end
	return p
end

local function applyAttrs(part, ...)
	for i = 1, select("#", ...) do
		local attrs = select(i, ...)
		if attrs then
			for k, v in attrs do
				part:SetAttribute(k, v)
			end
		end
	end
end

local function makeGrid(def)
	local W, H = def.width, def.height
	local grid, attrGrid = {}, {}
	for x = 0, W - 1 do
		grid[x], attrGrid[x] = {}, {}
	end
	local function fill(ch, x1, y1, x2, y2, attrs)
		for x = math.min(x1, x2), math.max(x1, x2) do
			for y = math.min(y1, y2), math.max(y1, y2) do
				if grid[x] and y >= 0 and y < H then
					grid[x][y] = ch ~= "." and ch or nil
					attrGrid[x][y] = attrs
				end
			end
		end
	end
	if def.border ~= false then
		fill("#", 0, 0, W - 1, 0)
		fill("#", 0, H - 1, W - 1, H - 1)
		fill("#", 0, 0, 0, H - 1)
		fill("#", W - 1, 0, W - 1, H - 1)
	end
	for _, op in def.ops do
		local ch, x1, y1 = op[1], op[2], op[3]
		local x2, y2, attrs = op[4], op[5], op[6]
		if type(x2) == "table" then
			attrs, x2, y2 = x2, nil, nil
		end
		fill(ch, x1, y1, x2 or x1, y2 or y1, attrs)
	end
	return grid, attrGrid
end

function Builder.buildLevel(index)
	local def = Layouts[index]
	assert(def, "no layout for level " .. tostring(index))
	return Builder.buildFromDef(def, index)
end

-- builds any layout table (same shape as a LevelLayouts entry) as level `index`
function Builder.buildFromDef(def, index)
	local W, H = def.width, def.height
	local originX = index * Config.LEVEL_SPACING
	local z = Config.LANE_Z

	local model = Instance.new("Model")
	model.Name = string.format("Level%02d", index)
	model:SetAttribute("LevelIndex", index)
	model:SetAttribute("DisplayName", def.name)
	model:SetAttribute("GemsRequired", def.gemsRequired or Config.DEFAULT_GEMS_REQUIRED)
	model:SetAttribute("ParTime", def.parTime or Config.DEFAULT_PAR_TIME)

	local function cellCenter(x, y)
		return Vector3.new(originX + x * CELL + CELL / 2, y * CELL + CELL / 2, z)
	end

	local function tagPart(part, tag)
		if tag then
			CollectionService:AddTag(part, tag)
		end
		part.Parent = model
		return part
	end

	local grid, attrGrid = makeGrid(def)
	local used = {}
	for x = 0, W - 1 do
		used[x] = {}
	end
	local teleporterCount = 0

	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local ch = grid[x][y]
			if not ch or used[x][y] then
				continue
			end
			used[x][y] = true
			local attrs = attrGrid[x][y]
			local style = STYLE[ch]
			local c = cellCenter(x, y)

			if style then
				local len = 1
				if style.merge == "h" then
					while x + len < W and grid[x + len][y] == ch and not used[x + len][y] and attrGrid[x + len][y] == attrs do
						used[x + len][y] = true
						len += 1
					end
				elseif style.merge == "v" then
					while y + len < H and grid[x][y + len] == ch and not used[x][y + len] and attrGrid[x][y + len] == attrs do
						used[x][y + len] = true
						len += 1
					end
				end
				local size, pos
				if style.merge == "v" then
					size = Vector3.new(CELL, CELL * len, DEPTH)
					pos = c + Vector3.new(0, (len - 1) * CELL / 2, 0)
				else
					size = Vector3.new(CELL * len, CELL, DEPTH)
					pos = c + Vector3.new((len - 1) * CELL / 2, 0, 0)
				end
				if style.thin then
					size = Vector3.new(size.X, 1, DEPTH)
					pos = pos + Vector3.new(0, CELL / 2 - 0.5, 0)
				elseif style.laser then
					size = Vector3.new(0.6, size.Y, 6)
				end
				local part = newPart({
					Name = style.tag or "Block",
					Size = size,
					Position = pos,
					Color = style.color,
					Transparency = style.transparency or 0,
					CanCollide = style.collide ~= false and not style.laser,
				})
				if style.laser then
					part.Material = Enum.Material.Neon
				end
				if ch == "I" then
					part.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0, 0, 100, 1)
				end
				if style.channel then
					part:SetAttribute("Channel", "L" .. index .. style.channel)
				end
				applyAttrs(part, style.attrs, attrs)
				tagPart(part, style.tag)
			elseif ch == "G" or ch == "S" then
				local part = newPart({
					Name = ch == "G" and "Gem" or "Contraband",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(2, 2, 2),
					Position = c,
					Color = ch == "G" and Color3.fromRGB(70, 255, 190) or Color3.fromRGB(255, 90, 210),
					Material = Enum.Material.Neon,
					CanCollide = false,
				})
				applyAttrs(part, attrs)
				tagPart(part, ch == "G" and "Gem" or "Contraband")
			elseif ch == "E" then
				local part = newPart({
					Name = "Exit",
					Size = Vector3.new(CELL, CELL * 2, 2),
					Position = c + Vector3.new(0, CELL / 2, -2),
					Color = Color3.fromRGB(90, 90, 100),
					CanCollide = false,
				})
				tagPart(part, "Exit")
			elseif ch == "P" then
				local part = newPart({
					Name = "LevelStart",
					Size = Vector3.new(1, 1, 1),
					Position = c,
					Transparency = 1,
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
				})
				tagPart(part, "LevelStart")
			elseif ch == "c" then
				local part = newPart({
					Name = "Checkpoint",
					Size = Vector3.new(0.8, CELL * 1.5, 0.8),
					Position = c + Vector3.new(0, -CELL / 2 + CELL * 0.75, -2),
					Color = Color3.fromRGB(235, 235, 235),
					CanCollide = false,
				})
				tagPart(part, "Checkpoint")
			elseif ch == "K" then
				local part = newPart({
					Name = "Crate",
					Anchored = false,
					Size = Vector3.new(3.6, 3.6, 3.6),
					Position = c,
					Color = Color3.fromRGB(184, 120, 62),
					Material = Enum.Material.WoodPlanks,
					CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.6, 0.1, 1, 1),
				})
				tagPart(part, "Crate")
			elseif ch == "O" then
				teleporterCount += 1
				local part = newPart({
					Name = "Teleporter",
					Size = Vector3.new(3, CELL, 3),
					Position = c,
					Color = Color3.fromRGB(170, 90, 255),
					Material = Enum.Material.Neon,
					Transparency = 0.4,
					CanCollide = false,
				})
				part:SetAttribute("Pair", string.format("L%dP%d", index, math.ceil(teleporterCount / 2)))
				tagPart(part, "Teleporter")
			elseif ch == "_" or ch == "," then
				local part = newPart({
					Name = "PressurePlate",
					-- flat and walk-through, so pushed crates slide onto it instead of catching on its edge
					Size = Vector3.new(CELL - 0.4, 0.2, DEPTH - 2),
					Position = c + Vector3.new(0, -CELL / 2 + 0.1, 0),
					CanCollide = false,
					Color = ch == "_" and Color3.fromRGB(255, 150, 40) or Color3.fromRGB(40, 200, 230),
				})
				part:SetAttribute("Channel", "L" .. index .. (ch == "_" and "A" or "B"))
				tagPart(part, "PressurePlate")
			else
				warn("[LevelBuilder] unknown cell '" .. ch .. "' in level " .. index)
			end
		end
	end

	-- Backdrop wall behind the play lane (drawn as the room's back wall)
	local backdrop = newPart({
		Name = "Backdrop",
		Size = Vector3.new(W * CELL, H * CELL, 1),
		Position = Vector3.new(originX + W * CELL / 2, H * CELL / 2, z - DEPTH / 2 - 0.5),
		Color = Color3.fromRGB(58, 50, 92),
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	backdrop.Parent = model

	-- Finale flood
	if def.rising then
		local height = H * CELL + 20
		local startTop = 2
		local water = newPart({
			Name = "RisingWater",
			Size = Vector3.new(W * CELL, height, DEPTH + 0.5),
			Position = Vector3.new(originX + W * CELL / 2, startTop - height / 2, z),
			Color = Color3.fromRGB(70, 150, 255),
			Transparency = 0.45,
			CanCollide = false,
			CastShadow = false,
		})
		water:SetAttribute("StartTop", startTop)
		water:SetAttribute("MaxTop", (H - 3) * CELL)
		water:SetAttribute("Speed", def.rising.speed or 2)
		water:SetAttribute("Delay", def.rising.delay or 4)
		tagPart(water, "RisingWater")
	end

	model.WorldPivot = CFrame.new(originX, 0, z)
	return model
end

function Builder.rebuildLevel(index)
	local levels = workspace:FindFirstChild("Levels")
	local old = levels:FindFirstChild(string.format("Level%02d", index))
	if old then
		old:Destroy()
	end
	local model = Builder.buildLevel(index)
	model.Parent = levels
	return model
end

------------------------------------------------------------------------
-- Lobby: World 1, Cell Block A. A cell block you explore, not one screen:
--   ground floor:  1-1 1-2 1-3 ...... [CAFETERIA arch] ...... 1-4 1-5 1-6
--   (a one-tile slab; the camera keeps to the floor you're on)
--   top floor:     1-7 .. 1-12 (sealed doors for levels still to come)
-- Zig-zag stairs at both ends climb through the slab. The arch
-- sits far enough from spawn that it starts off-screen. It is a passage
-- (paired teleporter) to the cafeteria, which leads on to the Goob-O-Matic
-- room; both are separate rooms with their own backdrops (camera bounds).
------------------------------------------------------------------------
local LOBBY = {
	L = -40, R = 200, -- inside faces of the outer walls
	floors = { 4, 42 }, -- ground floor, and the top of the slab (top floor)
	slabBottom = 38, -- the ground floor's ceiling: the slab is one tile thick
	ceiling = 78,
	stairW = 30, -- stairwell at each end: two flights of stairs zig-zagging up
	landingW = 4,
	world = 1,
	-- x offsets from L
	groundDoors = { 40, 60, 80, 150, 170, 190 },
	arch = 118,
	topDoors = { 40, 70, 100, 130, 160, 190 },
	cafeteria = { x = -300, w = 100 },
	machineRoom = { x = -500, w = 100 },
	roomCeiling = 36,
}

function Builder.buildLobby()
	local lobby = workspace:FindFirstChild("Lobby")
	lobby:ClearAllChildren()
	local z = Config.LANE_Z
	local L, R, F, TOP = LOBBY.L, LOBBY.R, LOBBY.floors, LOBBY.ceiling
	local WALL = Color3.fromRGB(62, 54, 54) -- dark warm steel: the shell's side faces show this colour
	local STEEL = Color3.fromRGB(120, 110, 106)
	local WARM_WALL = Color3.fromRGB(70, 60, 60) -- warm, dim stone for the lobby rooms

	local function solid(name, x1, x2, y1, y2, parent)
		local p = newPart({ Name = name, Size = Vector3.new(x2 - x1, y2 - y1, DEPTH), Position = Vector3.new((x1 + x2) / 2, (y1 + y2) / 2, z), Color = WALL })
		p.Parent = parent or lobby
		return p
	end
	-- one-way catwalk: uses the Cloud behaviour, drawn as a steel grate by the renderer
	local function catwalk(name, x1, x2, top, parent)
		local p = newPart({ Name = name, Size = Vector3.new(x2 - x1, 1, DEPTH), Position = Vector3.new((x1 + x2) / 2, top - 0.5, z), Color = STEEL })
		CollectionService:AddTag(p, Config.Tags.Cloud)
		p:SetAttribute("Catwalk", true)
		p.Parent = parent or lobby
		return p
	end
	local function backdropPart(parent, x1, x2, height)
		local bd = newPart({
			Name = "Backdrop",
			Size = Vector3.new(x2 - x1, height, 1),
			Position = Vector3.new((x1 + x2) / 2, height / 2, z - DEPTH / 2 - 0.5),
			Color = Color3.fromRGB(58, 50, 92),
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		bd:SetAttribute("LightScenery", true)
		bd:SetAttribute("WallColor", WARM_WALL)
		bd.Parent = parent
		return bd
	end
	local function room(name, x1, x2, top)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = lobby
		solid("Floor", x1 - 4, x2 + 4, 0, F[1], f)
		solid("Ceiling", x1 - 4, x2 + 4, top, top + 4, f)
		solid("Wall", x1 - 4, x1, F[1], top, f)
		solid("Wall", x2, x2 + 4, F[1], top, f)
		backdropPart(f, x1 - 4, x2 + 4, top + 4)
		return f
	end
	-- a passage between rooms: a paired teleporter the goober walks into
	local function passage(x, floorY, parent, pair)
		local tp = newPart({ Name = "Teleporter", Size = Vector3.new(3, CELL, 3), Position = Vector3.new(x, floorY + CELL / 2, z), Color = Color3.fromRGB(170, 90, 255), Material = Enum.Material.Neon, Transparency = 0.4, CanCollide = false })
		tp:SetAttribute("Pair", pair)
		tp:SetAttribute("Passage", true) -- drawn as a doorway, not a portal
		CollectionService:AddTag(tp, Config.Tags.Teleporter)
		tp.Parent = parent
		return tp
	end

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = lobby
	-- signs and background props sit well in front of the backdrop (SurfaceGuis are
	-- depth-sorted by part centre, and the huge backdrop would otherwise draw over them)
	local function sign(name, x, y, w, h, props, parent)
		local p = newPart({ Name = name, Size = Vector3.new(w, h, 0.2), Position = Vector3.new(x, y, z - 1.6), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		for k, v in props do
			p:SetAttribute(k, v)
		end
		p.Parent = parent or decor
		return p
	end
	-- props stand on y (their bottom edge)
	local function prop(kind, x, y, w, h, parent, extra)
		local attrs = { Prop = kind }
		for k, v in extra or {} do
			attrs[k] = v
		end
		return sign("Prop", x, y + h / 2, w, h, attrs, parent)
	end

	------------------------------------------------------------------
	-- the cell block
	------------------------------------------------------------------
	local SB = LOBBY.slabBottom
	local SW, LDW = LOBBY.stairW, LOBBY.landingW
	solid("Floor", L - 4, R + 4, 0, F[1])
	solid("Ceiling", L - 4, R + 4, TOP, TOP + 4)
	solid("Wall", L - 4, L, F[1], TOP)
	solid("Wall", R, R + 4, F[1], TOP)
	-- the floor between the storeys: one tile thick, open over the stairwells
	local slab = solid("Slab", L + SW, R - SW, SB, F[2])
	slab:SetAttribute("NoDress", true)
	local bdCell = backdropPart(lobby, L - 4, R + 4, TOP + 4)
	bdCell:SetAttribute("NoCameraBounds", true) -- the camera zones below frame it instead

	-- a sloped one-way flight (the goober walks up it; drawn by a "stairs" prop)
	local function flight(x1, y1, x2, y2)
		local A, B = Vector3.new(x1, y1, z), Vector3.new(x2, y2, z)
		local d = B - A
		local len = d.Magnitude
		local nrm = Vector3.new(-d.Y, d.X, 0) / len
		if nrm.Y < 0 then
			nrm = -nrm
		end
		local ext = 1.2 -- the low end digs into whatever it starts on
		local lowIsA = y1 < y2
		local dirv = d.Unit
		local c = (A + B) / 2 - nrm * 0.5 + (lowIsA and -dirv or dirv) * ext / 2
		local p = newPart({ Name = "Stairs", Size = Vector3.new(len + ext, 1, DEPTH), CFrame = CFrame.new(c) * CFrame.Angles(0, 0, d.X >= 0 and math.atan2(d.Y, d.X) or math.atan2(-d.Y, -d.X)), Color = STEEL })
		CollectionService:AddTag(p, Config.Tags.Cloud)
		p:SetAttribute("Ramp", true)
		p:SetAttribute("HiddenLedge", true)
		p.Parent = lobby
		local climbsRight = (x2 > x1) == (y2 > y1)
		prop("stairs", (x1 + x2) / 2, math.min(y1, y2) - 1, math.abs(x2 - x1), math.abs(y2 - y1) + 1, nil, { Dir = climbsRight and 1 or -1 })
	end
	local MID = (F[1] + F[2]) / 2
	-- left stairwell: up to the left, landing against the wall, then up to the right
	flight(L + SW, F[1], L + LDW, MID)
	catwalk("Landing", L, L + LDW, MID):SetAttribute("NoRail", true)
	flight(L + LDW, MID, L + SW, F[2])
	-- right stairwell, mirrored
	flight(R - SW, F[1], R - LDW, MID)
	catwalk("Landing", R - LDW, R, MID):SetAttribute("NoRail", true)
	flight(R - LDW, MID, R - SW, F[2])

	-- camera zones: the camera keeps to the storey you're on, and only follows you
	-- up and down inside a stairwell, so the floors never show each other
	local function zone(x1, x2, y1, y2, attrs)
		local p = newPart({ Name = "CameraZone", Size = Vector3.new(x2 - x1, y2 - y1, 1), Position = Vector3.new((x1 + x2) / 2, (y1 + y2) / 2, z), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
		p:SetAttribute("CameraZone", true)
		for k, v in attrs or {} do
			p:SetAttribute(k, v)
		end
		p.Parent = lobby
	end
	zone(L - 4, R + 4, -3, SB + 3, { SelMinY = -100, SelMaxY = F[2] - 2 })
	zone(L - 4, R + 4, SB - 1, TOP + 4, { SelMinY = F[2] - 2, SelMaxY = 200 })
	zone(L - 4, L + SW + 40, -3, TOP + 4, { SelMaxX = L + SW - 0.5, SelMinY = -100, SelMaxY = 200, Priority = 2 })
	zone(R - SW - 40, R + 4, -3, TOP + 4, { SelMinX = R - SW + 0.5, SelMinY = -100, SelMaxY = 200, Priority = 2 })

	-- doors: the first three on the ground floor, then the far three, then upstairs
	local doorSpots = {}
	for _, off in LOBBY.groundDoors do
		table.insert(doorSpots, { 1, L + off })
	end
	for _, off in LOBBY.topDoors do
		table.insert(doorSpots, { 2, L + off })
	end
	local archX = L + LOBBY.arch

	local doors = Instance.new("Folder")
	doors.Name = "Doors"
	doors.Parent = lobby
	for i, def in Layouts do
		local spot = doorSpots[i] or { 2, L + 16 + (i - 7) * 20 }
		local door = newPart({
			Name = string.format("Door%02d", i),
			Size = Vector3.new(6, 9, 1),
			Position = Vector3.new(spot[2], F[spot[1]] + 4.5, z - 2),
			Color = Color3.fromRGB(80, 205, 110),
			CanCollide = false,
		})
		door:SetAttribute("LevelIndex", i)
		door:SetAttribute("Label", string.format("%d-%d", LOBBY.world, i))
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = string.format("%d-%d  %s", LOBBY.world, i, def.name)
		prompt.ActionText = "Enter"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 6
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by the renderer
		prompt.Parent = door
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.PixelsPerStud = 30
		gui.Parent = door
		local label = Instance.new("TextLabel")
		label.Name = "Number"
		label.Size = UDim2.fromScale(1, 0.5)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = tostring(i)
		label.Parent = gui
		local sub = label:Clone()
		sub.Name = "Title"
		sub.Position = UDim2.fromScale(0.05, 0.55)
		sub.Size = UDim2.fromScale(0.9, 0.3)
		sub.Text = def.name
		sub.Parent = gui
		door.Parent = doors
	end
	-- empty slots on the top floor: sealed doors for levels still to come
	for k = #Layouts + 1, #doorSpots do
		local spot = doorSpots[k]
		prop("sealedDoor", spot[2], F[spot[1]], 6, 9, nil, { Label = string.format("%d-%d", LOBBY.world, k) })
	end

	-- railings between the doors on both floors
	for fl = 1, 2 do
		local xs = { { L + SW, 0.5 } }
		for _, sp in doorSpots do
			if sp[1] == fl then
				table.insert(xs, { sp[2], 4.2 })
			end
		end
		if fl == 1 then
			table.insert(xs, { archX, 9.2 })
		else
			table.insert(xs, { archX, 7.4 }) -- the kitchen door, right above
		end
		table.insert(xs, { R - SW, 0.5 })
		table.sort(xs, function(p, q)
			return p[1] < q[1]
		end)
		for k = 1, #xs - 1 do
			local a0, b0 = xs[k][1] + xs[k][2], xs[k + 1][1] - xs[k + 1][2]
			-- long stretches get a few short rail sections instead of one endless rail
			local len = b0 - a0
			local pieces = math.max(1, math.floor(len / 14))
			for p = 0, pieces - 1 do
				local pa = a0 + len * p / pieces + (p > 0 and 1.5 or 0)
				local pb = a0 + len * (p + 1) / pieces - (p < pieces - 1 and 1.5 or 0)
				if pb - pa > 1.5 then
					prop("rail", (pa + pb) / 2, F[fl], pb - pa, 2.6)
				end
			end
		end
	end

	-- hanging lamps under the slab light the ground floor
	for x = L + 76, R - SW - 6, 30 do
		prop("hangLamp", x, SB - 9, 6, 9)
	end

	-- the cafeteria entrance, far down the ground floor, and right above it on the
	-- top floor the locked kitchen door (both drawn by the renderer's LobbyProps)
	prop("cafeEntrance", archX, F[1], 18, 17, nil, { Text = "CAFETERIA" })
	prop("lockedDoor", archX, F[2], 14, 13, nil, { Label = "KITCHEN" })
	passage(archX, F[1], lobby, "LobbyCafeteria")

	-- the world sign greets you at spawn, over the first doors
	prop("worldSign", L + 50, F[1] + 16, 30, 9, nil, { Title = string.format("WORLD %d:", LOBBY.world), Sub = "CELL BLOCK A" })
	-- upstairs: maximum security, banners and guard towers
	local mid = (L + R) / 2
	sign("Sign", mid, F[2] + 17, 26, 6, { SignText = "MAXIMUM SECURITY", SignStyle = "warning", Tilt = 0 })
	prop("banner", mid - 22, F[2] + 14, 5, TOP - F[2] - 14)
	prop("banner", mid + 22, F[2] + 14, 5, TOP - F[2] - 14)
	prop("tower", L + 4, F[2] + 12, 9, TOP - F[2] - 12)
	prop("tower", R - 4, F[2] + 12, 9, TOP - F[2] - 12)
	------------------------------------------------------------------
	-- cell block clutter, against the back wall (behind the doors and rails)
	------------------------------------------------------------------
	local function wall(kind, x, y, w, h, extra)
		local p = prop(kind, x, y, w, h, nil, extra)
		p.Position = Vector3.new(p.Position.X, p.Position.Y, z - 3.2)
		return p
	end
	local G, U = F[1], F[2]
	-- ground floor
	wall("pipes", (L + SW + R - SW) / 2, SB - 5, (R - SW) - (L + SW), 2.5)
	wall("vent", L + 90, SB - 12, 4, 2.4)
	wall("vent", L + 160, SB - 12, 4, 2.4)
	wall("vent", L + 180, SB - 14, 4, 2.4)
	wall("tally", L + 50, G + 2, 3.5, 3, { Groups = 3 })
	wall("fusebox", L + 70, G, 3.5, 10)
	wall("vending", L + 90, G, 5, 9.5)
	wall("bench", L + 100, G, 7, 2.6)
	wall("noticeBoard", L + 100, G + 6, 7, 5.5)
	wall("clock", L + 100, G + 17, 3, 3)
	wall("fountain", L + 105.5, G + 1.5, 2.6, 4)
	wall("extinguisher", L + 129.5, G + 3, 1.6, 3.5)
	wall("bucket", L + 142, G, 3, 5)
	wall("stencil", L + 134, G + 13.5, 14, 4, { Text = "BLOCK A" })
	wall("secCam", L + 141, G + 20, 4, 3)
	wall("tally", L + 180, G + 2, 3.5, 3, { Groups = 2 })
	wall("laundryCart", L + 202, G, 6, 4)
	-- under the stairs
	wall("lockers", L + 10, G, 7, 9)
	wall("laundryCart", L + 19, G, 6, 4)
	wall("stencil", R - 14, G + 3, 9, 3, { Text = "UPPER TIER" })
	sign("Poster", L + 160, G + 7, 4.5, 6, { SignText = "Escaped twice. Came back for his hat.", SignStyle = "poster", Inmate = "0213", HeadId = "goob", Tilt = 0 }).Position += Vector3.new(0, 0, -1.4)

	-- top floor
	wall("pipes", (L + SW + R - SW) / 2, TOP - 3.5, (R - SW) - (L + SW), 2.5)
	for _, off in { 55, 85, 175, 205 } do
		wall("barredWindow", L + off, U, 7, TOP - U - 6)
	end
	wall("bench", L + 55, U, 7, 2.6)
	wall("lockers", L + 85, U, 9, 9)
	wall("fountain", L + 105, U + 1.5, 2.6, 4)
	wall("bucket", L + 108.8, U, 3, 5)
	wall("laundryCart", L + 145, U, 6, 4)
	wall("tally", L + 168, U + 2, 3, 3, { Groups = 2 })
	wall("extinguisher", L + 183, U + 3, 1.6, 3.5)
	wall("fusebox", L + 198.5, U, 3.5, 10)
	wall("secCam", L + 70, U + 18, 4, 3)
	wall("clock", L + 160, U + 15, 3, 3)
	wall("stencil", L + 120, U + 21.5, 10, 4, { Text = "TIER 2" })
	for _, off in { 64, 152, 190 } do
		wall("chains", L + off, TOP - 12, 1.2, 12)
	end

	local fence = prop("fence", (L + R) / 2, 0, R - L + 8, 3.5)
	fence.Position = Vector3.new(fence.Position.X, fence.Position.Y, z + DEPTH / 2 + 0.6) -- foreground, in front of the floor

	local spawn = workspace:FindFirstChild("SpawnLocation") or lobby:FindFirstChildWhichIsA("SpawnLocation", true)
	if not spawn then
		spawn = Instance.new("SpawnLocation")
	end
	spawn:ClearAllChildren()
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(4, 1, 6)
	spawn.Position = Vector3.new(L + SW + 4, F[1] + 0.5, z) -- by the stairs, next to 1-1
	spawn.Transparency = 1
	spawn.Parent = lobby

	------------------------------------------------------------------
	-- the cafeteria
	------------------------------------------------------------------
	local C = LOBBY.cafeteria
	local caf = room("Cafeteria", C.x, C.x + C.w, LOBBY.roomCeiling)
	local cx = C.x + C.w / 2
	prop("arch", C.x + 10, F[1], 10, 12, caf, { Text = "CELL BLOCK A" })
	passage(C.x + 10, F[1], caf, "LobbyCafeteria")
	prop("counter", cx - 18, F[1], 18, 4.5, caf)
	prop("menu", cx - 18, F[1] + 9, 11, 6, caf)
	prop("table", cx + 6, F[1], 13, 3.2, caf)
	prop("table", cx + 22, F[1], 13, 3.2, caf)
	prop("trayrack", cx - 31, F[1], 3, 5, caf)
	sign("Sign", cx, F[1] + 20, 24, 5, { SignText = "CAFETERIA", SignStyle = "notice", Tilt = 0 }, caf)
	prop("arch", C.x + C.w - 10, F[1], 10, 12, caf, { Text = "MAINTENANCE" })
	passage(C.x + C.w - 10, F[1], caf, "LobbyMachineRoom")
	local records = {
		{ "0001", "Stole the moon. Returned it upside down.", "goob" },
		{ "0042", "Ate the evidence. The evidence was a sandwich.", "toast" },
		{ "0137", "Tried to escape through a painting of a door.", "pickle" },
	}
	for i, r in records do
		sign("Poster", cx - 6 + (i - 1) * 14, F[1] + 13, 5, 6.5, { SignText = r[2], SignStyle = "poster", Inmate = r[1], HeadId = r[3], Tilt = 0 }, caf)
	end

	------------------------------------------------------------------
	-- the Goob-O-Matic room
	------------------------------------------------------------------
	local M = LOBBY.machineRoom
	local mr = room("MachineRoom", M.x, M.x + M.w, LOBBY.roomCeiling)
	local mc = M.x + M.w / 2
	prop("arch", M.x + 10, F[1], 10, 12, mr, { Text = "CAFETERIA" })
	passage(M.x + 10, F[1], mr, "LobbyMachineRoom")
	prop("machineOff", mc - 22, F[1], 8, 11, mr)
	prop("machineOff", mc + 22, F[1], 8, 11, mr)
	sign("Sign", mc + 36, F[1] + 15, 13, 4.5, { SignText = "COINS ONLY. NO IOUs", SignStyle = "warning", Tilt = 0 }, mr)

	-- the Goob-O-Matic: trade coins for a random collectible head
	-- (stays a direct child of Lobby: the Cosmetics service looks for Lobby.GoobOMatic)
	local machine = newPart({ Name = "GoobOMatic", Size = Vector3.new(12, 15, 2), Position = Vector3.new(mc, F[1] + 7.5, z - 2.5), Color = Color3.fromRGB(150, 70, 200), CanCollide = false, CanQuery = true })
	local mp = Instance.new("ProximityPrompt")
	mp.ObjectText = ""
	mp.ActionText = string.format("Insert %d coins", Style.GoobOMatic.cost)
	mp.HoldDuration = 0
	mp.MaxActivationDistance = 9
	mp.RequiresLineOfSight = false
	mp.KeyboardKeyCode = Enum.KeyCode.E
	mp.Style = Enum.ProximityPromptStyle.Custom
	mp.Parent = machine
	machine.Parent = lobby
end

function Builder.rebuildAll()
	local levels = workspace:FindFirstChild("Levels")
	levels:ClearAllChildren()
	for i = 1, #Layouts do
		Builder.buildLevel(i).Parent = levels
		task.wait()
	end
	Builder.buildLobby()
	return #Layouts
end

return Builder
