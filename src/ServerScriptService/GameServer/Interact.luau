-- Interact: grabbing, carrying, throwing and punching.
-- The server decides who hits / grabs whom; the affected player's own client applies
-- the resulting velocity (it simulates its own character), via the Launch remote.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage.Remotes

local Interact = {}

local Sessions -- injected

local carrying = {} -- [carrier] = { kind = "player", target = Player } | { kind = "crate", part = BasePart }
local carriedBy = {} -- [target player] = carrier player
local lastPunch = {}

local CARRY_HEIGHT = 5.2

local function now()
	return workspace:GetServerTimeNow()
end

local function rootOf(player)
	local c = player and player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 then
		return root, hum
	end
	return nil
end

local function facing(root)
	return root.CFrame.LookVector.X >= 0 and 1 or -1
end

local function isProtected(player)
	return (player:GetAttribute("ProtectedUntil") or 0) > now()
end

local function setGroup(character, group)
	if not character then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function launch(player, velocity, lockTime)
	Remotes.Launch:FireClient(player, velocity, lockTime)
end

local function sameLevel(a, b)
	local ia = Sessions.indexOf(a)
	return ia ~= nil and ia == Sessions.indexOf(b)
end

------------------------------------------------------------------------
-- Releasing
------------------------------------------------------------------------
local function freeTarget(target, velocity, lockTime)
	local carrier = carriedBy[target]
	carriedBy[target] = nil
	if carrier and carrying[carrier] and carrying[carrier].target == target then
		carrying[carrier] = nil
		carrier:SetAttribute("Carrying", nil)
	end
	target:SetAttribute("CarriedBy", nil)
	if velocity then
		launch(target, velocity, lockTime or 0.2)
	end
	local character = target.Character
	task.delay(0.35, function()
		if target.Character == character and not carriedBy[target] then
			setGroup(character, "Players")
		end
	end)
end

local function dropCrate(carrier, velocity)
	local c = carrying[carrier]
	if not (c and c.kind == "crate") then
		return
	end
	carrying[carrier] = nil
	carrier:SetAttribute("Carrying", nil)
	local crate = c.part
	crate:SetAttribute("CarriedBy", nil)
	crate.Anchored = false
	crate.CanCollide = true
	crate.CollisionGroup = "Default"
	pcall(function()
		crate:SetNetworkOwner(nil)
	end)
	crate.AssemblyLinearVelocity = velocity or Vector3.zero
	crate.AssemblyAngularVelocity = Vector3.zero
end

-- Drop whatever this player holds, and free them if they are being held.
function Interact.clear(player)
	local c = carrying[player]
	if c then
		if c.kind == "player" then
			freeTarget(c.target, Vector3.new(0, 30, 0), 0.1)
		else
			dropCrate(player)
		end
	end
	if carriedBy[player] then
		freeTarget(player, nil)
	end
	carrying[player] = nil
	player:SetAttribute("Carrying", nil)
	player:SetAttribute("CarriedBy", nil)
end

------------------------------------------------------------------------
-- Grab / throw
------------------------------------------------------------------------
local function throw(player)
	local c = carrying[player]
	local root = rootOf(player)
	if not (c and root) then
		return
	end
	local dir = facing(root)
	local carrierVel = root.AssemblyLinearVelocity
	local vel = Vector3.new(dir * Config.THROW_VELOCITY.X + carrierVel.X * 0.3, Config.THROW_VELOCITY.Y, 0)
	if c.kind == "player" then
		freeTarget(c.target, vel, Config.THROW_LOCK)
	else
		dropCrate(player, vel * 0.75)
	end
end

function Interact.grab(player)
	if carrying[player] then
		throw(player)
		return
	end
	if carriedBy[player] or player:GetAttribute("Frozen") then
		return
	end
	local root = rootOf(player)
	local level = Sessions.levelFolderOf(player)
	if not (root and level) then
		return
	end

	-- nearest teammate first
	local best, bestDist = nil, Config.GRAB_RANGE
	for _, other in Players:GetPlayers() do
		if other ~= player and sameLevel(player, other) and not carriedBy[other] and not carrying[other]
			and not isProtected(other) and not other:GetAttribute("Frozen") then
			local oroot = rootOf(other)
			if oroot then
				local d = (oroot.Position - root.Position).Magnitude
				if d <= bestDist then
					best, bestDist = other, d
				end
			end
		end
	end
	if best then
		carrying[player] = { kind = "player", target = best }
		carriedBy[best] = player
		player:SetAttribute("Carrying", best.UserId)
		best:SetAttribute("CarriedBy", player.UserId)
		setGroup(best.Character, "Carried")
		return
	end

	-- otherwise the nearest crate in this level
	local crate, crateDist = nil, Config.GRAB_RANGE
	for _, c in CollectionService:GetTagged(Config.Tags.Crate) do
		if c:IsDescendantOf(level) and not c:GetAttribute("CarriedBy") then
			local d = (c.Position - root.Position).Magnitude
			if d <= crateDist then
				crate, crateDist = c, d
			end
		end
	end
	if crate then
		carrying[player] = { kind = "crate", part = crate }
		player:SetAttribute("Carrying", -1)
		crate:SetAttribute("CarriedBy", player.UserId)
		crate.Anchored = true
		crate.CanCollide = false
		crate.CollisionGroup = "Carried"
	end
end

-- Walking into a crate shoves it. The client reports which way it is pushing
-- (a few times a second while it does); the crate is kept moving at PUSH_SPEED
-- until the reports stop.
local pushing = {} -- [crate] = { dir = 1 | -1, untilT = time }
local pushers = {} -- [player] = until time; shown to everyone as the Pushing attribute
function Interact.push(player, dir)
	if dir ~= 1 and dir ~= -1 then
		return
	end
	if carrying[player] or carriedBy[player] or player:GetAttribute("Frozen") then
		return
	end
	local root = rootOf(player)
	local level = Sessions.levelFolderOf(player)
	if not (root and level) then
		return
	end
	for _, c in CollectionService:GetTagged(Config.Tags.Crate) do
		if c:IsDescendantOf(level) and not c.Anchored and not c:GetAttribute("CarriedBy") then
			local off = c.Position - root.Position
			if math.sign(off.X) == dir and math.abs(off.X) <= c.Size.X / 2 + 2.6 and math.abs(off.Y) <= c.Size.Y / 2 + 1.6 then
				pushing[c] = { dir = dir, untilT = now() + 0.25 }
				pushers[player] = now() + 0.25
				if not player:GetAttribute("Pushing") then
					player:SetAttribute("Pushing", true)
				end
				return
			end
		end
	end
end

game:GetService("RunService").Heartbeat:Connect(function()
	local t = now()
	for pl, u in pushers do
		if t > u or not pl.Parent then
			pushers[pl] = nil
			if pl.Parent then
				pl:SetAttribute("Pushing", nil)
			end
		end
	end
	for c, p in pushing do
		if t > p.untilT or not c.Parent or c.Anchored or c:GetAttribute("CarriedBy") then
			pushing[c] = nil
		else
			local v = c.AssemblyLinearVelocity
			c.AssemblyLinearVelocity = Vector3.new(p.dir * Config.PUSH_SPEED, v.Y, 0)
		end
	end
end)

-- The carried player wriggles free (pressing jump while held).
function Interact.release(player)
	if carriedBy[player] then
		freeTarget(player, Vector3.new(0, 40, 0), 0.1)
	end
end

------------------------------------------------------------------------
-- Punch
------------------------------------------------------------------------
function Interact.punch(player)
	local t = now()
	if (lastPunch[player] or 0) + Config.PUNCH_COOLDOWN > t then
		return
	end
	lastPunch[player] = t
	if carriedBy[player] or player:GetAttribute("Frozen") then
		return
	end
	local root = rootOf(player)
	local level = Sessions.levelFolderOf(player)
	if not (root and level) then
		return
	end
	if carrying[player] then
		throw(player)
		return
	end

	local dir = facing(root)
	local origin = root.Position
	local function inBox(pos)
		local rel = pos - origin
		local forward = rel.X * dir
		return forward >= -1 and forward <= Config.PUNCH_RANGE and math.abs(rel.Y) <= 4.5
	end

	for _, other in Players:GetPlayers() do
		if other ~= player and sameLevel(player, other) and not isProtected(other) then
			local oroot = rootOf(other)
			if oroot and inBox(oroot.Position) then
				local vel = Vector3.new(dir * Config.PUNCH_KNOCKBACK.X, Config.PUNCH_KNOCKBACK.Y, 0)
				if carriedBy[other] then
					freeTarget(other, vel, Config.STUN_TIME)
				else
					if carrying[other] then
						Interact.clear(other)
					end
					launch(other, vel, Config.STUN_TIME)
				end
			end
		end
	end

	for _, crate in CollectionService:GetTagged(Config.Tags.Crate) do
		if crate:IsDescendantOf(level) and not crate.Anchored and inBox(crate.Position) then
			crate.AssemblyLinearVelocity = Vector3.new(dir * 38, 22, 0)
		end
	end

	Remotes.PunchFx:FireAllClients(origin + Vector3.new(dir * 3, 0.5, 0))
end

------------------------------------------------------------------------
function Interact.init(deps)
	Sessions = deps.Sessions

	RunService.Heartbeat:Connect(function()
		for carrier, c in carrying do
			local root = rootOf(carrier)
			if c.kind == "crate" then
				if root and c.part.Parent then
					c.part.CFrame = CFrame.new(root.Position + Vector3.new(0, CARRY_HEIGHT - 0.6, 0))
				else
					dropCrate(carrier)
				end
			elseif c.kind == "player" then
				if not (root and rootOf(c.target)) then
					freeTarget(c.target, nil)
					carrying[carrier] = nil
					carrier:SetAttribute("Carrying", nil)
				end
			end
		end
	end)
end

return Interact
