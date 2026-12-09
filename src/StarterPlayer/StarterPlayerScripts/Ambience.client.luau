-- Ambience: small moments of life and light.
--  * a red alarm tint that pulses with the siren when a checkpoint is claimed
--  * a warm glow spilling out of the cafeteria entrance
--  * puffs of steam leaking from the lobby pipes
--  * a fly buzzing round the snack machine
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local player = Players.LocalPlayer
local INK = Color3.fromRGB(28, 20, 40)

local function new(cls, props, parent)
	local x = Instance.new(cls)
	for k, v in props or {} do
		x[k] = v
	end
	if parent then
		x.Parent = parent
	end
	return x
end
local function round(f)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, f)
end

local stage = new("Folder", { Name = "AmbienceStage" }, workspace)
-- a flat see-through card facing the camera, drawn on with a SurfaceGui
local function card(name, cf, w, h)
	local p = new("Part", { Name = name, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.new(w, h, 0.05), CFrame = cf }, stage)
	local g = new("SurfaceGui", { Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 20, LightInfluence = 0, AlwaysOnTop = false }, p)
	g.Adornee = p
	return p, g
end

local function inMyArea(inst)
	local idx = player:GetAttribute("InLevel") or 0
	if idx == 0 then
		local lobby = workspace:FindFirstChild("Lobby")
		return lobby ~= nil and inst:IsDescendantOf(lobby)
	end
	local levels = workspace:FindFirstChild("Levels")
	local lvl = levels and levels:FindFirstChild(string.format("Level%02d", idx))
	return lvl ~= nil and inst:IsDescendantOf(lvl)
end

------------------------------------------------------------------------
-- alarm: the screen edges flash red three times with the siren
------------------------------------------------------------------------
local alarmGui = new("ScreenGui", { Name = "AlarmTint", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))
local tint = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 30, 40), BackgroundTransparency = 1, BorderSizePixel = 0 }, alarmGui)
-- strongest at the edges, clear in the middle (a vignette)
local vig = new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.22, 0.75), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(0.78, 0.75), NumberSequenceKeypoint.new(1, 0) }) }, tint)
local alarmToken = 0
local function alarm()
	alarmToken += 1
	local my = alarmToken
	task.spawn(function()
		for k = 1, 3 do
			if my ~= alarmToken then
				return
			end
			local peak = 0.55 + k * 0.12 -- each flash a little fainter
			TweenService:Create(tint, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = peak }):Play()
			task.wait(0.3)
			TweenService:Create(tint, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
			task.wait(0.8)
		end
	end)
end
local function watchCheckpoint(part)
	if not part:IsA("BasePart") then
		return
	end
	local function claimed()
		local c = part.Color
		return not (c.R > 0.85 and c.G > 0.85 and c.B > 0.85)
	end
	local was = claimed()
	part:GetPropertyChangedSignal("Color"):Connect(function()
		local now = claimed()
		if now and not was and inMyArea(part) then
			alarm()
		end
		was = now
	end)
end
for _, p in CollectionService:GetTagged("Checkpoint") do
	watchCheckpoint(p)
end
CollectionService:GetInstanceAddedSignal("Checkpoint"):Connect(watchCheckpoint)

------------------------------------------------------------------------
-- lobby props, found by their Prop attribute
------------------------------------------------------------------------
local function propsOf(kind)
	local list = {}
	local lobby = workspace:WaitForChild("Lobby", 30)
	if lobby then
		for _, d in lobby:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Prop") == kind then
				table.insert(list, d)
			end
		end
	end
	return list
end
local updates = {}

-- cafeteria: a warm glow from the doorway that gently breathes
for _, e in propsOf("cafeEntrance") do
	local p, sz = e.Position, e.Size
	local _, g = card("CafeGlow", CFrame.new(p.X, p.Y - sz.Y / 2 + sz.Y * 0.45, p.Z + 0.4), sz.X * 1.8, sz.Y * 1.1)
	-- soft in every direction: a stack of faint ellipses, each smaller one adding a little more light
	local rings = {}
	for k = 1, 14 do
		local sc = 1 - (k - 1) * 0.06
		local r = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(sc, sc), BackgroundColor3 = Color3.fromRGB(255, 190, 110), BackgroundTransparency = 0.988, BorderSizePixel = 0 }, g)
		round(r)
		rings[k] = r
	end
	-- and a pool of light on the floor in front of it
	local _, fg = card("CafeFloorLight", CFrame.new(p.X, p.Y - sz.Y / 2 + 0.4, p.Z + 0.5), sz.X * 1.5, 0.8)
	local pool = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 200, 120), BorderSizePixel = 0 }, fg)
	round(pool)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) }) }, pool)
	table.insert(updates, function(t)
		local k = 0.5 + 0.5 * math.sin(t * 1.3)
		for _, r in rings do
			r.BackgroundTransparency = 0.989 - 0.004 * k
		end
	end)
end

-- pipes: every so often a little burst of steam puffs out of a joint and drifts up
local rng = Random.new()
for _, pipe in propsOf("pipes") do
	local p, sz = pipe.Position, pipe.Size
	local vents = {}
	for x = p.X - sz.X / 2 + 18, p.X + sz.X / 2 - 10, 46 do
		local _, g = card("Steam", CFrame.new(x, p.Y + 3.5, p.Z + 0.15), 6, 8)
		local puffs = {}
		for i = 1, 6 do
			local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(235, 235, 245), BackgroundTransparency = 1, BorderSizePixel = 0 }, g)
			round(f)
			puffs[i] = { f = f, born = -99, dx = 0 }
		end
		table.insert(vents, { puffs = puffs, nextAt = rng:NextNumber(1, 8), i = 0 })
	end
	table.insert(updates, function(t)
		for _, v in vents do
			if t >= v.nextAt then
				-- a burst: three puffs, quickly one after another
				for k = 0, 2 do
					v.i = v.i % #v.puffs + 1
					local pf = v.puffs[v.i]
					pf.born = t + k * 0.12
					pf.dx = rng:NextNumber(-0.12, 0.12)
				end
				v.nextAt = t + rng:NextNumber(4, 10)
			end
			for _, pf in v.puffs do
				local a = t - pf.born
				if a < 0 or a > 1.6 then
					pf.f.BackgroundTransparency = 1
				else
					local u = a / 1.6
					local d = 20 + 70 * u
					pf.f.Size = UDim2.fromOffset(d, d)
					pf.f.Position = UDim2.fromScale(0.5 + pf.dx + math.sin(a * 4) * 0.03, 0.95 - 0.75 * u)
					pf.f.BackgroundTransparency = 0.45 + 0.55 * u
				end
			end
		end
	end)
end

-- snack machine: a fly zipping round it in loops, with a blur of wings
for _, m in propsOf("vending") do
	local p, sz = m.Position, m.Size
	local _, g = card("Fly", CFrame.new(p.X, p.Y, p.Z + 0.2), sz.X + 4, sz.Y + 2)
	local fly = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 2 }, g)
	round(fly)
	local wings = {}
	for s = -1, 1, 2 do
		local w = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, s * 3, 0, 1), Size = UDim2.fromOffset(7, 8), BackgroundColor3 = Color3.fromRGB(210, 225, 255), BackgroundTransparency = 0.35, BorderSizePixel = 0, Rotation = s * 30, ZIndex = 1 }, fly)
		round(w)
		new("UIStroke", { Thickness = 1, Color = INK, Transparency = 0.4 }, w)
		table.insert(wings, w)
	end
	local seed = rng:NextNumber(0, 10)
	table.insert(updates, function(t)
		local tt = t + seed
		-- wandering loops over the top half of the machine, with sudden darts
		local x = 0.5 + 0.38 * math.sin(tt * 1.7) * math.cos(tt * 0.45) + 0.05 * math.sin(tt * 9)
		local y = 0.3 + 0.16 * math.sin(tt * 2.6 + 1) + 0.04 * math.cos(tt * 11)
		fly.Position = UDim2.fromScale(x, y)
		local flap = (math.floor(t * 30) % 2 == 0) and 1 or 0.55
		for _, w in wings do
			w.Size = UDim2.fromOffset(7, 8 * flap)
		end
	end)
end

RunService.RenderStepped:Connect(function()
	-- only bother while in the lobby
	if (player:GetAttribute("InLevel") or 0) ~= 0 then
		return
	end
	local t = os.clock()
	for _, fn in updates do
		fn(t)
	end
end)
