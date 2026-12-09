--!nocheck
--[[
	Renderer25D: the 2.5D look.

	The levels are real 3D blocks seen from the side through a perspective camera,
	so you get depth, block tops, shadows and parallax. The cartoon style is drawn
	onto the blocks' faces with SurfaceGuis (ink-outlined tiles), and the goobers are
	flat cut-out puppets (a SurfaceGui on a thin card) that follow each character.

	Everything here is client-side decoration: physics and server logic are untouched.
	To go back to the flat 2D look, disable this script and enable Renderer2D.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local camera = workspace.CurrentCamera

local GooberLib = ReplicatedStorage:WaitForChild("Goober")
local Style = require(GooberLib:WaitForChild("Style"))
local Heads = require(GooberLib:WaitForChild("Heads"))

-- camera (tune these in Goober.Style)
local VIEW_STUDS = Style.Camera.viewStuds -- studs visible top to bottom at the play lane
local FOV = Style.Camera.fov -- narrow FOV from far away = nearly orthographic
local CAM_PITCH = Style.Camera.pitch -- degrees looking down, so block tops peek out

-- drawing
local PPS = 24 -- SurfaceGui pixels per stud
local s = PPS
local CUT_Z = 4.25 -- goober cut-outs stand just in front of the blocks' front faces
local CUT_W, CUT_H = 9, 11
local RIG_SCALE = Style.Goober.rigScale
local HEAD_STYLE = "square" -- "round" or "square"
local SQUARE = HEAD_STYLE == "square"
local HEAD_W, HEAD_H = 2.75, 2.75 -- round head

local INK = Style.INK
local WHITE = Style.WHITE
local CREAM = Style.CREAM
local GOLD = Style.GOLD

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
	return new("UICorner", { CornerRadius = r or UDim.new(0, math.max(2, s * 0.5)) }, p)
end

local function round(p)
	return corner(p, UDim.new(1, 0))
end

local function stroke(p, th, col)
	return new("UIStroke", {
		Thickness = th or math.max(1.5, s * 0.13),
		Color = col or INK,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, p)
end

local function shine(p, top, bottom)
	return new("UIGradient", { Rotation = 90, Color = ColorSequence.new(top or WHITE, bottom or Color3.fromRGB(205, 200, 215)) }, p)
end

local function text(parent, props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Style.Fonts.title
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or WHITE
	local l = new("TextLabel", props, parent)
	new("UIStroke", { Thickness = math.max(1.5, s * 0.12), Color = INK }, l)
	return l
end

local function darker(c, a)
	return c:Lerp(INK, a or 0.4)
end

local function lighter(c, a)
	return c:Lerp(WHITE, a or 0.35)
end

local clientStage = workspace:FindFirstChild("ClientStage") or new("Folder", { Name = "ClientStage" }, workspace)
local sceneFolder = new("Folder", { Name = "Scene" }, clientStage)
local cutoutFolder = new("Folder", { Name = "Cutouts" }, clientStage)

local function decorPart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = parent or sceneFolder
	return p
end

local sceneGuis = {}

local function surface(part, face, opts)
	opts = opts or {}
	local sg = new("SurfaceGui", {
		Name = "Stage25D",
		Adornee = part,
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = opts.pps or PPS,
		LightInfluence = (opts.light or 0.45) * 0.7, -- light shading only, so it stays mostly flat
		Brightness = opts.brightness or 1,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ClipsDescendants = true,
	}, playerGui)
	if not opts.keep then
		table.insert(sceneGuis, sg)
	end
	return sg
end

local function billboard(adornee, sizeStuds, opts)
	opts = opts or {}
	local bb = new("BillboardGui", {
		Name = "Stage25D",
		Adornee = adornee,
		Size = opts.offset and UDim2.fromOffset(sizeStuds.X, sizeStuds.Y) or UDim2.new(sizeStuds.X, 0, sizeStuds.Y, 0),
		StudsOffsetWorldSpace = opts.studsOffset or Vector3.zero,
		LightInfluence = 0,
		AlwaysOnTop = opts.onTop or false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		MaxDistance = 1000,
	}, playerGui)
	if not opts.keep then
		table.insert(sceneGuis, bb)
	end
	return bb
end

------------------------------------------------------------------------
-- lighting + sky
------------------------------------------------------------------------
Lighting.ClockTime = 14.2
Lighting.GeographicLatitude = 25
Lighting.Brightness = 1.9
Lighting.ExposureCompensation = -0.05
Lighting.GlobalShadows = true -- soft shadows give the flat scene a bit of depth
Lighting.ShadowSoftness = 0.25
Lighting.Ambient = Color3.fromRGB(116, 106, 142)
Lighting.OutdoorAmbient = Color3.fromRGB(116, 106, 142)
Lighting.EnvironmentDiffuseScale = 0.3
Lighting.EnvironmentSpecularScale = 0
Lighting.FogEnd = 100000
-- no haze: the far camera looks through a lot of air, so any Atmosphere washes the scene out
for _, c in Lighting:GetChildren() do
	if c:IsA("Atmosphere") or c:IsA("DepthOfFieldEffect") or c:IsA("SunRaysEffect") then
		c:Destroy()
	end
end


local skyPart = decorPart({ Name = "Sky", Size = Vector3.new(1800, 900, 1), Transparency = 1, CastShadow = false }, clientStage)
local skyGui = surface(skyPart, Enum.NormalId.Back, { pps = 1, light = 0, keep = true })
-- everything outside the level is plain dark grey
box(skyGui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(38, 38, 42) })
require(script:WaitForChild("SkyFx"))(skyGui, skyPart) -- a far-off prison wall, windows and searchlights

------------------------------------------------------------------------
-- theater curtains (screen overlay)
------------------------------------------------------------------------
local overlayGui = new("ScreenGui", { Name = "GooberCurtains", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)

local function buildCurtains()
	overlayGui:ClearAllChildren()
	if true then return end -- curtains removed: the screen edges stay clear
	local W, H = overlayGui.AbsoluteSize.X, overlayGui.AbsoluteSize.Y
	local cw = math.floor(W * 0.06)
	local DARK, MID, LIGHT = Color3.fromRGB(118, 12, 34), Color3.fromRGB(196, 32, 54), Color3.fromRGB(236, 84, 92)
	for side = 0, 1 do
		local f = box(overlayGui, { Size = UDim2.new(0, cw, 1, 0), Position = UDim2.new(side, side == 1 and -cw or 0, 0, 0), BackgroundColor3 = WHITE, ZIndex = 1 })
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
	local valance = box(overlayGui, { Size = UDim2.new(1, 0, 0, vh), BackgroundColor3 = WHITE, ZIndex = 3 })
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(DARK, MID) }, valance)
	box(overlayGui, { Position = UDim2.fromOffset(0, vh - 5), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = GOLD, ZIndex = 4 })
	local d = vh * 1.1
	for i = 0, math.ceil(W / d) do
		local sc = box(overlayGui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(i * d + d / 2, vh), Size = UDim2.fromOffset(d, d * 0.8), BackgroundColor3 = MID, ZIndex = 2 })
		round(sc)
		stroke(sc, 3)
		if i % 3 == 1 then
			local t = box(overlayGui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(i * d + d / 2, vh + d * 0.35), Size = UDim2.fromOffset(10, 16), BackgroundColor3 = GOLD, ZIndex = 2 })
			corner(t, UDim.new(0.5, 0))
			stroke(t, 2)
		end
	end
end

------------------------------------------------------------------------
-- effects (in the 3D world)
------------------------------------------------------------------------
local function burst(pos, label, color, size)
	size = size or 6
	local att = new("Attachment", { WorldPosition = Vector3.new(pos.X, pos.Y, CUT_Z + 1) }, workspace.Terrain)
	local bb = billboard(att, Vector2.new(size, size), { onTop = true, keep = true })
	local parts = {}
	for i = 1, 2 do
		local st = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), Rotation = i * 45 + math.random(-10, 10), BackgroundColor3 = i == 1 and color or lighter(color, 0.5), ZIndex = i })
		stroke(st, 4)
		table.insert(parts, st)
	end
	local lbl = text(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 0.5), Text = label, Rotation = math.random(-12, 12), ZIndex = 3 })
	local sc = new("UIScale", { Scale = 0.3 }, bb)
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.4, function()
		local ti = TweenInfo.new(0.22)
		TweenService:Create(sc, ti, { Scale = 1.3 }):Play()
		TweenService:Create(lbl, ti, { TextTransparency = 1 }):Play()
		TweenService:Create(lbl:FindFirstChildOfClass("UIStroke"), ti, { Transparency = 1 }):Play()
		for _, p in parts do
			TweenService:Create(p, ti, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(p:FindFirstChildOfClass("UIStroke"), ti, { Transparency = 1 }):Play()
		end
		task.delay(0.25, function()
			bb:Destroy()
			att:Destroy()
		end)
	end)
end

local function sparkle(pos, color, count)
	count = count or 7
	for i = 1, count do
		local a = (i / count) * math.pi * 2 + math.random() * 0.5
		local start = Vector3.new(pos.X, pos.Y, CUT_Z)
		local p = decorPart({ Size = Vector3.new(0.8, 0.8, 0.8), Color = color, Material = Enum.Material.Neon, CastShadow = false, CFrame = CFrame.new(start) * CFrame.Angles(0, 0, math.rad(45)) }, clientStage)
		local dist = math.random(25, 45) / 10
		local goal = CFrame.new(start + Vector3.new(math.cos(a) * dist, math.sin(a) * dist, math.random(-10, 10) / 10)) * CFrame.Angles(math.random(), math.random(), math.random())
		TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = goal, Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }):Play()
		task.delay(0.5, function()
			p:Destroy()
		end)
	end
end

-- fade a whole billboard out, then remove it
local function fadeOut(gui, dur, after)
	local ti = TweenInfo.new(dur)
	for _, d in gui:GetDescendants() do
		if d:IsA("Frame") then
			TweenService:Create(d, ti, { BackgroundTransparency = 1 }):Play()
		elseif d:IsA("TextLabel") then
			TweenService:Create(d, ti, { TextTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, ti, { Transparency = 1 }):Play()
		end
	end
	task.delay(dur + 0.05, function()
		gui:Destroy()
		if after then
			after()
		end
	end)
end

-- cartoon dust puffs (jumps, landings, respawns)
local function dust(pos, count)
	count = count or 4
	for i = 1, count do
		local side = i - (count + 1) / 2
		local att = new("Attachment", { WorldPosition = Vector3.new(pos.X + side * 0.8, pos.Y + 0.5, CUT_Z + 0.6) }, workspace.Terrain)
		local bb = billboard(att, Vector2.new(1.6, 1.6), { keep = true })
		local puff = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = CREAM })
		round(puff)
		local st = stroke(puff, 2)
		local ti = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(puff, ti, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0.5 + side * 0.45, 0.25), BackgroundTransparency = 1 }):Play()
		TweenService:Create(st, ti, { Transparency = 1 }):Play()
		task.delay(0.45, function()
			bb:Destroy()
			att:Destroy()
		end)
	end
end

-- death: a pale silhouette drifts up and fades
local DEATH_WORDS = { "OUCH", "TRY AGAIN", "RESPAWNING", "SO CLOSE" }
local function ghost(pos)
	local att = new("Attachment", { WorldPosition = Vector3.new(pos.X, pos.Y, CUT_Z + 1) }, workspace.Terrain)
	local bb = billboard(att, Vector2.new(4, 5.5), { keep = true, onTop = true })
	local body = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.62, 0.6), BackgroundColor3 = WHITE, BackgroundTransparency = 0.35 })
	corner(body, UDim.new(0.12, 0))
	stroke(body, 3)


	text(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.97), Size = UDim2.fromScale(1.5, 0.18), Text = DEATH_WORDS[math.random(1, #DEATH_WORDS)], })
	local start = att.WorldPosition
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / 1.6
		if k >= 1 or not bb.Parent then
			conn:Disconnect()
			return
		end
		att.WorldPosition = start + Vector3.new(0, k * 4, 0)
	end)
	task.delay(1.0, function()
		fadeOut(bb, 0.6, function()
			att:Destroy()
		end)
	end)
end

-- balloon pop: torn rubber shreds snap outward, spinning and dropping, with a soft
-- puff of air. inverse = true runs it backwards for a respawn: the shreds fly back together.
local POP_TIME = 0.32 -- how long the shreds fly (and fly back)

local function pop(pos, color, inverse, color2)
	local center = Vector3.new(pos.X, pos.Y + 0.3, CUT_Z + 1)
	local skin = color2 or darker(color, 0.12)
	-- the shreds: ragged strips of rubber, each on its own arc (thrown out, then gravity)
	local shreds = {}
	local n = 9
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + (math.random() - 0.5) * 0.5
		local speed = 15 + math.random() * 9
		local w, h = 0.7 + math.random() * 0.7, 0.28 + math.random() * 0.22
		local att = new("Attachment", { Position = center }, workspace.Terrain)
		local bb = billboard(att, Vector2.new(1.8, 1.8), { keep = true, onTop = true })
		local piece = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(w / 1.8, h / 1.8), BackgroundColor3 = (i % 2 == 0) and color or skin })
		corner(piece, UDim.new(0.2, 0))
		stroke(piece, 2)
		-- a torn flap hanging off one end so it reads as ripped, not a neat rectangle
		local flap = box(piece, { AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromScale(math.random() < 0.5 and 0.05 or 0.6, 0.7), Size = UDim2.fromScale(0.35, 0.9), Rotation = math.random(-25, 25), BackgroundColor3 = piece.BackgroundColor3 })
		stroke(flap, 2)
		shreds[i] = {
			att = att, bb = bb, piece = piece, flap = flap,
			w0 = w / 1.8, h0 = h / 1.8,
			v = Vector3.new(math.cos(a) * speed, math.sin(a) * speed + 4, 0),
			spin = (math.random() < 0.5 and -1 or 1) * (500 + math.random() * 500),
			rot0 = math.deg(a),
		}
	end
	-- a soft puff of escaping air
	local patt = new("Attachment", { Position = center }, workspace.Terrain)
	local pbb = billboard(patt, Vector2.new(5, 5), { keep = true, onTop = true })
	local puff = box(pbb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE })
	round(puff)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.6, 0.8), NumberSequenceKeypoint.new(1, 1) }) }, puff)
	local psc = new("UIScale", {}, pbb)

	local GRAV = Vector3.new(0, -60, 0)
	local function place(tt)
		-- tt: time along the outward flight, 0..POP_TIME
		local u = tt / POP_TIME
		for _, sh in shreds do
			sh.att.Position = center + sh.v * tt + GRAV * (0.5 * tt * tt)
			sh.piece.Rotation = sh.rot0 + sh.spin * tt
			-- rubber snaps back and shrivels as it flies
			local sc = 1 - 0.45 * u
			sh.piece.Size = UDim2.fromScale(sh.w0 * sc, sh.h0)
			sh.piece.BackgroundTransparency = math.max(0, (u - 0.7) / 0.3)
			local st = sh.piece:FindFirstChildOfClass("UIStroke")
			if st then
				st.Transparency = sh.piece.BackgroundTransparency
			end
			sh.flap.BackgroundTransparency = sh.piece.BackgroundTransparency
		end
		psc.Scale = 0.35 + 1.3 * math.min(1, u * 1.6)
		puff.BackgroundTransparency = math.min(1, u * 1.4)
	end
	place(inverse and POP_TIME or 0)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = math.min(1, (os.clock() - t0) / POP_TIME)
		place(inverse and POP_TIME * (1 - k * k) or POP_TIME * (1 - (1 - k) * (1 - k)))
		if k >= 1 then
			conn:Disconnect()
			for _, sh in shreds do
				sh.bb:Destroy()
				sh.att:Destroy()
			end
			pbb:Destroy()
			patt:Destroy()
		end
	end)
end

------------------------------------------------------------------------
-- what kind of thing is this part?
------------------------------------------------------------------------
local TAG_KINDS = {
	{ "Gem", "gem" }, { "Contraband", "contraband" }, { "Exit", "exit" }, { "Checkpoint", "checkpoint" },
	{ "Teleporter", "teleporter" }, { "Crate", "crate" }, { "PressurePlate", "plate" }, { "Laser", "laser" },
	{ "RisingWater", "water" }, { "Water", "water" }, { "Cloud", "cloud" }, { "Hazard", "hazard" },
	{ "Ice", "ice" }, { "Bounce", "bounce" }, { "Crumble", "crumble" }, { "Conveyor", "conveyor" },
	{ "TNT", "tnt" }, { "Breakable", "breakable" }, { "Door", "door" },
}

local function kindOf(p)
	if p:GetAttribute("Prop") then
		return "prop" -- background scenery (cafeteria tables, broken machines, ...)
	end
	if p:GetAttribute("Passage") or p:GetAttribute("HiddenLedge") or p:GetAttribute("CameraZone") then
		return "hidden" -- lobby passages and ladder rungs: drawn by their props instead
	end
	if p.Name == "GoobOMatic" then
		return "goobomatic"
	end
	if p:GetAttribute("SignText") then
		return "sign"
	end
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
	if p:GetAttribute("Catwalk") then
		return "catwalk" -- one-way (Cloud) platform drawn as a steel grate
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

local function blockedAt(x, y, ignore)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignore, clientStage }
	for _, q in workspace:GetPartBoundsInBox(CFrame.new(x, y, 0), Vector3.new(1, 1, 1), params) do
		if q.CanCollide and q.Transparency < 1 and not (q.Parent and q.Parent:FindFirstChildOfClass("Humanoid")) then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------
-- tile decorations (drawn on a block's front face)
------------------------------------------------------------------------
local Grime = require(script:WaitForChild("Grime"))({ s = s, INK = INK, WHITE = WHITE, box = box, corner = corner, round = round, stroke = stroke, new = new, lighter = lighter, darker = darker })
local DECOR = {}

-- riveted steel plate: tight corners, an inset seam and a bolt in each corner
local grimeRng = Random.new(19) -- wear on steel plates (same look every build)
DECOR.solid = function(rec, tile)
	local c = tile:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(0, s * 0.15)
	end
	local g = tile:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(Color3.fromRGB(205, 205, 215), Color3.fromRGB(132, 130, 146))
	end
	local col = tile.BackgroundColor3
	local inset = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.74, 0.74), BackgroundTransparency = 1 })
	corner(inset, UDim.new(0, s * 0.1))
	stroke(inset, 2, darker(col, 0.4))
	for _, q in { { 0.11, 0.11 }, { 0.89, 0.11 }, { 0.11, 0.89 }, { 0.89, 0.89 } } do
		local bolt = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(q[1], q[2]), Size = UDim2.fromOffset(s * 0.2, s * 0.2), BackgroundColor3 = lighter(col, 0.35), ZIndex = 2 })
		round(bolt)
		stroke(bolt, 1.5)
		if grimeRng:NextNumber() < 0.12 then
			bolt.Visible = false -- a missing rivet
		end
	end
	-- wear and tear: rust bloom, scratches, and dirt settled along the bottom
	if grimeRng:NextNumber() < 0.35 then
		local rs = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(grimeRng:NextNumber(0.25, 0.75), grimeRng:NextNumber(0.3, 0.8)), Size = UDim2.fromScale(grimeRng:NextNumber(0.25, 0.5), grimeRng:NextNumber(0.2, 0.4)), BackgroundColor3 = Color3.fromRGB(128, 70, 44), BackgroundTransparency = 0.55 })
		round(rs)
	end
	if grimeRng:NextNumber() < 0.3 then
		for _ = 1, 2 do
			box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(grimeRng:NextNumber(0.3, 0.7), grimeRng:NextNumber(0.3, 0.7)), Size = UDim2.fromScale(grimeRng:NextNumber(0.25, 0.45), 0.035), Rotation = grimeRng:NextNumber(-35, 35), BackgroundColor3 = darker(col, 0.45), BackgroundTransparency = 0.3 })
		end
	end
	Grime.plate(tile, col)
	local dirt = box(tile, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.35), BackgroundColor3 = Color3.fromRGB(30, 24, 30) })
	corner(dirt, UDim.new(0, s * 0.15))
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.55) }, dirt)
end

-- ice: pale see-through blue, deeper at the bottom, with a frosty top edge,
-- faint inner cracks, a facet glare and a glint that sweeps across now and then
local iceRng = Random.new(31)
DECOR.ice = function(rec, tile, i, j)
	local c = tile:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(0, s * 0.2)
	end
	local g = tile:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(Color3.fromRGB(240, 252, 255), Color3.fromRGB(120, 190, 238))
	end
	local st = tile:FindFirstChildOfClass("UIStroke")
	if st then
		st.Color = Color3.fromRGB(36, 74, 120)
	end
	tile.ClipsDescendants = true
	-- facet glare across the upper-left corner
	box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.22, 0.22), Size = UDim2.fromScale(1.1, 0.34), Rotation = -32, BackgroundColor3 = WHITE, BackgroundTransparency = 0.72 })
	-- glassy streaks
	for _, q in { { 0.34, 0.5, 0.09, 0.85, 0.35 }, { 0.5, 0.5, 0.04, 0.6, 0.5 } } do
		local st2 = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(q[1], q[2]), Size = UDim2.fromScale(q[3], q[4]), Rotation = 38, BackgroundColor3 = WHITE, BackgroundTransparency = q[5] })
		round(st2)
	end
	-- hairline cracks frozen inside
	local cx, cy = iceRng:NextNumber(0.45, 0.75), iceRng:NextNumber(0.5, 0.8)
	for _ = 1, 3 do
		box(tile, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(cx, cy), Size = UDim2.new(iceRng:NextNumber(0.18, 0.32), 0, 0, 2), Rotation = iceRng:NextNumber(0, 360), BackgroundColor3 = WHITE, BackgroundTransparency = 0.45 })
	end
	-- frost along the top of the block
	if j == 0 then
		local frost = box(tile, { Size = UDim2.fromScale(1, 0.16), BackgroundColor3 = Color3.fromRGB(248, 253, 255), BackgroundTransparency = 0.05, ZIndex = 2 })
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.6) }, frost)
		for k = 0, 2 do
			local bump = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.18 + k * 0.32, 0.16), Size = UDim2.fromScale(0.16, 0.1), BackgroundColor3 = Color3.fromRGB(248, 253, 255), BackgroundTransparency = 0.25, ZIndex = 2 })
			round(bump)
		end
	end
	-- a glint that slides across the face (animated in BUILD.ice)
	local glint = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-1, 0.5), Size = UDim2.fromScale(0.14, 1.6), Rotation = 30, BackgroundColor3 = WHITE, BackgroundTransparency = 0.45, ZIndex = 3 })
	rec.glints = rec.glints or {}
	table.insert(rec.glints, { f = glint, ph = i * 0.18 + j * 0.06 })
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

DECOR.hazard = function(rec, tile)
	box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 1.4), Rotation = 45, BackgroundColor3 = Color3.fromRGB(150, 24, 40), BackgroundTransparency = 0.2 })
	tile.ClipsDescendants = true
end

-- crumbling blocks are panes of glass: clear blue-white with a pale rim,
-- glare streaks, and a spider-web crack on some panes
local GLASS = Color3.fromRGB(196, 232, 246)
local glassRng = Random.new(47)
DECOR.crumble = function(rec, tile)
	local c = tile:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(0, s * 0.1)
	end
	local g = tile:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(Color3.fromRGB(250, 254, 255), Color3.fromRGB(160, 210, 232))
	end
	local st = tile:FindFirstChildOfClass("UIStroke")
	if st then
		st.Color = Color3.fromRGB(60, 112, 140)
		st.Thickness = math.max(1.5, s * 0.1)
	end
	tile.ClipsDescendants = true
	-- inner rim, like the bevel on a thick pane
	local rim = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.84), BackgroundTransparency = 1 })
	corner(rim, UDim.new(0, s * 0.06))
	stroke(rim, 1.5, Color3.fromRGB(235, 250, 255)).Transparency = 0.35
	-- glare streaks
	box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.3, 0.38), Size = UDim2.fromScale(0.1, 1.1), Rotation = 35, BackgroundColor3 = WHITE, BackgroundTransparency = 0.3 })
	box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.46, 0.42), Size = UDim2.fromScale(0.04, 0.8), Rotation = 35, BackgroundColor3 = WHITE, BackgroundTransparency = 0.45 })
	-- a crack radiating from a chip on some panes
	if glassRng:NextNumber() < 0.45 then
		local cx, cy = glassRng:NextNumber(0.3, 0.75), glassRng:NextNumber(0.3, 0.75)
		local chip = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(cx, cy), Size = UDim2.fromOffset(s * 0.12, s * 0.12), BackgroundColor3 = WHITE, ZIndex = 2 })
		round(chip)
		local a0 = glassRng:NextNumber(0, 360)
		for k = 0, 4 do
			box(tile, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(cx, cy), Size = UDim2.new(glassRng:NextNumber(0.2, 0.45), 0, 0, 2), Rotation = a0 + k * 72 + glassRng:NextNumber(-15, 15), BackgroundColor3 = WHITE, BackgroundTransparency = 0.15, ZIndex = 2 })
		end
	end
end

DECOR.tnt = function(rec, tile)
	box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.4), BackgroundColor3 = CREAM })
	text(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.36), Text = "TNT", TextColor3 = Color3.fromRGB(220, 40, 40), ZIndex = 2 })
end

DECOR.breakable = function(rec, tile)
	for _, r in { 40, -40 } do
		local plank = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.2, 1.15), Rotation = r, BackgroundColor3 = Color3.fromRGB(170, 120, 70) })
		stroke(plank, 2)
	end
	tile.ClipsDescendants = true
end

DECOR.conveyor = function(rec, tile)
	local dir = (rec.part:GetAttribute("Speed") or 1) >= 0 and 1 or -1
	rec.dir = dir
	box(tile, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 0.4), BackgroundColor3 = Color3.fromRGB(46, 46, 66) })
	local lbl = text(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.5), Text = dir > 0 and ">>" or "<<", TextColor3 = GOLD, ZIndex = 2 })
	rec.anim = rec.anim or {}
	table.insert(rec.anim, lbl)
end

DECOR.door = function(rec, tile)
	for k = 1, 3 do
		box(tile, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 4, 0), Size = UDim2.fromScale(0.08, 1), BackgroundColor3 = INK })
	end
end

local function tileGrid(gui, nx, ny, color, rec, deco, transparency)
	if nx * ny > 400 then
		nx, ny = 1, 1
	end
	for i = 0, nx - 1 do
		for j = 0, ny - 1 do
			local tile = box(gui, {
				Position = UDim2.new(i / nx, 2, j / ny, 2),
				Size = UDim2.new(1 / nx, -4, 1 / ny, -4),
				BackgroundColor3 = color,
				BackgroundTransparency = transparency or 0,
				ClipsDescendants = deco == DECOR.conveyor,
			})
			corner(tile)
			stroke(tile)
			shine(tile)
			table.insert(rec.tiles, tile)
			if deco then
				deco(rec, tile, i, j, nx, ny)
			end
		end
	end
end


------------------------------------------------------------------------
-- industrial dressing for floating platforms: yellow handrails (or a hazard
-- stripe on small ledges) and steel girder legs with X-bracing down to
-- whatever is underneath. All of it sits behind the play lane.
------------------------------------------------------------------------
local GIRDER = Style.Blocks.girder
local RAIL_YELLOW = Style.Blocks.railing
local supportBudget = 0 -- girder pieces built in this scene (capped for performance)

local function inkBeam(cf, len, th, col)
	local p = decorPart({ Name = "Girder", Size = Vector3.new(len, th, th), Color = col, CastShadow = false, CFrame = cf })
	local g = surface(p, Enum.NormalId.Back, { pps = 12 })
	local f = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = col })
	stroke(f, 2)
	return p
end

local function beamBetween(a, b, th, col)
	local d = b - a
	if d.Magnitude < 0.1 then
		return
	end
	return inkBeam(CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(d.Y, d.X)), d.Magnitude + th, th, col)
end

local function hazardBand(parent, widthStuds, h)
	local band = box(parent, { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = INK, ClipsDescendants = true, ZIndex = 5 })
	local n = math.max(2, math.floor(widthStuds / 1.2))
	for k = 0, n do
		box(band, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(k / n, 0.5), Size = UDim2.new(0, s * 0.45, 3, 0), Rotation = 35, BackgroundColor3 = Style.WARNING, ZIndex = 6 })
	end
	stroke(band, 2)
	return band
end

local function dressPlatform(rec, part, front)
	local p, sz = part.Position, part.Size
	local top, bottom = p.Y + sz.Y / 2, p.Y - sz.Y / 2
	local x1, x2 = p.X - sz.X / 2, p.X + sz.X / 2
	if part:GetAttribute("NoDress") then
		return -- e.g. the lobby's floor slab: no girder legs under it
	end
	-- not the room's outer ceiling
	local bd = part.Parent and part.Parent:FindFirstChild("Backdrop")
	if bd and top >= bd.Position.Y + bd.Size.Y / 2 - 1 then
		return
	end
	-- a platform has open air above and below it
	for _, x in { x1 + 1, p.X, x2 - 1 } do
		if blockedAt(x, top + 2, part) or blockedAt(x, bottom - 2, part) then
			return
		end
	end

	if sz.X >= 8 then
		local RAIL_H = 2.6
		local railP = decorPart({ Name = "Railing", Size = Vector3.new(sz.X - 0.6, RAIL_H, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, top + RAIL_H / 2, p.Z - sz.Z / 2 + 0.5) })
		local rg = surface(railP, Enum.NormalId.Back)
		for _, yy in { 0, 0.45 } do
			local bar = box(rg, { Position = UDim2.fromScale(0, yy), Size = UDim2.new(1, 0, 0, s * 0.3), BackgroundColor3 = RAIL_YELLOW, ZIndex = 2 })
			corner(bar, UDim.new(0, s * 0.15))
			stroke(bar, 2.5)
		end
		local posts = math.max(1, math.floor(sz.X / 4))
		for k = 0, posts do
			local post = box(rg, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(math.clamp(k / posts, 0.02, 0.98), 0), Size = UDim2.new(0, s * 0.28, 1, 0), BackgroundColor3 = RAIL_YELLOW })
			stroke(post, 2.5)
		end
	else
		hazardBand(front, sz.X, s * 0.7)
	end

	if supportBudget > 220 then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local ex = { clientStage, part }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ex, pl.Character)
		end
	end
	params.FilterDescendantsInstances = ex
	local zl = p.Z - sz.Z / 2 + 1.6
	local legs = {}
	local n = math.max(1, math.ceil((sz.X - 2) / 16))
	for k = 0, n do
		local x = x1 + 1 + (sz.X - 2) * k / n
		local hit = workspace:Raycast(Vector3.new(x, bottom - 0.05, 0), Vector3.new(0, -70, 0), params)
		if hit then
			legs[k + 1] = { x = x, ground = hit.Position.Y }
			beamBetween(Vector3.new(x, hit.Position.Y, zl), Vector3.new(x, bottom, zl), 0.8, GIRDER)
			supportBudget += 1
		else
			legs[k + 1] = false
		end
	end
	for k = 1, n do
		local a, b = legs[k], legs[k + 1]
		local w = a and b and (b.x - a.x) or 0
		if w >= 3.5 then
			local y = math.max(a.ground, b.ground)
			local seg = math.max(w, (bottom - y) / 6)
			while y < bottom - 1 do
				local y1 = math.min(y + seg, bottom)
				beamBetween(Vector3.new(a.x, y, zl), Vector3.new(b.x, y1, zl), 0.45, GIRDER)
				beamBetween(Vector3.new(a.x, y1, zl), Vector3.new(b.x, y, zl), 0.45, GIRDER)
				supportBudget += 2
				y = y1
			end
		end
	end
end

-- numbered, barred cell doors on the back wall along long walkways (levels only)
local cellNo = 100
local function cellDoors(part)
	local p, sz = part.Position, part.Size
	if sz.X < 16 or (part.Parent and (part.Parent.Name == "Lobby" or part.Parent.Name == "MachineRoom")) then
		return
	end
	local top = p.Y + sz.Y / 2
	local bd = part.Parent and part.Parent:FindFirstChild("Backdrop")
	local zc = bd and (bd.Position.Z + bd.Size.Z / 2 + 0.15) or (p.Z - sz.Z / 2 + 0.3)
	local BARS = Color3.fromRGB(150, 150, 168)
	local n = math.floor(sz.X / 16)
	for k = 1, n do
		local x = p.X - sz.X / 2 + (k - 0.5) * sz.X / n
		local clear = true
		for _, q in { { 0, 2 }, { 0, 6 }, { -2, 2 }, { 2, 2 } } do
			if blockedAt(x + q[1], top + q[2], part) then
				clear = false
			end
		end
		if clear then
			cellNo += 1
			local d = decorPart({ Name = "CellDoor", Size = Vector3.new(5, 7.5, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(x, top + 3.75, zc) })
			local g = surface(d, Enum.NormalId.Back, { light = 0.5 })
			local plate = box(g, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 0.11), BackgroundColor3 = CREAM, ZIndex = 3 })
			stroke(plate, 2)
			local num = text(plate, { Size = UDim2.fromScale(1, 1), Text = tostring(cellNo), TextColor3 = INK, Font = Enum.Font.GothamBold, ZIndex = 4 })
			num:FindFirstChildOfClass("UIStroke").Enabled = false
			local frame = box(g, { Position = UDim2.fromScale(0, 0.14), Size = UDim2.fromScale(1, 0.86), BackgroundColor3 = Color3.fromRGB(64, 62, 78) })
			stroke(frame, 3)
			local inside = box(frame, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.78, 0.88), BackgroundColor3 = Color3.fromRGB(24, 22, 34) })
			stroke(inside, 2)
			for b = 1, 4 do
				box(inside, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(b / 5, 0), Size = UDim2.new(0, s * 0.22, 1, 0), BackgroundColor3 = BARS })
			end
			box(inside, { Position = UDim2.fromScale(0, 0.45), Size = UDim2.new(1, 0, 0, s * 0.25), BackgroundColor3 = BARS })
		end
	end
end

local PropStyle = require(script:WaitForChild("PropStyle"))({ s = s, INK = INK, WHITE = WHITE, box = box, corner = corner, round = round, stroke = stroke, new = new, surface = surface, decorPart = decorPart, lighter = lighter, darker = darker, blockedAt = blockedAt })
local function buildTiled(rec, part, kind)
	local sz = part.Size
	part.Material = Enum.Material.SmoothPlastic
	local front = surface(part, Enum.NormalId.Back)
	rec.guis = { front }
	-- the camera tilts down a little, so block tops peek out: tile them too
	if CAM_PITCH > 0 then
		local top = surface(part, Enum.NormalId.Top, { light = 0.25 })
		table.insert(rec.guis, top)
		rec.topGui = top
	end
	rec.tiles = {}
	local nx, ny, nz = math.max(1, math.round(sz.X / 4)), math.max(1, math.round(sz.Y / 4)), math.max(1, math.round(sz.Z / 4))
	local tr = (kind == "ice" and 0.15) or (kind == "crumble" and 0.5) or 0
	-- plain blocks all share the steel palette, whatever colour the builder gave them
	local col = (kind == "solid" and Style.Blocks.solid) or (kind == "crumble" and GLASS) or part.Color
	if kind == "crumble" or kind == "ice" then
		-- see-through blocks: hide the solid part so only the drawn panes show
		part.LocalTransparencyModifier = kind == "crumble" and 0.8 or 0.55
	end
	tileGrid(front, nx, ny, col, rec, DECOR[kind], tr)
	if rec.topGui then
		-- a Top-face canvas runs along the part's depth (Z) horizontally and its X vertically
		tileGrid(rec.topGui, nz, nx, lighter(col, 0.3), rec, nil, tr)
	end
	if kind == "solid" then
		dressPlatform(rec, part, front)
		cellDoors(part)
	end
	if kind == "hazard" then
		PropStyle.spikes(rec, part)
	end
end

local function setGuis(rec, on)
	if rec.guisOn ~= on then
		rec.guisOn = on
		for _, g in rec.guis do
			g.Enabled = on
		end
	end
end

------------------------------------------------------------------------
-- builders per kind; each may set rec.update(rec, t, dt)
------------------------------------------------------------------------
local BUILD = {}

for _, k in { "solid", "bounce", "hazard" } do
	BUILD[k] = function(rec, part)
		buildTiled(rec, part, k)
	end
end

BUILD.ice = function(rec, part)
	buildTiled(rec, part, "ice")
	if rec.glints then
		rec.update = function(r, t)
			-- every few seconds a glint runs across the block, tile after tile
			for _, gl in r.glints do
				local u = ((t * 0.35 - gl.ph) % 2.6) - 0.3
				gl.f.Position = UDim2.fromScale(u, 0.5)
			end
		end
	end
end

BUILD.crumble = function(rec, part)
	buildTiled(rec, part, "crumble")
	rec.update = function(r)
		local vis = part.Transparency < 0.85
		if r.vis and not vis then
			sparkle(part.Position, GLASS, 12) -- shattered glass
		end
		r.vis = vis
		setGuis(r, vis)
	end
end

BUILD.breakable = function(rec, part)
	buildTiled(rec, part, "breakable")
	rec.update = function(r)
		local vis = part.Transparency < 0.95 and part:GetAttribute("Broken") ~= true
		if r.vis and not vis then
			sparkle(part.Position, part.Color, 8)
		end
		r.vis = vis
		setGuis(r, vis)
	end
end

BUILD.door = function(rec, part)
	buildTiled(rec, part, "door")
	rec.update = function(r)
		setGuis(r, part:GetAttribute("Open") ~= true)
	end
end

BUILD.tnt = function(rec, part)
	buildTiled(rec, part, "tnt")
	rec.update = function(r)
		setGuis(r, part.Transparency < 0.95)
		if r.lastColor ~= part.Color then
			r.lastColor = part.Color
			for k, tile in r.tiles do
				tile.BackgroundColor3 = k <= #r.tiles / 2 and part.Color or lighter(part.Color, 0.25)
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

------------------------------------------------------------------------
-- light cones: a wedge of light from a lamp down to the floor, built from thin
-- strips (smooth edges via a sideways fade), brightest at the lamp
------------------------------------------------------------------------
local LIGHT_WARM = Color3.fromRGB(255, 212, 140)

-- fills a frame hpx pixels tall; topW is the cone's width at the lamp (0..1 of the frame width)
local function coneStrips(parent, hpx, topW, opts)
	opts = opts or {}
	local col = opts.color or LIGHT_WARM
	local a0, a1 = opts.a0 or 0.7, opts.a1 or 0.9
	local STRIP = 3
	local n = math.max(6, math.floor(hpx / STRIP))
	for i = 0, n - 1 do
		local v = (i + 0.5) / n
		local strip = box(parent, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, i * STRIP),
			Size = UDim2.new(topW + (1 - topW) * v, 0, 0, STRIP),
			BackgroundColor3 = col,
			BackgroundTransparency = a0 + (a1 - a0) * v,
			BorderSizePixel = 0,
		})
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0), NumberSequenceKeypoint.new(0.78, 0), NumberSequenceKeypoint.new(1, 1) }) }, strip)
	end
	if opts.pool ~= false then
		local pool = box(parent, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, math.max(8, math.floor(hpx * 0.1))), BackgroundColor3 = col, BackgroundTransparency = 0.55, ZIndex = 2 })
		corner(pool, UDim.new(0.5, 0))
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 1) }) }, pool)
	end
end

-- how far down to the floor from a point (studs), or nil if nothing below
local function dropToFloor(x, y, maxLen)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { clientStage }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ex, pl.Character)
		end
	end
	params.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(Vector3.new(x, y, 0), Vector3.new(0, -(maxLen or 60), 0), params)
	return hit and (y - hit.Position.Y) or nil
end

-- a free-standing cone in the world, from (x, topY) down to the floor (in front of the wall, behind the lane)
local function worldCone(x, topY, z, opts)
	opts = opts or {}
	local len = math.clamp(dropToFloor(x, topY - 0.2, 60) or 14, 3, 50)
	local topWs = opts.topW or 2.4
	local botW = math.min(opts.maxW or 20, topWs + len * (opts.spread or 0.55))
	local pps = 12
	local cp = decorPart({ Name = "LightCone", Size = Vector3.new(botW, len, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(x, topY - len / 2, z) })
	local g = surface(cp, Enum.NormalId.Back, { light = 0, pps = pps })
	local holder = box(g, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	coneStrips(holder, math.floor(len * pps), topWs / botW, opts)
	return holder, cp
end

-- the room's back wall: grey prison stone with riveted steel columns, tall
-- arched barred windows onto the night yard, rusty pipes along the top,
-- hanging lamps throwing soft light cones, and the odd dangling chain
BUILD.backdrop = function(rec, part)
	local sz = part.Size
	local pps = 12
	local function px(st)
		return math.floor(st * pps + 0.5)
	end
	local g = surface(part, Enum.NormalId.Back, { pps = pps, light = 0.6 })
	-- transparent SurfaceGuis are depth-sorted by centre: the wall's centre is high up, so it
	-- would otherwise draw over props and door frames mounted close in front of it
	g.ZOffset = -10
	local WALL = part:GetAttribute("WallColor") or Style.Background.wall
	local light = part:GetAttribute("LightScenery")
	local f = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WALL })
	shine(f, Color3.fromRGB(120, 116, 136), Color3.fromRGB(205, 200, 214)) -- dark up in the rafters, never bright
	local rng = Random.new(math.floor(sz.X * 7 + sz.Y))
	local lt = math.max(1, math.floor(pps * 0.14))

	-- stone courses: 3 stud rows of staggered 6 stud blocks, a few darker stones
	local line = darker(WALL, 0.32)
	local BH, BW = 3, 6
	local rows = math.max(1, math.floor(sz.Y / BH))
	local cols = math.ceil(sz.X / BW)
	for r = 1, rows - 1 do
		box(f, { Position = UDim2.new(0, 0, r / rows, 0), Size = UDim2.new(1, 0, 0, lt), BackgroundColor3 = line, ZIndex = 2 })
	end
	if rows * cols < 2600 then
		for r = 0, rows - 1 do
			for c = 0, cols do
				local x = c * BW + (r % 2) * BW / 2
				if x > 0.5 and x < sz.X - 0.5 then
					box(f, { Position = UDim2.new(0, px(x), r / rows, 0), Size = UDim2.new(0, lt, 1 / rows, 0), BackgroundColor3 = line, ZIndex = 2 })
				end
				if rng:NextNumber() < 0.07 then
					box(f, { Position = UDim2.new(0, px(x), r / rows, 0), Size = UDim2.new(0, px(BW), 1 / rows, 0), BackgroundColor3 = darker(WALL, 0.14), ZIndex = 1 })
				end
			end
		end
	end

	-- run-down: water stains running down from the ceiling
	local STAIN = darker(WALL, 0.5)
	for _ = 1, math.floor(sz.X / 9) do
		local x, y0 = rng:NextNumber(1, sz.X - 1), rng:NextNumber(0, sz.Y * 0.35)
		local st = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(y0)), Size = UDim2.fromOffset(px(rng:NextNumber(0.8, 2.8)), px(rng:NextNumber(4, math.max(5, math.min(sz.Y * 0.6, 30))))), BackgroundColor3 = STAIN, ZIndex = 2 })
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }) }, st)
	end
	-- cracks: short jagged lines wandering down the stone
	local CRACK = darker(WALL, 0.6)
	for _ = 1, math.floor(sz.X / 14) do
		local cx, cy = rng:NextNumber(2, sz.X - 2), rng:NextNumber(2, sz.Y - 4)
		for _ = 1, rng:NextInteger(3, 5) do
			local ang = rng:NextNumber(50, 130)
			local len = rng:NextNumber(0.8, 2.2)
			local dx, dy = math.cos(math.rad(ang)) * len, math.sin(math.rad(ang)) * len
			box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(cx + dx / 2), px(cy + dy / 2)), Size = UDim2.fromOffset(px(len) + 1, math.max(1, lt)), Rotation = ang, BackgroundColor3 = CRACK, ZIndex = 3 })
			cx, cy = cx + dx, cy + dy
		end
	end
	-- missing and broken bricks: dark holes in the courses
	if rows * cols < 2600 and not part:GetAttribute("LightScenery") then
		for _ = 1, math.floor(sz.X / 22) do
			local rr = rng:NextInteger(0, rows - 1)
			local x = rng:NextInteger(0, cols - 1) * BW + (rr % 2) * BW / 2
			local hole = box(f, { Position = UDim2.new(0, px(x) + lt, rr / rows, lt), Size = UDim2.new(0, px(BW * (rng:NextNumber() < 0.5 and 1 or 0.5)) - lt, 1 / rows, -lt), BackgroundColor3 = darker(WALL, 0.55), ZIndex = 3 })
			new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(90, 90, 90), WHITE) }, hole)
		end
	end
	-- grime building up along the floor
	local grime = box(f, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.22), BackgroundColor3 = Color3.fromRGB(18, 14, 22), ZIndex = 2 })
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.4) }, grime)

	-- tall arched windows with bars (only in rooms tall enough)
	local nWin = (sz.Y >= 36 and not light) and math.max(1, math.floor(sz.X / 44)) or 0
	local function arch(cx, topY, w, h, col, outlined, z)
		local holder = box(f, { Position = UDim2.fromOffset(px(cx - w / 2), px(topY)), Size = UDim2.fromOffset(px(w), px(h)), BackgroundTransparency = 1, ZIndex = z })
		local circ = box(holder, { Size = UDim2.fromOffset(px(w), px(w)), BackgroundColor3 = col })
		round(circ)
		local rect = box(holder, { Position = UDim2.fromOffset(0, px(w / 2)), Size = UDim2.fromOffset(px(w), px(h - w / 2)), BackgroundColor3 = col })
		if outlined then
			stroke(circ, 4)
			stroke(rect, 4)
		end
		return holder, circ, rect
	end
	local SKY_TOP, SKY_LOW = Color3.fromRGB(34, 44, 98), Color3.fromRGB(78, 96, 158)
	for k = 1, nWin do
		local cx = (k - 0.5) / nWin * sz.X
		local w, h = 10, 14
		local topY = math.max(3.5, sz.Y * 0.1)
		-- stone surround, then the sky (outlined copy under a plain copy = no seams)
		arch(cx, topY - 0.8, w + 1.6, h + 0.8, darker(WALL, 0.2), true, 3)
		arch(cx, topY - 0.8, w + 1.6, h + 0.8, darker(WALL, 0.2), false, 4)
		arch(cx, topY, w, h, SKY_TOP, true, 5)
		local _, _, rect = arch(cx, topY, w, h, SKY_TOP, false, 6)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(SKY_TOP, SKY_LOW) }, rect)
		local fx = box(f, { Position = UDim2.fromOffset(px(cx - w / 2), px(topY)), Size = UDim2.fromOffset(px(w), px(h)), BackgroundTransparency = 1, ZIndex = 7 })
		if k % 2 == 1 then
			-- guard tower out in the yard, sweeping its searchlight
			local TOWER = Color3.fromRGB(20, 22, 46)
			box(fx, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.14, 0.42), BackgroundColor3 = TOWER })
			box(fx, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(0.34, 0.1), BackgroundColor3 = TOWER })
			box(fx, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.42, 0.04), BackgroundColor3 = TOWER })
			local beam = box(fx, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.55, 0.55), Size = UDim2.fromScale(0.42, 0.1), Rotation = -24, BackgroundColor3 = Color3.fromRGB(255, 240, 170), BackgroundTransparency = 0.55 })
			new("UIGradient", { Transparency = NumberSequence.new(0, 1) }, beam)
			rec.update = rec.update or function(r, t)
				for _, b in r.beams do
					b.Rotation = -24 + math.sin(t * 0.7 + b.LayoutOrder) * 14
				end
			end
			rec.beams = rec.beams or {}
			beam.LayoutOrder = k
			table.insert(rec.beams, beam)
		end
		-- bars: verticals stop at the arch, plus a few cross bars
		local bars = box(f, { Position = UDim2.fromOffset(px(cx - w / 2), px(topY)), Size = UDim2.fromOffset(px(w), px(h)), BackgroundTransparency = 1, ZIndex = 8 })
		local r = w / 2
		for xo = -r + 1.25, r - 1.2, 1.25 do
			local yTop = r - math.sqrt(math.max(0, r * r - xo * xo))
			box(bars, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(r + xo), px(yTop)), Size = UDim2.fromOffset(math.max(2, px(0.22)), px(h - yTop)), BackgroundColor3 = INK })
		end
		for _, yy in { r, r + (h - r) * 0.5 } do
			box(bars, { Position = UDim2.fromOffset(0, px(yy)), Size = UDim2.new(1, 0, 0, math.max(2, px(0.3))), BackgroundColor3 = INK })
		end
	end

	-- riveted steel columns between the windows and at both ends
	local colXs = { 1.4, sz.X - 1.4 }
	for k = 1, math.max(0, nWin - 1) do
		table.insert(colXs, k / nWin * sz.X)
	end
	if nWin == 0 and not light then
		for k = 1, math.floor(sz.X / 40) do
			table.insert(colXs, k * 40)
		end
	end
	local COLUMN = Color3.fromRGB(74, 70, 88)
	for _, x in colXs do
		local c = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), 0), Size = UDim2.new(0, px(2.4), 1, 0), BackgroundColor3 = COLUMN, ZIndex = 9 })
		stroke(c, 3)
		new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(190, 190, 205)), ColorSequenceKeypoint.new(0.45, WHITE), ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 170, 190)) }) }, c)
		if sz.Y < 140 then
			for yy = 1.5, sz.Y - 1, 3 do
				for _, xs in { 0.22, 0.78 } do
					local rv = box(c, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(xs, 0, 0, px(yy)), Size = UDim2.fromOffset(px(0.35), px(0.35)), BackgroundColor3 = Color3.fromRGB(150, 146, 166), ZIndex = 2 })
					round(rv)
				end
			end
		end
	end

	-- set dressing: prison props painted on the back wall. Purely visual, nothing
	-- here collides or can be touched (like stage scenery behind the play area)
	local anims = {}
	local taken = {}
	for k = 1, nWin do
		local cx = (k - 0.5) / nWin * sz.X
		table.insert(taken, { cx - 7.5, cx + 7.5, 0, math.max(3.5, sz.Y * 0.1) + 15.5 })
	end
	for _, x in colXs do
		table.insert(taken, { x - 2, x + 2, 0, sz.Y })
	end
	local function claim(x0, x1, y0, y1)
		if x0 < 1.5 or x1 > sz.X - 1.5 or y0 < 0 or y1 > sz.Y then
			return false
		end
		for _, t in taken do
			if x0 < t[2] and x1 > t[1] and y0 < t[4] and y1 > t[3] then
				return false
			end
		end
		table.insert(taken, { x0, x1, y0, y1 })
		return true
	end
	local function label(parent, props)
		props.BackgroundTransparency = 1
		props.TextScaled = true
		props.Font = props.Font or Style.Fonts.title
		return new("TextLabel", props, parent)
	end
	local DARK_CELL = Color3.fromRGB(20, 16, 28)
	local BAR = Color3.fromRGB(46, 44, 58)
	local SIL = Color3.fromRGB(10, 8, 16)
	local blockLetter = string.char(65 + (math.floor(sz.X * 3 + sz.Y) % 6))
	local cellNo = rng:NextInteger(10, 60)

	-- a holding cell: bunk, toilet, bars, and now and then an inmate peeking out
	local function cell(x, yb)
		local w, h = 6, 7
		if not claim(x - w / 2 - 0.4, x + w / 2 + 0.4, yb - h - 1.6, yb) then
			return
		end
		local c = box(f, { Position = UDim2.fromOffset(px(x - w / 2), px(yb - h)), Size = UDim2.fromOffset(px(w), px(h)), BackgroundColor3 = DARK_CELL, ZIndex = 4 })
		stroke(c, 3)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(150, 140, 170), Color3.fromRGB(70, 66, 84)) }, c)
		-- bunk bed
		for _, yy in { 0.48, 0.78 } do
			box(c, { Position = UDim2.fromScale(0.06, yy), Size = UDim2.fromScale(0.56, 0.07), BackgroundColor3 = Color3.fromRGB(86, 80, 100), ZIndex = 5 })
			box(c, { Position = UDim2.fromScale(0.08, yy - 0.04), Size = UDim2.fromScale(0.5, 0.05), BackgroundColor3 = Color3.fromRGB(130, 120, 108), ZIndex = 5 }) -- thin mattress
		end
		for _, xx in { 0.06, 0.58 } do
			box(c, { Position = UDim2.fromScale(xx, 0.4), Size = UDim2.fromScale(0.04, 0.6), BackgroundColor3 = Color3.fromRGB(70, 66, 84), ZIndex = 5 })
		end
		-- steel toilet
		local tl = box(c, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.83, 1), Size = UDim2.fromScale(0.2, 0.16), BackgroundColor3 = Color3.fromRGB(120, 124, 136), ZIndex = 5 })
		corner(tl, UDim.new(0.3, 0))
		-- an inmate in the shadows, blinking
		if rng:NextNumber() < 0.55 then
			local sx = rng:NextNumber(0.3, 0.7)
			local hd = box(c, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(sx, 0.62), Size = UDim2.fromScale(0.36, 0.27), BackgroundColor3 = SIL, ZIndex = 6 })
			corner(hd, UDim.new(0.12, 0))
			box(c, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(sx, 0.6), Size = UDim2.fromScale(0.24, 0.3), BackgroundColor3 = SIL, ZIndex = 6 })
			local eyes = {}
			for _, ex in { 0.32, 0.68 } do
				table.insert(eyes, box(hd, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(ex, 0.48), Size = UDim2.fromScale(0.09, 0.3), BackgroundColor3 = Color3.fromRGB(240, 236, 210), ZIndex = 7 }))
			end
			local phase = rng:NextNumber(0, 10)
			table.insert(anims, function(t)
				local open = ((t + phase) % 4.5) > 0.14
				for _, e in eyes do
					e.Visible = open
				end
			end)
		end
		-- bars, with a cross bar and a heavy lock plate
		for k = 1, 8 do
			box(c, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 9, 0), Size = UDim2.new(0, math.max(2, px(0.2)), 1, 0), BackgroundColor3 = BAR, ZIndex = 8 })
		end
		for _, yy in { 0.04, 0.5 } do
			box(c, { Position = UDim2.fromScale(0, yy), Size = UDim2.new(1, 0, 0, math.max(2, px(0.28))), BackgroundColor3 = BAR, ZIndex = 8 })
		end
		box(c, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.9, 0.56), Size = UDim2.fromScale(0.12, 0.12), BackgroundColor3 = Color3.fromRGB(70, 68, 82), ZIndex = 9 })
		-- number plate above the door
		cellNo += 1
		local plate = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(px(x), px(yb - h - 0.25)), Size = UDim2.fromOffset(px(2.6), px(1.1)), BackgroundColor3 = Color3.fromRGB(186, 178, 150), ZIndex = 5 })
		stroke(plate, 2)
		label(plate, { Size = UDim2.fromScale(0.9, 0.85), Position = UDim2.fromScale(0.05, 0.08), Text = blockLetter .. "-" .. cellNo, TextColor3 = INK, ZIndex = 6 })
	end

	-- paper posters on the wall
	local POSTERS = {
		{ "WANTED", "ESCAPED INMATE", Color3.fromRGB(200, 60, 50), true },
		{ "RULE #4", "NO DIGGING", Color3.fromRGB(40, 70, 130), false },
		{ "INMATE OF", "THE MONTH", Color3.fromRGB(60, 120, 70), true },
		{ "RULE #9", "LINE UP FOR ROLL CALL", Color3.fromRGB(40, 70, 130), false },
		{ "MISSING", "1 SPOON", Color3.fromRGB(200, 60, 50), false },
	}
	local function poster(x, y)
		local w, h = 3.2, 4.2
		if not claim(x - w / 2, x + w / 2, y - h / 2, y + h / 2) then
			return
		end
		local d = POSTERS[rng:NextInteger(1, #POSTERS)]
		local p = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.fromOffset(px(w), px(h)), BackgroundColor3 = Color3.fromRGB(206, 196, 168), ZIndex = 5 })
		stroke(p, 2)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(190, 180, 160)) }, p)
		label(p, { Position = UDim2.fromScale(0.06, 0.04), Size = UDim2.fromScale(0.88, 0.2), Text = d[1], TextColor3 = d[3], ZIndex = 6 })
		if d[4] then
			-- mugshot: a goober head silhouette
			local hd = box(p, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.3), BackgroundColor3 = Color3.fromRGB(60, 56, 74), ZIndex = 6 })
			corner(hd, UDim.new(0.12, 0))
		end
		label(p, { Position = UDim2.fromScale(0.06, d[4] and 0.72 or 0.36), Size = UDim2.fromScale(0.88, d[4] and 0.18 or 0.4), Text = d[2], TextColor3 = INK, Font = Style.Fonts.body, TextWrapped = true, ZIndex = 6 })
		-- tape on the corners, one corner torn away
		for i, q in { { 0.12, 0.02 }, { 0.88, 0.02 } } do
			if not (i == 2 and rng:NextNumber() < 0.4) then
				box(p, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(q[1], q[2]), Size = UDim2.fromScale(0.3, 0.07), Rotation = i == 1 and -30 or 30, BackgroundColor3 = Color3.fromRGB(230, 220, 170), BackgroundTransparency = 0.25, ZIndex = 7 })
			end
		end
	end

	-- scratched tally marks counting the days
	local function tallies(x, y)
		local groups = rng:NextInteger(3, 6)
		local w, h = groups * 1.6, 1.6
		if not claim(x - 0.2, x + w, y, y + h) then
			return
		end
		local SCR = lighter(WALL, 0.28)
		for gIdx = 0, groups - 1 do
			local gx = x + gIdx * 1.6
			for i = 0, 3 do
				box(f, { Position = UDim2.fromOffset(px(gx + i * 0.28), px(y)), Size = UDim2.fromOffset(math.max(2, px(0.1)), px(h)), BackgroundColor3 = SCR, ZIndex = 4 })
			end
			if gIdx < groups - 1 or rng:NextNumber() < 0.5 then
				box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(gx + 0.42), px(y + h / 2)), Size = UDim2.fromOffset(px(1.6), math.max(2, px(0.1))), Rotation = -55, BackgroundColor3 = SCR, ZIndex = 4 })
			end
		end
	end

	-- a wall clock that actually ticks
	local function clock(x, y)
		if not claim(x - 1.4, x + 1.4, y - 1.4, y + 1.4) then
			return
		end
		local face = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.fromOffset(px(2.6), px(2.6)), BackgroundColor3 = Color3.fromRGB(220, 214, 196), ZIndex = 5 })
		round(face)
		stroke(face, 3)
		for i = 0, 11 do
			local a = math.rad(i * 30)
			box(face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.sin(a) * 0.38, 0.5 - math.cos(a) * 0.38), Size = UDim2.fromScale(0.04, 0.1), Rotation = i * 30, BackgroundColor3 = INK, ZIndex = 6 })
		end
		local function hand(len, wdt)
			local pivot = box(face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0, 0), BackgroundTransparency = 1, ZIndex = 7 })
			box(pivot, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(math.max(2, px(wdt)), px(len)), BackgroundColor3 = INK, ZIndex = 7 })
			return pivot
		end
		local hr, mn = hand(0.6, 0.18), hand(0.95, 0.12)
		table.insert(anims, function(t)
			mn.Rotation = (t * 6) % 360
			hr.Rotation = (t * 0.5 + 120) % 360
		end)
	end

	-- "days without incident" board, permanently stuck at zero
	local function incidentBoard(x, y)
		local w, h = 6.5, 3.2
		if not claim(x - w / 2, x + w / 2, y - h / 2, y + h / 2) then
			return false
		end
		local b = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.fromOffset(px(w), px(h)), BackgroundColor3 = Color3.fromRGB(38, 60, 48), ZIndex = 5 })
		stroke(b, 3)
		label(b, { Position = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.62, 0.84), Text = "DAYS WITHOUT AN ESCAPE ATTEMPT", TextWrapped = true, TextColor3 = Color3.fromRGB(226, 222, 200), Font = Style.Fonts.body, ZIndex = 6 })
		local n = box(b, { Position = UDim2.fromScale(0.7, 0.14), Size = UDim2.fromScale(0.25, 0.72), BackgroundColor3 = Color3.fromRGB(226, 222, 200), ZIndex = 6 })
		label(n, { Size = UDim2.fromScale(1, 1), Text = "0", TextColor3 = Color3.fromRGB(196, 40, 40), ZIndex = 7 })
		return true
	end

	-- security camera on a bracket, slowly panning, with a blinking red light
	local function camera(x, y, dir)
		local holder = box(f, { Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 12 })
		box(holder, { AnchorPoint = Vector2.new(dir > 0 and 0 or 1, 0.5), Size = UDim2.fromOffset(px(1.2), math.max(2, px(0.25))), BackgroundColor3 = Color3.fromRGB(60, 58, 70), ZIndex = 12 })
		local pivot = box(holder, { Position = UDim2.fromOffset(px(1.1 * dir), 0), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 12 })
		local body = box(pivot, { AnchorPoint = Vector2.new(dir > 0 and 0 or 1, 0.5), Size = UDim2.fromOffset(px(1.9), px(0.9)), BackgroundColor3 = Color3.fromRGB(196, 196, 204), ZIndex = 13 })
		corner(body, UDim.new(0.2, 0))
		stroke(body, 2)
		local lens = box(body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(dir > 0 and 1 or 0, 0.5), Size = UDim2.fromOffset(px(0.5), px(0.7)), BackgroundColor3 = Color3.fromRGB(30, 30, 40), ZIndex = 14 })
		corner(lens, UDim.new(0.3, 0))
		local led = box(body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(dir > 0 and 0.25 or 0.75, 0.3), Size = UDim2.fromOffset(px(0.25), px(0.25)), BackgroundColor3 = Color3.fromRGB(255, 50, 50), ZIndex = 14 })
		round(led)
		local phase = rng:NextNumber(0, 6)
		table.insert(anims, function(t)
			pivot.Rotation = 18 * dir + math.sin(t * 0.5 + phase) * 16
			led.Visible = (t + phase) % 1.2 < 0.6
		end)
	end

	-- rotating alarm beacon
	local function beacon(x, y)
		local base = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(y + 0.9)), Size = UDim2.fromOffset(px(1.4), px(0.4)), BackgroundColor3 = Color3.fromRGB(60, 58, 70), ZIndex = 12 })
		stroke(base, 2)
		local dome = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.fromOffset(px(1), px(1)), BackgroundColor3 = Color3.fromRGB(200, 40, 40), ZIndex = 12 })
		corner(dome, UDim.new(0.45, 0))
		stroke(dome, 2)
		local glow = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(y + 0.5)), Size = UDim2.fromOffset(px(9), px(9)), BackgroundColor3 = Color3.fromRGB(255, 40, 40), BackgroundTransparency = 1, ZIndex = 3 })
		round(glow)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.7), NumberSequenceKeypoint.new(0.55, 0.7), NumberSequenceKeypoint.new(1, 1) }) }, glow)
		table.insert(anims, function(t)
			local k = (math.sin(t * 5) + 1) / 2
			glow.BackgroundTransparency = 0.35 + (1 - k) * 0.65
			glow.Rotation = t * 200
		end)
	end

	-- barbed wire coiled along the top of the wall
	local WIRE = Color3.fromRGB(150, 150, 164)
	for x = 1, sz.X - 1, 1.2 do
		for _, rot in { 35, -35 } do
			box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(3.6)), Size = UDim2.fromOffset(px(1.3), math.max(1, px(0.1))), Rotation = rot, BackgroundColor3 = WIRE, ZIndex = 10 })
		end
	end
	box(f, { Position = UDim2.fromOffset(0, px(3.6)), Size = UDim2.new(1, 0, 0, math.max(1, px(0.08))), BackgroundColor3 = WIRE, ZIndex = 10 })

	-- big faded stencil naming the cell block
	if not light then
		local w, h = 18, 5
		for _ = 1, 8 do
			local x, y = rng:NextNumber(w / 2 + 2, math.max(w / 2 + 3, sz.X - w / 2 - 2)), rng:NextNumber(6, math.max(7, sz.Y * 0.5))
			if claim(x - w / 2, x + w / 2, y - h / 2, y + h / 2) then
				label(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.fromOffset(px(w), px(h)), Text = "CELL BLOCK " .. blockLetter, TextColor3 = Color3.fromRGB(230, 200, 70), TextTransparency = 0.6, ZIndex = 3 })
				break
			end
		end
	end

	-- cameras and the beacon hang off the columns
	for i, x in colXs do
		if i % 2 == 0 and x > 4 and x < sz.X - 4 then
			camera(x + 1.2, 6.5, 1)
		elseif i > 2 and x > 4 and x < sz.X - 4 then
			camera(x - 1.2, 6.5, -1)
		end
	end
	if light then
		camera(5, sz.Y * 0.36, 1)
	elseif #colXs >= 3 then
		beacon(colXs[3], 4.4)
	else
		beacon(sz.X / 2, 4.4)
	end

	-- a row of cells along the floor, more set into a tall wall's middle
	for x = 6, light and -1 or sz.X - 6, 8 do
		cell(x + rng:NextNumber(-1, 1), sz.Y - 0.2)
	end
	if sz.Y >= 40 and not light then
		for x = 10, sz.X - 10, 12 do
			if rng:NextNumber() < 0.6 then
				cell(x + rng:NextNumber(-1.5, 1.5), sz.Y * 0.55)
			end
		end
	end
	-- wall clutter in the free spaces
	local boardDone = false
	for _ = 1, light and 0 or math.floor(sz.X / 6) do
		local x, y = rng:NextNumber(3, sz.X - 3), rng:NextNumber(7, sz.Y - 9)
		local pick = rng:NextNumber()
		if not boardDone and pick < 0.12 then
			boardDone = incidentBoard(x, y)
		elseif pick < 0.55 then
			poster(x, y)
		elseif pick < 0.8 then
			tallies(x, y)
		elseif pick < 0.9 then
			clock(x, y)
		end
	end

	Grime.wall({ f = f, sz = sz, px = px, rng = rng, claim = claim, anims = anims, WALL = WALL, colXs = colXs, pipeY = 1.6, light = light }) -- run-down extras
	if #anims > 0 then
		local prev = rec.update
		rec.update = function(r, t, dt)
			if prev then
				prev(r, t, dt)
			end
			for _, fn in anims do
				fn(t)
			end
		end
	end

	-- rusty pipe along the top with flanges, and a couple of pipes running down
	local RUST = Color3.fromRGB(156, 78, 64)
	local function pipeShade(p, rot)
		new("UIGradient", {
			Rotation = rot,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 150, 160)), ColorSequenceKeypoint.new(0.35, WHITE), ColorSequenceKeypoint.new(1, Color3.fromRGB(130, 130, 145)) }),
		}, p)
	end
	local pipeY = 1.6
	local pipe = box(f, { Position = UDim2.fromOffset(0, px(pipeY)), Size = UDim2.new(1, 0, 0, px(1.2)), BackgroundColor3 = RUST, ZIndex = 11 })
	stroke(pipe, 3)
	pipeShade(pipe, 90)
	for x = 6, sz.X - 2, 14 do
		local fl = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(pipeY + 0.6)), Size = UDim2.fromOffset(px(0.7), px(1.8)), BackgroundColor3 = darker(RUST, 0.15), ZIndex = 12 })
		stroke(fl, 3)
		local streak = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(pipeY + 1.3)), Size = UDim2.fromOffset(px(rng:NextNumber(0.4, 0.8)), px(rng:NextNumber(2, 7))), BackgroundColor3 = darker(RUST, 0.25), ZIndex = 2 })
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.25, 1) }, streak)
	end
	for _ = 1, light and 0 or math.max(1, math.floor(sz.X / 70)) do
		local x = rng:NextNumber(8, math.max(9, sz.X - 8))
		local len = rng:NextNumber(sz.Y * 0.25, sz.Y * 0.6)
		local down = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(pipeY + 0.6)), Size = UDim2.fromOffset(px(1.1), px(len)), BackgroundColor3 = RUST, ZIndex = 11 })
		stroke(down, 3)
		pipeShade(down, 0)
		local cap = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(pipeY + 0.6 + len)), Size = UDim2.fromOffset(px(1.7), px(0.7)), BackgroundColor3 = darker(RUST, 0.15), ZIndex = 12 })
		stroke(cap, 3)
	end

	-- dangling chains
	for _ = 1, light and 0 or math.floor(sz.X / 55) do
		local x = rng:NextNumber(4, math.max(5, sz.X - 4))
		local links = rng:NextInteger(6, 14)
		for i = 0, links - 1 do
			local wide = i % 2 == 0
			local l = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(pipeY + 1.2 + i * 0.75)), Size = UDim2.fromOffset(px(wide and 0.55 or 0.18), px(0.9)), BackgroundTransparency = wide and 1 or 0, BackgroundColor3 = Color3.fromRGB(120, 118, 136), ZIndex = 10 })
			corner(l, UDim.new(0.5, 0))
			stroke(l, 2, Color3.fromRGB(120, 118, 136))
		end
	end

	-- hanging lamps: cord, shade, bulb and a soft stepped cone of light
	local nLamp = light and 2 or math.max(1, math.floor(sz.X / 26))
	local flickerK = (nLamp >= 2 and not light) and rng:NextInteger(1, nLamp) or 0
	for k = 1, nLamp do
		local glow = {}
		local x = light and (sz.X / 2 + (k == 1 and -20 or 20)) or ((k - 0.5) / nLamp * sz.X + 3)
		local cord = 3 + (k % 2) * 1.5
		box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), 0), Size = UDim2.fromOffset(math.max(2, px(0.15)), px(cord)), BackgroundColor3 = INK, ZIndex = 13 })
		local shade = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(cord)), Size = UDim2.fromOffset(px(2.6), px(1.1)), BackgroundColor3 = Color3.fromRGB(70, 68, 84), ZIndex = 14 })
		corner(shade, UDim.new(0.45, 0))
		stroke(shade, 3)
		local bulb = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(cord + 1.1)), Size = UDim2.fromOffset(px(0.9), px(0.6)), BackgroundColor3 = Color3.fromRGB(255, 236, 150), ZIndex = 15 })
		round(bulb)
		table.insert(glow, bulb)
		-- a cone of light from the shade down to the floor
		local top = cord + 1.3
		local wx = part.Position.X - sz.X / 2 + x
		local wy = part.Position.Y + sz.Y / 2 - top
		local len = math.clamp(dropToFloor(wx, wy - 0.2, sz.Y) or (sz.Y - top - 2), 4, sz.Y - top)
		local botW = math.min(20, 2.6 + len * 0.55)
		local coneF = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(top)), Size = UDim2.fromOffset(px(botW), px(len)), BackgroundTransparency = 1, ZIndex = 8 })
		coneStrips(coneF, px(len), 2.6 / botW, { a0 = 0.72, a1 = 0.92 })
		glow[#glow + 1] = coneF
		if k == flickerK then
			-- a dying bulb: mostly on, stutters off now and then
			local prev = rec.update
			rec.update = function(r, t, dt)
				if prev then
					prev(r, t, dt)
				end
				local on = math.noise(t * 7, k * 1.7) < 0.32 and (t % 4.3) > 0.25
				for _, gfr in glow do
					gfr.Visible = on
				end
			end
		end
	end
end

-- liquid pools (green acid; the finale's rising water keeps its blue): a body
-- that darkens with depth, a smooth rolling wave along the top with a bright
-- foam line riding it, and bubbles drifting up
local liquidRng = Random.new(73)
BUILD.water = function(rec, part)
	part.Material = Enum.Material.SmoothPlastic
	part.LocalTransparencyModifier = 1
	local col = part.Color -- each pool keeps the colour the level gave it
	local sz = part.Size
	local wp = (sz.X * sz.Y > 2000) and 8 or PPS -- big pools draw at a lower resolution
	local W, H = sz.X * wp, sz.Y * wp
	local AMP = math.max(4, wp * 0.3) -- wave height in pixels
	local TOP = lighter(col, 0.15)

	local front = surface(part, Enum.NormalId.Back, { pps = wp, light = 0.1 })
	rec.guis = { front }
	local body = box(front, { Position = UDim2.fromOffset(0, AMP * 2), Size = UDim2.new(1, 0, 1, -AMP * 2), BackgroundColor3 = WHITE })
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(TOP, darker(col, 0.5)) }, body)
	stroke(body, math.max(2, wp * 0.12))

	-- the wave: thin columns whose tops follow two rolling sine waves, the same
	-- colour as the top of the body so they join it seamlessly, each with a foam cap
	local COLW = 4
	local cols = {}
	local foamH = math.max(2, math.floor(wp * 0.1))
	for k = 0, math.ceil(W / COLW) do
		local c = box(front, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(k * COLW, AMP * 2 + 1), Size = UDim2.fromOffset(COLW + 1, AMP), BackgroundColor3 = TOP })
		local cap = box(c, { Size = UDim2.new(1, 0, 0, foamH), BackgroundColor3 = lighter(col, 0.6), ZIndex = 2 })
		box(c, { Position = UDim2.fromOffset(0, -math.max(2, wp * 0.12)), Size = UDim2.new(1, 0, 0, math.max(2, wp * 0.12)), BackgroundColor3 = INK, ZIndex = 3 }) -- ink edge, like the sprite
		table.insert(cols, { f = c, x = k * COLW / wp })
	end

	-- bubbles
	local bubbles = {}
	for _ = 1, math.clamp(math.floor(sz.X * sz.Y / 8), 3, 30) do
		local d = liquidRng:NextNumber(0.2, 0.4) * wp
		local bf = box(front, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(d, d), BackgroundColor3 = lighter(col, 0.45), BackgroundTransparency = 0.35, ZIndex = 2 })
		round(bf)
		table.insert(bubbles, { f = bf, x = liquidRng:NextNumber(0.05, 0.95) * W, speed = liquidRng:NextNumber(0.6, 1.2) * wp / math.max(H, 1), ph = liquidRng:NextNumber(), wob = liquidRng:NextNumber(0, 6) })
	end

	-- no top sheet: a flat lid above the moving wave looked wrong; the wave is the surface
	local ripples = {}

	rec.update = function(r, t)
		for _, c in cols do
			local h = 0.5 + 0.32 * math.sin(c.x * 1.4 - t * 2.2) + 0.18 * math.sin(c.x * 3.1 + t * 1.3)
			c.f.Size = UDim2.fromOffset(COLW + 1, AMP * (0.4 + h * 1.4))
		end
		for _, bb in bubbles do
			local u = (t * bb.speed + bb.ph) % 1 -- 0 at the bottom, 1 at the surface
			bb.f.Position = UDim2.fromOffset(bb.x + math.sin(t * 3 + bb.wob) * wp * 0.12, H - u * (H - AMP * 2))
			bb.f.BackgroundTransparency = 0.35 + (u > 0.8 and (u - 0.8) / 0.2 * 0.65 or 0)
		end
		for _, rp in ripples do
			rp.f.Position = UDim2.fromScale(0, (t * 0.25 + rp.ph) % 1)
		end
	end
end

BUILD.spawn = function(rec, part)
	part.Material = Enum.Material.SmoothPlastic
end

BUILD.cloud = PropStyle.cloud

-- lobby catwalks and ledges: one-way steel grates. Long ones get a handrail
-- drawn on the back wall so it sits behind the goobers
BUILD.catwalk = function(rec, part)
	part.LocalTransparencyModifier = 1
	local p, sz = part.Position, part.Size
	local STEEL = part.Color
	local bar = decorPart({ Name = "Grate", Size = Vector3.new(sz.X, sz.Y, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, p.Y, p.Z + sz.Z / 2 + 0.1) })
	local g = surface(bar, Enum.NormalId.Back)
	local f = box(g, { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), BackgroundColor3 = STEEL, ClipsDescendants = true })
	corner(f, UDim.new(0, s * 0.2))
	stroke(f, math.max(3, s * 0.16))
	-- grate top (visible because the camera tilts down a little)
	local tg = surface(part, Enum.NormalId.Top, { light = 0.25 })
	local tf = box(tg, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = lighter(STEEL, 0.2) })
	stroke(tf, 3)
	for k = 1, math.floor(sz.Z) - 1 do
		-- Top canvas: horizontal = depth (Z), so these lines run along the catwalk
		box(tf, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / sz.Z, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = darker(STEEL, 0.25) })
	end
	local n = math.floor(sz.X / 1.5)
	for k = 1, n - 1 do
		box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(k / n, 0.5), Size = UDim2.new(0, math.max(2, s * 0.12), 1.6, 0), Rotation = 30, BackgroundColor3 = darker(STEEL, 0.35) })
	end
	if sz.X > 20 and not part:GetAttribute("NoRail") then
		local RAIL_H = 3
		local railP = decorPart({ Name = "Rail", Size = Vector3.new(sz.X, RAIL_H, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, p.Y + sz.Y / 2 + RAIL_H / 2, p.Z - sz.Z / 2 + 0.3) })
		local rg = surface(railP, Enum.NormalId.Back)
		local RAIL = RAIL_YELLOW
		local top = box(rg, { Size = UDim2.new(1, 0, 0, s * 0.35), BackgroundColor3 = RAIL, ZIndex = 2 })
		stroke(top, 3)
		for k = 0, math.floor(sz.X / 4) do
			local post = box(rg, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(math.clamp(k * 4 / sz.X, 0.01, 0.99), 0, 0, 0), Size = UDim2.new(0, s * 0.25, 1, 0), BackgroundColor3 = RAIL })
			stroke(post, 3)
		end
	end
end

BUILD.plate = PropStyle.plate

BUILD.laser = function(rec, part)
	local p, sz = part.Position, part.Size
	for _, dy in { sz.Y / 2, -sz.Y / 2 } do
		local cap = decorPart({ Name = "LaserCap", Size = Vector3.new(2.4, 1.2, 3), Color = Color3.fromRGB(110, 110, 130), CFrame = CFrame.new(p.X, p.Y + dy, p.Z) })
		decorPart({ Name = "LaserLed", Size = Vector3.new(0.8, 0.5, 3.1), Color = part.Color, Material = Enum.Material.Neon, CFrame = CFrame.new(p.X, p.Y + dy, p.Z) })
	end
end

-- instant pickups: the moment your own character touches a gem or contraband it
-- vanishes on your screen (LocalGot) and the server is told straight away. If the
-- server doesn't take it within a moment, it comes back.
local PICK_R = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")).PICKUP_RADIUS
local function pickupState(part, rec, t)
	local serverVis = part.Transparency < 0.95
	if serverVis and rec.serverVis == false then
		part:SetAttribute("LocalGot", nil) -- level reset: it's back
	end
	rec.serverVis = serverVis
	if part:GetAttribute("LocalGot") then
		if serverVis and t - (rec.gotAt or t) > 1.2 then
			part:SetAttribute("LocalGot", nil) -- the server said no
		else
			return false
		end
	end
	if not serverVis then
		return false
	end
	if (player:GetAttribute("InLevel") or 0) ~= 0 then
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if root then
			local d = root.Position - part.Position
			if Vector3.new(d.X, d.Y, 0).Magnitude <= PICK_R then
				rec.gotAt = t
				part:SetAttribute("LocalGot", true)
				Remotes.Action:FireServer("Pickup", part)
				return false
			end
		end
	end
	return true
end

-- pickup burst: white flash, a shockwave ring, sparks flying out, and the item
-- itself pops up, spins and shrinks away upward
local FX_SIZE = 12
local CollectBig = require(script:WaitForChild("CollectBig"))({ billboard = billboard, box = box, round = round, new = new, WHITE = WHITE, INK = INK, titleFont = Style.Fonts.title })
local function collectFx(part, image, frac, c1, c2, big)
	if big then
		return CollectBig(part, image, frac * FX_SIZE, c1, c2)
	end
	local fb = billboard(part, Vector2.new(FX_SIZE, FX_SIZE))
	fb.Enabled = false
	fb.ClipsDescendants = false
	local C = Vector2.new(0.5, 0.5)
	local flash = box(fb, { AnchorPoint = C, Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = WHITE, ZIndex = 1 })
	round(flash)
	local ring = box(fb, { AnchorPoint = C, Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 2 })
	round(ring)
	local rs = new("UIStroke", { Color = c1, Thickness = 6 }, ring)
	local item = new("ImageLabel", { AnchorPoint = C, BackgroundTransparency = 1, Image = image, ScaleType = Enum.ScaleType.Fit, ZIndex = 4 }, fb)
	local sparks = {}
	for k = 1, 10 do
		local sp = box(fb, { AnchorPoint = C, Rotation = 45, BackgroundColor3 = (k % 3 == 0) and WHITE or (k % 2 == 0 and c2 or c1), ZIndex = 3 })
		sparks[k] = { f = sp, a = (k / 10) * math.pi * 2 + (k % 2) * 0.3, d = (k % 2 == 0) and 0.42 or 0.32 }
	end
	local fx = { t0 = nil }
	function fx.play(t)
		fx.t0 = t
		fb.Enabled = true
	end
	function fx.stop()
		fx.t0 = nil
		fb.Enabled = false
	end
	function fx.update(t)
		if not fx.t0 then
			return
		end
		local e = t - fx.t0
		if e > 0.75 then
			return fx.stop()
		end
		local out = function(u)
			u = math.clamp(u, 0, 1)
			return 1 - (1 - u) ^ 3
		end
		-- flash
		local fu = e / 0.22
		flash.Size = UDim2.fromScale(frac * (0.8 + out(fu) * 0.9), frac * (0.8 + out(fu) * 0.9))
		flash.BackgroundTransparency = 0.1 + math.clamp(fu, 0, 1) * 0.9
		-- shockwave ring
		local ru = e / 0.5
		local rsz = frac * 0.6 + out(ru) * 0.75
		ring.Size = UDim2.fromScale(rsz, rsz)
		rs.Transparency = math.clamp(ru, 0, 1)
		rs.Thickness = 7 * (1 - math.clamp(ru, 0, 1)) + 1
		-- sparks
		local su = e / 0.6
		for _, sp in sparks do
			local d = out(su) * sp.d
			sp.f.Position = UDim2.fromScale(0.5 + math.cos(sp.a) * d, 0.5 + math.sin(sp.a) * d)
			local z = 0.045 * (1 - math.clamp(su, 0, 1))
			sp.f.Size = UDim2.fromScale(z, z)
		end
		-- the item: quick pop, then spin, rise and shrink away
		local sc, y, rot, tr
		if e < 0.12 then
			sc, y, rot, tr = frac * (1 + e / 0.12 * 0.35), 0, 0, 0
		else
			local u = math.clamp((e - 0.12) / 0.55, 0, 1)
			sc = frac * 1.35 * (1 - u * u)
			y = -u * u * 0.32
			rot = u * 540
			tr = u * u
		end
		item.Size = UDim2.fromScale(sc, sc)
		item.Position = UDim2.fromScale(0.5, 0.5 + y)
		item.Rotation = rot
		item.ImageTransparency = tr
	end
	return fx
end

BUILD.gem = function(rec, part)
	part.LocalTransparencyModifier = 1
	local p = part.Position
	local GEMC = Color3.fromRGB(120, 190, 255)
	local bb = billboard(part, Vector2.new(4.2, 4.2))
	local glow = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.95, 0.95), BackgroundColor3 = GEMC, BackgroundTransparency = 0.8 })
	round(glow)
	-- the gem picture, with a small glint at its centre
	new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.82, 0.82), BackgroundTransparency = 1, Image = "rbxassetid://84423496016791", ScaleType = Enum.ScaleType.Fit, ZIndex = 2 }, bb)
	-- two little purple sparkles beside it
	local PURP = Color3.fromRGB(170, 110, 255)
	local sp1 = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.9, 0.12), Size = UDim2.fromScale(0.08, 0.08), BackgroundColor3 = PURP, ZIndex = 3 })
	local sp2 = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.08, 0.78), Size = UDim2.fromScale(0.06, 0.06), BackgroundColor3 = PURP, ZIndex = 3 })
	local glint = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.08, 0.08), Rotation = 45, BackgroundColor3 = WHITE, ZIndex = 4 })
	local fx = collectFx(part, "rbxassetid://84423496016791", 4.2 * 0.82 / FX_SIZE, GEMC, PURP, true)
	local shown = true
	rec.update = function(r, t)
		local vis = pickupState(part, r, t)
		if shown and not vis then
			fx.play(t)
		elseif vis and not shown then
			fx.stop()
		end
		fx.update(t)
		shown = vis
		bb.Enabled = vis
		if vis then
			local ph = t * 2.4 + p.X
			bb.StudsOffsetWorldSpace = Vector3.new(0, math.sin(ph) * 0.25, 0)
			glow.BackgroundTransparency = 0.78 + math.sin(ph * 1.3) * 0.08
			local tw = math.max(0, math.sin(t * 1.7 + p.X * 0.7))
			glint.BackgroundTransparency = 1 - tw * tw
			sp1.BackgroundTransparency = 0.5 - math.sin(ph * 1.7) * 0.5
			sp2.BackgroundTransparency = 0.5 + math.sin(ph * 1.7) * 0.5
		end
	end
end

BUILD.contraband = function(rec, part)
	part.LocalTransparencyModifier = 1
	local p = part.Position
	local bb = billboard(part, Vector2.new(4.5, 4.5))
	-- warm glow behind it, then the metal plate picture
	local glow = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.85, 0.6), BackgroundColor3 = Color3.fromRGB(255, 196, 70), BackgroundTransparency = 0.72 })
	round(glow)
	new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "rbxassetid://118473558741708", ScaleType = Enum.ScaleType.Fit, ZIndex = 2 }, bb)
	local fx = collectFx(part, "rbxassetid://118473558741708", 4.5 / FX_SIZE, Color3.fromRGB(255, 196, 70), WHITE)
	local shown = true
	rec.update = function(r, t)
		local vis = pickupState(part, r, t)
		if shown and not vis then
			fx.play(t)
		elseif vis and not shown then
			fx.stop()
		end
		fx.update(t)
		shown = vis
		bb.Enabled = vis
		if vis then
			bb.StudsOffsetWorldSpace = Vector3.new(0, math.sin(t * 2 + p.X) * 0.2, 0)
		end
	end
end

local DoorFx = require(script:WaitForChild("DoorFx"))({ new = new, RIG_SCALE = RIG_SCALE })
BUILD.exit = function(rec, part)
	local p, sz = part.Position, part.Size
	part.Material = Enum.Material.SmoothPlastic
	local g = surface(part, Enum.NormalId.Back, { light = 0.2 })
	local frame = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(34, 28, 52) })
	corner(frame, UDim.new(0.3, 0))
	local glow = box(frame, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(120, 255, 150), BackgroundTransparency = 1 })
	corner(glow, UDim.new(0.3, 0))
	local bars = {}
	for k = 1, 3 do
		table.insert(bars, box(frame, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 4, 0.05), Size = UDim2.new(0, 9, 0.9, 0), BackgroundColor3 = Color3.fromRGB(150, 150, 170), ZIndex = 2 }))
	end
	local signPart = decorPart({ Name = "ExitSign", Size = Vector3.new(5.5, 2.2, 0.6), Color = Color3.fromRGB(60, 40, 70), CFrame = CFrame.new(p.X, p.Y + sz.Y / 2 + 1.5, p.Z) })
	local sg = surface(signPart, Enum.NormalId.Back, { light = 0 })
	local sign = box(sg, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(220, 50, 60) })
	corner(sign)
	stroke(sign, 4)
	text(sign, { Size = UDim2.fromScale(1, 1), Text = "EXIT" })
	rec.update = function(r, t)
		local open = part:GetAttribute("Open") == true
		glow.BackgroundTransparency = open and (0.35 + math.sin(t * 5) * 0.2) or 1
		sign.BackgroundColor3 = open and Color3.fromRGB(70, 200, 100) or Color3.fromRGB(220, 50, 60)
		signPart.Size = open and Vector3.new(5.5, 2.2, 0.6) * (1 + math.abs(math.sin(t * 4)) * 0.1) or Vector3.new(5.5, 2.2, 0.6)
	end
	DoorFx.exit(rec, frame, bars, part)
end

-- prison checkpoints (pole, siren and flag): see the CheckpointFx module
BUILD.checkpoint = require(script:WaitForChild("CheckpointFx"))({ s = s, INK = INK, decorPart = decorPart, surface = surface, box = box, corner = corner, round = round, stroke = stroke, new = new })

BUILD.teleporter = function(rec, part)
	local g = surface(part, Enum.NormalId.Back, { light = 0 })
	local ring = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE })
	new("UIAspectRatioConstraint", {}, ring)
	round(ring)
	stroke(ring, 4)
	local grad = new("UIGradient", { Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 70, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 160, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 70, 255)),
	}) }, ring)
	local hole = box(ring, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(40, 20, 70) })
	round(hole)
	stroke(hole, 3)
	rec.update = function(r, t)
		grad.Rotation = (t * 240) % 360
	end
end

BUILD.crate = function(rec, part)
	-- The real crate is a physics part the server moves (and carries by setting its
	-- CFrame), which shows up jittery and tumbling. Draw an upright stand-in instead:
	-- it tracks the carrier's root directly while held, and the crate otherwise.
	part.Material = Enum.Material.SmoothPlastic
	part.LocalTransparencyModifier = 1
	local CRATE = Color3.fromRGB(196, 132, 70)
	local view = decorPart({ Name = "CrateView", Size = part.Size, Color = CRATE, CFrame = CFrame.new(part.Position) })
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Top } do
		local g = surface(view, face, { light = 0.4 })
		local f = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CRATE })
		stroke(f, 5)
		shine(f)
		local inner = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), BackgroundTransparency = 1, ClipsDescendants = true })
		stroke(inner, 3, Color3.fromRGB(120, 70, 30))
		for _, rot in { 45, -45 } do
			box(inner, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 1.35), Rotation = rot, BackgroundColor3 = Color3.fromRGB(150, 95, 45) })
		end
	end
	-- held over the head: the crate's bottom sits just on the top of the head, the
	-- raised hands gripping its lower corners
	local HEAD_TOP = 0.45 * Style.Camera.pitch / 6 + 4.75 * Style.Goober.rigScale -- feet to the top of the head
	rec.update = function()
		if not part.Parent then
			view.Transparency = 1
			return
		end
		view.Transparency = 0
		part.LocalTransparencyModifier = 1
		local pos = part.Position
		local by = part:GetAttribute("CarriedBy")
		if by ~= rec.lastBy then
			rec.lastBy = by
			rec.liftFrom = view.Position
			rec.liftAt = os.clock()
		end
		if by then
			local pl = Players:GetPlayerByUserId(by)
			local hrp = pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			local hum = pl and pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
			if hrp and hum then
				local feetY = hrp.Position.Y - hrp.Size.Y / 2 - hum.HipHeight
				local target = Vector3.new(hrp.Position.X, feetY + HEAD_TOP + part.Size.Y / 2 - 0.65, hrp.Position.Z)
				-- swung up from where it was in a quick arc
				local k = math.clamp((os.clock() - rec.liftAt) / 0.25, 0, 1)
				local e = 1 - (1 - k) ^ 3
				pos = rec.liftFrom:Lerp(target, e) + Vector3.new(0, math.sin(k * math.pi) * 1.2, 0)
			end
		end
		view.CFrame = CFrame.new(pos.X, pos.Y, pos.Z)
	end
end

-- a jail-cell door: a number plate over a barred opening with a glimpse of the
-- cell behind it. Locked cells are barred up: steel straps across the bars and a padlock.
local BAR = Color3.fromRGB(156, 154, 170)
local function cellDoor(parent, label)
	local d = {}
	-- the cell behind the bars
	d.cell = box(parent, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.98), Size = UDim2.fromScale(0.9, 0.72), BackgroundColor3 = Color3.fromRGB(64, 52, 50), ZIndex = 1 })
	corner(d.cell, UDim.new(0.06, 0))
	stroke(d.cell, 3)
	d.cellGrad = new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(150, 120, 96), Color3.fromRGB(70, 56, 52)) }, d.cell)
	-- bunk and a tiny barred window inside
	box(d.cell, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.08, 0.86), Size = UDim2.fromScale(0.55, 0.1), BackgroundColor3 = Color3.fromRGB(40, 32, 32), ZIndex = 2 })
	box(d.cell, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.08, 0.96), Size = UDim2.fromScale(0.06, 0.12), BackgroundColor3 = Color3.fromRGB(40, 32, 32), ZIndex = 2 })
	local win = box(d.cell, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.68, 0.12), Size = UDim2.fromScale(0.26, 0.16), BackgroundColor3 = Color3.fromRGB(120, 170, 220), ZIndex = 2 })
	stroke(win, 2)
	d.win = win
	-- the bars
	local NB = 5
	d.bars = {}
	for k = 1, NB do
		local bar = box(d.cell, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / (NB + 1), 0), Size = UDim2.new(0, s * 0.32, 1, 0), BackgroundColor3 = BAR, ZIndex = 4 })
		corner(bar, UDim.new(0.5, 0))
		stroke(bar, 2)
		table.insert(d.bars, bar)
	end
	for _, y in { 0.06, 0.55 } do
		local cross = box(d.cell, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 0, 0, s * 0.36), BackgroundColor3 = BAR, ZIndex = 5 })
		stroke(cross, 2)
		table.insert(d.bars, cross)
	end
	-- the number plate over the cell
	local plate = box(parent, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.02), Size = UDim2.fromScale(0.9, 0.24), BackgroundColor3 = Color3.fromRGB(52, 46, 48), ZIndex = 3 })
	d.plate = plate
	corner(plate, UDim.new(0.18, 0))
	stroke(plate, 3)
	d.num = new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Style.Fonts.title, Text = label, TextColor3 = Color3.fromRGB(236, 226, 206), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.8, 0.56), ZIndex = 4 }, plate)
	new("UIStroke", { Thickness = 2, Color = INK }, d.num)
	d.stars = {}
	for k = 1, 3 do
		d.stars[k] = new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Style.Fonts.title, Text = "★", TextColor3 = Color3.fromRGB(90, 82, 80), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.3 + (k - 1) * 0.2, 0.62), Size = UDim2.fromScale(0.2, 0.34), ZIndex = 4 }, plate)
		new("UIStroke", { Thickness = 1.5, Color = INK }, d.stars[k])
	end
	-- barred up: two riveted steel straps across the bars, and a padlock where they cross
	d.boards = {}
	for _, rot in { 32, -32 } do
		local strap = box(d.cell, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.25, 0.11), Rotation = rot, BackgroundColor3 = Color3.fromRGB(98, 92, 100), ZIndex = 6 })
		stroke(strap, 2.5)
		for _, u in { 0.2, 0.8 } do
			local rv = box(strap, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(u, 0.5), Size = UDim2.fromOffset(s * 0.2, s * 0.2), BackgroundColor3 = Color3.fromRGB(150, 144, 150), ZIndex = 7 })
			round(rv)
		end
		table.insert(d.boards, strap)
	end
	d.lock = box(d.cell, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromScale(0.3, 0.2), BackgroundColor3 = Color3.fromRGB(196, 160, 80), ZIndex = 9 })
	corner(d.lock, UDim.new(0.2, 0))
	stroke(d.lock, 2)
	local shackle = box(d.lock, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.05), Size = UDim2.fromScale(0.6, 0.6), BackgroundTransparency = 1, ZIndex = 8 })
	corner(shackle, UDim.new(0.5, 0))
	stroke(shackle, 3, Color3.fromRGB(196, 160, 80))
	local hole = box(d.lock, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.16, 0.34), BackgroundColor3 = INK, ZIndex = 10 })
	corner(hole, UDim.new(0.5, 0))
	-- open (unlocked) or barred up (locked)
	function d.setOpen(open)
		for _, b in d.boards do
			b.Visible = not open
		end
		d.lock.Visible = not open
		d.cellGrad.Color = open and ColorSequence.new(Color3.fromRGB(255, 206, 140), Color3.fromRGB(150, 110, 84)) or ColorSequence.new(Color3.fromRGB(36, 30, 34), Color3.fromRGB(14, 12, 14))
		for _, b in d.bars do
			b.BackgroundColor3 = open and BAR or Color3.fromRGB(70, 68, 80)
		end
		for _, b in d.boards do
			b.BackgroundColor3 = open and Color3.fromRGB(98, 92, 100) or Color3.fromRGB(62, 58, 66)
		end
		d.lock.BackgroundColor3 = open and Color3.fromRGB(196, 160, 80) or Color3.fromRGB(132, 108, 60)
		d.plate.BackgroundColor3 = open and Color3.fromRGB(52, 46, 48) or Color3.fromRGB(30, 26, 28)
		d.win.BackgroundColor3 = open and Color3.fromRGB(120, 170, 220) or Color3.fromRGB(40, 48, 66)
		d.num.TextTransparency = open and 0 or 0.6
		for _, st in d.stars do
			st.TextTransparency = open and 0 or 0.6
		end
	end
	return d
end

BUILD.lobbyDoor = function(rec, part)
	local p, sz = part.Position, part.Size
	local old = part:FindFirstChildWhichIsA("SurfaceGui")
	if old then
		old.Enabled = false
	end
	part.LocalTransparencyModifier = 1
	local idx = part:GetAttribute("LevelIndex")
	local label = part:GetAttribute("Label") or tostring(idx)
	-- frame: a heavy riveted surround, drawn on a slightly bigger card behind the door
	local frameP = decorPart({ Name = "DoorFrame", Size = Vector3.new(sz.X + 1.6, sz.Y + 1, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, p.Y + 0.5, p.Z - 0.2) })
	local fg = surface(frameP, Enum.NormalId.Back, { light = 0.3 })
	local frame = box(fg, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(104, 92, 88) })
	corner(frame, UDim.new(0.16, 0))
	local frameStroke = stroke(frame, 4)
	for _, q in { { 0.08, 0.06 }, { 0.92, 0.06 }, { 0.08, 0.5 }, { 0.92, 0.5 }, { 0.08, 0.94 }, { 0.92, 0.94 } } do
		local rv = box(frame, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(q[1], q[2]), Size = UDim2.fromOffset(s * 0.22, s * 0.22), BackgroundColor3 = Color3.fromRGB(150, 136, 126), ZIndex = 2 })
		round(rv)
	end
	-- the cell door itself
	local g = surface(part, Enum.NormalId.Back, { light = 0.3 })
	local cd = cellDoor(g, label)
	local stars = cd.stars
	-- a caged lamp over the door, with a soft pool of light
	local lampP = decorPart({ Name = "DoorLamp", Size = Vector3.new(4, 2.6, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, p.Y + sz.Y / 2 + 1.6, p.Z) })
	local lg = surface(lampP, Enum.NormalId.Back, { light = 0 })
	local lamp = box(lg, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.05), Size = UDim2.fromScale(0.7, 0.3), BackgroundColor3 = Color3.fromRGB(255, 196, 96), ZIndex = 3 })
	corner(lamp, UDim.new(0.4, 0))
	stroke(lamp, 3)
	local glowL = box(lg, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromScale(0.9, 0.7), BackgroundColor3 = Color3.fromRGB(255, 200, 110), ZIndex = 2 })
	corner(glowL, UDim.new(0.5, 0))
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.7, 1) }, glowL)

	-- the lamp's cone of light, spreading down over the door to the floor (in front of the door)
	local coneTop = p.Y + sz.Y / 2 + 1.4
	local coneBot = p.Y - sz.Y / 2 - 0.4
	local coneH = coneTop - coneBot
	local coneW = sz.X + 5
	local coneP = decorPart({ Name = "DoorCone", Size = Vector3.new(coneW, coneH, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, (coneTop + coneBot) / 2, p.Z + 0.9) })
	local cg = surface(coneP, Enum.NormalId.Back, { light = 0, pps = 12 })
	local cone = box(cg, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local LIGHT = Color3.fromRGB(255, 212, 140)
	local hpx = math.floor(coneH * 12)
	local STRIP = 3 -- pixels per strip: thin enough to read as a smooth wedge
	local nStrips = math.max(8, math.floor(hpx / STRIP))
	local topW = 2.6 / coneW
	for i = 0, nStrips - 1 do
		local v = (i + 0.5) / nStrips
		local strip = box(cone, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, i * STRIP),
			Size = UDim2.new(topW + (1 - topW) * v, 0, 0, STRIP),
			BackgroundColor3 = LIGHT,
			BackgroundTransparency = 0.7 + 0.16 * v, -- brightest at the lamp
			BorderSizePixel = 0,
			ZIndex = 1,
		})
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 0), NumberSequenceKeypoint.new(0.78, 0), NumberSequenceKeypoint.new(1, 1) }) }, strip)
	end
	-- where the cone hits the floor
	local pool = box(cone, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 0, 0, 12 * 1.4), BackgroundColor3 = LIGHT, BackgroundTransparency = 0.55, ZIndex = 2 })
	corner(pool, UDim.new(0.5, 0))
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, pool)

	local STAR_ON, STAR_OFF = Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 82, 80)
	local RANK_STARS = { S = 3, A = 2, B = 1, C = 1 }
	local GLOW = Color3.fromRGB(255, 190, 80)
	local lastKey
	rec.update = function(r, t)
		local unlocked = (player:GetAttribute("Unlocked") or 1) >= idx
		local n = RANK_STARS[player:GetAttribute("Best_" .. idx) or ""] or 0
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local near = hrp and math.abs(hrp.Position.X - p.X) < 4 and math.abs(hrp.Position.Y - (p.Y - sz.Y / 2)) < 4
		local key = tostring(unlocked) .. n .. tostring(near)
		if key ~= lastKey then
			lastKey = key
			for k = 1, 3 do
				stars[k].TextColor3 = k <= n and STAR_ON or STAR_OFF
			end
			cd.setOpen(unlocked)
			lamp.BackgroundColor3 = unlocked and Color3.fromRGB(255, 196, 96) or Color3.fromRGB(58, 52, 50)
			glowL.Visible = unlocked
			cone.Visible = unlocked
			frame.BackgroundColor3 = unlocked and Color3.fromRGB(104, 92, 88) or Color3.fromRGB(52, 46, 46)
			frameStroke.Color = near and GLOW or INK
			frameStroke.Thickness = near and 6 or 4
		end
	end
	DoorFx.door(rec, cd, idx)
end
BUILD.title = function(rec, part)
	local old = part:FindFirstChildWhichIsA("SurfaceGui")
	if old then
		old.Enabled = false
	end
	part.Color = Color3.fromRGB(60, 24, 70)
	local g = surface(part, Enum.NormalId.Back, { light = 0 })
	local f = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(60, 24, 70) })
	corner(f, UDim.new(0, s))
	stroke(f, 10, GOLD)
	local lbl = text(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.86, 0.55), Text = "MISFIT BREAKOUT", TextColor3 = Color3.fromRGB(255, 220, 90), ZIndex = 3 })
	lbl:FindFirstChildOfClass("UIStroke").Thickness = 7
	text(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.86), Size = UDim2.fromScale(0.6, 0.12), Text = "~ a misfit planet prison production ~", Font = Enum.Font.GothamBold, TextColor3 = CREAM, ZIndex = 3 })
	local bulbs = {}
	local n = math.floor(part.Size.X / 2.2)
	for _, yy in { 0.07, 0.93 } do
		for k = 0, n - 1 do
			local b = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((k + 0.5) / n, yy), Size = UDim2.fromOffset(0.8 * s, 0.8 * s), BackgroundColor3 = WHITE, ZIndex = 2 })
			round(b)
			table.insert(bulbs, b)
		end
	end
	rec.update = function(r, t)
		local phase = math.floor(t * 4) % 2
		for k, b in bulbs do
			b.BackgroundColor3 = (k % 2 == phase) and Color3.fromRGB(255, 240, 150) or Color3.fromRGB(150, 100, 60)
		end
	end
end

------------------------------------------------------------------------
-- prison humour: crooked signs and inmate posters
------------------------------------------------------------------------
local function inkText(parent, props)
	props.TextColor3 = props.TextColor3 or INK
	local l = text(parent, props)
	l:FindFirstChildOfClass("UIStroke").Enabled = false
	return l
end

-- background scenery props (cafeteria, machine room). Purely visual: they never collide.
local PROP = {}
PROP.counter = function(f)
	local top = box(f, { Position = UDim2.fromScale(0, 0.3), Size = UDim2.fromScale(1, 0.14), BackgroundColor3 = Color3.fromRGB(170, 172, 184), ZIndex = 3 })
	stroke(top, 3)
	local body = box(f, { Position = UDim2.fromScale(0.02, 0.44), Size = UDim2.fromScale(0.96, 0.56), BackgroundColor3 = Color3.fromRGB(120, 124, 140), ZIndex = 2 })
	stroke(body, 3)
	for k = 1, 3 do
		box(body, { Position = UDim2.fromScale((k - 0.5) / 3 - 0.13, 0.2), Size = UDim2.fromScale(0.26, 0.6), BackgroundColor3 = Color3.fromRGB(104, 108, 124), ZIndex = 3 })
	end
	-- sneeze guard
	local glass = box(f, { Position = UDim2.fromScale(0.05, 0), Size = UDim2.fromScale(0.9, 0.08), BackgroundColor3 = Color3.fromRGB(180, 220, 235), BackgroundTransparency = 0.4, ZIndex = 4 })
	stroke(glass, 2)
	for _, x in { 0.08, 0.92 } do
		box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.04), Size = UDim2.fromScale(0.015, 0.28), BackgroundColor3 = INK, ZIndex = 4 })
	end
	-- pots of something grey
	for k, x in { 0.25, 0.5, 0.75 } do
		local pot = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.31), Size = UDim2.fromScale(0.16, 0.14), BackgroundColor3 = Color3.fromRGB(150, 150, 160), ZIndex = 3 })
		stroke(pot, 2)
		local food = box(pot, { Position = UDim2.fromScale(0.08, -0.15), Size = UDim2.fromScale(0.84, 0.35), BackgroundColor3 = ({ Color3.fromRGB(196, 190, 160), Color3.fromRGB(150, 170, 90), Color3.fromRGB(170, 120, 90) })[k], ZIndex = 4 })
		round(food)
	end
end
PROP.menu = function(f)
	local b = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(34, 40, 36), ZIndex = 2 })
	stroke(b, 4, Color3.fromRGB(110, 76, 48))
	local items = { "TODAY'S MENU", "GRUEL", "MORE GRUEL", "MYSTERY LOAF", "WATER (WET)" }
	for i, t in items do
		local l = new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = i == 1 and Style.Fonts.title or Style.Fonts.body, Text = t, TextColor3 = i == 1 and Style.WARNING or Color3.fromRGB(230, 230, 220), Position = UDim2.fromScale(0.08, 0.06 + (i - 1) * 0.18), Size = UDim2.fromScale(0.84, i == 1 and 0.18 or 0.14), ZIndex = 3 }, b)
		l.TextXAlignment = i == 1 and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
	end
end
PROP.table = function(f)
	local top = box(f, { Position = UDim2.fromScale(0.02, 0.22), Size = UDim2.fromScale(0.96, 0.16), BackgroundColor3 = Color3.fromRGB(170, 172, 184), ZIndex = 3 })
	stroke(top, 3)
	for _, x in { 0.12, 0.88 } do
		local leg = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.38), Size = UDim2.fromScale(0.04, 0.62), BackgroundColor3 = Color3.fromRGB(96, 98, 112), ZIndex = 2 })
		stroke(leg, 2)
	end
	-- benches
	for _, x in { 0.02, 0.6 } do
		local bench = box(f, { Position = UDim2.fromScale(x, 0.6), Size = UDim2.fromScale(0.38, 0.12), BackgroundColor3 = Color3.fromRGB(130, 132, 146), ZIndex = 4 })
		stroke(bench, 2)
	end
	-- trays with bowls
	for _, x in { 0.25, 0.55, 0.8 } do
		local tray = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.23), Size = UDim2.fromScale(0.16, 0.06), BackgroundColor3 = Color3.fromRGB(196, 150, 90), ZIndex = 4 })
		stroke(tray, 2)
		local bowl = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.18), Size = UDim2.fromScale(0.07, 0.12), BackgroundColor3 = Color3.fromRGB(226, 222, 210), ZIndex = 5 })
		corner(bowl, UDim.new(0.4, 0))
		stroke(bowl, 2)
	end
end
PROP.trayrack = function(f)
	local frame = box(f, { Position = UDim2.fromScale(0.05, 0), Size = UDim2.fromScale(0.9, 1), BackgroundColor3 = Color3.fromRGB(96, 98, 112), BackgroundTransparency = 0.3, ZIndex = 2 })
	stroke(frame, 3)
	for k = 0, 6 do
		box(f, { Position = UDim2.fromScale(0.12, 0.1 + k * 0.12), Size = UDim2.fromScale(0.76, 0.06), BackgroundColor3 = Color3.fromRGB(196, 150, 90), ZIndex = 3 })
	end
end
PROP.passage = function(f, part)
	-- a dark doorway with a lit sign over it
	local hole = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.86, 0.8), BackgroundColor3 = Color3.fromRGB(14, 12, 20), ZIndex = 2 })
	corner(hole, UDim.new(0.3, 0))
	stroke(hole, 4, Color3.fromRGB(90, 88, 104))
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(60, 50, 90), Color3.fromRGB(150, 90, 230)) }, hole)
	local plate = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(1, 0.15), BackgroundColor3 = CREAM, ZIndex = 3 })
	stroke(plate, 3)
	new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Style.Fonts.title, Text = part:GetAttribute("Text") or "", TextColor3 = INK, Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.9, 0.8), ZIndex = 4 }, plate)
end
PROP.machineOff = function(f)
	local cab = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.9, 1), BackgroundColor3 = Color3.fromRGB(110, 70, 140), ZIndex = 2 })
	corner(cab, UDim.new(0.12, 0))
	stroke(cab, 4)
	local globe = box(cab, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.08), Size = UDim2.fromScale(0.75, 0.42), BackgroundColor3 = Color3.fromRGB(150, 170, 190), BackgroundTransparency = 0.25, ZIndex = 3 })
	corner(globe, UDim.new(0.45, 0))
	stroke(globe, 3)
	local slot = box(cab, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.3, 0.14), BackgroundColor3 = Color3.fromRGB(30, 28, 40), ZIndex = 3 })
	stroke(slot, 2)
	-- taped-over: OUT OF ORDER
	local tape = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(1.1, 0.13), Rotation = -14, BackgroundColor3 = Style.WARNING, ZIndex = 5 })
	stroke(tape, 2)
	new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Style.Fonts.title, Text = "OUT OF ORDER", TextColor3 = INK, Size = UDim2.fromScale(1, 0.9), Position = UDim2.fromScale(0, 0.05), ZIndex = 6 }, tape)
end
-- one flight of stairs: a zig-zag of steel steps with a stringer and a handrail.
-- Dir = 1 climbs to the right, -1 to the left.
PROP.stairs = function(f, part)
	local dir = part:GetAttribute("Dir") or 1
	local STEP = Color3.fromRGB(128, 118, 112)
	local RAIL = Color3.fromRGB(196, 150, 70)
	local n = math.max(4, math.floor(part.Size.X / 1.6))
	for i = 0, n - 1 do
		local u = i / n
		local x = dir > 0 and u or (1 - u - 1 / n)
		local yTop = 1 - (i + 1) / n
		local st = box(f, { Position = UDim2.fromScale(x, yTop), Size = UDim2.fromScale(1 / n + 0.004, 1.6 / n), BackgroundColor3 = STEP, ZIndex = 2 })
		stroke(st, 2)
		box(st, { Size = UDim2.new(1, 0, 0.18, 0), BackgroundColor3 = Color3.fromRGB(170, 160, 150), BorderSizePixel = 0, ZIndex = 3 })
	end
	-- handrail posts and rail, following the slope
	local ang = math.deg(math.atan2(part.Size.Y, part.Size.X)) * -dir
	local len = math.sqrt(part.Size.X ^ 2 + part.Size.Y ^ 2) / part.Size.X
	local rail = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -s * 2.4), Size = UDim2.new(len, 0, 0, s * 0.28), Rotation = ang, BackgroundColor3 = RAIL, ZIndex = 4 })
	corner(rail, UDim.new(0.5, 0))
	stroke(rail, 2)
end

------------------------------------------------------------------------
-- cell block clutter (lobby): wall fixtures and things standing against the wall
------------------------------------------------------------------------
local function grad(obj, c1, c2, rot)
	return new("UIGradient", { Rotation = rot or 90, Color = ColorSequence.new(c1, c2) }, obj)
end
local function label(parent, props)
	local t = new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Style.Fonts.title, TextColor3 = Color3.fromRGB(236, 226, 206), ZIndex = 4 }, parent)
	for k, v in props do
		t[k] = v
	end
	return t
end

-- a run of pipes along the wall: a fat steel main with flanges and valve wheels, a thin copper line under it
PROP.pipes = function(f, part)
	local w = part.Size.X
	for _, y in { 0.02 } do
		local n = math.max(2, math.floor(w / 9))
		for k = 0, n do
			box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / n, y), Size = UDim2.new(0, s * 0.35, 0.3, 0), BackgroundColor3 = Color3.fromRGB(44, 40, 42), ZIndex = 1 })
		end
	end
	local main = box(f, { Position = UDim2.fromScale(0, 0.14), Size = UDim2.fromScale(1, 0.42), BackgroundColor3 = Color3.fromRGB(110, 102, 100), ZIndex = 2 })
	stroke(main, 2.5)
	grad(main, Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 120, 120))
	local thin = box(f, { Position = UDim2.fromScale(0, 0.66), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = Color3.fromRGB(150, 92, 60), ZIndex = 2 })
	stroke(thin, 2)
	grad(thin, Color3.fromRGB(255, 255, 255), Color3.fromRGB(140, 140, 140))
	local n = math.max(2, math.floor(w / 6))
	for k = 1, n - 1 do
		local x = k / n
		local fl = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.35), Size = UDim2.new(0, s * 0.55, 0.6, 0), BackgroundColor3 = Color3.fromRGB(128, 120, 116), ZIndex = 3 })
		stroke(fl, 2)
		local fl2 = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x + 0.5 / n, 0.76), Size = UDim2.new(0, s * 0.4, 0.3, 0), BackgroundColor3 = Color3.fromRGB(170, 110, 72), ZIndex = 3 })
		stroke(fl2, 2)
		if k % 3 == 1 then
			-- a red valve wheel on the main
			local wheel = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x + 0.5 / n, 0.35), Size = UDim2.fromOffset(s * 1.5, s * 1.5), BackgroundTransparency = 1, ZIndex = 5 })
			round(wheel)
			stroke(wheel, 4, Color3.fromRGB(176, 58, 50))
			for _, rot in { 0, 90 } do
				box(wheel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, s * 0.18), Rotation = rot, BackgroundColor3 = Color3.fromRGB(176, 58, 50), BorderSizePixel = 0, ZIndex = 5 })
			end
		end
	end
end

PROP.vent = function(f)
	local fr = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(86, 82, 86) })
	corner(fr, UDim.new(0.12, 0))
	stroke(fr, 2.5)
	local inner = box(fr, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.84, 0.7), BackgroundColor3 = Color3.fromRGB(20, 18, 20), ZIndex = 2 })
	for k = 1, 4 do
		local sl = box(inner, { Position = UDim2.fromScale(0, (k - 0.6) / 4.4), Size = UDim2.fromScale(1, 0.12), BackgroundColor3 = Color3.fromRGB(96, 92, 96), ZIndex = 3 })
		stroke(sl, 1)
	end
end

-- "SNAX" vending machine with a lit window of snacks
PROP.vending = function(f, part)
	local rng = Random.new(math.floor(part.Position.X * 7 + part.Position.Y))
	local body = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(156, 52, 56) })
	corner(body, UDim.new(0.06, 0))
	stroke(body, 3)
	local head = box(body, { Position = UDim2.fromScale(0.06, 0.03), Size = UDim2.fromScale(0.88, 0.11), BackgroundColor3 = Color3.fromRGB(245, 232, 200), ZIndex = 2 })
	corner(head, UDim.new(0.2, 0))
	stroke(head, 2)
	label(head, { Size = UDim2.fromScale(1, 1), Text = "SNAX", TextColor3 = Color3.fromRGB(156, 52, 56), ZIndex = 3 })
	local glass = box(body, { Position = UDim2.fromScale(0.06, 0.18), Size = UDim2.fromScale(0.6, 0.56), BackgroundColor3 = Color3.fromRGB(150, 190, 210), ZIndex = 2 })
	stroke(glass, 2)
	grad(glass, Color3.fromRGB(255, 255, 255), Color3.fromRGB(110, 120, 140))
	local SNACKS = { Color3.fromRGB(240, 196, 60), Color3.fromRGB(90, 160, 230), Color3.fromRGB(230, 90, 80), Color3.fromRGB(110, 200, 110), Color3.fromRGB(240, 140, 50), Color3.fromRGB(190, 110, 220) }
	for row = 0, 3 do
		box(glass, { Position = UDim2.fromScale(0, (row + 1) / 4 - 0.03), Size = UDim2.fromScale(1, 0.03), BackgroundColor3 = Color3.fromRGB(70, 70, 80), BorderSizePixel = 0, ZIndex = 3 })
		for c = 0, 2 do
			if rng:NextNumber() > 0.18 then
				local sn = box(glass, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale((c + 0.5) / 3, (row + 1) / 4 - 0.03), Size = UDim2.fromScale(0.22, 0.15), BackgroundColor3 = SNACKS[rng:NextInteger(1, #SNACKS)], ZIndex = 4 })
				corner(sn, UDim.new(0.2, 0))
				stroke(sn, 1.5)
			end
		end
	end
	local pad = box(body, { Position = UDim2.fromScale(0.72, 0.18), Size = UDim2.fromScale(0.22, 0.34), BackgroundColor3 = Color3.fromRGB(60, 56, 60), ZIndex = 2 })
	stroke(pad, 2)
	for k = 0, 5 do
		box(pad, { Position = UDim2.fromScale(0.15 + (k % 2) * 0.4, 0.08 + math.floor(k / 2) * 0.22), Size = UDim2.fromScale(0.3, 0.14), BackgroundColor3 = Color3.fromRGB(200, 196, 186), ZIndex = 3 })
	end
	local slot = box(body, { Position = UDim2.fromScale(0.76, 0.58), Size = UDim2.fromScale(0.14, 0.08), BackgroundColor3 = Color3.fromRGB(30, 26, 28), ZIndex = 2 })
	corner(slot, UDim.new(0.3, 0))
	local tray = box(body, { Position = UDim2.fromScale(0.1, 0.8), Size = UDim2.fromScale(0.52, 0.1), BackgroundColor3 = Color3.fromRGB(24, 20, 22), ZIndex = 2 })
	corner(tray, UDim.new(0.2, 0))
	stroke(tray, 2)
end

PROP.fountain = function(f)
	local STEEL = Color3.fromRGB(176, 178, 186)
	box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.new(0, s * 0.35, 0.58, 0), BackgroundColor3 = Color3.fromRGB(90, 88, 94), ZIndex = 1 })
	local plate = box(f, { Position = UDim2.fromScale(0.1, 0), Size = UDim2.fromScale(0.8, 0.3), BackgroundColor3 = STEEL, ZIndex = 2 })
	corner(plate, UDim.new(0.15, 0))
	stroke(plate, 2)
	local bowl = box(f, { Position = UDim2.fromScale(0, 0.26), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = STEEL, ZIndex = 3 })
	corner(bowl, UDim.new(0.4, 0))
	stroke(bowl, 2.5)
	grad(bowl, Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 160))
	local spout = box(f, { Position = UDim2.fromScale(0.62, 0.17), Size = UDim2.fromScale(0.16, 0.12), BackgroundColor3 = Color3.fromRGB(140, 140, 150), ZIndex = 4 })
	stroke(spout, 1.5)
end

PROP.bench = function(f)
	local WOOD = Color3.fromRGB(128, 92, 62)
	for _, x in { 0.12, 0.88 } do
		local leg = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.4), Size = UDim2.new(0, s * 0.4, 0.6, 0), BackgroundColor3 = Color3.fromRGB(56, 54, 60), ZIndex = 1 })
		stroke(leg, 2)
	end
	local seat = box(f, { Position = UDim2.fromScale(0, 0.28), Size = UDim2.fromScale(1, 0.22), BackgroundColor3 = WOOD, ZIndex = 2 })
	corner(seat, UDim.new(0.3, 0))
	stroke(seat, 2.5)
	box(seat, { Position = UDim2.fromScale(0, 0.45), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(90, 62, 40), BorderSizePixel = 0, ZIndex = 3 })
end

PROP.noticeBoard = function(f, part)
	local rng = Random.new(math.floor(part.Position.X * 3))
	local fr = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(112, 80, 54) })
	corner(fr, UDim.new(0.06, 0))
	stroke(fr, 3)
	local cork = box(fr, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromScale(0.9, 0.78), BackgroundColor3 = Color3.fromRGB(184, 140, 96), ZIndex = 2 })
	label(fr, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.01), Size = UDim2.fromScale(0.6, 0.12), Text = "NOTICES", TextColor3 = Color3.fromRGB(245, 232, 200), ZIndex = 3 })
	local PAPER = { Color3.fromRGB(245, 240, 226), Color3.fromRGB(250, 226, 120), Color3.fromRGB(200, 226, 245), Color3.fromRGB(245, 200, 200) }
	for k = 0, 5 do
		local col, row = k % 3, math.floor(k / 3)
		local pp = box(cork, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.18 + col * 0.32 + rng:NextNumber(-0.04, 0.04), 0.28 + row * 0.46), Size = UDim2.fromScale(0.24, 0.36), Rotation = rng:NextNumber(-9, 9), BackgroundColor3 = PAPER[rng:NextInteger(1, #PAPER)], ZIndex = 3 + k })
		stroke(pp, 1.5)
		for l = 1, 3 do
			box(pp, { Position = UDim2.fromScale(0.15, 0.2 + l * 0.18), Size = UDim2.fromScale(rng:NextNumber(0.4, 0.7), 0.06), BackgroundColor3 = Color3.fromRGB(110, 100, 96), BorderSizePixel = 0, ZIndex = 3 + k })
		end
		local pin = box(pp, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromOffset(s * 0.28, s * 0.28), BackgroundColor3 = Color3.fromRGB(210, 60, 50), ZIndex = 3 + k })
		round(pin)
	end
end

PROP.lockers = function(f, part)
	local n = math.max(2, math.floor(part.Size.X / 2.8))
	local ajar = math.floor(n / 2) + 1
	for k = 1, n do
		local x = (k - 1) / n
		local col = box(f, { Position = UDim2.fromScale(x, 0), Size = UDim2.new(1 / n, -2, 1, 0), BackgroundColor3 = Color3.fromRGB(84, 104, 120), ZIndex = 1 })
		corner(col, UDim.new(0.06, 0))
		stroke(col, 2.5)
		if k == ajar then
			col.BackgroundColor3 = Color3.fromRGB(26, 24, 28) -- open: dark inside, a jumpsuit on the hook
			local suit = box(col, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.45, 0.12), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(230, 120, 44), ZIndex = 2 })
			corner(suit, UDim.new(0.2, 0))
			stroke(suit, 1.5)
			local door = box(col, { AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromScale(0.86, 0.02), Size = UDim2.fromScale(0.3, 0.96), BackgroundColor3 = Color3.fromRGB(100, 120, 136), ZIndex = 3 })
			stroke(door, 2)
		else
			for v = 1, 3 do
				box(col, { Position = UDim2.fromScale(0.22, 0.06 + v * 0.045), Size = UDim2.fromScale(0.56, 0.02), BackgroundColor3 = Color3.fromRGB(40, 48, 58), BorderSizePixel = 0, ZIndex = 2 })
			end
			local h = box(col, { Position = UDim2.fromScale(0.72, 0.48), Size = UDim2.fromScale(0.12, 0.1), BackgroundColor3 = Color3.fromRGB(190, 190, 196), ZIndex = 2 })
			stroke(h, 1)
			label(col, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.26), Size = UDim2.fromScale(0.6, 0.1), Text = tostring(100 + k * 7 + math.floor(part.Position.X) % 50), TextColor3 = Color3.fromRGB(220, 226, 230), ZIndex = 2 })
		end
	end
end

PROP.bucket = function(f)
	local handle = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.62, 0.6), Size = UDim2.new(0, s * 0.22, 0.7, 0), Rotation = 14, BackgroundColor3 = Color3.fromRGB(170, 130, 84), ZIndex = 1 })
	stroke(handle, 1.5)
	local b = box(f, { Position = UDim2.fromScale(0.06, 0.48), Size = UDim2.fromScale(0.88, 0.42), BackgroundColor3 = Color3.fromRGB(226, 184, 44), ZIndex = 2 })
	corner(b, UDim.new(0.18, 0))
	stroke(b, 2.5)
	local wr = box(f, { Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.42, 0.14), BackgroundColor3 = Color3.fromRGB(120, 118, 124), ZIndex = 3 })
	stroke(wr, 2)
	for _, x in { 0.22, 0.78 } do
		local wh = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 1), Size = UDim2.fromOffset(s * 0.5, s * 0.5), BackgroundColor3 = Color3.fromRGB(30, 28, 30), ZIndex = 3 })
		round(wh)
	end
end

PROP.extinguisher = function(f)
	local bracket = box(f, { Position = UDim2.fromScale(0.15, 0.3), Size = UDim2.fromScale(0.7, 0.08), BackgroundColor3 = Color3.fromRGB(70, 70, 76), ZIndex = 1 })
	stroke(bracket, 1.5)
	local can = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.7, 0.72), BackgroundColor3 = Color3.fromRGB(206, 52, 46), ZIndex = 2 })
	corner(can, UDim.new(0.35, 0))
	stroke(can, 2.5)
	grad(can, Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 170, 170), 0)
	local top = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.18), Size = UDim2.fromScale(0.4, 0.14), BackgroundColor3 = Color3.fromRGB(40, 38, 40), ZIndex = 3 })
	stroke(top, 1.5)
	local hose = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.86, 0.24), Size = UDim2.new(0, s * 0.18, 0.5, 0), BackgroundColor3 = Color3.fromRGB(30, 28, 30), ZIndex = 3 })
	local tag = box(can, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.7, 0.22), BackgroundColor3 = Color3.fromRGB(245, 236, 220), ZIndex = 3 })
	corner(tag, UDim.new(0.2, 0))
end

PROP.fusebox = function(f)
	for k = 1, 3 do
		box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.25 + k * 0.13, 0.5), Size = UDim2.new(0, s * 0.2, 0.5, 0), BackgroundColor3 = Color3.fromRGB(30, 28, 32), BorderSizePixel = 0, ZIndex = 1 })
	end
	local bx = box(f, { Size = UDim2.fromScale(1, 0.55), BackgroundColor3 = Color3.fromRGB(118, 118, 112), ZIndex = 2 })
	corner(bx, UDim.new(0.08, 0))
	stroke(bx, 2.5)
	local door = box(bx, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.8), BackgroundColor3 = Color3.fromRGB(134, 134, 128), ZIndex = 3 })
	stroke(door, 1.5)
	local warn = box(door, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Style.WARNING, Rotation = 45, ZIndex = 4 })
	stroke(warn, 2)
	label(door, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromScale(0.4, 0.4), Text = "!", TextColor3 = INK, ZIndex = 5 })
end

-- a wall clock (the minute hand creeps round)
PROP.clock = function(f)
	local face = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(245, 238, 222) })
	round(face)
	stroke(face, 4)
	for k = 0, 11 do
		local a = math.rad(k * 30)
		box(face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.sin(a) * 0.38, 0.5 - math.cos(a) * 0.38), Size = UDim2.new(0, s * (k % 3 == 0 and 0.18 or 0.1), 0.1, 0), Rotation = k * 30, BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2 })
	end
	local hour = box(face, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, s * 0.2, 0.24, 0), BackgroundColor3 = INK, BorderSizePixel = 0, Rotation = 110, ZIndex = 3 })
	local minute = box(face, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, s * 0.14, 0.36, 0), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 3 })
	local hub = box(face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.1, 0.1), BackgroundColor3 = Color3.fromRGB(176, 58, 50), ZIndex = 4 })
	round(hub)
	return function(t)
		minute.Rotation = (t * 6) % 360
		hour.Rotation = 110 + (t * 0.5) % 360
	end
end

-- a security camera on an arm, slowly panning, with a blinking light
PROP.secCam = function(f)
	local mount = box(f, { Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.16, 0.5), BackgroundColor3 = Color3.fromRGB(70, 68, 74) })
	stroke(mount, 2)
	local arm = box(f, { Position = UDim2.fromScale(0.14, 0.28), Size = UDim2.fromScale(0.3, 0.12), BackgroundColor3 = Color3.fromRGB(90, 88, 94), ZIndex = 2 })
	stroke(arm, 1.5)
	local head = box(f, { AnchorPoint = Vector2.new(0.1, 0.5), Position = UDim2.fromScale(0.4, 0.38), Size = UDim2.fromScale(0.56, 0.36), BackgroundColor3 = Color3.fromRGB(214, 212, 206), ZIndex = 3 })
	corner(head, UDim.new(0.2, 0))
	stroke(head, 2.5)
	local lens = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.92, 0.55), Size = UDim2.fromScale(0.22, 0.6), BackgroundColor3 = Color3.fromRGB(30, 34, 44), ZIndex = 4 })
	corner(lens, UDim.new(0.3, 0))
	local led = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.2, 0.3), Size = UDim2.fromScale(0.1, 0.2), BackgroundColor3 = Color3.fromRGB(255, 60, 50), ZIndex = 4 })
	round(led)
	return function(t)
		head.Rotation = 8 + math.sin(t * 0.6) * 14
		led.Visible = (t % 1.6) < 0.8
	end
end

-- a high barred window with night outside, and a shaft of moonlight down the wall
PROP.barredWindow = function(f, part)
	local WIN = 0.25
	local beamN = 24
	for i = 0, beamN - 1 do
		local v = (i + 0.5) / beamN
		local strip = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, WIN + (1 - WIN) * i / beamN), Size = UDim2.new(0.7 + 0.5 * v, 0, (1 - WIN) / beamN, 1), BackgroundColor3 = Color3.fromRGB(170, 200, 255), BackgroundTransparency = 0.84 + 0.14 * v, BorderSizePixel = 0, ZIndex = 1 })
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) }) }, strip)
	end
	local fr = box(f, { Size = UDim2.fromScale(1, WIN), BackgroundColor3 = Color3.fromRGB(96, 88, 88), ZIndex = 2 })
	corner(fr, UDim.new(0.1, 0))
	stroke(fr, 3)
	local glass = box(fr, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.8), BackgroundColor3 = Color3.fromRGB(70, 96, 150), ZIndex = 3 })
	grad(glass, Color3.fromRGB(80, 110, 170), Color3.fromRGB(150, 180, 230))
	stroke(glass, 2)
	local moon = box(glass, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.7, 0.3), Size = UDim2.fromOffset(s * 1.2, s * 1.2), BackgroundColor3 = Color3.fromRGB(250, 244, 220), ZIndex = 4 })
	round(moon)
	for k = 1, 4 do
		local bar = box(glass, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 5, 0), Size = UDim2.new(0, s * 0.28, 1, 0), BackgroundColor3 = BAR, ZIndex = 5 })
		stroke(bar, 1.5)
	end
	local sill = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, WIN - 0.01), Size = UDim2.fromScale(1.08, 0.025), BackgroundColor3 = Color3.fromRGB(120, 112, 108), ZIndex = 3 })
	stroke(sill, 2)
end

-- a canvas laundry cart heaped with orange jumpsuits
PROP.laundryCart = function(f)
	local SUIT = Color3.fromRGB(232, 122, 44)
	for k = 0, 3 do
		local lump = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.16 + k * 0.23, 0.3 + (k % 2) * 0.06), Size = UDim2.fromScale(0.32, 0.34), BackgroundColor3 = SUIT, ZIndex = 1 })
		corner(lump, UDim.new(0.5, 0))
		stroke(lump, 2)
	end
	local bin = box(f, { Position = UDim2.fromScale(0.02, 0.32), Size = UDim2.fromScale(0.96, 0.52), BackgroundColor3 = Color3.fromRGB(206, 200, 182), ZIndex = 2 })
	corner(bin, UDim.new(0.12, 0))
	stroke(bin, 2.5)
	box(bin, { Size = UDim2.fromScale(1, 0.16), BackgroundColor3 = Color3.fromRGB(120, 118, 124), ZIndex = 3 })
	label(bin, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(0.8, 0.4), Text = "LAUNDRY", TextColor3 = Color3.fromRGB(120, 110, 100), ZIndex = 3 })
	for _, x in { 0.18, 0.82 } do
		local wh = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 1), Size = UDim2.fromOffset(s * 0.6, s * 0.6), BackgroundColor3 = Color3.fromRGB(30, 28, 30), ZIndex = 3 })
		round(wh)
	end
end

-- chalk tally marks: days served
PROP.tally = function(f, part)
	local groups = part:GetAttribute("Groups") or 3
	local CHALK = Color3.fromRGB(226, 220, 204)
	for gI = 0, groups - 1 do
		local gx = (gI + 0.1) / groups
		for k = 0, 3 do
			box(f, { Position = UDim2.fromScale(gx + k * 0.16 / groups * 1.4, 0.1), Size = UDim2.new(0, s * 0.14, 0.8, 0), Rotation = (k % 2 == 0) and 3 or -2, BackgroundColor3 = CHALK, BackgroundTransparency = 0.3, BorderSizePixel = 0 })
		end
		box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(gx + 0.3 / groups, 0.5), Size = UDim2.new(0.85 / groups, 0, 0, s * 0.14), Rotation = -38, BackgroundColor3 = CHALK, BackgroundTransparency = 0.3, BorderSizePixel = 0 })
	end
end

-- a chain hanging from the ceiling, with a hook
PROP.chains = function(f, part)
	local n = math.max(4, math.floor(part.Size.Y / 0.9))
	for k = 0, n - 1 do
		local link = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, k / n), Size = (k % 2 == 0) and UDim2.new(0.7, 0, 1.25 / n, 0) or UDim2.new(0.22, 0, 1.25 / n, 0), BackgroundTransparency = 1, ZIndex = 1 + k % 2 })
		corner(link, UDim.new(0.5, 0))
		stroke(link, 2.5, Color3.fromRGB(110, 106, 116))
	end
end

-- paint stencilled straight onto the wall
PROP.stencil = function(f, part)
	label(f, { Size = UDim2.fromScale(1, 1), Text = part:GetAttribute("Text") or "", TextColor3 = part:GetAttribute("Paint") or Color3.fromRGB(214, 188, 84), TextTransparency = 0.45, ZIndex = 1 })
end

PROP.hangLamp = function(f)
	local IRON = Color3.fromRGB(52, 46, 46)
	box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 3, 0.62, 0), BackgroundColor3 = IRON, BorderSizePixel = 0, ZIndex = 2 })
	local shade = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(0.8, 0.16), BackgroundColor3 = Color3.fromRGB(72, 96, 84), ZIndex = 3 })
	corner(shade, UDim.new(0.3, 0))
	stroke(shade, 2)
	local bulb = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.74), Size = UDim2.fromScale(0.3, 0.09), BackgroundColor3 = Color3.fromRGB(255, 236, 180), ZIndex = 4 })
	corner(bulb, UDim.new(0.5, 0))
end

PROP.ladder = function(f, part)
	local RAIL = Color3.fromRGB(196, 150, 70)
	for _, x in { 0.12, 0.88 } do
		local rail = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0), Size = UDim2.new(0.12, 0, 1, 0), BackgroundColor3 = RAIL, ZIndex = 3 })
		corner(rail, UDim.new(0.5, 0))
		stroke(rail, 2)
	end
	local n = part and math.max(9, math.floor(part.Size.Y / 2)) or 9
	for k = 1, n do
		local rung = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, k / (n + 1)), Size = UDim2.fromScale(0.78, 0.2 / (n + 1)), BackgroundColor3 = RAIL, ZIndex = 2 })
		stroke(rung, 2)
	end
end
PROP.rail = function(f, part)
	local BRASS = Color3.fromRGB(200, 150, 70)
	local top = box(f, { Position = UDim2.fromScale(0, 0.05), Size = UDim2.fromScale(1, 0.16), BackgroundColor3 = BRASS, ZIndex = 3 })
	corner(top, UDim.new(0.5, 0))
	stroke(top, 2)
	local n = math.max(2, math.floor(part.Size.X / 2.4) + 1)
	for k = 0, n - 1 do
		local post = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(n == 1 and 0.5 or 0.04 + k * 0.92 / (n - 1), 0.1), Size = UDim2.new(0, s * 0.22, 0.9, 0), BackgroundColor3 = BRASS, ZIndex = 2 })
		stroke(post, 2)
	end
end
PROP.sealedDoor = function(f, part)
	local frame = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(56, 50, 50) })
	corner(frame, UDim.new(0.14, 0))
	stroke(frame, 4)
	local inner = box(frame, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.94), BackgroundTransparency = 1, ZIndex = 2 })
	local cd = cellDoor(inner, part:GetAttribute("Label") or "")
	cd.setOpen(false)
end

-- doorways between the cafeteria, machine room and cell blocks: security doors (DoorStyle module)
PROP.arch = require(script:WaitForChild("DoorStyle"))({ s = s, INK = INK, box = box, corner = corner, round = round, stroke = stroke, new = new, titleFont = Style.Fonts.title })
-- the cafeteria entrance and the locked kitchen door: see the LobbyProps module
require(script:WaitForChild("LobbyProps"))({
	s = s, INK = INK, PROP = PROP, player = player, worldCone = worldCone,
	box = box, corner = corner, round = round, stroke = stroke, new = new, text = text,
})
PROP.worldSign = function(f, part)
	local plate = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(80, 70, 70) })
	corner(plate, UDim.new(0.1, 0))
	stroke(plate, 5)
	local inner = box(plate, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.96, 0.88), BackgroundTransparency = 1, ZIndex = 2 })
	corner(inner, UDim.new(0.08, 0))
	stroke(inner, 2, Color3.fromRGB(130, 116, 110))
	-- cell icon with a goober behind bars
	local icon = box(plate, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.05, 0.5), Size = UDim2.fromScale(0.2, 0.7), BackgroundColor3 = Color3.fromRGB(60, 52, 52), ZIndex = 3 })
	stroke(icon, 3, Color3.fromRGB(200, 186, 176))
	local hd = box(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromScale(0.42, 0.34), BackgroundColor3 = Color3.fromRGB(200, 186, 176), ZIndex = 4 })
	corner(hd, UDim.new(0.15, 0))
	for k = 1, 4 do
		box(icon, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 5, 0), Size = UDim2.new(0, s * 0.3, 1, 0), BackgroundColor3 = Color3.fromRGB(200, 186, 176), ZIndex = 5 })
	end
	local TXT = Color3.fromRGB(210, 196, 186)
	new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Style.Fonts.title, Text = part:GetAttribute("Title") or "", TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.3, 0.12), Size = UDim2.fromScale(0.65, 0.36), ZIndex = 3 }, plate)
	new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Style.Fonts.title, Text = part:GetAttribute("Sub") or "", TextColor3 = TXT, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromScale(0.3, 0.52), Size = UDim2.fromScale(0.65, 0.36), ZIndex = 3 }, plate)
end
PROP.banner = function(f)
	local RED = Color3.fromRGB(140, 34, 30)
	local cloth = box(f, { Size = UDim2.fromScale(1, 0.9), BackgroundColor3 = RED })
	stroke(cloth, 3)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 160, 160)), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 140, 140)) }) }, cloth)
	-- swallowtail
	for _, x in { 0.25, 0.75 } do
		local tail = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.86), Size = UDim2.fromScale(0.5, 0.1), BackgroundColor3 = RED })
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.2) }, tail)
	end
	-- goober face emblem
	local emb = box(cloth, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromScale(0.62, 0.2), BackgroundTransparency = 1, ZIndex = 2 })
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, emb)
	corner(emb, UDim.new(0.18, 0))
	stroke(emb, 3, Color3.fromRGB(220, 170, 150))
	for _, x in { 0.32, 0.68 } do
		box(emb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.45), Size = UDim2.fromScale(0.08, 0.24), BackgroundColor3 = Color3.fromRGB(220, 170, 150), ZIndex = 3 })
	end
	box(emb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromScale(0.36, 0.06), BackgroundColor3 = Color3.fromRGB(220, 170, 150), ZIndex = 3 })
end
PROP.tower = function(f)
	local STONE = Color3.fromRGB(92, 80, 76)
	local post = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.4, 0.5), BackgroundColor3 = STONE })
	stroke(post, 3)
	local base = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.06), BackgroundColor3 = STONE, ZIndex = 2 })
	stroke(base, 3)
	local hut = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.32), BackgroundColor3 = Color3.fromRGB(70, 60, 58), ZIndex = 2 })
	stroke(hut, 3)
	local win = box(hut, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.8, 0.64), BackgroundColor3 = Color3.fromRGB(255, 190, 90), ZIndex = 3 })
	stroke(win, 2)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 230, 160), Color3.fromRGB(230, 140, 60)) }, win)
	-- a guard watching
	local g = box(win, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.3, 0.55), BackgroundColor3 = Color3.fromRGB(60, 40, 30), ZIndex = 4 })
	corner(g, UDim.new(0.15, 0))
	box(win, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.42, 0.08), BackgroundColor3 = Color3.fromRGB(60, 40, 30), ZIndex = 4 }) -- cap brim
	for k = 1, 2 do
		box(win, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / 3, 0), Size = UDim2.new(0, s * 0.15, 1, 0), BackgroundColor3 = Color3.fromRGB(70, 60, 58), ZIndex = 5 })
	end
	local roof = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1, 0.09), BackgroundColor3 = Color3.fromRGB(60, 52, 50), ZIndex = 3 })
	stroke(roof, 3)
	local cap = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.12), Size = UDim2.fromScale(0.55, 0.08), BackgroundColor3 = Color3.fromRGB(60, 52, 50), ZIndex = 3 })
	stroke(cap, 3)
end
PROP.fence = function(f, part)
	local POST = Color3.fromRGB(40, 36, 38)
	local mesh = box(f, { Position = UDim2.fromScale(0, 0.15), Size = UDim2.fromScale(1, 0.85), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2 })
	local n = math.floor(part.Size.X / 0.9)
	for k = -4, n + 4 do
		for _, rot in { 45, -45 } do
			box(mesh, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, k * s * 0.9, 0.5, 0), Size = UDim2.new(0, 2, 2, 0), Rotation = rot, BackgroundColor3 = Color3.fromRGB(70, 64, 66), ZIndex = 2 })
		end
	end
	box(f, { Position = UDim2.fromScale(0, 0.12), Size = UDim2.new(1, 0, 0, s * 0.25), BackgroundColor3 = POST, ZIndex = 3 })
	local posts = math.max(2, math.floor(part.Size.X / 14))
	for k = 0, posts do
		box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / posts, 0), Size = UDim2.new(0, s * 0.45, 1, 0), BackgroundColor3 = POST, ZIndex = 3 })
	end
end

BUILD.hidden = function(rec, part)
	part.LocalTransparencyModifier = 1
end

BUILD.prop = function(rec, part)
	part.LocalTransparencyModifier = 1
	local g = surface(part, Enum.NormalId.Back, { light = 0.3 })
	local f = box(g, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local draw = PROP[part:GetAttribute("Prop")]
	if draw then
		local anim = draw(f, part)
		if type(anim) == "function" then
			rec.update = function(_, t, dt)
				anim(t, dt)
			end
		end
	end
	if part:GetAttribute("Prop") == "hangLamp" then
		-- its cone of light, from the bulb down to the floor (just in front of the doors and props)
		local p, sz = part.Position, part.Size
		worldCone(p.X, p.Y + sz.Y / 2 - sz.Y * 0.8, p.Z + 0.5, { topW = sz.X * 0.5, a0 = 0.74, a1 = 0.92 })
	end
	local kind = part:GetAttribute("Prop")
	if kind == "arch" or kind == "cafeEntrance" then
		-- doorways are entered with E: a key cap pops up while you stand in one
		local p, sz = part.Position, part.Size
		local hintY = kind == "cafeEntrance" and (p.Y - sz.Y / 2 + 10.4) or (p.Y + sz.Y / 2 + 1.8)
		local hintP = decorPart({ Name = "EnterHint", Size = Vector3.new(4.4, 2.4, 0.2), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, hintY, p.Z + 0.4) })
		local showKey = DoorFx.keyCap(hintP, "E") -- the same key cap as the lobby doors
		local floorY = p.Y - sz.Y / 2
		-- walking in through it (DoorFx draws the goober inside the opening)
		local hole = f:FindFirstChild("Doorway", true)
		if hole then
			local cafe = kind == "cafeEntrance"
			DoorFx.passage(hole, part, sz.X * (cafe and 0.5 or 0.74), sz.Y * (cafe and 0.58 or 0.62), cafe and 5 or 4)
		end
		local animUpdate = rec.update
		rec.update = function(r, t, dt)
			if animUpdate then
				animUpdate(r, t, dt)
			end
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local near = hrp and math.abs(hrp.Position.X - p.X) < 2.8 and hrp.Position.Y - floorY < 7 and hrp.Position.Y > floorY - 1
			showKey(near and true or false)
		end
	end
end

BUILD.sign = function(rec, part)
	part.LocalTransparencyModifier = 1
	local style = part:GetAttribute("SignStyle") or "warning"
	local g = surface(part, Enum.NormalId.Back, { light = 0.25 })
	local colors = { warning = Style.WARNING, notice = CREAM, poster = Color3.fromRGB(245, 230, 196) }
	local panel = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.86), Rotation = part:GetAttribute("Tilt") or 0, BackgroundColor3 = colors[style] or CREAM })
	corner(panel, UDim.new(0, s * 0.35))
	stroke(panel, s * 0.22)
	for _, x in (style == "poster" and { 0.5 } or { 0.05, 0.95 }) do
		local nail = box(panel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.07), Size = UDim2.fromOffset(s * 0.4, s * 0.4), BackgroundColor3 = Color3.fromRGB(160, 160, 180), ZIndex = 6 })
		round(nail)
		stroke(nail, 2)
	end
	local msg = part:GetAttribute("SignText")
	if style == "warning" then
		for _, yy in { 0, 1 } do
			local band = box(panel, { AnchorPoint = Vector2.new(0.5, yy), Position = UDim2.fromScale(0.5, yy == 0 and 0.06 or 0.94), Size = UDim2.fromScale(0.9, 0.16), BackgroundColor3 = INK, ClipsDescendants = true, ZIndex = 2 })
			for k = 0, 16 do
				box(band, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(k / 16, 0.5), Size = UDim2.new(0, s * 0.45, 2.4, 0), Rotation = 35, BackgroundColor3 = Style.WARNING, ZIndex = 3 })
			end
		end
		inkText(panel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.5), Text = msg, ZIndex = 4 })
	elseif style == "notice" then
		local head = box(panel, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.fromScale(0.5, 0.26), BackgroundColor3 = Style.DANGER, ZIndex = 2 })
		corner(head, UDim.new(0.3, 0))
		stroke(head, 3)
		text(head, { Size = UDim2.fromScale(1, 1), Text = "OFFICIAL NOTICE", ZIndex = 3 })
		inkText(panel, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.9, 0.48), Text = msg, Font = Enum.Font.GothamBold, ZIndex = 4 })
	else
		-- inmate record: number, mugshot (a real collectible head), crime
		inkText(panel, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.86, 0.13), Text = "INMATE #" .. (part:GetAttribute("Inmate") or "????"), TextColor3 = Color3.fromRGB(200, 40, 50), ZIndex = 4 })
		local mugH = part.Size.Y * s * 0.86 * 0.44
		local mug = box(panel, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.new(0.78, 0, 0, mugH), BackgroundColor3 = Color3.fromRGB(196, 200, 220), ClipsDescendants = true, ZIndex = 2 })
		stroke(mug, 3)
		for k = 1, 3 do
			box(mug, { Position = UDim2.fromScale(0, k / 4), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(140, 144, 170), ZIndex = 1 })
		end
		local def = Heads.get(part:GetAttribute("HeadId"))
		local ref = Heads.build(def, mug, { px = mugH * 0.78 / math.max(def.w, def.h), th = 3, col = Style.Goober.color, z = 3 })
		ref.frame.Position = UDim2.fromScale(0.5, 0.54)
		inkText(panel, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromScale(0.86, 0.26), Text = "CRIME: " .. msg, Font = Enum.Font.GothamBold, ZIndex = 4 })
		rec.update = function(_, t)
			Heads.animate(ref, t)
		end
	end
end

------------------------------------------------------------------------
-- the Goob-O-Matic: a badly built machine that spits out collectible heads
------------------------------------------------------------------------
-- the head machine in the back room (MachineStyle module)
BUILD.goobomatic = require(script:WaitForChild("MachineStyle"))({ s = s, INK = INK, WHITE = WHITE, Style = Style, box = box, corner = corner, round = round, stroke = stroke, new = new, surface = surface, decorPart = decorPart, burst = burst, dust = dust, sparkle = sparkle })

------------------------------------------------------------------------
-- goobers: flat cut-out puppets standing in the 3D world
------------------------------------------------------------------------
local GOOBER_COLORS = { Style.Goober.color } -- every goober's skin (head, hands, feet) is the same white
local INMATE_SUIT = Color3.fromRGB(226, 116, 40) -- prison-issue jumpsuit
local INMATE_SKIN = Color3.fromRGB(226, 190, 158) -- hands
local INMATE_SHOE = Color3.fromRGB(84, 58, 46) -- chunky brown boots
-- the player character is drawn from one sprite sheet, packed into one image
-- per direction (the left one is mirrored with readable number tags): the
-- standing frame, the four running frames (sheet frames 3-6; the sheet's first
-- and last sprint frames are start/stop steps, so they're left out of the loop)
-- and six jump frames. ox/oy/pw/ph: where the frame sits in the image (pixels);
-- w/h: drawn size in rig units (every frame keeps the sheet's own scale, the
-- standing frame is INMATE_H tall); ax: the head's centre across the frame
-- (frames line up on the head); lift: how far the sprint hop raises him
local INMATE_H = 4.75
local INMATE_ATLAS_RIGHT = "rbxassetid://74368290578431"
local INMATE_ATLAS_LEFT = "rbxassetid://87519276101705"
local INMATE_STAND = { ox = 0, oy = 0, pw = 149, ph = 235, w = 3.012, h = 4.750, ax = 0.527, lift = 0.000 }
local INMATE_FRAMES = {
	run = { -- sheet frames 3, added stride frame 2, added stride frame 1, then 4, 5
		{ ox = 400, oy = 0, pw = 178, ph = 238, w = 3.598, h = 4.811, ax = 0.593, lift = -0.040 },
		{ ox = 400, oy = 732, pw = 169, ph = 232, w = 3.416, h = 4.689, ax = 0.586, lift = 0.061 }, -- added stride frame 2
		{ ox = 200, oy = 732, pw = 163, ph = 234, w = 3.295, h = 4.730, ax = 0.567, lift = 0.020 }, -- added stride frame 1
		{ ox = 600, oy = 0, pw = 184, ph = 218, w = 3.719, h = 4.406, ax = 0.614, lift = 0.493 },
		{ ox = 0, oy = 244, pw = 178, ph = 237, w = 3.598, h = 4.790, ax = 0.598, lift = -0.091 },
	},
	jump = {
		{ ox = 600, oy = 244, pw = 179, ph = 219, w = 3.618, h = 4.427, ax = 0.601, lift = 0.000 }, -- crouch
		{ ox = 0, oy = 488, pw = 163, ph = 241, w = 3.295, h = 4.871, ax = 0.561, lift = 0.000 }, -- push off
		{ ox = 200, oy = 488, pw = 169, ph = 218, w = 3.416, h = 4.406, ax = 0.568, lift = 0.000 }, -- rising
		{ ox = 400, oy = 488, pw = 193, ph = 208, w = 3.901, h = 4.204, ax = 0.567, lift = 0.000 }, -- top
		{ ox = 600, oy = 488, pw = 145, ph = 231, w = 2.931, h = 4.669, ax = 0.510, lift = 0.000 }, -- falling
		{ ox = 0, oy = 732, pw = 166, ph = 224, w = 3.355, h = 4.528, ax = 0.560, lift = 0.000 }, -- landing
	},
}
-- pushing a crate, lifting it and holding it over the head: a small second
-- sheet (imgR / imgL), drawn from the standing frame with new arms
local CARRY_R, CARRY_L = "rbxassetid://102441431650357", "rbxassetid://95241447559168"
INMATE_FRAMES.carry = {
	push1 = { ox = 0, oy = 0, pw = 203, ph = 242, w = 4.104, h = 4.892, ax = 0.448, lift = 0, imgR = CARRY_R, imgL = CARRY_L },
	push2 = { ox = 209, oy = 0, pw = 213, ph = 242, w = 4.306, h = 4.892, ax = 0.486, lift = 0, imgR = CARRY_R, imgL = CARRY_L },
	lift = { ox = 428, oy = 0, pw = 203, ph = 239, w = 4.104, h = 4.831, ax = 0.502, lift = 0, imgR = CARRY_R, imgL = CARRY_L },
	hold = { ox = 637, oy = 0, pw = 190, ph = 240, w = 3.841, h = 4.852, ax = 0.500, lift = 0, imgR = CARRY_R, imgL = CARRY_L },
}
-- load the pictures up front so the first sprint or jump doesn't blink
task.spawn(function()
	local list = {}
	for _, id in { INMATE_ATLAS_RIGHT, INMATE_ATLAS_LEFT, CARRY_R, CARRY_L } do
		table.insert(list, new("ImageLabel", { Image = id }))
	end
	game:GetService("ContentProvider"):PreloadAsync(list)
end)

local function P(x, y)
	return UDim2.fromOffset(x * s, -y * s)
end

-- hand-drawn look: every outline "boils" (thickness jitters a few times a second)
local BOIL_RATE = Style.Outline.boilRate -- seconds between boil frames
local function collectStrokes(root)
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("UIStroke") then
			table.insert(list, { d, d.Thickness })
		end
	end
	return list
end

-- flat cel shading: darker base with a lit shape offset toward the top-left
local function celShade(frame, col, radius, z)
	frame.BackgroundColor3 = darker(col, 0.3)
	local lit = box(frame, { Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.86, 0.8), BackgroundColor3 = col, ZIndex = z or 5 })
	corner(lit, radius)
	local glint = box(frame, { Position = UDim2.fromScale(0.1, 0.08), Size = UDim2.fromScale(0.22, 0.07), BackgroundColor3 = WHITE, BackgroundTransparency = 0.15, Rotation = -8, ZIndex = (z or 5) })
	round(glint)
	return lit
end

-- the body is one merged silhouette: each piece is drawn twice, an outlined copy
-- underneath (OUTLINE_Z) and a plain fill on top (FILL_Z), so joints have no inner lines
local OUTLINE_Z, FILL_Z = 1, 3
-- goober outline weight: thin and steady for a clean, finished look
local GOOB_TH = math.max(2, s * 0.17)
-- oz/fz: ZIndex of the outlined copy and the fill copy (default: merged into the body)
local function makeLimb(rig, x, y, len, w, col, tipW, tipH, oz, fz, tipCol)
	local th = GOOB_TH
	local function layer(z, outlined)
		local pivot = box(rig, { Size = UDim2.fromOffset(0, 0), Position = P(x, y), BackgroundTransparency = 1, ZIndex = z })
		local seg = box(pivot, { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(w * s, len * s), BackgroundColor3 = col, ZIndex = 1 })
		corner(seg, UDim.new(0.2, 0))
		local tip = box(pivot, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, len * s), Size = UDim2.fromOffset(tipW * s, tipH * s), BackgroundColor3 = tipCol or col, ZIndex = 2 })
		corner(tip, UDim.new(0.3, 0))
		if outlined then
			stroke(seg, th)
			stroke(tip, th)
		end
		return pivot, tip, seg
	end
	local pivot, tip, seg = layer(oz or OUTLINE_Z, true)
	local fill, ftip, fseg = layer(fz or FILL_Z, false)
	return { pivot = pivot, tip = tip, seg = seg, fill = fill, ftip = ftip, fseg = fseg, len = len, w = w, tipW = tipW, tipH = tipH, y = y }
end


-- bendy "noodle" arm: a chain of short capsules joined end to end. Each joint
-- bends a little, so the arm curves like rubber instead of a stiff stick. The
-- capsules overlap at the joints so the bend stays smooth, and like every limb
-- it is drawn twice (outlined copy under a plain fill) to keep one outline.
local ARM_SEGS = 3
local function makeArm(rig, x, y, len, w, col, tipW, tipH, tipCol, oz, fz)
	local th = GOOB_TH
	local segLen = len / ARM_SEGS
	local function layer(z, outlined)
		local pivot = box(rig, { Size = UDim2.fromOffset(0, 0), Position = P(x, y), BackgroundTransparency = 1, ZIndex = z })
		local joints, parent, tip = {}, pivot, nil
		for i = 1, ARM_SEGS do
			local seg = box(parent, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(0, -w * s / 2), Size = UDim2.fromOffset(w * s, (segLen + w) * s), BackgroundColor3 = col, ZIndex = 1 })
			round(seg)
			if outlined then
				stroke(seg, th)
			end
			if i < ARM_SEGS then
				local joint = box(parent, { Size = UDim2.fromOffset(0, 0), Position = UDim2.fromOffset(0, segLen * s), BackgroundTransparency = 1, ZIndex = 1 })
				table.insert(joints, joint)
				parent = joint
			else
				tip = box(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, segLen * s), Size = UDim2.fromOffset(tipW * s, tipH * s), BackgroundColor3 = tipCol or col, ZIndex = 2 })
				corner(tip, UDim.new(0.3, 0))
				if outlined then
					stroke(tip, th)
				end
			end
		end
		return pivot, tip, joints
	end
	local pivot, tip, joints = layer(oz or OUTLINE_Z, true)
	local fill, ftip, fjoints = layer(fz or FILL_Z, false)
	return { pivot = pivot, tip = tip, joints = joints, fill = fill, ftip = ftip, fjoints = fjoints, len = len, w = w, tipW = tipW, tipH = tipH, y = y, bend = 0 }
end

-- curl a bendy arm: `deg` is the total bend from shoulder to hand, positive
-- curling the hand toward the way the goober faces
local function bendArm(g, arm, deg)
	local r = -g.face * deg / #arm.joints
	for i, j in arm.joints do
		j.Rotation = r
		arm.fjoints[i].Rotation = r
	end
end

-- body proportions (rig units = studs before RIG_SCALE)
-- shorter legs, longer body: hips moved down by exactly what the legs lost,
-- so the total height from neck to soles is unchanged
-- chunky, blocky inmate: a wide jumpsuit body, thick sleeves and legs, big boots
local LIMB_W = 0.62 -- arm (sleeve) thickness
local LEG_W = 0.98 -- leg thickness
local FOOT_W, FOOT_H = 1.08, 0.34 -- chunky boots
local HAND_W, HAND_H = 0.64, 0.6
local TORSO_W, TORSO_H = 2.2, 1.3
local TORSO_TOP = -0.245
local TORSO_Y = TORSO_TOP - TORSO_H / 2
local HIP_Y, LEG_LEN = TORSO_TOP - TORSO_H + 0.15, 0.78
local ARM_LEN = 0.9
local SHOULDER_Y = TORSO_TOP - 0.25
-- run cycle: how far legs and arms swing (degrees) at full speed
local RUN_LEG_AMP, RUN_ARM_AMP = 44, 46
local FOOT_DROP = -HIP_Y + LEG_LEN + FOOT_H / 2 -- rig origin down to the soles
-- with the camera tilted down, stand on the middle of the visible block top
local SOLE_LIFT = 0.45 * CAM_PITCH / 6
local NECK_Y = -0.3 -- where the bottom of the head sits
local HIPS_W = 1 -- lower body width, as a fraction of TORSO_W
-- legs sit so their outer edges line up with the body's edges
local LEG_X = TORSO_W * HIPS_W / 2 - LEG_W / 2
local ARM_X = TORSO_W / 2 + LIMB_W / 2 - 0.15

-- the goober's card is drawn GOOB_SHARP times sharper than the scenery (the
-- sprite art has far more detail than 24 pixels per stud); everything on it is
-- laid out in normal units and scaled up by a UIScale, so sizes don't change
local GOOB_SHARP = 2.5

local function makeGoober(plr)
	local col = GOOBER_COLORS[(plr.UserId % #GOOBER_COLORS) + 1]
	local th = GOOB_TH

	local card = decorPart({ Name = "Cutout_" .. plr.Name, Size = Vector3.new(CUT_W, CUT_H, 0.05), Transparency = 1, CastShadow = false }, cutoutFolder)
	local gui = surface(card, Enum.NormalId.Back, { light = 0.15, keep = true, pps = PPS * GOOB_SHARP })
	gui.ClipsDescendants = false
	local shadow = decorPart({ Name = "Shadow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 3, 3), Color = Color3.new(0, 0, 0), Transparency = 0.6, CastShadow = false }, cutoutFolder)

	local root = box(gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -s * GOOB_SHARP), Size = UDim2.fromOffset(3.4 * s, 4.8 * s), BackgroundTransparency = 1 })
	new("UIScale", { Scale = GOOB_SHARP }, root)
	local rig = box(root, { Size = UDim2.fromOffset(0, 0), Position = UDim2.new(0.5, 0, 1, -(FOOT_DROP * RIG_SCALE + SOLE_LIFT) * s), BackgroundTransparency = 1 })
	new("UIScale", { Scale = RIG_SCALE }, rig)

	-- prison issue: an orange jumpsuit (body, sleeves, legs); the goober's own
	-- colour shows on its head, hands and feet
	local SUIT = INMATE_SUIT
	local frontArm = makeArm(rig, -ARM_X, SHOULDER_Y, ARM_LEN, LIMB_W, SUIT, HAND_W, HAND_H, INMATE_SKIN, 6, 7)
	local backArm = makeArm(rig, ARM_X, SHOULDER_Y, ARM_LEN, LIMB_W, SUIT, HAND_W, HAND_H, INMATE_SKIN, -1, 0)
	local frontLeg = makeLimb(rig, -LEG_X, HIP_Y, LEG_LEN, LEG_W, SUIT, FOOT_W, FOOT_H, nil, nil, INMATE_SHOE)
	local backLeg = makeLimb(rig, LEG_X, HIP_Y, LEG_LEN, LEG_W, SUIT, FOOT_W, FOOT_H, nil, nil, INMATE_SHOE)

	local function torsoLayer(z, outlined)
		local holder = box(rig, { AnchorPoint = Vector2.new(0.5, 0.5), Position = P(0, TORSO_Y), Size = UDim2.fromOffset(TORSO_W * s, TORSO_H * s), BackgroundTransparency = 1, ZIndex = z })
		-- blocky: shoulders (full width) over narrower hips, both with small corners.
		-- The hips' flat bottom edge is the top of the gap between the legs, so the
		-- legs and crotch make a rectangle with no bottom line
		for _, p in { { 0.5, 0.25, 1, 0.5, 0.1 }, { 0.5, 0.62, HIPS_W, 0.76, 0.06 } } do
			local f = box(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromScale(p[3], p[4]), BackgroundColor3 = SUIT, ZIndex = 1 })
			corner(f, UDim.new(p[5], 0))
			if outlined then
				stroke(f, th)
			end
		end
		return holder
	end
	local body = torsoLayer(OUTLINE_Z + 1, true)
	local bodyFill = torsoLayer(FILL_Z + 1, false)
	-- clean prison-issue jumpsuit: white undershirt in a V under a pointed
	-- collar, a white number tag beside it, and a flat shade on the far side
	local shadeR = box(bodyFill, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.2, 1), BackgroundColor3 = darker(SUIT, 0.18), ZIndex = 2 })
	corner(shadeR, UDim.new(0.1, 0))
	local vee = box(bodyFill, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0.3 * s), Size = UDim2.fromOffset(0.75 * s, 0.75 * s), Rotation = 45, BackgroundColor3 = Color3.fromRGB(244, 240, 232), ZIndex = 3 })
	stroke(vee, th * 0.8)
	for _, sx in { -1, 1 } do
		local lap = box(bodyFill, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, sx * 0.38 * s, 0, 0.5 * s), Size = UDim2.fromOffset(0.8 * s, 0.28 * s), Rotation = sx * -40, BackgroundColor3 = SUIT, ZIndex = 4 })
		corner(lap, UDim.new(0.25, 0))
		stroke(lap, th * 0.8)
	end
	local tag = box(bodyFill, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0.6 * s, 0, 0.86 * s), Size = UDim2.fromOffset(0.6 * s, 0.4 * s), BackgroundColor3 = Color3.fromRGB(246, 244, 238), ZIndex = 5 })
	corner(tag, UDim.new(0.12, 0))
	stroke(tag, th * 0.7)
	new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.86, 0.78), Text = "042", TextScaled = true, Font = Enum.Font.GothamBlack, TextColor3 = INK, ZIndex = 6 }, tag)

	-- collectible head: purely cosmetic, drawn on the same rig, hitbox untouched
	local headId = plr:GetAttribute("Head") or Heads.DEFAULT
	local headRef = Heads.build(Heads.get(headId), rig, { px = s, th = th, col = col, z = 8 })
	local head = headRef.frame

	-- the inmate picture stands in for the drawn puppet: the drawn parts stay
	-- (so the animation code keeps working) but are hidden
	for _, c in rig:GetChildren() do
		if c:IsA("GuiObject") then
			c.Visible = false
		end
	end
	local st = INMATE_STAND
	local sprite = new("ImageLabel", { Name = "InmateSprite", BackgroundTransparency = 1, AnchorPoint = Vector2.new(st.ax, 1), Position = P(0, -FOOT_DROP), Size = UDim2.fromOffset(st.w * s, st.h * s), Image = INMATE_ATLAS_RIGHT, ImageRectOffset = Vector2.new(st.ox, st.oy), ImageRectSize = Vector2.new(st.pw, st.ph), ScaleType = Enum.ScaleType.Stretch, ZIndex = 20 }, rig)

	if plr ~= player then
		text(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(180 * GOOB_SHARP, 26 * GOOB_SHARP), Text = plr.DisplayName, Font = Enum.Font.GothamBold, TextColor3 = col, ZIndex = 10 })
	end
	return {
		card = card, gui = gui, shadow = shadow, root = root, rig = rig, head = head, body = body, bodyFill = bodyFill, sprite = sprite,
		antenna = headRef.antenna, eyeList = headRef.eyes, mouth = headRef.mouth, tongue = headRef.tongue, tooth = headRef.tooth,
		headRef = headRef, headId = headId, hw = headRef.w, hh = headRef.h, mouthDef = headRef.mouthDef, stretch = 0,
		arms = { front = frontArm, back = backArm }, legs = { front = frontLeg, back = backLeg },
		face = 1, squash = 0, grounded = true, airVy = 0, nextBlink = os.clock() + 2, dead = false,
		phase = 0, punchT = 0, spin = 0, pose = {},
		strokes = collectStrokes(root), boilT = 0, jit = 0, jit2 = 0,
		hRot = 0, hVel = 0, aAng = 0, aVel = 0, nextDerp = os.clock() + 3, derp = nil, derpUntil = 0,
	}
end

-- shows one frame of the inmate sheet (nil = the standing frame)
local function setSpriteFrame(g, fr, hop)
	fr = fr or INMATE_STAND
	local left = g.face < 0
	local sp = g.sprite
	sp.Image = left and (fr.imgL or INMATE_ATLAS_LEFT) or (fr.imgR or INMATE_ATLAS_RIGHT)
	sp.ImageRectOffset = Vector2.new(fr.ox, fr.oy)
	sp.ImageRectSize = Vector2.new(fr.pw, fr.ph)
	sp.Size = UDim2.fromOffset(fr.w * s, fr.h * s)
	sp.AnchorPoint = Vector2.new(left and 1 - fr.ax or fr.ax, 1)
	sp.Position = P(0, -FOOT_DROP + fr.lift * (hop or 1))
end

-- sprint tuning:
-- the loop: sheet frames 3, the two added stride frames, 4, 5, 6
local SPRINT_LOOP = INMATE_FRAMES.run
-- frames advance with distance run, not time, so the feet keep up with the
-- ground: one new frame every STUDS_PER_FRAME studs (bigger = slower legs)
local STUDS_PER_FRAME = 2
-- the run frames' lifts are set so the head moves smoothly (level, a little
-- higher mid-leap, a little lower on landing); 1 uses them as set
local SPRINT_HOP = 1

-- picks the frame: in the air by how fast he's rising or falling, a squat or
-- landing pose just after a real fall, the sprint cycle while running. It is
-- forgiving on purpose so the picture doesn't flicker: a moment off the ground
-- (a bump, a step down) isn't a jump, a short hop doesn't get a landing pose,
-- and running starts and stops at slightly different speeds.
local AIR_GRACE = 0.08 -- seconds off the ground before a fall shows the jump frames
local LAND_AFTER = 0.25 -- seconds in the air before touching down shows a landing pose
local RUN_START, RUN_STOP = 3, 1.5 -- studs per second
local function updateSprite(g, grounded, speed, vy, dt)
	local now = os.clock()
	g.airT = grounded and 0 or (g.airT or 0) + dt
	-- a real jump shows at once; walking off a ledge waits out the grace time
	local inAir = not grounded and (g.airT > AIR_GRACE or vy > 15)
	if inAir ~= g.sAir then
		if inAir then
			g.takeoffAt = now
		else
			g.landAt, g.landVy, g.landAir = now, g.airVy or 0, g.lastAirT or 0
		end
		g.sAir = inAir
	end
	if not grounded then
		g.lastAirT = g.airT
	end
	g.running = speed > (g.running and RUN_STOP or RUN_START)
	local J = INMATE_FRAMES.jump
	local fr = nil
	if inAir then
		if g.takeoffAt and now - g.takeoffAt < 0.08 and vy > 0 then
			fr = J[2] -- push off
		elseif vy > 18 then
			fr = J[3] -- rising
		elseif vy > -18 then
			fr = J[4] -- top of the jump
		else
			fr = J[5] -- falling
		end
	elseif g.landAt and now - g.landAt < 0.12 and g.landAir > LAND_AFTER and g.landVy < -30 then
		fr = g.landVy < -70 and J[1] or J[6] -- big drops squat, small ones just land
	elseif g.running then
		g.runDist = (g.runDist or 0) + speed * dt
		fr = SPRINT_LOOP[math.floor(g.runDist / STUDS_PER_FRAME) % #SPRINT_LOOP + 1]
	else
		g.runDist = 0 -- the next run starts from its first frame
	end
	if g.override then
		fr = g.override -- pushing / lifting / holding (picked in updateGoober)
	end
	setSpriteFrame(g, fr, fr and table.find(SPRINT_LOOP, fr) and SPRINT_HOP or 1)
end

DoorFx.setFrame, DoorFx.run, DoorFx.jump, DoorFx.s = setSpriteFrame, INMATE_FRAMES.run, INMATE_FRAMES.jump, s

local function aim(g, limb, key, target, dt, speed)
	local cur = g.pose[key] or 0
	cur += (target - cur) * math.min(1, dt * (speed or 18))
	g.pose[key] = cur
	limb.pivot.Rotation = -g.face * cur
	limb.fill.Rotation = limb.pivot.Rotation
end

local goobers = {}

local function notePunch(pos)
	for plr, g in goobers do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - pos).Magnitude < 5 then
			g.punchT = 0.22
		end
	end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function hideCharacter(char, hum)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("Decal") then
			d.Transparency = 1
		end
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
end

local function setGooberVisible(g, on)
	if g.visible ~= on then
		g.visible = on
		g.gui.Enabled = on
		g.shadow.Transparency = on and 0.6 or 1
	end
end

------------------------------------------------------------------------
-- death in acid: see the AcidFx module (melt to the bones, then sink)
------------------------------------------------------------------------
local Acid = require(script:WaitForChild("AcidFx"))({
	s = s, PPS = PPS, CUT_Z = CUT_Z, INK = INK, WHITE = WHITE,
	box = box, corner = corner, round = round, stroke = stroke, new = new,
	lighter = lighter, darker = darker, decorPart = decorPart, surface = surface, cutoutFolder = cutoutFolder,
})
local liquidAt, applyFade, acidMelt, ACID_SHOW = Acid.liquidAt, Acid.applyFade, Acid.acidMelt, Acid.ACID_SHOW

local function updateGoober(g, plr, t, dt, myLevel)
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) or (plr:GetAttribute("InLevel") or 0) ~= myLevel then
		setGooberVisible(g, false)
		return
	end
	hideCharacter(char, hum)
	local respawned = false
	if g.char ~= char then
		respawned = g.char ~= nil
		g.char, g.dead, g.spin = char, false, 0
		g.acid = false
		if g.flesh then
			applyFade(g.flesh, 0) -- put the melted drawing back
			g.flesh = nil
		end
	end
	local pos = hrp.Position
	local popColor = GOOBER_COLORS[(plr.UserId % #GOOBER_COLORS) + 1]
	local rigScale = g.rig:FindFirstChildOfClass("UIScale")
	if hum.Health <= 0 then
		if not g.dead then
			local liquid = liquidAt(pos)
			if liquid then
				-- died in acid: melt down to the bones, which then sink
				g.dead, g.deadAt, g.popped, g.acid = true, os.clock(), true, true
				g.flesh = acidMelt(g, pos, pos.Y - hrp.Size.Y / 2 - hum.HipHeight, liquid)
			end
		end
		if g.acid then
			local shown = os.clock() - g.deadAt < ACID_SHOW
			if not shown and g.flesh then
				setGooberVisible(g, false)
				applyFade(g.flesh, 0) -- hidden now, so restore it for the respawn
				g.flesh = nil
			end
			setGooberVisible(g, shown)
			return
		end
		if not g.dead then
			-- death: swell up like an over-filled balloon...
			g.dead, g.deadAt, g.popped, g.tore = true, os.clock(), false, false
			g.popPos = pos
			if rigScale then
				TweenService:Create(rigScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = RIG_SCALE * 1.35 }):Play()
			end
		end
		local since = os.clock() - g.deadAt
		if not g.popped and since >= 0.19 then
			-- ...and it bursts
			g.popped = true
			pop(g.popPos, popColor, false, INMATE_SUIT)
			if rigScale then
				rigScale.Scale = RIG_SCALE
			end
		end
		setGooberVisible(g, not g.popped)
		return
	end
	if respawned then
		-- respawn: the pop in reverse, then the goober springs into being where it closes
		g.spawnAt = os.clock()
		pop(pos, popColor, true, INMATE_SUIT)
		if rigScale then
			rigScale.Scale = 0.05
		end
	end
	if g.spawnAt then
		local k = os.clock() - g.spawnAt
		if k < POP_TIME then
			setGooberVisible(g, false)
			return
		end
		g.spawnAt = nil
		-- the shreds have come back together: the goober shrinks back down
		-- from its over-filled size (a death, in reverse)
		if rigScale then
			rigScale.Scale = RIG_SCALE * 1.35
			TweenService:Create(rigScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = RIG_SCALE }):Play()
		end
	end
	setGooberVisible(g, true)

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
		dust(Vector3.new(pos.X, feetY, 0), g.airVy < -70 and 5 or 3)
	end
	if not grounded and g.grounded and vel.Y > 15 then
		-- take-off: stretch tall and kick up dust
		g.stretch = 1
		dust(Vector3.new(pos.X, feetY, 0), 2)
	end
	g.stretch = math.max(0, (g.stretch or 0) - dt * 6)
	if not grounded then
		g.airVy = vel.Y
	end
	g.grounded = grounded
	g.squash = math.max(0, g.squash - dt * 5)
	g.punchT = math.max(0, g.punchT - dt)

	local tumbling = (not grounded and math.abs(vel.X) > 40) or carried
	if tumbling and not carried then
		-- (no cartoon spin when flung: he stays upright)
	else
		local target = math.round(g.spin / 360) * 360
		g.spin += (target - g.spin) * math.min(1, dt * 14)
		if math.abs(g.spin - target) < 1 then
			g.spin = 0
		end
	end

	local speed = math.abs(vel.X)
	local run = grounded and math.clamp(speed / 22, 0, 1) or 0
	-- quick running cadence
	g.phase += dt * (grounded and (6 + speed * 0.55) or 0)
	local sw = math.sin(g.phase)
	-- running, not walking: the body sinks on each footfall (legs under him) and
	-- springs up at full stride, so both feet leave the floor for a moment
	local bob = grounded and (math.abs(sw) * 0.12 - (1 - math.abs(sw)) * 0.04) * run * RIG_SCALE or 0
	-- a puff of dust each time a foot lands at full speed
	local stepIdx = math.floor(g.phase / math.pi)
	if grounded and run > 0.6 and stepIdx ~= g.lastStep then
		dust(Vector3.new(pos.X, feetY, 0), 1)
	end
	g.lastStep = stepIdx
	local breathe = math.sin(t * 2.4) * 0.05

	local A, L = g.arms, g.legs
	if carried then
		aim(g, A.front, "af", 20 + math.sin(t * 3) * 6, dt, 12)
		aim(g, A.back, "ab", -20 + math.cos(t * 3) * 6, dt, 12)
		aim(g, L.front, "lf", 8, dt, 12)
		aim(g, L.back, "lb", -8, dt, 12)
	elseif carrying then
		aim(g, A.front, "af", 125, dt)
		aim(g, A.back, "ab", -125, dt)
		aim(g, L.front, "lf", grounded and 35 * sw * run or 20, dt)
		aim(g, L.back, "lb", grounded and -35 * sw * run or -15, dt)
	elseif not grounded then
		if vel.Y > 5 then
			aim(g, A.front, "af", 40, dt, 18)
			aim(g, A.back, "ab", -30, dt, 18)
			aim(g, L.front, "lf", 32, dt, 18)
			aim(g, L.back, "lb", -10, dt, 18)
		else
			aim(g, A.front, "af", 55, dt, 14)
			aim(g, A.back, "ab", -45, dt, 14)
			aim(g, L.front, "lf", 12, dt, 14)
			aim(g, L.back, "lb", -12, dt, 14)
		end
	else
		-- standing: arms hang straight down against the body, barely breathing
		local idleArm = 9 + math.sin(t * 2.4) * 0.8
		if false then
			-- scratches head, deep in thought, no thoughts arrive
			aim(g, A.front, "af", 165 + math.sin(t * 30) * 14, dt, 25)
		else
			-- each arm swings opposite its leg, like a real run
			-- arms pump hard with a forward bias
			aim(g, A.front, "af", idleArm * (1 - run) + (12 - RUN_ARM_AMP * sw) * run, dt, 30)
		end
		aim(g, A.back, "ab", -idleArm * (1 - run) + (12 + RUN_ARM_AMP * sw) * run, dt, 30)
		-- standing: legs hang straight down and parallel so the gap between them stays square
		aim(g, L.front, "lf", RUN_LEG_AMP * sw * run, dt, 30)
		aim(g, L.back, "lb", -RUN_LEG_AMP * sw * run, dt, 30)
	end
	local fistScale = g.punchT > 0 and 1.15 or 1
	if g.punchT > 0 then
		g.pose.af = 95
		A.front.pivot.Rotation = -g.face * 95
		A.front.fill.Rotation = A.front.pivot.Rotation
	end
	local fist = UDim2.fromOffset(A.front.tipW * fistScale * s, A.front.tipH * fistScale * s)
	A.front.tip.Size, A.front.ftip.Size = fist, fist

	-- bendy arms. Running: elbows curl forward and the forearms lag behind each
	-- swing, so they whip back and forth like rubber. Flailing: noodly wiggle.
	local bendF, bendB = 0, 0
	if carried or (not grounded and not carrying and vel.Y <= 5) then
		bendF, bendB = 15, 15
	elseif carrying then
		bendF, bendB = 0, 0
	elseif not grounded then
		bendF, bendB = 30, 30
	else
		bendF = (35 + math.cos(g.phase) * 12) * run
		bendB = (35 - math.cos(g.phase) * 12) * run
	end
	if g.punchT > 0 then
		bendF = 0 -- punches land straight
	end
	local bk = math.min(1, dt * 18)
	A.front.bend += (bendF - A.front.bend) * bk
	A.back.bend += (bendB - A.back.bend) * bk
	bendArm(g, A.front, A.front.bend)
	bendArm(g, A.back, A.back.bend)
	-- arms come out of the sides, legs stand apart; front limbs on the facing side
	-- seen from the side while running, the hips line up under the body
	local legX = LEG_X * (1 - 0.7 * run)
	for _, p in { { A.front, ARM_X }, { A.back, -ARM_X }, { L.front, legX }, { L.back, -legX } } do
		local pos = P(p[2] * g.face, p[1].y)
		p[1].pivot.Position, p[1].fill.Position = pos, pos
	end
	for i, leg in { L.front, L.back } do
		local side = leg == L.front and g.face or -g.face
		-- a leg swinging forward through the air tucks up (cartoon knee bend) so it
		-- clears the floor; the planted leg stays full length
		local swingFwd = (i == 1 and 1 or -1) * math.cos(g.phase)
		local len = leg.len * (1 - 0.25 * math.max(0, swingFwd) * run)
		local segSize = UDim2.fromOffset(leg.w * s, len * s)
		leg.seg.Size, leg.fseg.Size = segSize, segSize
		-- standing: boots point outward; running: both point where he's going
		local fx = side * 0.03 * (1 - run) + g.face * 0.1 * run
		local fp = UDim2.fromOffset(fx * s, len * s)
		leg.tip.Position, leg.ftip.Position = fp, fp
	end

	local lean = g.punchT > 0 and 6 or (grounded and 6 * run or math.clamp(vel.X * 0.1, -4, 4) * g.face)
	-- soles stay planted: squash shrinks the goober, it never pushes it into the floor
	g.rig.Position = UDim2.new(0.5, 0, 1, -(FOOT_DROP * RIG_SCALE + SOLE_LIFT) * s)
	local hx, hy = 1, 1
	-- (no squash and stretch: the goober keeps a solid, rigid shape)
	g.head.Size = UDim2.fromOffset(g.hw * hx * s, g.hh * hy * s)
	-- keep the head's bottom edge planted on the body so the neck never opens up
	g.head.Position = P(0, NECK_Y + g.hh * hy / 2)
	-- the body squashes and stretches with the head
	local bodySize = UDim2.fromOffset(TORSO_W * (1 + (hx - 1) * 0.8) * s, TORSO_H * (1 + (hy - 1) * 0.8) * s)
	g.body.Size, g.bodyFill.Size = bodySize, bodySize
	if g.headRef.parts.setFacing then
		g.headRef.parts.setFacing(g.face)
	end
	-- crate poses: a quick lift as you pick it up, then held over the head (a
	-- little waddle while walking); shoving it along with both arms out
	local CF = INMATE_FRAMES.carry
	local carryNow = plr:GetAttribute("Carrying") ~= nil
	if carryNow and not g.wasCarry then
		g.liftAt = t
	end
	g.wasCarry = carryNow
	local pushing = false
	if not carryNow and grounded then
		if plr == player then
			local pt = plr:GetAttribute("PushLocal")
			pushing = pt ~= nil and os.clock() - pt < 0.2
		else
			pushing = plr:GetAttribute("Pushing") == true
		end
	end
	local ov, waddle = nil, 0
	if carryNow then
		if t - (g.liftAt or 0) < 0.2 then
			ov = CF.lift
		else
			ov = CF.hold
			if grounded and speed > 2 then
				waddle = math.sin(g.phase) * 4
			end
		end
	elseif pushing then
		-- strain: the two shove frames swap as the feet dig in
		g.pushDist = (g.pushDist or 0) + math.max(speed, 4) * dt
		local stepN = math.floor(g.pushDist / 1.1)
		ov = stepN % 2 == 0 and CF.push1 or CF.push2
		if stepN ~= g.pushStep then
			g.pushStep = stepN
			dust(Vector3.new(pos.X - g.face * 1, feetY, 0), 1)
		end
	end
	g.override = ov
	updateSprite(g, grounded, speed, vel.Y, dt)
	g.sprite.Rotation = waddle
	DoorFx.push(g, pos, grounded, speed, dt)
	Heads.animate(g.headRef, t)
	if t - g.boilT > BOIL_RATE then
		g.boilT = t
		g.jit = (math.random() - 0.5) * 3
		g.jit2 = (math.random() - 0.5) * 4
		-- (no line boil on the goober: outlines stay crisp and steady)
	end
	-- secondary motion: springy head bobble and floppy antenna, kicked by acceleration
	local step = math.min(dt, 1 / 30)
	local accX = (vel.X - (g.lastVX or vel.X)) / math.max(step, 1 / 240)
	local accY = (vel.Y - (g.lastVY or vel.Y)) / math.max(step, 1 / 240)
	g.lastVX, g.lastVY = vel.X, vel.Y
	accX, accY = math.clamp(accX, -600, 600), math.clamp(accY, -900, 900)
	local headTarget = -g.face * lean * 0.5 + (grounded and math.sin(g.phase * 0.5) * 6 * run or 0)
	g.hVel += ((headTarget - g.hRot) * 140 - g.hVel * 8 - accX * 0.05) * step
	g.hRot = math.clamp(g.hRot + g.hVel * step, -28, 28)
	-- the wobble swings the whole goober as one piece instead of the head alone
	g.rig.Rotation = g.spin
	g.head.Rotation = 0
	g.body.Rotation = 0
	g.aVel += (-g.aAng * 110 - g.aVel * 3.5 - accX * 0.35 + (accY < -200 and accY * 0.04 or 0) * g.face) * step
	g.aAng = math.clamp(g.aAng + g.aVel * step, -70, 70)
	if g.antenna then
		g.antenna.Rotation = 14 + g.aAng
	end

	-- move the cut-out card and its ground shadow
	g.card.CFrame = CFrame.new(pos.X, feetY + CUT_H / 2 - 1, CUT_Z)
	DoorFx.goober(g, plr, pos.X)
	rayParams.FilterDescendantsInstances = { clientStage, char }
	local hit = workspace:Raycast(Vector3.new(pos.X, pos.Y, 0), Vector3.new(0, -40, 0), rayParams)
	if hit then
		local h = math.clamp(feetY - hit.Position.Y, 0, 30)
		local r = math.max(1.2, 3.2 - h * 0.08)
		g.shadow.Size = Vector3.new(0.1, r, r * 0.8)
		g.shadow.CFrame = CFrame.new(pos.X, hit.Position.Y + 0.06, 2.4) * CFrame.Angles(0, 0, math.rad(90))
		g.shadow.Transparency = 0.55 + math.clamp(h / 40, 0, 0.35)
	else
		g.shadow.Transparency = 1
	end

	-- idle derp moments
	if false then -- (idle derp moments disabled)
		local picks = { "cross", "blep", "lookup", "wild", "yawn", "scratch" }
		local pick = picks[math.random(1, #picks)]
		g.derp, g.derpUntil = pick, t + ((pick == "blep" or pick == "yawn") and 1.6 or 1.2)
	end
	if g.derp and (t > g.derpUntil or run > 0.3 or not grounded) then
		g.derp = nil
		g.nextDerp = t + 3.5 + math.random() * 4
	end

	-- googly pupils: loose in the eye, pulled by gravity and flung by acceleration
	local scared = tumbling or carried or (not grounded and vel.Y < -40)
	for i, e in g.eyeList do
		local target = Vector2.new(g.face * 0.45, 0.15)
		if g.derp == "cross" then
			target = Vector2.new(i == 1 and 0.5 or -0.5, 0.2)
		elseif g.derp == "lookup" then
			target = Vector2.new(0.1, -0.55)
		elseif g.derp == "wild" then
			target = Vector2.new(math.sin(t * (9 + i * 3)) * 0.5, math.cos(t * (7 + i * 4)) * 0.5)
		end
		e.vel = Vector2.zero
		e.pos += (target - e.pos) * math.min(1, step * 12)
		local m = e.pos.Magnitude
		if m > 0.55 then
			local n = e.pos / m
			e.pos = n * 0.55
			e.vel = (e.vel - n * e.vel:Dot(n) * 1.5)
		end
		e.pupil.Position = UDim2.fromScale(0.5 + e.pos.X * e.range, 0.5 + e.pos.Y * e.range)
		local ps = 1
		e.pupil.Size = UDim2.fromScale(e.pw * ps, e.ph * ps)
		-- mirrored heads (the cube) flip the whole face instead of nudging it
		if g.headRef.def.mirror then
			e.frame.Position = UDim2.fromScale(g.face < 0 and 1 - e.x or e.x, e.y)
		else
			e.frame.Position = UDim2.fromScale(e.x + g.face * 0.025, e.y)
		end
	end

	-- eyelids: one droopy eye, blinks, wide open when scared
	local blinking = false
	if t > g.nextBlink then
		if t > g.nextBlink + 0.13 then
			g.nextBlink = t + 1.8 + math.random() * 3
		else
			blinking = true
		end
	end
	for _, e in g.eyeList do
		local lid = blinking and 1.05 or e.baseLid
		e.lid.Size = UDim2.new(1, 0, lid, 0)
		e.lidLine.Visible = lid > 0.05
	end

	-- line faces keep one fixed flat mouth: no tongue, no opening, no wobble
	if g.headRef.def.face == "line" then
		g.tongue.Visible = false
		g.mouth.Size = UDim2.fromScale(g.mouthDef.w, 0.12 * (g.mouthDef.hs or 1))
		local mx = g.mouthDef.x
		if g.headRef.def.mirror and g.face < 0 then
			mx = 1 - mx
		end
		g.mouth.Position = UDim2.fromScale(mx, g.mouthDef.y)
		return
	end

	-- mouth, buck tooth and floppy tongue
	local tongueOut = g.derp == "blep" or scared or (grounded and run > 0.75)
	g.tongue.Visible = tongueOut
	if tongueOut then
		g.tongue.Rotation = 8 + math.sin(t * 20) * 18 * math.max(run, 0.3)
	end
	local mw, mh = g.mouthDef.w / 0.4, g.mouthDef.hs or 1
	if scared or g.punchT > 0 then
		g.mouth.Size = UDim2.fromScale(0.32 * mw, 0.26 * math.max(1, mh * 0.8))
	elseif g.derp == "yawn" then
		g.mouth.Size = UDim2.fromScale(0.26 * mw, (0.34 + math.sin(t * 3) * 0.05) * math.max(1, mh * 0.8))
	elseif not grounded then
		g.mouth.Size = UDim2.fromScale(0.18 * mw, 0.17 * mh)
	else
		g.mouth.Size = UDim2.fromScale((0.4 + run * 0.05) * mw, 0.12 * mh)
	end
	g.mouth.Position = UDim2.fromScale(g.mouthDef.x + 0.05 * g.face, g.mouthDef.y)
end

------------------------------------------------------------------------
-- interaction bubble
------------------------------------------------------------------------
local bubbles = {}

local function makeBubble(prompt)
	local part = prompt.Parent
	local up = part:IsA("BasePart") and part.Size.Y / 2 + 4 or 4
	local bb = billboard(part, Vector2.new(230, 64), { offset = true, onTop = true, keep = true, studsOffset = Vector3.new(0, up, 3) })
	bb.Active = true
	local b = new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = CREAM, Size = UDim2.new(1, 0, 0, 56) }, bb)
	corner(b, UDim.new(0, 14))
	stroke(b, 3)
	local key = box(b, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = GOLD })
	corner(key, UDim.new(0, 8))
	stroke(key, 3)
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	text(key, { Size = UDim2.fromScale(1, 1), Text = touch and "TAP" or "E" })
	text(b, { Position = UDim2.fromOffset(56, 6), Size = UDim2.new(1, -64, 0, 24), Text = prompt.ObjectText, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 120, 70) })
	local act = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(56, 32), Size = UDim2.new(1, -64, 0, 18), Text = prompt.ActionText, TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = INK }, b)
	local tail = box(bb, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(14, 14), Rotation = 45, BackgroundColor3 = CREAM, ZIndex = 0 })
	stroke(tail, 3)
	b.Activated:Connect(function()
		prompt:InputHoldBegin()
		task.wait()
		prompt:InputHoldEnd()
	end)
	local sc = new("UIScale", { Scale = 0.4 }, bb)
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return { gui = bb, act = act, prompt = prompt }
end

ProximityPromptService.PromptShown:Connect(function(prompt)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or prompt.Parent:GetAttribute("LevelIndex") then
		return -- (doors show a small floating key instead, from DoorFx)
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
local dynamic = {}
local bounds = nil -- the biggest room (the skyline is built around it)
local boundsList = {} -- every room with a backdrop; the lobby camera stays inside the one you're in
local cameraZones = {} -- lobby: explicit camera boxes (one per floor, one per stairwell)
local snapCamera = true

local function clearScene()
	for _, g in sceneGuis do
		g:Destroy()
	end
	sceneGuis = {}
	sceneFolder:ClearAllChildren()
	dynamic = {}
	supportBudget = 0
	cellNo = 100
end

local function buildSkyline()
	if true then
		return -- the outside is plain dark grey now (no towers or yard wall)
	end
	local rng = Random.new(11)
	local SIL = Color3.fromRGB(58, 34, 88)
	local x = bounds.minX - 120
	while x < bounds.maxX + 120 do
		local w = rng:NextNumber(10, 22)
		local h = rng:NextNumber(40, 110)
		local z = rng:NextNumber(-140, -60)
		local base = bounds.minY - 30
		decorPart({ Name = "Tower", Size = Vector3.new(w, h, 8), Color = SIL, CastShadow = false, CFrame = CFrame.new(x, base + h / 2, z) })
		for c = 0, 2 do
			decorPart({ Name = "Crenel", Size = Vector3.new(w * 0.22, w * 0.22, 8), Color = SIL, CastShadow = false, CFrame = CFrame.new(x - w * 0.39 + c * w * 0.39, base + h + w * 0.11, z) })
		end
		for k = 1, rng:NextInteger(1, 4) do
			decorPart({ Name = "Window", Size = Vector3.new(w * 0.3, w * 0.36, 0.4), Color = Color3.fromRGB(255, 214, 110), Material = Enum.Material.Neon, CastShadow = false, CFrame = CFrame.new(x, base + h - k * w * 0.6, z + 4.1) })
		end
		x += w + rng:NextNumber(12, 30)
	end
	-- prison wall in the middle distance
	decorPart({ Name = "YardWall", Size = Vector3.new(bounds.maxX - bounds.minX + 400, 40, 4), Color = Color3.fromRGB(78, 48, 112), CastShadow = false, CFrame = CFrame.new((bounds.minX + bounds.maxX) / 2, bounds.minY - 10, -40) })
end

local function buildScene()
	clearScene()
	local idx = player:GetAttribute("InLevel") or 0
	local amb = idx > 0 and Color3.fromRGB(116, 106, 142) or Color3.fromRGB(150, 120, 96)
	Lighting.Ambient, Lighting.OutdoorAmbient = amb, amb
	local container
	if idx > 0 then
		container = workspace:WaitForChild("Levels"):WaitForChild(string.format("Level%02d", idx), 5)
	else
		container = workspace:WaitForChild("Lobby")
	end
	bounds = nil
	boundsList = {}
	cameraZones = {}
	if not container then
		return
	end
	local count = 0
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") then
			local kind = kindOf(d)
			local build = kind and BUILD[kind]
			if build then
				local rec = { part = d, kind = kind, guis = {}, tiles = {} }
				local ok, err = pcall(build, rec, d)
				if not ok then
					warn("[Renderer25D] " .. kind .. ": " .. tostring(err))
				elseif rec.update then
					table.insert(dynamic, rec)
				end
				if d:GetAttribute("CameraZone") then
					-- the part is the box the camera stays inside; Sel* attributes narrow where it applies
					local p, sz = d.Position, d.Size
					local b = { minX = p.X - sz.X / 2, maxX = p.X + sz.X / 2, minY = p.Y - sz.Y / 2, maxY = p.Y + sz.Y / 2 }
					b.selMinX = d:GetAttribute("SelMinX") or b.minX
					b.selMaxX = d:GetAttribute("SelMaxX") or b.maxX
					b.selMinY = d:GetAttribute("SelMinY") or b.minY
					b.selMaxY = d:GetAttribute("SelMaxY") or b.maxY
					b.priority = d:GetAttribute("Priority") or 1
					table.insert(cameraZones, b)
				end
				if kind == "backdrop" then
					local p, sz = d.Position, d.Size
					local b = { minX = p.X - sz.X / 2 - 3, maxX = p.X + sz.X / 2 + 3, minY = p.Y - sz.Y / 2 - 3, maxY = p.Y + sz.Y / 2 + 3 }
					if not d:GetAttribute("NoCameraBounds") then
						table.insert(boundsList, b)
					end
					if not bounds or (b.maxX - b.minX) * (b.maxY - b.minY) > (bounds.maxX - bounds.minX) * (bounds.maxY - bounds.minY) then
						bounds = b
					end
				end
				count += 1
				if count % 60 == 0 then
					task.wait()
				end
			end
		end
	end
	buildSkyline()
	snapCamera = true
end

------------------------------------------------------------------------
-- per frame
------------------------------------------------------------------------
local cam = Vector2.new(0, 20)
local deathFocus = nil -- where the local goober died (the camera holds there)

local function step(dt)
	local t = os.clock()
	local myLevel = player:GetAttribute("InLevel") or 0
	local vp = camera.ViewportSize
	local aspect = vp.X / math.max(vp.Y, 1)

	-- levels use their own zoom; the camera stays centred on the goober the whole time
	local view = myLevel > 0 and (Style.Camera.levelViewStuds or VIEW_STUDS) or VIEW_STUDS

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		-- once dead, the body may keep falling (through acid, off a ledge): hold the
		-- camera where it happened until the respawn
		local myHum = char:FindFirstChildOfClass("Humanoid")
		local focus, v = hrp.Position, hrp.AssemblyLinearVelocity
		if myHum and myHum.Health <= 0 then
			deathFocus = deathFocus or focus
			focus, v = deathFocus, Vector3.zero
		else
			deathFocus = nil
		end
		local tx = focus.X + math.clamp(v.X * 0.2, -6, 6)
		local ty = focus.Y + 5
		-- only the lobby stops at its walls; in levels the camera keeps following
		local bounds = bounds
		local zone = nil
		if myLevel == 0 then
			-- an explicit camera zone the goober is in (highest priority wins)
			local px, py = focus.X, focus.Y
			for _, b in cameraZones do
				if px >= b.selMinX and px <= b.selMaxX and py >= b.selMinY and py <= b.selMaxY and (not zone or b.priority > zone.priority) then
					zone = b
				end
			end
		end
		if zone then
			bounds = zone
		elseif myLevel == 0 and #boundsList > 0 then
			-- the room the goober is in (or the nearest one)
			local px, py, best, bestD = focus.X, focus.Y, nil, math.huge
			for _, b in boundsList do
				local dx = math.max(b.minX - px, 0, px - b.maxX)
				local dy = math.max(b.minY - py, 0, py - b.maxY)
				local d = dx + dy
				if d < bestD then
					best, bestD = b, d
				end
			end
			bounds = best or bounds
		end
		if bounds and myLevel == 0 then
			local hh = view / 2
			local hw = hh * aspect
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
			cam = cam:Lerp(target, 1 - math.exp(-dt * Style.Camera.followSpeed))
		end
	end
	local dist = (view / 2) / math.tan(math.rad(FOV / 2))
	local look = Vector3.new(cam.X, cam.Y, 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	camera.CFrame = CFrame.lookAt(look + Vector3.new(0, dist * math.tan(math.rad(CAM_PITCH)), dist), look)
	skyPart.CFrame = CFrame.new(cam.X, cam.Y + 40, -320)

	for _, rec in dynamic do
		rec.update(rec, t, dt)
	end

	for _, plr in Players:GetPlayers() do
		local g = goobers[plr]
		if g and g.headId ~= (plr:GetAttribute("Head") or Heads.DEFAULT) then
			-- head swapped (Goob-O-Matic or closet): rebuild this goober's drawing
			local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if hrp and g.visible then
				dust(hrp.Position - Vector3.new(0, 1, 0), 5)
				sparkle(hrp.Position + Vector3.new(0, 2, 0), GOLD, 10)
			end
			g.card:Destroy()
			g.gui:Destroy()
			g.shadow:Destroy()
			g = nil
		end
		if not g then
			g = makeGoober(plr)
			goobers[plr] = g
		end
		updateGoober(g, plr, t, dt, myLevel)
	end

	for _, b in bubbles do
		b.act.Text = b.prompt.ActionText
	end
end

Players.PlayerRemoving:Connect(function(plr)
	local g = goobers[plr]
	if g then
		g.card:Destroy()
		g.gui:Destroy()
		g.shadow:Destroy()
		goobers[plr] = nil
	end
end)

Remotes:WaitForChild("PunchFx").OnClientEvent:Connect(function(pos)
	if typeof(pos) == "Vector3" then
		burst(pos, "POW!", Color3.fromRGB(255, 220, 60), 5)
		notePunch(pos)
	end
end)

workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Explosion") then
		burst(d.Position, "BOOM!", Color3.fromRGB(255, 130, 40), 12)
		sparkle(d.Position, Color3.fromRGB(255, 200, 60), 12)
	end
end)

player:GetAttributeChangedSignal("InLevel"):Connect(function()
	task.defer(buildScene)
end)

overlayGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	task.defer(buildCurtains)
end)

while overlayGui.AbsoluteSize.Y < 10 do
	task.wait()
end
buildCurtains()
buildScene()
RunService:BindToRenderStep("Renderer25D", Enum.RenderPriority.Last.Value, step)
