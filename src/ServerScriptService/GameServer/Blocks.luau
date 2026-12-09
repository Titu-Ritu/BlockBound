-- Blocks: server-side behaviour for tagged environment parts.
-- Every behaviour is driven by CollectionService tags + attributes, so a designer can
-- copy a block anywhere (or tag a new part) and it just works without new scripts.
-- Client-side feel (bounce, ice, clouds, teleporters, hazard death) lives in PlatformerController.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Tags = Config.Tags

local Blocks = {}

local function tagged(tag)
	return CollectionService:GetTagged(tag)
end

local function liveRoots()
	local list = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then
			table.insert(list, { player = p, root = root, humanoid = hum })
		end
	end
	return list
end

-- Is a point resting on top of a part (within `above` studs over its top face)?
local function isOnTop(pos, part, above)
	local rel = part.CFrame:PointToObjectSpace(pos)
	local half = part.Size / 2
	return math.abs(rel.X) <= half.X + 0.9 and rel.Y >= half.Y - 0.5 and rel.Y <= half.Y + (above or 4)
end

local function isNear(pos, part, pad)
	local rel = part.CFrame:PointToObjectSpace(pos)
	local half = part.Size / 2 + Vector3.new(pad, pad, pad)
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z + 4
end

local function anyRootNear(part, pad)
	for _, r in liveRoots() do
		if isNear(r.root.Position, part, pad) then
			return true
		end
	end
	return false
end

local function remember(part)
	if part:GetAttribute("OrigTransparency") == nil then
		part:SetAttribute("OrigTransparency", part.Transparency)
		part:SetAttribute("OrigCanCollide", part.CanCollide)
		part:SetAttribute("OrigCFrame", part.CFrame)
	end
end

local function hide(part)
	part.Transparency = 1
	part.CanCollide = false
end

local function restore(part)
	part.Transparency = part:GetAttribute("OrigTransparency") or 0
	part.CanCollide = part:GetAttribute("OrigCanCollide") ~= false
end

------------------------------------------------------------------------
-- Crumble blocks
------------------------------------------------------------------------
local function crumble(part)
	if part:GetAttribute("State") ~= "Idle" then
		return
	end
	part:SetAttribute("State", "Crumbling")
	local delayTime = part:GetAttribute("Delay") or 0.5
	local respawnTime = part:GetAttribute("RespawnTime") or 3
	local orig = part:GetAttribute("OrigTransparency") or 0
	task.spawn(function()
		local t0 = os.clock()
		local flip = false
		while os.clock() - t0 < delayTime do
			flip = not flip
			part.Transparency = flip and 0.5 or orig
			task.wait(0.08)
		end
		part.Transparency = 0.9
		part.CanCollide = false
		part:SetAttribute("State", "Gone")
		task.wait(respawnTime)
		while anyRootNear(part, 1.5) do
			task.wait(0.2)
		end
		restore(part)
		part:SetAttribute("State", "Idle")
	end)
end

------------------------------------------------------------------------
-- Breakables / TNT
------------------------------------------------------------------------
local function breakBlock(part)
	if part:GetAttribute("Broken") then
		return
	end
	part:SetAttribute("Broken", true)
	hide(part)
end

local lightTNT

local function explode(part)
	local pos = part.Position
	local radius = part:GetAttribute("Radius") or 10
	part:SetAttribute("State", "Gone")
	hide(part)

	local ex = Instance.new("Explosion")
	ex.Position = pos
	ex.BlastPressure = 0
	ex.BlastRadius = radius
	ex.DestroyJointRadiusPercent = 0
	ex.ExplosionType = Enum.ExplosionType.NoCraters
	ex.Parent = workspace

	for _, r in liveRoots() do
		if (r.root.Position - pos).Magnitude <= radius then
			r.humanoid.Health = 0
		end
	end
	for _, b in tagged(Tags.Breakable) do
		if (b.Position - pos).Magnitude <= radius + 1 then
			breakBlock(b)
		end
	end
	for _, c in tagged(Tags.Crate) do
		local offset = c.Position - pos
		if not c.Anchored and offset.Magnitude <= radius and offset.Magnitude > 0.01 then
			c.AssemblyLinearVelocity = Vector3.new(offset.Unit.X * 50, 45, 0)
		end
	end
	for _, t in tagged(Tags.TNT) do
		if t ~= part and t:GetAttribute("State") == "Idle" and (t.Position - pos).Magnitude <= radius then
			lightTNT(t, 0.15)
		end
	end

	local respawnTime = part:GetAttribute("RespawnTime") or 6
	task.delay(respawnTime, function()
		if part:GetAttribute("State") == "Gone" then
			while anyRootNear(part, 1.5) do
				task.wait(0.2)
			end
			restore(part)
			part:SetAttribute("State", "Idle")
		end
	end)
end

lightTNT = function(part, fuseOverride)
	if part:GetAttribute("State") ~= "Idle" then
		return
	end
	part:SetAttribute("State", "Lit")
	local fuse = fuseOverride or part:GetAttribute("Fuse") or 1.2
	local origColor = part.Color
	task.spawn(function()
		local t0 = os.clock()
		local flip = false
		while os.clock() - t0 < fuse do
			flip = not flip
			part.Color = flip and Color3.new(1, 1, 1) or origColor
			task.wait(0.1)
		end
		part.Color = origColor
		if part:GetAttribute("State") == "Lit" then
			explode(part)
		end
	end)
end

------------------------------------------------------------------------
-- Plates and doors
------------------------------------------------------------------------
local channelOpenUntil = {} -- [channel] = time the doors may close

local function plateIsPressed(plate)
	for _, r in liveRoots() do
		if isOnTop(r.root.Position, plate, 4.2) then
			return true
		end
	end
	for _, c in tagged(Tags.Crate) do
		if isOnTop(c.Position, plate, 3.5) then
			return true
		end
	end
	return false
end

local function updatePlatesAndDoors()
	local channelAll = {} -- [channel] = true when every plate is pressed
	for _, plate in tagged(Tags.PressurePlate) do
		local ch = plate:GetAttribute("Channel") or "A"
		local pressed = plateIsPressed(plate)
		if plate:GetAttribute("Pressed") ~= pressed then
			plate:SetAttribute("Pressed", pressed)
			plate.Transparency = pressed and 0.5 or (plate:GetAttribute("OrigTransparency") or 0)
		end
		if channelAll[ch] == nil then
			channelAll[ch] = pressed
		else
			channelAll[ch] = channelAll[ch] and pressed
		end
	end

	local now = os.clock()
	for _, door in tagged(Tags.Door) do
		local ch = door:GetAttribute("Channel") or "A"
		if channelAll[ch] then
			channelOpenUntil[ch] = now + (door:GetAttribute("HoldTime") or 0)
		end
		local open = channelAll[ch] == true or (channelOpenUntil[ch] or 0) > now
		if door:GetAttribute("Open") ~= open then
			door:SetAttribute("Open", open)
			if open then
				door.Transparency = 0.85
				door.CanCollide = false
			else
				restore(door)
			end
		end
	end
end

------------------------------------------------------------------------
-- Lasers
------------------------------------------------------------------------
local function updateLasers()
	local t = workspace:GetServerTimeNow()
	for _, laser in tagged(Tags.Laser) do
		local on = laser:GetAttribute("OnTime") or 1.5
		local off = laser:GetAttribute("OffTime") or 1.5
		local offset = laser:GetAttribute("Offset") or 0
		local active = ((t + offset) % (on + off)) < on
		if laser:GetAttribute("Active") ~= active then
			laser:SetAttribute("Active", active)
			laser.Transparency = active and 0.15 or 0.9
		end
	end
end

------------------------------------------------------------------------
-- Crates
------------------------------------------------------------------------
local laneAttachment = workspace:WaitForChild("LaneAnchor"):WaitForChild("LaneAttachment")

local function setupCrate(crate)
	remember(crate)
	-- keep crates upright: they slide and fall but never tumble or roll
	if not crate:FindFirstChild("KeepUpright") then
		local upAtt = crate:FindFirstChild("LaneAttachment") or Instance.new("Attachment")
		upAtt.Name = "LaneAttachment"
		upAtt.Parent = crate
		local up = Instance.new("AlignOrientation")
		up.Name = "KeepUpright"
		up.Mode = Enum.OrientationAlignmentMode.OneAttachment
		up.Attachment0 = upAtt
		up.RigidityEnabled = true
		up.CFrame = CFrame.new()
		up.Parent = crate
	end
	if crate:FindFirstChild("LanePlane") then
		return
	end
	local att = crate:FindFirstChild("LaneAttachment") or Instance.new("Attachment")
	att.Name = "LaneAttachment"
	att.Parent = crate
	local plane = Instance.new("PlaneConstraint")
	plane.Name = "LanePlane"
	plane.Attachment0 = laneAttachment
	plane.Attachment1 = att
	plane.Parent = crate
	if not crate.Anchored then
		pcall(function()
			crate:SetNetworkOwner(nil)
		end)
	end
end

function Blocks.resetCrate(crate)
	if crate:GetAttribute("CarriedBy") then
		return
	end
	local cf = crate:GetAttribute("OrigCFrame")
	if cf then
		crate.Anchored = false
		crate.AssemblyLinearVelocity = Vector3.zero
		crate.AssemblyAngularVelocity = Vector3.zero
		crate.CFrame = CFrame.new(cf.Position)
		pcall(function()
			crate:SetNetworkOwner(nil)
		end)
	end
end

local function updateCrates()
	for _, crate in tagged(Tags.Crate) do
		if not crate.Anchored and crate.Position.Y < -40 then
			Blocks.resetCrate(crate)
		end
	end
end

------------------------------------------------------------------------
-- Rising water (finale)
------------------------------------------------------------------------
local risingState = {} -- [part] = { active = bool, startedAt = time }

local function setWaterTop(part, top)
	local cf = part.CFrame
	part.CFrame = CFrame.new(cf.X, top - part.Size.Y / 2, cf.Z)
end

local function waterTop(part)
	return part.Position.Y + part.Size.Y / 2
end

local function updateRising(dt)
	local now = os.clock()
	for part, st in risingState do
		if st.active and part.Parent and now - st.startedAt >= (part:GetAttribute("Delay") or 3) then
			local maxTop = part:GetAttribute("MaxTop") or math.huge
			local top = waterTop(part)
			if top < maxTop then
				setWaterTop(part, math.min(maxTop, top + (part:GetAttribute("Speed") or 2) * dt))
			end
		end
	end
end

local function risingIn(levelFolder)
	local list = {}
	for _, part in tagged(Tags.RisingWater) do
		if part:IsDescendantOf(levelFolder) then
			table.insert(list, part)
		end
	end
	return list
end

function Blocks.setRising(levelFolder, active)
	for _, part in risingIn(levelFolder) do
		risingState[part] = { active = active, startedAt = os.clock() }
		if not active then
			setWaterTop(part, part:GetAttribute("StartTop") or waterTop(part))
		end
	end
end

-- Pull the flood back down below a respawn point so nobody respawns underwater.
function Blocks.lowerWater(levelFolder, y)
	for _, part in risingIn(levelFolder) do
		local startTop = part:GetAttribute("StartTop") or -10
		local target = math.max(startTop, y)
		if waterTop(part) > target then
			setWaterTop(part, target)
		end
		local st = risingState[part]
		if st then
			st.startedAt = os.clock() -- grace period before it starts rising again
		end
	end
end

------------------------------------------------------------------------
-- Reset a whole level to its authored state
------------------------------------------------------------------------
function Blocks.resetLevel(levelFolder)
	for _, d in levelFolder:GetDescendants() do
		if d:IsA("BasePart") then
			if d:HasTag(Tags.Crate) then
				Blocks.resetCrate(d)
			elseif d:HasTag(Tags.Breakable) then
				d:SetAttribute("Broken", false)
				restore(d)
			elseif d:HasTag(Tags.TNT) then
				d:SetAttribute("State", "Idle")
				restore(d)
			end
		end
	end
	Blocks.setRising(levelFolder, false)
end

------------------------------------------------------------------------
-- Touch-style triggers (crumble, TNT) checked by proximity
------------------------------------------------------------------------
local function updateTriggers()
	local roots = liveRoots()
	if #roots == 0 then
		return
	end
	for _, part in tagged(Tags.Crumble) do
		if part:GetAttribute("State") == "Idle" then
			for _, r in roots do
				if isOnTop(r.root.Position, part, 3.6) then
					crumble(part)
					break
				end
			end
		end
	end
	for _, part in tagged(Tags.TNT) do
		if part:GetAttribute("State") == "Idle" then
			for _, r in roots do
				if isNear(r.root.Position, part, 2.4) then
					lightTNT(part)
					break
				end
			end
		end
	end
end

------------------------------------------------------------------------
local function initPart(part, tag)
	if not part:IsA("BasePart") then
		return
	end
	remember(part)
	if tag == Tags.Crumble or tag == Tags.TNT then
		part:SetAttribute("State", "Idle")
	elseif tag == Tags.Conveyor then
		part.AssemblyLinearVelocity = Vector3.new(part:GetAttribute("Speed") or 12, 0, 0)
	elseif tag == Tags.Crate then
		setupCrate(part)
	elseif tag == Tags.RisingWater then
		if part:GetAttribute("StartTop") == nil then
			part:SetAttribute("StartTop", waterTop(part))
		end
		risingState[part] = { active = false, startedAt = 0 }
	end
end

function Blocks.init()
	for _, tag in Tags do
		for _, part in tagged(tag) do
			initPart(part, tag)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
			initPart(part, tag)
		end)
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		updateLasers()
		updateRising(dt)
		acc += dt
		if acc >= 1 / 15 then
			acc = 0
			updateTriggers()
			updatePlatesAndDoors()
			updateCrates()
		end
	end)
end

Blocks.isOnTop = isOnTop
Blocks.isNear = isNear

return Blocks
