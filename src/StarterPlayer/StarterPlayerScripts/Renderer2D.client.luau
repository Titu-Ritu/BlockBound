--!nocheck
--[[
	Renderer2D: draws the whole game as a flat cartoon "stage" made of UI.

	The real game still runs on 3D parts (physics, collisions, server logic). This
	script covers the 3D view with a full-screen ScreenGui and redraws every part of
	the current scene (lobby or level) as outlined cartoon tiles, items and goobers.
	A 2D camera follows the local player, clamped to the room.

	World (x, y) in studs -> pixels: px = (x - origin) * s, py = -y * s, inside the
	`world` frame, which is moved every frame. s = screen height / VIEW_STUDS.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local VIEW_STUDS = 52 -- how many studs tall the screen shows
local DEPTH = 0.8 -- 2.5D slab offset in studs
local INK = Color3.fromRGB(28, 20, 40)
local WHITE = Color3.new(1, 1, 1)
local CREAM = Color3.fromRGB(255, 246, 224)
local GOLD = Color3.fromRGB(255, 200, 50)
local Z = { backdrop = 1, side = 2, block = 3, item = 4, char = 6, water = 7, fx = 8, ui = 9 }

local s = 10 -- pixels per stud
local origin = 0 -- world x of the current scene's left edge
local bounds = nil

------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------
local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do
		i[k] = v
	end
	if parent then
		i.Parent = parent
	end
	return i
end

local function box(parent, props)
	props.BorderSizePixel = 0
	return new("Frame", props, parent)
end

local function corner(p, r)
	return new("UICorner", { CornerRadius = r or UDim.new(0, math.max(2, s * 0.55)) }, p)
end

local function round(p)
	return corner(p, UDim.new(1, 0))
end

local function stroke(p, th, col)
	return new("UIStroke", {
		Thickness = th or math.max(1.5, s * 0.18),
		Color = col or INK,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, p)
end

local function shine(p, top, bottom)
	return new("UIGradient", { Rotation = 90, Color = ColorSequence.new(top or WHITE, bottom or Color3.fromRGB(200, 198, 212)) }, p)
end

local function text(parent, props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamBlack
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or WHITE
	local l = new("TextLabel", props, parent)
	new("UIStroke", { Thickness = math.max(1.5, s * 0.15), Color = INK }, l)
	return l
end

local function darker(c, a)
	return c:Lerp(INK, a or 0.4)
end

local function lighter(c, a)
	return c:Lerp(WHITE, a or 0.35)
end

-- place a frame centred on world point (cx, cy) with a size in studs
local function place(f, cx, cy, sx, sy)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset((cx - origin) * s, -cy * s)
	if sx then
		f.Size = UDim2.fromOffset(sx * s, sy * s)
	end
end

------------------------------------------------------------------------
-- screen layers
------------------------------------------------------------------------
local gui = new("ScreenGui", {
	Name = "GooberStage",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 0,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local sky = box(gui, { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, ZIndex = 1 })
new("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(38, 20, 72)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(112, 48, 128)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 128, 112)),
	}),
}, sky)
local far = box(gui, { Name = "Far", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, ClipsDescendants = true })
local near = box(gui, { Name = "Near", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, ClipsDescendants = true })
local world = box(gui, { Name = "World", Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 4 })
local overlay = box(gui, { Name = "Curtains", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 })

local beams, strip = {}, nil

local function buildBackLayers()
	far:ClearAllChildren()
	near:ClearAllChildren()
	beams = {}
	local W, H = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	local rng = Random.new(7)
	for _ = 1, 45 do
		local d = rng:NextNumber(2, 4)
		local st = box(far, {
			Size = UDim2.fromOffset(d, d),
			Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber() * 0.5),
			BackgroundColor3 = Color3.fromRGB(255, 240, 200),
			BackgroundTransparency = rng:NextNumber(0.1, 0.6),
		})
		round(st)
	end
	-- moon
	local moon = box(far, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.78, 0.2), Size = UDim2.fromOffset(H * 0.13, H * 0.13), BackgroundColor3 = Color3.fromRGB(255, 236, 190) })
	round(moon)
	stroke(moon, 3, Color3.fromRGB(255, 210, 150))
	-- searchlights
	for i = 1, 4 do
		local b = box(far, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new((i - 0.5) / 4, 0, 0.75, 0),
			Size = UDim2.new(0, H * 0.14, 1.5, 0),
			BackgroundColor3 = Color3.fromRGB(255, 246, 200),
			BackgroundTransparency = 0.78,
		})
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.1) }, b)
		table.insert(beams, b)
	end
	-- prison skyline (two copies side by side so it can scroll forever)
	strip = box(near, { Name = "Strip", Size = UDim2.new(0, W * 2, 1, 0), BackgroundTransparency = 1 })
	local SIL = Color3.fromRGB(58, 34, 88)
	local towers = {}
	local x = 0
	while x < W do
		local tw = rng:NextNumber(0.07, 0.12) * H
		local th = rng:NextNumber(0.28, 0.5) * H
		table.insert(towers, { x = x, w = tw, h = th, win = rng:NextInteger(1, 3) })
		x += tw + rng:NextNumber(0.08, 0.2) * H
	end
	for copy = 0, 1 do
		for _, tw in towers do
			local f = box(strip, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, tw.x + copy * W, 1, 0), Size = UDim2.fromOffset(tw.w, tw.h), BackgroundColor3 = SIL })
			stroke(f, 3, Color3.fromRGB(40, 22, 62))
			for c = 0, 2 do
				box(f, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(c * 0.4, 0, 0, 0), Size = UDim2.new(0.2, 0, 0, tw.w * 0.25), BackgroundColor3 = SIL })
			end
			for k = 1, tw.win do
				local wf = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, k * tw.w * 0.55), Size = UDim2.fromOffset(tw.w * 0.3, tw.w * 0.36), BackgroundColor3 = Color3.fromRGB(255, 214, 110) })
				corner(wf, UDim.new(0.4, 0))
			end
		end
	end
	local wall = box(near, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.16), BackgroundColor3 = Color3.fromRGB(70, 42, 104) })
	stroke(wall, 3, Color3.fromRGB(40, 22, 62))
end

local function buildCurtains()
	overlay:ClearAllChildren()
	local W, H = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	local cw = math.floor(W * 0.06)
	local DARK, MID, LIGHT = Color3.fromRGB(118, 12, 34), Color3.fromRGB(196, 32, 54), Color3.fromRGB(236, 84, 92)
	for side = 0, 1 do
		local f = box(overlay, { Size = UDim2.new(0, cw, 1, 0), Position = UDim2.new(side, side == 1 and -cw or 0, 0, 0), BackgroundColor3 = WHITE, ZIndex = 1 })
		local kps = {}
		for i = 0, 8 do
			table.insert(kps, ColorSequenceKeypoint.new(i / 8, i % 2 == 0 and DARK or (i % 4 == 1 and LIGHT or MID)))
		end
		new("UIGradient", { Color = ColorSequence.new(kps) }, f)
		box(f, { Position = UDim2.new(side == 0 and 1 or 0, side == 0 and -4 or 0, 0, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = INK })
		local rope = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.new(1.1, 0, 0, 12), BackgroundColor3 = GOLD, ZIndex = 2 })
		round(rope)
		stroke(rope, 3)
		local tassel = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(side == 0 and 1 or 0, 0, 0.7, 4), Size = UDim2.fromOffset(14, 26), BackgroundColor3 = GOLD, ZIndex = 2 })
		corner(tassel, UDim.new(0.5, 0))
		stroke(tassel, 3)
	end
	local vh = math.floor(H * 0.055)
	local valance = box(overlay, { Size = UDim2.new(1, 0, 0, vh), BackgroundColor3 = WHITE, ZIndex = 3 })
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(DARK, MID) }, valance)
	box(overlay, { Position = UDim2.fromOffset(0, vh - 5), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = GOLD, ZIndex = 4 })
	local d = vh * 1.1
	local n = math.ceil(W / d)
	for i = 0, n do
		local sc = box(overlay, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(i * d + d / 2, vh), Size = UDim2.fromOffset(d, d * 0.8), BackgroundColor3 = MID, ZIndex = 2 })
		round(sc)
		stroke(sc, 3)
		if i % 3 == 1 then
			local t = box(overlay, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(i * d + d / 2, vh + d * 0.35), Size = UDim2.fromOffset(10, 16), BackgroundColor3 = GOLD, ZIndex = 2 })
			corner(t, UDim.new(0.5, 0))
			stroke(t, 2)
		end
	end
end

------------------------------------------------------------------------
-- records: one per drawn part
------------------------------------------------------------------------
local dynamic = {}
local goobers = {}
local bubbles = {}

local function R(rec, inst)
	if rec and rec.dyn then
		if inst:IsA("UIStroke") then
			table.insert(rec.strokes, { inst, inst.Transparency })
		elseif inst:IsA("TextLabel") then
			table.insert(rec.texts, { inst, inst.TextTransparency })
		else
			table.insert(rec.fills, { inst, inst.BackgroundTransparency })
		end
	end
	return inst
end

local function setAlpha(rec, a)
	if math.abs(a - rec.alpha) < 0.01 then
		return
	end
	rec.alpha = a
	local hidden = a >= 0.95
	for _, root in rec.roots do
		root.Visible = not hidden
	end
	if hidden then
		return
	end
	for _, e in rec.fills do
		e[1].BackgroundTransparency = e[2] + (1 - e[2]) * a
	end
	for _, e in rec.strokes do
		e[1].Transparency = e[2] + (1 - e[2]) * a
	end
	for _, e in rec.texts do
		e[1].TextTransparency = e[2] + (1 - e[2]) * a
	end
end

------------------------------------------------------------------------
-- effects
------------------------------------------------------------------------
local function burst(x, y, label, color, size)
	size = size or 6
	local root = box(world, { BackgroundTransparency = 1, ZIndex = Z.fx })
	place(root, x, y, size, size)
	local parts = {}
	for i = 1, 2 do
		local st = box(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), Rotation = i * 45 + math.random(-10, 10), BackgroundColor3 = i == 1 and color or lighter(color, 0.5), ZIndex = i })
		stroke(st, math.max(2, s * 0.22))
		table.insert(parts, st)
	end
	local lbl = text(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 0.5), Text = label, Rotation = math.random(-12, 12), ZIndex = 3 })
	local sc = new("UIScale", { Scale = 0.3 }, root)
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.4, function()
		if not root.Parent then
			return
		end
		local ti = TweenInfo.new(0.22)
		TweenService:Create(sc, ti, { Scale = 1.3 }):Play()
		TweenService:Create(lbl, ti, { TextTransparency = 1 }):Play()
		TweenService:Create(lbl:FindFirstChildOfClass("UIStroke"), ti, { Transparency = 1 }):Play()
		for _, p in parts do
			TweenService:Create(p, ti, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(p:FindFirstChildOfClass("UIStroke"), ti, { Transparency = 1 }):Play()
		end
		task.delay(0.25, function()
			root:Destroy()
		end)
	end)
end

local function sparkle(x, y, color, count)
	for i = 1, count or 7 do
		local a = (i / (count or 7)) * math.pi * 2 + math.random() * 0.5
		local d = box(world, { BackgroundColor3 = color, Rotation = 45, ZIndex = Z.fx })
		place(d, x, y, 0.9, 0.9)
		stroke(d, math.max(1.5, s * 0.12))
		local dist = math.random(25, 45) / 10
		local goal = UDim2.fromOffset((x + math.cos(a) * dist - origin) * s, -(y + math.sin(a) * dist) * s)
		TweenService:Create(d, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = goal, Rotation = 225, BackgroundTransparency = 1, Size = UDim2.fromOffset(0.3 * s, 0.3 * s) }):Play()
		TweenService:Create(d:FindFirstChildOfClass("UIStroke"), TweenInfo.new(0.45), { Transparency = 1 }):Play()
		task.delay(0.5, function()
			d:Destroy()
		end)
	end
end

------------------------------------------------------------------------
-- what kind of thing is this part?
------------------------------------------------------------------------
local TAG_KINDS = {
	{ "Gem", "gem" }, { "Contraband", "contraband" }, { "Exit", "exit" }, { "Checkpoint", "checkpoint" },
	{ "Teleporter", "teleporter" }, { "Crate", "crate" }, { "PressurePlate", "plate" }, { "Laser", "laser" },
	{ "RisingWater", "risingWater" }, { "Water", "water" }, { "Cloud", "cloud" }, { "Hazard", "hazard" },
	{ "Ice", "ice" }, { "Bounce", "bounce" }, { "Crumble", "crumble" }, { "Conveyor", "conveyor" },
	{ "TNT", "tnt" }, { "Breakable", "breakable" }, { "Door", "door" },
}

local function kindOf(p)
	if p.Name == "Backdrop" then
		return "backdrop"
	end
	if p:IsA("SpawnLocation") then
		return "spawn"
	end
	if p.Name == "Title" then
		return "title"
	end
	if p.Parent and p.Parent.Name == "Doors" and p:GetAttribute("LevelIndex") then
		return "lobbyDoor"
	end
	for _, tk in TAG_KINDS do
		if CollectionService:HasTag(p, tk[1]) then
			return tk[2]
		end
	end
	if p.Transparency >= 1 then
		return nil
	end
	return "solid"
end

local DYNAMIC = {
	gem = true, contraband = true, exit = true, checkpoint = true, teleporter = true, crate = true, plate = true,
	laser = true, risingWater = true, crumble = true, tnt = true, breakable = true, door = true, conveyor = true,
	title = true, lobbyDoor = true,
}

------------------------------------------------------------------------
-- tiles (solid-ish blocks drawn cell by cell)
------------------------------------------------------------------------
local function blockedAt(x, y, ignore)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignore }
	for _, q in workspace:GetPartBoundsInBox(CFrame.new(x, y, 0), Vector3.new(1, 1, 1), params) do
		if q.CanCollide and q.Transparency < 1 and not (q.Parent and q.Parent:FindFirstChildOfClass("Humanoid")) then
			return true
		end
	end
	return false
end

local DECOR = {}

DECOR.solid = function(rec, tile)
	local hl = R(rec, box(tile, { Position = UDim2.fromScale(0.14, 0.12), Size = UDim2.fromScale(0.3, 0.12), BackgroundColor3 = WHITE, BackgroundTransparency = 0.5 }))
	round(hl)
	local dot = R(rec, box(tile, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(0.86, 0.86), Size = UDim2.fromScale(0.12, 0.12), BackgroundColor3 = INK, BackgroundTransparency = 0.6 }))
	round(dot)
end

DECOR.ice = function(rec, tile)
	local st = R(rec, box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.45, 0.45), Size = UDim2.fromScale(0.14, 0.9), Rotation = 40, BackgroundColor3 = WHITE, BackgroundTransparency = 0.25 }))
	round(st)
	local st2 = R(rec, box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.72, 0.4), Size = UDim2.fromScale(0.07, 0.45), Rotation = 40, BackgroundColor3 = WHITE, BackgroundTransparency = 0.35 }))
	round(st2)
end

DECOR.bounce = function(rec, tile)
	local top = box(tile, { Size = UDim2.fromScale(1, 0.3), BackgroundColor3 = Color3.fromRGB(255, 120, 60) })
	corner(top)
	stroke(top)
	for k = 1, 2 do
		local coil = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45 + k * 0.17), Size = UDim2.fromScale(0.7, 0.07), BackgroundColor3 = INK })
		round(coil)
	end
end

DECOR.hazard = function(rec, tile, i, j, nx, ny, cont, part, cellPx)
	local stripe = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 1.4), Rotation = 45, BackgroundColor3 = Color3.fromRGB(150, 24, 40), BackgroundTransparency = 0.2 })
	tile.ClipsDescendants = true
	if (rec.spikesUp and j == 0) or (not rec.spikesUp and j == ny - 1) then
		for k = 0, 1 do
			local sp = box(cont, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale((i + 0.25 + k * 0.5) / nx, rec.spikesUp and 0 or 1),
				Size = UDim2.fromOffset(cellPx * 0.4, cellPx * 0.4),
				Rotation = 45,
				BackgroundColor3 = Color3.fromRGB(236, 236, 246),
				ZIndex = 0,
			})
			stroke(sp)
		end
	end
end

DECOR.crumble = function(rec, tile)
	for _, c in { { 0.35, 0.4, 35, 0.55 }, { 0.65, 0.62, -50, 0.45 }, { 0.45, 0.75, 70, 0.3 } } do
		R(rec, box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromScale(0.06, c[4]), Rotation = c[3], BackgroundColor3 = INK }))
	end
end

DECOR.tnt = function(rec, tile)
	R(rec, box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.4), BackgroundColor3 = CREAM }))
	R(rec, text(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.36), Text = "TNT", TextColor3 = Color3.fromRGB(220, 40, 40), ZIndex = 2 }))
	local fuse = R(rec, box(tile, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(0.08, 0.2), BackgroundColor3 = INK }))
end

DECOR.breakable = function(rec, tile)
	for _, r in { 40, -40 } do
		local plank = R(rec, box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.2, 1.15), Rotation = r, BackgroundColor3 = Color3.fromRGB(170, 120, 70) }))
		R(rec, stroke(plank, math.max(1, s * 0.1)))
	end
	tile.ClipsDescendants = true
end

DECOR.conveyor = function(rec, tile)
	local dir = (rec.part:GetAttribute("Speed") or 1) >= 0 and 1 or -1
	rec.dir = dir
	local belt = box(tile, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 0.4), BackgroundColor3 = Color3.fromRGB(46, 46, 66) })
	local lbl = text(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.5), Text = dir > 0 and ">>" or "<<", TextColor3 = GOLD, ZIndex = 2 })
	rec.anim = rec.anim or {}
	table.insert(rec.anim, lbl)
end

DECOR.door = function(rec, tile)
	for k = 1, 3 do
		R(rec, box(tile, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 4, 0), Size = UDim2.fromScale(0.08, 1), BackgroundColor3 = INK }))
	end
end

local function buildTiled(rec, part, kind)
	local p, size = part.Position, part.Size
	local color = part.Color
	local nx = math.max(1, math.round(size.X / 4))
	local ny = math.max(1, math.round(size.Y / 4))
	if nx * ny > 400 then
		nx, ny = 1, 1
	end
	if kind == "hazard" then
		rec.spikesUp = not blockedAt(p.X, p.Y + size.Y / 2 + 1, part)
	end
	local side = R(rec, box(world, { BackgroundColor3 = darker(color, 0.45), ZIndex = Z.side }))
	place(side, p.X + DEPTH, p.Y + DEPTH, size.X, size.Y)
	corner(side)
	R(rec, stroke(side))
	local cont = box(world, { BackgroundTransparency = 1, ZIndex = Z.block })
	place(cont, p.X, p.Y, size.X, size.Y)
	rec.roots = { side, cont }
	rec.tiles = {}
	local cellPx = math.min(size.X / nx, size.Y / ny) * s
	for i = 0, nx - 1 do
		for j = 0, ny - 1 do
			local tile = R(rec, box(cont, {
				Position = UDim2.fromScale(i / nx, j / ny),
				Size = UDim2.fromScale(1 / nx, 1 / ny),
				BackgroundColor3 = color,
				BackgroundTransparency = kind == "ice" and 0.08 or 0,
				ZIndex = 1,
				ClipsDescendants = kind == "conveyor",
			}))
			corner(tile)
			R(rec, stroke(tile))
			shine(tile)
			table.insert(rec.tiles, tile)
			local deco = DECOR[kind]
			if deco then
				deco(rec, tile, i, j, nx, ny, cont, part, cellPx)
			end
		end
	end
end

------------------------------------------------------------------------
-- builders per kind; each may set rec.update(rec, t, dt)
------------------------------------------------------------------------
local BUILD = {}

local function tiledKind(kind)
	return function(rec, part)
		buildTiled(rec, part, kind)
	end
end
for _, k in { "solid", "ice", "bounce", "hazard" } do
	BUILD[k] = tiledKind(k)
end

BUILD.crumble = function(rec, part)
	buildTiled(rec, part, "crumble")
	rec.update = function(r)
		local a = part.Transparency
		if a >= 0.85 and not r.gone then
			r.gone = true
			sparkle(part.Position.X, part.Position.Y, part.Color, 6)
			a = 1
		elseif a < 0.85 then
			r.gone = false
		end
		setAlpha(r, r.gone and 1 or a * 0.6)
	end
end

BUILD.breakable = function(rec, part)
	buildTiled(rec, part, "breakable")
	rec.update = function(r)
		local gone = part.Transparency >= 0.95 or part:GetAttribute("Broken") == true
		if gone and not r.gone then
			sparkle(part.Position.X, part.Position.Y, part.Color, 8)
		end
		r.gone = gone
		setAlpha(r, gone and 1 or 0)
	end
end

BUILD.door = function(rec, part)
	buildTiled(rec, part, "door")
	rec.update = function(r)
		setAlpha(r, part:GetAttribute("Open") and 0.8 or 0)
	end
end

BUILD.tnt = function(rec, part)
	buildTiled(rec, part, "tnt")
	rec.update = function(r)
		local gone = part.Transparency >= 0.95
		setAlpha(r, gone and 1 or 0)
		if r.lastColor ~= part.Color then
			r.lastColor = part.Color
			for _, tile in r.tiles do
				tile.BackgroundColor3 = part.Color
			end
		end
	end
end

BUILD.conveyor = function(rec, part)
	buildTiled(rec, part, "conveyor")
	rec.update = function(r, t)
		local off = ((t * 1.2) % 1) * r.dir
		for _, lbl in r.anim do
			lbl.Position = UDim2.fromScale(0.5 + off - r.dir * 0.5, 0.5)
		end
	end
end

BUILD.backdrop = function(rec, part)
	local p, sz = part.Position, part.Size
	local f = box(world, { BackgroundColor3 = part.Color, ZIndex = Z.backdrop })
	place(f, p.X, p.Y, sz.X, sz.Y)
	shine(f, Color3.fromRGB(215, 205, 240), Color3.fromRGB(255, 255, 255))
	stroke(f, math.max(3, s * 0.35))
	corner(f, UDim.new(0, s))
	local line = darker(part.Color, 0.3)
	local rows = math.max(1, math.floor(sz.Y / 4))
	local lt = math.max(1, math.floor(s * 0.14))
	for r = 1, rows - 1 do
		box(f, { Position = UDim2.new(0, 0, r / rows, 0), Size = UDim2.new(1, 0, 0, lt), BackgroundColor3 = line })
	end
	local cols = math.floor(sz.X / 8)
	if rows * cols < 1500 then
		for r = 0, rows - 1 do
			for c = 0, cols do
				local xs = (c * 8 + (r % 2) * 4) / sz.X
				if xs > 0.005 and xs < 0.995 then
					box(f, { Position = UDim2.new(xs, 0, r / rows, 0), Size = UDim2.new(0, lt, 1 / rows, 0), BackgroundColor3 = line })
				end
			end
		end
	end
	-- barred prison windows
	if sz.Y >= 40 then
		local n = math.floor(sz.X / 36)
		for k = 1, n do
			local wx = (k - 0.5) / n
			local w = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(wx, 0.3), Size = UDim2.fromOffset(6 * s, 5 * s), BackgroundColor3 = Color3.fromRGB(120, 70, 150), ZIndex = 2 })
			new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(90, 60, 170), Color3.fromRGB(255, 150, 130)) }, w)
			corner(w, UDim.new(0.5, 0))
			stroke(w, math.max(2, s * 0.25))
			for b = 1, 3 do
				box(w, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(b / 4, 0), Size = UDim2.new(0, math.max(2, s * 0.3), 1, 0), BackgroundColor3 = INK, ZIndex = 3 })
			end
		end
	end
end

local function wavesOn(frame, widthStuds, rec)
	local n = math.max(1, math.floor(widthStuds / 2.5))
	for k = 0, n - 1 do
		local wv = box(frame, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((k + 0.5) / n, 0), Size = UDim2.fromOffset(2.6 * s, 1.1 * s), BackgroundColor3 = Color3.fromRGB(150, 210, 255) })
		round(wv)
		if rec then
			rec.waves = rec.waves or {}
			table.insert(rec.waves, wv)
		end
	end
end

BUILD.water = function(rec, part)
	local p, sz = part.Position, part.Size
	local f = box(world, { BackgroundColor3 = Color3.fromRGB(60, 140, 250), BackgroundTransparency = 0.3, ZIndex = Z.water })
	place(f, p.X, p.Y, sz.X, sz.Y)
	wavesOn(f, sz.X)
end

BUILD.risingWater = function(rec, part)
	local sz = part.Size
	local f = box(world, { BackgroundColor3 = Color3.fromRGB(60, 140, 250), BackgroundTransparency = 0.3, ZIndex = Z.water })
	wavesOn(f, sz.X, rec)
	rec.update = function(r, t)
		local pp = part.Position
		place(f, pp.X, pp.Y, part.Size.X, part.Size.Y)
		for k, wv in r.waves do
			wv.Position = UDim2.new(wv.Position.X.Scale, 0, 0, math.sin(t * 3 + k) * s * 0.25)
		end
	end
end

BUILD.cloud = function(rec, part)
	local p, sz = part.Position, part.Size
	local cont = box(world, { BackgroundTransparency = 1, ZIndex = Z.block })
	place(cont, p.X, p.Y, sz.X, 1.8)
	local n = math.max(2, math.floor(sz.X / 2.6))
	for k = 0, n - 1 do
		local puff = box(cont, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((k + 0.5) / n, 0.15), Size = UDim2.fromOffset(2.6 * s, 2.2 * s), BackgroundColor3 = WHITE, ZIndex = 1 })
		round(puff)
		stroke(puff)
	end
	local pill = box(cont, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, ZIndex = 2 })
	round(pill)
	stroke(pill)
	shine(pill, WHITE, Color3.fromRGB(205, 220, 255))
	local cover = box(cont, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, -0.1), Size = UDim2.new(1, -s * 1.2, 0.7, 0), BackgroundColor3 = WHITE, ZIndex = 3 })
	round(cover)
end

BUILD.spawn = function(rec, part)
	local p, sz = part.Position, part.Size
	local f = box(world, { BackgroundColor3 = part.Color, ZIndex = Z.item })
	place(f, p.X, p.Y, sz.X, sz.Y)
	round(f)
	stroke(f)
end

BUILD.plate = function(rec, part)
	local p, sz = part.Position, part.Size
	local cont = box(world, { BackgroundTransparency = 1, ZIndex = Z.item })
	place(cont, p.X, p.Y - sz.Y / 2 + 0.6, sz.X, 1.2)
	local base = box(cont, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0.45), BackgroundColor3 = Color3.fromRGB(120, 120, 140), ZIndex = 2 })
	corner(base)
	stroke(base)
	local button = box(cont, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(0.75, 0.6), BackgroundColor3 = part:GetAttribute("OrigColor") or part.Color, ZIndex = 1 })
	corner(button)
	stroke(button)
	shine(button)
	rec.update = function()
		local pressed = part:GetAttribute("Pressed") == true
		button.Position = UDim2.fromScale(0.5, pressed and 0.85 or 0.7)
		button.Size = UDim2.fromScale(0.75, pressed and 0.35 or 0.6)
	end
end

BUILD.laser = function(rec, part)
	local p, sz = part.Position, part.Size
	local glow = box(world, { BackgroundColor3 = part.Color, BackgroundTransparency = 0.55, ZIndex = Z.item })
	place(glow, p.X, p.Y, 1.6, sz.Y)
	round(glow)
	local core = box(glow, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.35, 1), BackgroundColor3 = Color3.fromRGB(255, 230, 235) })
	round(core)
	for _, dy in { sz.Y / 2, -sz.Y / 2 } do
		local cap = box(world, { BackgroundColor3 = Color3.fromRGB(110, 110, 130), ZIndex = Z.item + 1 })
		place(cap, p.X, p.Y + dy, 2.4, 1.2)
		corner(cap)
		stroke(cap)
		local led = box(cap, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.5), BackgroundColor3 = part.Color })
		round(led)
	end
	rec.update = function(r, t)
		local on = part.Transparency < 0.5
		glow.Visible = on
		if on then
			glow.Size = UDim2.fromOffset((1.4 + math.sin(t * 30) * 0.25) * s, sz.Y * s)
		end
	end
end

BUILD.gem = function(rec, part)
	local p = part.Position
	local cont = box(world, { BackgroundTransparency = 1, ZIndex = Z.item })
	place(cont, p.X, p.Y, 2.4, 2.4)
	local d = box(cont, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.68, 0.68), Rotation = 45, BackgroundColor3 = Color3.fromRGB(70, 240, 190) })
	corner(d, UDim.new(0.15, 0))
	stroke(d, math.max(2, s * 0.2))
	shine(d, WHITE, Color3.fromRGB(150, 180, 220))
	local glint = box(cont, { Position = UDim2.fromScale(0.36, 0.3), Size = UDim2.fromScale(0.14, 0.14), BackgroundColor3 = WHITE, Rotation = 45 })
	local shown = true
	rec.update = function(r, t)
		local vis = part.Transparency < 0.95
		if shown and not vis then
			sparkle(p.X, p.Y, Color3.fromRGB(70, 240, 190), 8)
			burst(p.X, p.Y + 2, "+1", Color3.fromRGB(70, 240, 190), 4)
		end
		shown = vis
		cont.Visible = vis
		if vis then
			cont.Position = UDim2.fromOffset((p.X - origin) * s, -(p.Y + math.sin(t * 3 + p.X) * 0.35) * s)
			d.Rotation = 45 + math.sin(t * 2 + p.X) * 8
		end
	end
end

BUILD.contraband = function(rec, part)
	local p = part.Position
	local cont = box(world, { BackgroundColor3 = Color3.fromRGB(255, 100, 200), ZIndex = Z.item })
	place(cont, p.X, p.Y, 2.6, 2.6)
	round(cont)
	stroke(cont, math.max(2, s * 0.2))
	shine(cont)
	local star = text(cont, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.9, 0.9), Text = "★", Font = Enum.Font.GothamBlack, TextColor3 = GOLD })
	local shown = true
	rec.update = function(r, t)
		local vis = part.Transparency < 0.95
		if shown and not vis then
			sparkle(p.X, p.Y, GOLD, 10)
			burst(p.X, p.Y + 2, "SECRET!", Color3.fromRGB(255, 100, 200), 6)
		end
		shown = vis
		cont.Visible = vis
		if vis then
			cont.Rotation = math.sin(t * 2.5) * 15
		end
	end
end

BUILD.exit = function(rec, part)
	local p, sz = part.Position, part.Size
	local frame = box(world, { BackgroundColor3 = Color3.fromRGB(34, 28, 52), ZIndex = Z.item })
	place(frame, p.X, p.Y, sz.X + 0.8, sz.Y)
	corner(frame, UDim.new(0.3, 0))
	stroke(frame, math.max(3, s * 0.3), Color3.fromRGB(110, 110, 130))
	local glow = box(frame, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(120, 255, 150), BackgroundTransparency = 1 })
	corner(glow, UDim.new(0.3, 0))
	local bars = {}
	for k = 1, 3 do
		table.insert(bars, box(frame, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 4, 0.05), Size = UDim2.new(0, math.max(3, s * 0.4), 0.9, 0), BackgroundColor3 = Color3.fromRGB(150, 150, 170), ZIndex = 2 }))
	end
	local sign = box(world, { BackgroundColor3 = Color3.fromRGB(220, 50, 60), ZIndex = Z.item + 1 })
	place(sign, p.X, p.Y + sz.Y / 2 + 1.4, 5.5, 2.2)
	corner(sign)
	stroke(sign, math.max(2, s * 0.2))
	text(sign, { Size = UDim2.fromScale(1, 1), Text = "EXIT" })
	local sc = new("UIScale", {}, sign)
	rec.update = function(r, t)
		local open = part:GetAttribute("Open") == true
		for _, b in bars do
			b.Visible = not open
		end
		glow.BackgroundTransparency = open and (0.35 + math.sin(t * 5) * 0.2) or 1
		sign.BackgroundColor3 = open and Color3.fromRGB(70, 200, 100) or Color3.fromRGB(220, 50, 60)
		sc.Scale = open and (1 + math.abs(math.sin(t * 4)) * 0.12) or 1
	end
end

BUILD.checkpoint = function(rec, part)
	local p, sz = part.Position, part.Size
	local pole = box(world, { BackgroundColor3 = Color3.fromRGB(200, 200, 215), ZIndex = Z.item })
	place(pole, p.X, p.Y, 0.6, sz.Y)
	round(pole)
	stroke(pole)
	local flag = box(world, { AnchorPoint = Vector2.new(0, 0), BackgroundColor3 = part.Color, ZIndex = Z.item })
	flag.Position = UDim2.fromOffset((p.X + 0.3 - origin) * s, -(p.Y + sz.Y / 2) * s)
	flag.Size = UDim2.fromOffset(2.6 * s, 1.8 * s)
	corner(flag, UDim.new(0, s * 0.3))
	stroke(flag)
	rec.update = function(r, t)
		flag.BackgroundColor3 = part.Color
		flag.Rotation = math.sin(t * 4 + p.X) * 4
	end
end

BUILD.teleporter = function(rec, part)
	local p = part.Position
	local ring = box(world, { BackgroundColor3 = WHITE, ZIndex = Z.item })
	place(ring, p.X, p.Y, 3.4, 3.4)
	round(ring)
	stroke(ring, math.max(2, s * 0.22))
	local g = new("UIGradient", { Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 70, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 160, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 70, 255)),
	}) }, ring)
	local hole = box(ring, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(40, 20, 70) })
	round(hole)
	stroke(hole)
	rec.update = function(r, t)
		g.Rotation = (t * 240) % 360
	end
end

BUILD.crate = function(rec, part)
	local sz = part.Size
	local f = box(world, { BackgroundColor3 = Color3.fromRGB(196, 132, 70), ZIndex = Z.item + 1 })
	corner(f, UDim.new(0, s * 0.35))
	stroke(f, math.max(2, s * 0.2))
	shine(f)
	local inner = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.7), BackgroundTransparency = 1 })
	stroke(inner, math.max(1.5, s * 0.14), Color3.fromRGB(120, 70, 30))
	for _, r in { 45, -45 } do
		box(inner, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 1.35), Rotation = r, BackgroundColor3 = Color3.fromRGB(150, 95, 45) })
	end
	inner.ClipsDescendants = true
	rec.update = function()
		local pp = part.Position
		place(f, pp.X, pp.Y, sz.X, sz.Y)
		f.Rotation = -part.Orientation.Z
	end
end

BUILD.lobbyDoor = function(rec, part)
	local p, sz = part.Position, part.Size
	local sg = part:FindFirstChildWhichIsA("SurfaceGui")
	local num = sg and sg:FindFirstChild("Number") and sg.Number.Text or "?"
	local title = sg and sg:FindFirstChild("Title") and sg.Title.Text or ""
	local frame = box(world, { BackgroundColor3 = Color3.fromRGB(80, 60, 100), ZIndex = Z.item })
	place(frame, p.X, p.Y + 0.4, sz.X + 1.4, sz.Y + 0.8)
	corner(frame, UDim.new(0.25, 0))
	stroke(frame, math.max(2, s * 0.22))
	local door = box(frame, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.8, 0.9), BackgroundColor3 = part.Color, ZIndex = 2 })
	corner(door, UDim.new(0.25, 0))
	stroke(door, math.max(2, s * 0.2))
	shine(door)
	for k = 0, 1 do
		local panel = box(door, { Position = UDim2.fromScale(0.18, 0.42 + k * 0.28), Size = UDim2.fromScale(0.64, 0.2), BackgroundTransparency = 1, ZIndex = 3 })
		corner(panel)
		stroke(panel, math.max(1.5, s * 0.12), darker(part.Color, 0.5))
	end
	local knob = box(door, { Position = UDim2.fromScale(0.74, 0.58), Size = UDim2.fromScale(0.13, 0.09), BackgroundColor3 = GOLD, ZIndex = 4 })
	round(knob)
	stroke(knob, math.max(1.5, s * 0.12))
	local numLbl = text(door, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.8, 0.3), Text = num, ZIndex = 4 })
	local plaque = box(world, { BackgroundColor3 = CREAM, ZIndex = Z.item })
	place(plaque, p.X, p.Y + sz.Y / 2 + 2.2, 11, 2)
	corner(plaque)
	stroke(plaque, math.max(2, s * 0.18))
	text(plaque, { Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.9, 0.8), Text = string.upper(title), TextColor3 = Color3.fromRGB(255, 120, 70) })
	rec.update = function()
		door.BackgroundColor3 = part.Color
	end
end

BUILD.title = function(rec, part)
	local p, sz = part.Position, part.Size
	local f = box(world, { BackgroundColor3 = Color3.fromRGB(60, 24, 70), ZIndex = Z.item })
	place(f, p.X, p.Y, sz.X, sz.Y)
	corner(f, UDim.new(0, s * 1.2))
	stroke(f, math.max(3, s * 0.4), GOLD)
	local lbl = text(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.6), Text = "GOOBER BREAKOUT", TextColor3 = Color3.fromRGB(255, 220, 90), ZIndex = 3 })
	lbl:FindFirstChildOfClass("UIStroke").Thickness = math.max(2, s * 0.3)
	local bulbs = {}
	local n = math.floor(sz.X / 2.2)
	for _, yy in { 0.06, 0.94 } do
		for k = 0, n - 1 do
			local b = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((k + 0.5) / n, yy), Size = UDim2.fromOffset(0.8 * s, 0.8 * s), BackgroundColor3 = WHITE, ZIndex = 2 })
			round(b)
			table.insert(bulbs, b)
		end
	end
	local sub = text(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1.05), Size = UDim2.fromScale(0.7, 0.28), Text = "~ a goober planet prison production ~", Font = Enum.Font.GothamBold, TextColor3 = CREAM, ZIndex = 3 })
	rec.update = function(r, t)
		local phase = math.floor(t * 4) % 2
		for k, b in bulbs do
			b.BackgroundColor3 = (k % 2 == phase) and Color3.fromRGB(255, 240, 150) or Color3.fromRGB(150, 100, 60)
		end
	end
end

------------------------------------------------------------------------
-- goobers (the players)
------------------------------------------------------------------------
local GOOBER_COLORS = {
	Color3.fromRGB(255, 146, 60), Color3.fromRGB(90, 200, 255), Color3.fromRGB(255, 110, 180),
	Color3.fromRGB(140, 226, 90), Color3.fromRGB(180, 130, 255), Color3.fromRGB(255, 214, 70),
}

-- Rig coordinates are in studs relative to the rig centre (2.4 studs above the feet), y up.
-- The drawing is a bit bigger than the hitbox so the goober reads clearly on screen.
local RIG_SCALE = 1.3
-- Goober head shape: "round" (blob) or "square" (chunky block head). Flip to compare.
local HEAD_STYLE = "square"
local SQUARE = HEAD_STYLE == "square"
local HEAD_W, HEAD_H = SQUARE and 2.7 or 2.8, SQUARE and 2.6 or 2.45
local function P(x, y)
	return UDim2.fromOffset(x * s, -y * s)
end

local function makeLimb(rig, x, y, len, w, col, z, tipW, tipH, tipCol)
	local th = math.max(1.5, s * 0.16)
	local pivot = box(rig, { Size = UDim2.fromOffset(0, 0), Position = P(x, y), BackgroundTransparency = 1, ZIndex = z })
	local seg = box(pivot, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(w * s, len * s), BackgroundColor3 = col, ZIndex = 1 })
	round(seg)
	stroke(seg, th)
	local tip = box(pivot, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, len * s), Size = UDim2.fromOffset(tipW * s, tipH * s), BackgroundColor3 = tipCol, ZIndex = 2 })
	round(tip)
	stroke(tip, th)
	return { pivot = pivot, tip = tip, len = len, tipW = tipW, tipH = tipH }
end

local function makeGoober(plr)
	local col = GOOBER_COLORS[(plr.UserId % #GOOBER_COLORS) + 1]
	local th = math.max(2, s * 0.2)
	local root = box(world, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(3.4 * s, 4.8 * s), BackgroundTransparency = 1, ZIndex = Z.char })
	local rig = box(root, { Size = UDim2.fromOffset(0, 0), Position = UDim2.new(0.5, 0, 1, -2.4 * s), BackgroundTransparency = 1 })
	new("UIScale", { Scale = RIG_SCALE }, rig)

	local shirt = Color3.fromRGB(245, 236, 214)
	local backArm = makeLimb(rig, 0.12, -0.5, 1.45, 0.38, darker(shirt, 0.2), 1, 0.74, 0.74, darker(col, 0.2))
	local backLeg = makeLimb(rig, 0.3, -1.4, 0.95, 0.42, darker(col, 0.45), 2, 0.9, 0.48, darker(INK, -0.4))
	local frontLeg = makeLimb(rig, -0.3, -1.4, 0.95, 0.42, darker(col, 0.35), 3, 0.9, 0.48, INK:Lerp(WHITE, 0.15))

	-- little striped prison shirt
	local body = box(rig, { AnchorPoint = Vector2.new(0.5, 0.5), Position = P(0, -0.75), Size = UDim2.fromOffset(1.6 * s, 1.45 * s), BackgroundColor3 = shirt, ZIndex = 4 })
	corner(body, UDim.new(0.38, 0))
	stroke(body, th)
	body.ClipsDescendants = true
	for k = 1, 2 do
		box(body, { Position = UDim2.fromScale(0, 0.18 + k * 0.26), Size = UDim2.fromScale(1, 0.14), BackgroundColor3 = Color3.fromRGB(70, 60, 90), ZIndex = 4 })
	end

	-- big head
	local head = box(rig, { AnchorPoint = Vector2.new(0.5, 0.5), Position = P(0, 1.0), Size = UDim2.fromOffset(HEAD_W * s, HEAD_H * s), BackgroundColor3 = col, ZIndex = 6 })
	corner(head, UDim.new(SQUARE and 0.14 or 0.42, 0))
	stroke(head, th)
	shine(head, WHITE, Color3.fromRGB(210, 200, 220))
	local stalk = box(head, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(SQUARE and 0.8 or 0.55, 0.04), Size = UDim2.new(0, math.max(2, s * 0.16), 0.25, 0), BackgroundColor3 = INK, ZIndex = 4, Rotation = SQUARE and 22 or 10 })
	local bulb = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(SQUARE and 0.88 or 0.6, -0.2), Size = UDim2.fromOffset(0.62 * s, 0.62 * s), BackgroundColor3 = GOLD, ZIndex = 4 })
	round(bulb)
	stroke(bulb, th * 0.8)
	local cheek = {}
	for i = 1, 2 do
		local c = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(i == 1 and 0.18 or 0.82, 0.68), Size = UDim2.fromScale(0.16, 0.1), BackgroundColor3 = Color3.fromRGB(255, 120, 140), BackgroundTransparency = 0.35, ZIndex = 6 })
		round(c)
		cheek[i] = c
	end
	local eyes = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.72, 0.42), BackgroundTransparency = 1, ZIndex = 6 })
	local pupils, eyeFrames = {}, {}
	for i = 1, 2 do
		local e = box(eyes, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(i == 1 and 0.27 or 0.73, 0.5), Size = UDim2.fromScale(0.44, 1), BackgroundColor3 = WHITE, ZIndex = 6 })
		if SQUARE then
			-- goofy mismatched eyes
			new("UIScale", { Scale = i == 1 and 0.85 or 1.12 }, e)
		end
		corner(e, UDim.new(0.5, 0))
		stroke(e, th * 0.85)
		local pu = box(e, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.6, 0.55), Size = UDim2.fromScale(0.46, 0.5), BackgroundColor3 = INK, ZIndex = 7 })
		corner(pu, UDim.new(0.5, 0))
		local gl = box(pu, { Position = UDim2.fromScale(0.18, 0.14), Size = UDim2.fromScale(0.36, 0.32), BackgroundColor3 = WHITE, ZIndex = 8 })
		round(gl)
		pupils[i], eyeFrames[i] = pu, e
	end
	local mouth = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.fromScale(0.26, 0.08), BackgroundColor3 = INK, ZIndex = 6 })
	round(mouth)
	if SQUARE then
		local teeth = box(mouth, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromScale(0.7, 0.32), BackgroundColor3 = WHITE, ZIndex = 8 })
		corner(teeth, UDim.new(0.3, 0))
	end
	local tongue = box(mouth, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.6, 0.45), BackgroundColor3 = Color3.fromRGB(255, 110, 130), ZIndex = 7, Visible = false })
	round(tongue)

	local frontArm = makeLimb(rig, -0.12, -0.5, 1.45, 0.38, shirt, 5, 0.74, 0.74, col)

	if plr ~= player then
		text(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -3 * s), Size = UDim2.fromOffset(160, 22), Text = plr.DisplayName, Font = Enum.Font.GothamBold, TextColor3 = col, ZIndex = 10 })
	end
	return {
		root = root, rig = rig, head = head, body = body, pupils = pupils, eyes = eyeFrames, mouth = mouth, tongue = tongue,
		arms = { front = frontArm, back = backArm }, legs = { front = frontLeg, back = backLeg },
		face = 1, squash = 0, grounded = true, airVy = 0, nextBlink = os.clock() + 2, dead = false,
		phase = 0, punchT = 0, spin = 0, pose = {},
	}
end

-- smoothly move a limb toward an angle ("forward" degrees, 0 = hanging down)
local function aim(g, limb, key, target, dt, speed)
	local cur = g.pose[key] or 0
	cur += (target - cur) * math.min(1, dt * (speed or 18))
	g.pose[key] = cur
	limb.pivot.Rotation = -g.face * cur
end

local function notePunch(pos)
	for plr, g in goobers do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - pos).Magnitude < 5 then
			g.punchT = 0.22
		end
	end
end

local function updateGoober(g, plr, t, dt, myLevel)
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) or (plr:GetAttribute("InLevel") or 0) ~= myLevel then
		g.root.Visible = false
		return
	end
	if g.char ~= char then
		g.char, g.dead, g.spin = char, false, 0
	end
	local pos = hrp.Position
	if hum.Health <= 0 then
		if not g.dead then
			g.dead = true
			sparkle(pos.X, pos.Y, GOOBER_COLORS[(plr.UserId % #GOOBER_COLORS) + 1], 12)
			burst(pos.X, pos.Y + 1, "OOF!", Color3.fromRGB(200, 200, 220), 6)
		end
		g.root.Visible = false
		return
	end
	g.root.Visible = true

	local feetY = pos.Y - hrp.Size.Y / 2 - hum.HipHeight
	local vel = hrp.AssemblyLinearVelocity
	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	local carried = plr:GetAttribute("CarriedBy") ~= nil
	local carrying = plr:GetAttribute("Carrying") ~= nil
	if math.abs(vel.X) > 1.5 and not carried then
		g.face = vel.X > 0 and 1 or -1
	end
	if grounded and not g.grounded and g.airVy < -25 then
		g.squash = 1
	end
	if not grounded then
		g.airVy = vel.Y
	end
	g.grounded = grounded
	g.squash = math.max(0, g.squash - dt * 5)
	g.punchT = math.max(0, g.punchT - dt)

	-- thrown / knocked back: tumble head over heels
	local tumbling = (not grounded and math.abs(vel.X) > 40) or carried
	if tumbling and not carried then
		g.spin += g.face * 900 * dt
	else
		local target = math.round(g.spin / 360) * 360
		g.spin += (target - g.spin) * math.min(1, dt * 14)
		if math.abs(g.spin - target) < 1 then
			g.spin = 0
		end
	end

	local speed = math.abs(vel.X)
	local run = grounded and math.clamp(speed / 22, 0, 1) or 0
	g.phase += dt * (grounded and (6 + speed * 0.55) or 0)
	local sw = math.sin(g.phase)
	local bob = grounded and math.abs(math.cos(g.phase)) * 0.22 * run or 0
	local breathe = math.sin(t * 2.4) * 0.05

	-- pose
	local A = g.arms
	local L = g.legs
	if carried then
		aim(g, A.front, "af", 90 + math.sin(t * 22) * 30, dt, 30)
		aim(g, A.back, "ab", -90 + math.cos(t * 22) * 30, dt, 30)
		aim(g, L.front, "lf", math.sin(t * 20) * 40, dt, 30)
		aim(g, L.back, "lb", -math.sin(t * 20) * 40, dt, 30)
	elseif carrying then
		aim(g, A.front, "af", 125, dt)
		aim(g, A.back, "ab", -125, dt)
		aim(g, L.front, "lf", grounded and 35 * sw * run or 20, dt)
		aim(g, L.back, "lb", grounded and -35 * sw * run or -15, dt)
	elseif not grounded then
		if vel.Y > 5 then -- rising: arms up, knees tucked
			aim(g, A.front, "af", 100, dt, 22)
			aim(g, A.back, "ab", -115, dt, 22)
			aim(g, L.front, "lf", 45, dt, 22)
			aim(g, L.back, "lb", -15, dt, 22)
		else -- falling: windmill flail
			aim(g, A.front, "af", 85 + math.sin(t * 24) * 35, dt, 30)
			aim(g, A.back, "ab", -95 + math.cos(t * 24) * 35, dt, 30)
			aim(g, L.front, "lf", 20 + math.sin(t * 18) * 15, dt, 30)
			aim(g, L.back, "lb", -20 - math.sin(t * 18) * 15, dt, 30)
		end
	else
		local idleArm = 10 + math.sin(t * 2.4) * 4
		aim(g, A.front, "af", run > 0.05 and -55 * sw * run or idleArm, dt, 25)
		aim(g, A.back, "ab", run > 0.05 and 55 * sw * run or -idleArm, dt, 25)
		aim(g, L.front, "lf", 45 * sw * run, dt, 25)
		aim(g, L.back, "lb", -45 * sw * run, dt, 25)
	end
	if g.punchT > 0 then
		g.pose.af = 95
		A.front.pivot.Rotation = -g.face * 95
		A.front.tip.Size = UDim2.fromOffset(A.front.tipW * 1.5 * s, A.front.tipH * 1.5 * s)
	else
		A.front.tip.Size = UDim2.fromOffset(A.front.tipW * s, A.front.tipH * s)
	end
	-- shoes point the way we face
	for _, leg in { L.front, L.back } do
		leg.tip.Position = UDim2.fromOffset(g.face * 0.2 * s, leg.len * s)
	end

	-- body placement, lean, squash and stretch
	local lean = g.punchT > 0 and 14 or (grounded and 9 * run or math.clamp(vel.X * 0.25, -10, 10) * g.face)
	g.rig.Rotation = g.face * lean + g.spin
	g.rig.Position = UDim2.new(0.5, 0, 1, -(2.4 * RIG_SCALE + bob - g.squash * 0.35) * s)
	local hx, hy = 1, 1
	if not grounded and not tumbling then
		local k = math.clamp(math.abs(vel.Y) / 220, 0, 0.14)
		hx, hy = 1 - k, 1 + k
	end
	hx += g.squash * 0.22 + breathe * 0.3
	hy -= g.squash * 0.2 - breathe * 0.3
	g.head.Size = UDim2.fromOffset(HEAD_W * hx * s, HEAD_H * hy * s)
	g.head.Position = P(0, 1.0 - g.squash * 0.2)
	g.head.Rotation = -g.face * lean * 0.5 + (grounded and math.sin(g.phase * 0.5) * 4 * run or 0)
	g.root.Position = UDim2.fromOffset((pos.X - origin) * s, -feetY * s)

	-- face
	local look = math.clamp(-vel.Y / 300, -0.15, 0.15)
	for _, pu in g.pupils do
		pu.Position = UDim2.fromScale(0.5 + 0.18 * g.face, 0.55 + look)
	end
	local blinking = false
	if t > g.nextBlink then
		if t > g.nextBlink + 0.12 then
			g.nextBlink = t + 2 + math.random() * 2.5
		else
			blinking = true
		end
	end
	local scared = tumbling or carried or (not grounded and vel.Y < -40)
	for _, e in g.eyes do
		e.Size = UDim2.fromScale(scared and 0.5 or 0.44, blinking and 0.12 or (scared and 1.15 or 1))
	end
	if scared or g.punchT > 0 then
		g.mouth.Size = UDim2.fromScale(0.24, 0.24)
		g.tongue.Visible = true
	elseif not grounded then
		g.mouth.Size = UDim2.fromScale(0.14, 0.14)
		g.tongue.Visible = false
	else
		g.mouth.Size = SQUARE and UDim2.fromScale(0.4 + run * 0.06, 0.13) or UDim2.fromScale(0.26 + run * 0.06, 0.08)
		g.tongue.Visible = false
	end
	g.mouth.Position = UDim2.fromScale(0.5 + 0.08 * g.face, 0.78)
end

------------------------------------------------------------------------
-- custom interaction bubble (replaces Roblox's default prompt look)
------------------------------------------------------------------------
local function makeBubble(prompt)
	local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = CREAM, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(230, 58), ZIndex = Z.ui }, world)
	corner(b, UDim.new(0, 14))
	stroke(b, 3)
	local key = box(b, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = GOLD, ZIndex = Z.ui })
	corner(key, UDim.new(0, 8))
	stroke(key, 3)
	local touch = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled
	text(key, { Size = UDim2.fromScale(1, 1), Text = touch and "TAP" or "E", ZIndex = Z.ui })
	text(b, { Position = UDim2.fromOffset(56, 6), Size = UDim2.new(1, -64, 0, 26), Text = prompt.ObjectText, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 120, 70), ZIndex = Z.ui })
	local act = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(56, 32), Size = UDim2.new(1, -64, 0, 18), Text = prompt.ActionText, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = INK, ZIndex = Z.ui }, b)
	local tail = box(b, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(16, 16), Rotation = 45, BackgroundColor3 = CREAM, ZIndex = Z.ui - 1 })
	stroke(tail, 3)
	b.Activated:Connect(function()
		prompt:InputHoldBegin()
		task.wait()
		prompt:InputHoldEnd()
	end)
	local sc = new("UIScale", { Scale = 0.4 }, b)
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return { gui = b, act = act, prompt = prompt }
end

ProximityPromptService.PromptShown:Connect(function(prompt)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	if bubbles[prompt] then
		bubbles[prompt].gui:Destroy()
	end
	bubbles[prompt] = makeBubble(prompt)
end)

ProximityPromptService.PromptHidden:Connect(function(prompt)
	local b = bubbles[prompt]
	if b then
		bubbles[prompt] = nil
		b.gui:Destroy()
	end
end)

------------------------------------------------------------------------
-- scene building
------------------------------------------------------------------------
local snapCamera = true

local function buildScene()
	world:ClearAllChildren()
	dynamic, goobers, bubbles = {}, {}, {}
	local H = gui.AbsoluteSize.Y
	if H < 10 then
		return
	end
	s = H / VIEW_STUDS
	local idx = player:GetAttribute("InLevel") or 0
	local container
	if idx > 0 then
		container = workspace:WaitForChild("Levels"):WaitForChild(string.format("Level%02d", idx), 5)
		origin = idx * 1000
	else
		container = workspace:WaitForChild("Lobby")
		origin = 0
	end
	bounds = nil
	if not container then
		return
	end
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			local kind = kindOf(d)
			local build = kind and BUILD[kind]
			if build then
				local rec = { part = d, kind = kind, dyn = DYNAMIC[kind], fills = {}, strokes = {}, texts = {}, roots = {}, alpha = 0 }
				local ok, err = pcall(build, rec, d)
				if not ok then
					warn("[Renderer2D] " .. kind .. ": " .. tostring(err))
				elseif rec.update then
					table.insert(dynamic, rec)
				end
				if kind == "backdrop" then
					local p, sz = d.Position, d.Size
					bounds = { minX = p.X - sz.X / 2 - 3, maxX = p.X + sz.X / 2 + 3, minY = p.Y - sz.Y / 2 - 3, maxY = p.Y + sz.Y / 2 + 3 }
				end
			end
		end
	end
	snapCamera = true
end

local function rebuildAll()
	buildBackLayers()
	buildCurtains()
	buildScene()
end

------------------------------------------------------------------------
-- per-frame
------------------------------------------------------------------------
local cam = Vector2.new(0, 20)

local function step(dt)
	local t = os.clock()
	local W, H = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	local myLevel = player:GetAttribute("InLevel") or 0

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		local v = hrp.AssemblyLinearVelocity
		local tx = hrp.Position.X + math.clamp(v.X * 0.2, -6, 6)
		local ty = hrp.Position.Y + 6
		if bounds then
			local hw, hh = W / s / 2, H / s / 2
			if bounds.maxX - bounds.minX <= hw * 2 then
				tx = (bounds.minX + bounds.maxX) / 2
			else
				tx = math.clamp(tx, bounds.minX + hw, bounds.maxX - hw)
			end
			if bounds.maxY - bounds.minY <= hh * 2 then
				ty = (bounds.minY + bounds.maxY) / 2
			else
				ty = math.clamp(ty, bounds.minY + hh, bounds.maxY - hh)
			end
		end
		local target = Vector2.new(tx, ty)
		if snapCamera or (target - cam).Magnitude > 150 then
			cam = target
			snapCamera = false
		else
			cam = cam:Lerp(target, 1 - math.exp(-dt * 7))
		end
	end
	world.Position = UDim2.fromOffset(math.round(W / 2 - (cam.X - origin) * s), math.round(H / 2 + cam.Y * s))

	if strip then
		strip.Position = UDim2.fromOffset(-((cam.X * s * 0.25) % math.max(W, 1)), math.clamp(cam.Y * s * 0.05, 0, H * 0.1))
	end
	for i, b in beams do
		b.Rotation = math.sin(t * 0.45 + i * 1.7) * 18
	end

	for _, rec in dynamic do
		rec.update(rec, t, dt)
	end

	for _, plr in Players:GetPlayers() do
		local g = goobers[plr]
		if not g then
			g = makeGoober(plr)
			goobers[plr] = g
		end
		updateGoober(g, plr, t, dt, myLevel)
	end

	for prompt, b in bubbles do
		local part = prompt.Parent
		if part and part:IsA("BasePart") then
			b.gui.Position = UDim2.fromOffset((part.Position.X - origin) * s, -(part.Position.Y + part.Size.Y / 2 + 4) * s)
			b.act.Text = prompt.ActionText
		end
	end
end

Players.PlayerRemoving:Connect(function(plr)
	local g = goobers[plr]
	if g then
		g.root:Destroy()
		goobers[plr] = nil
	end
end)

Remotes:WaitForChild("PunchFx").OnClientEvent:Connect(function(pos)
	if typeof(pos) == "Vector3" then
		burst(pos.X, pos.Y, "POW!", Color3.fromRGB(255, 220, 60), 5)
		notePunch(pos)
	end
end)

workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Explosion") then
		local p = d.Position
		burst(p.X, p.Y, "BOOM!", Color3.fromRGB(255, 130, 40), 12)
		sparkle(p.X, p.Y, Color3.fromRGB(255, 200, 60), 12)
	end
end)

player:GetAttributeChangedSignal("InLevel"):Connect(function()
	task.defer(buildScene)
end)

local resizeToken = 0
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	resizeToken += 1
	local my = resizeToken
	task.delay(0.25, function()
		if my == resizeToken then
			rebuildAll()
		end
	end)
end)

while gui.AbsoluteSize.Y < 10 do
	task.wait()
end
rebuildAll()
RunService:BindToRenderStep("Renderer2D", Enum.RenderPriority.Last.Value, step)
