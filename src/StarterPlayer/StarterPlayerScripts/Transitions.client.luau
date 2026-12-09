-- Transitions: an iris wipe (a black circle closing in on your goober, then opening
-- again around it) for respawning after a death and for going between the lobby and
-- a level without a door (doors have their own fade, in DoorFx).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "IrisWipe"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 25
gui.Parent = player:WaitForChild("PlayerGui")
-- a see-through circle with a huge black outline: everything outside it is black
local hole = Instance.new("Frame")
hole.AnchorPoint = Vector2.new(0.5, 0.5)
hole.BackgroundTransparency = 1
hole.Visible = false
hole.Parent = gui
Instance.new("UICorner", hole).CornerRadius = UDim.new(0.5, 0)
local ring = Instance.new("UIStroke")
ring.Thickness = 4000
ring.Color = Color3.new(0, 0, 0)
ring.Parent = hole

local radius, target, speed, centerFn = 2000, 2000, 0, nil
local BIG = 2000

local function screenPos(worldPos)
	local cam = workspace.CurrentCamera
	if not (cam and worldPos) then
		return gui.AbsoluteSize / 2
	end
	local p = cam:WorldToViewportPoint(worldPos)
	local size = gui.AbsoluteSize
	return Vector2.new(math.clamp(p.X, 0, size.X), math.clamp(p.Y, 0, size.Y))
end
local function myPos()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position
end

-- close: shrink to nothing over dur; open: grow from nothing over dur
local function close(dur, at)
	centerFn = at or myPos
	target, speed = 0, BIG / dur
	if radius >= BIG then
		radius = math.max(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) * 0.8
	end
end
local function open(dur)
	centerFn = myPos
	radius = 0
	target, speed = BIG, BIG / dur
end

RunService.RenderStepped:Connect(function(dt)
	if radius < target then
		-- opening: speeds up as it goes
		radius = math.min(target, radius + speed * dt * (0.25 + radius / 600))
	elseif radius > target then
		radius = math.max(target, radius - speed * dt * 0.6)
	end
	local showing = radius < BIG
	hole.Visible = showing
	if showing then
		local c = screenPos(centerFn and centerFn() or nil)
		hole.Position = UDim2.fromOffset(c.X, c.Y)
		hole.Size = UDim2.fromOffset(math.max(2, radius * 2), math.max(2, radius * 2)) -- (never 0: the outline needs something to go round)
	end
end)

-- dying: the iris closes on the body just before the respawn, and opens on the new goober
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
local waitingRespawn = false
local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	if waitingRespawn then
		waitingRespawn = false
		task.wait(0.12) -- let the camera find the new goober
		open(0.5)
	end
	if not (hum and hrp) then
		return
	end
	hum.Died:Connect(function()
		local at = hrp.Position
		local delayT = inLiquid(at) and (Config.ACID_RESPAWN_TIME or 2.6) or (Config.RESPAWN_TIME or 1)
		waitingRespawn = true
		task.delay(math.max(0.05, delayT - 0.45), function()
			if waitingRespawn then
				close(0.4, function()
					return at
				end)
			end
		end)
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- going between the lobby and a level without a door: open up on the new place
local lastDoor = 0
player:GetAttributeChangedSignal("DoorEnter"):Connect(function()
	lastDoor = os.clock()
end)
player:GetAttributeChangedSignal("InLevel"):Connect(function()
	if player:GetAttribute("DoorEnter") or os.clock() - lastDoor < 1.5 or waitingRespawn then
		return -- a door's own fade (or the respawn) covers this
	end
	radius = 0
	task.wait(0.15)
	open(0.55)
end)
