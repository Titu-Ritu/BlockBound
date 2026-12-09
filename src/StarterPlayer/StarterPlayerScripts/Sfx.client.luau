-- Sfx: the game's sound effects. Everything is picked up by watching what happens
-- (your own goober's movement, gems and contraband being taken, checkpoints being
-- reached, doors, dying, the results card), so no other script needs to call it.
-- Music lives in the Music script.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer

-- name = { sound id, volume, pitch, random pitch spread }
local SOUNDS = {
	step = { 87061775498714, 0.05, 1.1, 0.12 },
	step2 = { 140594308250996, 0.05, 1.1, 0.12 },
	jump = { 133564751966469, 0.06, 1, 0.06 },
	double = { 133564751966469, 0.06, 1.25, 0.06 },
	land = { 9113480917, 0.4, 1.15, 0.08 },
	boing = { 2772396665, 0.45, 1, 0.05 },
	gem = { 9116394545, 0.6, 1.1, 0 },
	coin = { 91478228840490, 0.55, 1, 0.05 },
	cell = { 9114885622, 0.45, 1, 0 },
	sizzle = { 9119165650, 0.6, 1, 0.05 },
	thud = { 9113480915, 0.55, 0.9, 0.05 },
	siren = { 129496339606661, 0.3, 1, 0 },
	finish = { 1840076509, 0.6, 1, 0 },
}

local folder = Instance.new("Folder")
folder.Name = "GooberSfx"
folder.Parent = SoundService
local templates = {}
for name, def in SOUNDS do
	local snd = Instance.new("Sound")
	snd.Name = name
	snd.SoundId = "rbxassetid://" .. def[1]
	snd.Volume = def[2]
	snd.Parent = folder
	templates[name] = snd
end
task.spawn(function()
	game:GetService("ContentProvider"):PreloadAsync(folder:GetChildren())
end)

local rng = Random.new()
local function play(name, volumeScale)
	local def, tpl = SOUNDS[name], templates[name]
	if not tpl then
		return
	end
	local snd = tpl:Clone()
	snd.Volume = def[2] * (volumeScale or 1)
	snd.PlaybackSpeed = def[3] + rng:NextNumber(-def[4], def[4])
	snd.Parent = folder
	snd:Play()
	Debris:AddItem(snd, snd.TimeLength > 0 and snd.TimeLength / snd.PlaybackSpeed + 0.2 or 4)
end

-- only things in the level you're in (or the lobby) make sound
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
-- your own goober: footsteps, jumps, double jumps, bounce pads, landings
------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local state = { vy = 0, ground = true, minVy = 0, stepDist = 0, stepAlt = false, floor = nil, airT = 0 }

RunService.Heartbeat:Connect(function(dt)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) or hum.Health <= 0 then
		return
	end
	if player:GetAttribute("Frozen") then
		return
	end
	rayParams.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -4.2, 0), rayParams)
	local ground = hit ~= nil and hit.Instance.CanCollide
	local v = hrp.AssemblyLinearVelocity
	local pvy = state.vy

	if not ground then
		state.airT += dt
		state.minVy = math.min(state.minVy, v.Y)
	end
	-- jumping: suddenly going up fast
	if v.Y > 30 and v.Y - pvy > 25 then
		local wasBounce = state.floor and state.floor.Parent and CollectionService:HasTag(state.floor, "Bounce")
		if wasBounce and state.airT < 0.2 then
			play("boing")
		elseif state.airT > 0.12 and not state.ground then
			play("double")
		else
			play("jump")
		end
	end
	-- landing after a fall
	if ground and not state.ground and state.minVy < -35 then
		play("land", math.clamp(-state.minVy / 90, 0.45, 1.2))
		state.stepDist = 0
	end
	if ground then
		state.airT = 0
		state.minVy = 0
		state.floor = hit.Instance
		-- footsteps, by distance run
		local speed = math.abs(v.X)
		if speed > 6 then
			state.stepDist += speed * dt
			if state.stepDist > 2.6 then
				state.stepDist = 0
				state.stepAlt = not state.stepAlt
				play(state.stepAlt and "step" or "step2", math.clamp(speed / 28, 0.5, 1))
			end
		else
			state.stepDist = 1.6 -- the first step comes quickly
		end
	end
	state.ground = ground
	state.vy = v.Y
end)

------------------------------------------------------------------------
-- gems and contraband being taken, checkpoints being reached
------------------------------------------------------------------------
local function watchPickup(part, name)
	if not part:IsA("BasePart") then
		return
	end
	local function visible()
		return part.Transparency < 0.95 and not part:GetAttribute("LocalGot")
	end
	local shown = visible()
	local function check()
		local vis = visible()
		if shown and not vis and inMyArea(part) then
			play(name)
		end
		shown = vis
	end
	part:GetPropertyChangedSignal("Transparency"):Connect(check)
	part:GetAttributeChangedSignal("LocalGot"):Connect(check)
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
			play("siren")
			task.delay(1.1, play, "siren", 0.8)
			task.delay(2.2, play, "siren", 0.6)
		end
		was = now
	end)
end
for tag, fn in { Gem = function(p) watchPickup(p, "gem") end, Contraband = function(p) watchPickup(p, "coin") end, Checkpoint = watchCheckpoint } do
	for _, p in CollectionService:GetTagged(tag) do
		fn(p)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(fn)
end

------------------------------------------------------------------------
-- doors: the cell bars clank as you go in (level doors and level exits)
------------------------------------------------------------------------
player:GetAttributeChangedSignal("DoorEnter"):Connect(function()
	local key = player:GetAttribute("DoorEnter")
	if type(key) == "number" or (type(key) == "string" and key:sub(1, 1) == "X") then
		play("cell")
	end
end)

------------------------------------------------------------------------
-- dying: a sizzle in acid / rising water, a thud otherwise
------------------------------------------------------------------------
local function inLiquid(pos)
	for _, tag in { "Water", "RisingWater" } do
		for _, w in CollectionService:GetTagged(tag) do
			if w:IsA("BasePart") then
				local lp = w.CFrame:PointToObjectSpace(pos)
				local h = w.Size / 2 + Vector3.new(1, 3, 3)
				if math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y and math.abs(lp.Z) < h.Z then
					return true
				end
			end
		end
	end
	return false
end
local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	if not (hum and hrp) then
		return
	end
	state.ground, state.vy, state.minVy, state.airT = true, 0, 0, 0
	hum.Died:Connect(function()
		play(inLiquid(hrp.Position) and "sizzle" or "thud")
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

------------------------------------------------------------------------
-- finishing a level: a little sting when the results card comes up
------------------------------------------------------------------------
local function watchResults(f)
	if f.Name == "Results" and f:IsA("GuiObject") then
		f:GetPropertyChangedSignal("Visible"):Connect(function()
			if f.Visible then
				play("finish")
			end
		end)
	end
end
local pg = player:WaitForChild("PlayerGui")
for _, d in pg:GetDescendants() do
	watchResults(d)
end
pg.DescendantAdded:Connect(watchResults)
