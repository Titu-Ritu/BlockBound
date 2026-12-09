-- Main: server entry point. Wires the modules together and handles players.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = ReplicatedStorage.Remotes

local Data = require(script.Parent.Data)
local Blocks = require(script.Parent.Blocks)
local Sessions = require(script.Parent.Sessions)
local Interact = require(script.Parent.Interact)
local Cosmetics = require(script.Parent.Cosmetics)
local CustomLevels = require(script.Parent.CustomLevels)

workspace.Gravity = Config.GRAVITY
Players.RespawnTime = Config.RESPAWN_TIME
-- respawns are done here (not automatically) so a death in acid can wait for its animation
Players.CharacterAutoLoads = false
local CollectionService = game:GetService("CollectionService")

-- is this root in (or right on top of) a pool of acid / the rising water?
local function inLiquid(root)
	local p = root.Position
	for _, tag in { Config.Tags.Water, Config.Tags.RisingWater } do
		for _, part in CollectionService:GetTagged(tag) do
			if part:IsA("BasePart") then
				local rel = part.CFrame:PointToObjectSpace(p)
				local h = part.Size / 2
				if math.abs(rel.X) <= h.X + 1.5 and rel.Y <= h.Y + 3.5 and rel.Y >= -h.Y - 1 and math.abs(rel.Z) <= h.Z + 2 then
					return true
				end
			end
		end
	end
	return false
end

-- Collision groups: players bump into each other (stand on heads, build bridges),
-- but whoever / whatever is being carried passes through players.
pcall(function()
	PhysicsService:RegisterCollisionGroup("Players")
	PhysicsService:RegisterCollisionGroup("Carried")
end)
PhysicsService:CollisionGroupSetCollidable("Carried", "Players", false)
PhysicsService:CollisionGroupSetCollidable("Carried", "Carried", false)

Blocks.init()
Interact.init({ Sessions = Sessions })
Sessions.init({ Data = Data, Blocks = Blocks, Interact = Interact })
Cosmetics.init({ Data = Data })
CustomLevels.init({ Sessions = Sessions })

local laneAttachment = workspace:WaitForChild("LaneAnchor"):WaitForChild("LaneAttachment")

local function setupCharacter(player, character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (root and humanoid) then
		return
	end

	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Players"
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = player:GetAttribute("CarriedBy") and "Carried" or "Players"
		end
	end)

	-- 2.5D: lock the character to the lane plane
	local att = Instance.new("Attachment")
	att.Name = "LaneAttachment"
	att.Parent = root
	local plane = Instance.new("PlaneConstraint")
	plane.Name = "LanePlane"
	plane.Attachment0 = laneAttachment
	plane.Attachment1 = att
	plane.Parent = root

	humanoid.BreakJointsOnDeath = false
	humanoid.Died:Connect(function()
		local acid = inLiquid(root)
		Interact.clear(player)
		Sessions.onDied(player)
		task.delay(acid and Config.ACID_RESPAWN_TIME or Config.RESPAWN_TIME, function()
			-- (something else may already have respawned them, e.g. going back to the lobby)
			if player.Parent and player.Character == character then
				player:LoadCharacter()
			end
		end)
	end)

	Sessions.onCharacterAdded(player, character)
end

local function onPlayerAdded(player)
	player:SetAttribute("InLevel", 0)
	player:SetAttribute("Frozen", false)
	Data.load(player)
	Cosmetics.onPlayerAdded(player)
	player.CharacterAdded:Connect(function(character)
		setupCharacter(player, character)
	end)
	if player.Character then
		task.spawn(setupCharacter, player, player.Character)
	end
	Sessions.pushHud(player)
	if not player.Character then
		player:LoadCharacter()
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end

local lastAction = {}
Players.PlayerRemoving:Connect(function(player)
	Interact.clear(player)
	Sessions.onPlayerRemoving(player)
	Cosmetics.onPlayerRemoving(player)
	Data.release(player)
	lastAction[player] = nil
end)

game:BindToClose(function()
	Data.saveAll()
end)

-- Client requests. Everything is validated server-side.
Remotes.Action.OnServerEvent:Connect(function(player, action, arg)
	if type(action) ~= "string" then
		return
	end
	if action == "Push" then
		Interact.push(player, arg) -- frequent while walking into a crate, so it skips the rate limit
		return
	end
	if action == "Pickup" then
		-- touched a gem / contraband on their screen (checked in Sessions.pickup)
		if typeof(arg) == "Instance" and arg:IsA("BasePart") then
			Sessions.pickup(player, arg)
		end
		return
	end
	if action == "Passage" then
		-- a lobby doorway: walk in (DoorEnter / DoorX, drawn by every client), then come
		-- out of the doorway it pairs with
		local tp = arg
		if typeof(tp) ~= "Instance" or not tp:IsA("BasePart") or not tp:GetAttribute("Passage") or not tp:IsDescendantOf(workspace) then
			return
		end
		if player:GetAttribute("DoorEnter") or (player:GetAttribute("InLevel") or 0) ~= 0 then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local d = tp.Position - root.Position
		if Vector3.new(d.X, d.Y, 0).Magnitude > 4.5 then
			return
		end
		local key = "P" .. math.floor(tp.Position.X + 0.5)
		player:SetAttribute("DoorX", tp.Position.X)
		player:SetAttribute("DoorEnter", key)
		task.delay(2.4, function()
			if not player.Parent or player:GetAttribute("DoorEnter") ~= key then
				return
			end
			local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local pair = tp:GetAttribute("Pair")
			for _, other in workspace:GetDescendants() do
				if r and other ~= tp and other:IsA("BasePart") and other:GetAttribute("Passage") and other:GetAttribute("Pair") == pair then
					player.Character:PivotTo(CFrame.new(other.Position.X, other.Position.Y + 1, r.Position.Z) * r.CFrame.Rotation)
					r.AssemblyLinearVelocity = Vector3.zero
					break
				end
			end
			player:SetAttribute("DoorEnter", nil)
		end)
		return
	end
	local t = os.clock()
	local la = lastAction[player]
	if la and t - la < 0.05 then
		return
	end
	lastAction[player] = t

	if action == "Punch" then
		Interact.punch(player)
	elseif action == "Grab" then
		Interact.grab(player)
	elseif action == "Release" then
		Interact.release(player)
	elseif action == "Choice" and type(arg) == "string" then
		Sessions.choice(player, arg)
	elseif action == "Equip" and type(arg) == "string" then
		Cosmetics.equip(player, arg)
	elseif action == "Lobby" then
		Sessions.toLobby(player)
	elseif action == "Restart" then
		local idx = Sessions.indexOf(player)
		if idx then
			Sessions.enter(player, idx)
		end
	end
end)
