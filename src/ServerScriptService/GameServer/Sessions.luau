-- Sessions: level loading, shared objectives, checkpoints, results.
-- Each level has at most one live session. Everyone who enters the same level plays
-- it together (shared gems, shared exit), which is how co-op happens.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Tags = Config.Tags
local Remotes = ReplicatedStorage.Remotes

local Sessions = {}

local Data, Blocks, Interact -- injected by init

local levelsByIndex = {}
local maxLevel = 0
local sessions = {} -- [levelIndex] = session
local states = {} -- [player] = per-player state

local OPEN_COLOR = Color3.fromRGB(80, 230, 120)
local EXIT_LOCKED = Color3.fromRGB(90, 90, 100)

local function now()
	return workspace:GetServerTimeNow()
end

local function notify(player, text)
	Remotes.Notify:FireClient(player, text)
end

local function rootOf(player)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 then
		return root, hum
	end
	return nil
end

local function stateOf(player)
	local s = states[player]
	if not s then
		s = { sessionIndex = nil, resultsLevel = nil, deaths = 0, entryTime = 0, checkpoint = nil, checkpointPart = nil }
		states[player] = s
	end
	return s
end

local function collectTagged(levelFolder, tag)
	local list = {}
	for _, d in levelFolder:GetDescendants() do
		if d:IsA("BasePart") and d:HasTag(tag) then
			table.insert(list, d)
		end
	end
	return list
end

local function lobbySpawnCFrame()
	local lobby = workspace:FindFirstChild("Lobby")
	local spawn = lobby and lobby:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return spawn.CFrame + Vector3.new(0, 4, 0)
	end
	return CFrame.new(0, 10, 0)
end

local function teleportCharacter(player, cf)
	local root = rootOf(player)
	if root then
		player.Character:PivotTo(cf)
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

------------------------------------------------------------------------
-- Session objects
------------------------------------------------------------------------
local function getSession(index)
	local s = sessions[index]
	if s then
		return s
	end
	local level = levelsByIndex[index]
	if not level then
		return nil
	end
	local starts = collectTagged(level, Tags.LevelStart)
	s = {
		index = index,
		level = level,
		name = level:GetAttribute("DisplayName") or level.Name,
		players = {},
		gemParts = collectTagged(level, Tags.Gem),
		contrabandParts = collectTagged(level, Tags.Contraband),
		checkpoints = collectTagged(level, Tags.Checkpoint),
		exits = collectTagged(level, Tags.Exit),
		startCFrame = starts[1] and (CFrame.new(starts[1].Position + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, -math.pi / 2, 0))
			or CFrame.new(level:GetPivot().Position + Vector3.new(0, 10, 0)),
		collected = {},
		gemCount = 0,
		contrabandCount = 0,
		exitOpen = false,
		gemsRequired = level:GetAttribute("GemsRequired") or Config.DEFAULT_GEMS_REQUIRED,
		parTime = level:GetAttribute("ParTime") or Config.DEFAULT_PAR_TIME,
	}
	s.gemsRequired = math.min(s.gemsRequired, #s.gemParts)
	sessions[index] = s
	return s
end

local function setExitOpen(s, open)
	s.exitOpen = open
	for _, e in s.exits do
		e.Color = open and OPEN_COLOR or EXIT_LOCKED
		e.Material = open and Enum.Material.Neon or Enum.Material.SmoothPlastic
		e:SetAttribute("Open", open)
	end
end

local function resetSession(s)
	s.exiting = false
	s.collected = {}
	s.gemCount = 0
	s.contrabandCount = 0
	for _, g in s.gemParts do
		g.Transparency = g:GetAttribute("OrigTransparency") or 0
	end
	for _, g in s.contrabandParts do
		g.Transparency = g:GetAttribute("OrigTransparency") or 0
	end
	for _, cp in s.checkpoints do
		cp.Color = Color3.fromRGB(235, 235, 235)
	end
	setExitOpen(s, s.gemsRequired <= 0)
	Blocks.resetLevel(s.level)
end

local function hudFor(player)
	local st = stateOf(player)
	local s = st.sessionIndex and sessions[st.sessionIndex]
	if not s then
		return { inLevel = false }
	end
	return {
		inLevel = true,
		levelIndex = s.index,
		levelName = s.name,
		gems = s.gemCount,
		gemsRequired = s.gemsRequired,
		gemsTotal = #s.gemParts,
		contraband = s.contrabandCount,
		contrabandTotal = #s.contrabandParts,
		exitOpen = s.exitOpen,
		deaths = st.deaths,
		entryTime = st.entryTime,
	}
end

function Sessions.pushHud(player)
	Remotes.HudUpdate:FireClient(player, hudFor(player))
end

local function pushHudAll(s)
	for p in s.players do
		Sessions.pushHud(p)
	end
end

function Sessions.indexOf(player)
	local st = states[player]
	return st and st.sessionIndex
end

function Sessions.levelFolderOf(player)
	local idx = Sessions.indexOf(player)
	return idx and levelsByIndex[idx]
end

------------------------------------------------------------------------
-- Entering / leaving
------------------------------------------------------------------------
local function removeFromSession(player)
	local st = stateOf(player)
	local s = st.sessionIndex and sessions[st.sessionIndex]
	st.sessionIndex = nil
	player:SetAttribute("InLevel", 0)
	if Interact then
		Interact.clear(player)
	end
	if s then
		s.players[player] = nil
		if next(s.players) == nil then
			resetSession(s)
		else
			pushHudAll(s)
		end
	end
end

function Sessions.enter(player, index)
	local level = levelsByIndex[index]
	if not level then
		return
	end
	local data = Data.get(player)
	if data and index > data.Unlocked and not level:GetAttribute("Custom") then
		notify(player, "Locked! Finish level " .. (index - 1) .. " first.")
		return
	end
	removeFromSession(player)

	local s = getSession(index)
	if next(s.players) == nil then
		resetSession(s)
		Blocks.setRising(s.level, true)
	end
	s.players[player] = true

	local st = stateOf(player)
	st.sessionIndex = index
	st.resultsLevel = nil
	st.deaths = 0
	st.entryTime = now()
	st.checkpoint = s.startCFrame
	st.checkpointPart = nil
	player:SetAttribute("Frozen", false)
	player:SetAttribute("ProtectedUntil", now() + Config.SPAWN_PROTECTION)

	if rootOf(player) then
		teleportCharacter(player, st.checkpoint)
	else
		player:LoadCharacter()
	end
	player:SetAttribute("InLevel", index)
	notify(player, s.name)
	pushHudAll(s)
end

-- Walking in through a lobby door: the player's goober walks to the doorway while
-- the bars slide up, steps into the cell and the screen fades out (all drawn on the
-- clients from the DoorEnter / DoorX attributes); then they're taken into the level
local DOOR_WALK_TIME = 3.05
function Sessions.enterViaDoor(player, index, door)
	if player:GetAttribute("DoorEnter") or (player:GetAttribute("InLevel") or 0) ~= 0 then
		return
	end
	local level = levelsByIndex[index]
	if not level then
		return
	end
	local data = Data.get(player)
	if data and index > data.Unlocked and not level:GetAttribute("Custom") then
		Sessions.enter(player, index) -- shows the "Locked!" message
		return
	end
	player:SetAttribute("DoorX", door.Position.X)
	player:SetAttribute("DoorEnter", index)
	task.delay(DOOR_WALK_TIME, function()
		if player.Parent and player:GetAttribute("DoorEnter") == index then
			Sessions.enter(player, index)
		end
		if player.Parent then
			player:SetAttribute("DoorEnter", nil)
		end
	end)
end

function Sessions.toLobby(player)
	removeFromSession(player)
	local st = stateOf(player)
	st.resultsLevel = nil
	player:SetAttribute("Frozen", false)
	if rootOf(player) then
		teleportCharacter(player, lobbySpawnCFrame())
	else
		player:LoadCharacter()
	end
	Sessions.pushHud(player)
end

------------------------------------------------------------------------
-- Completion
------------------------------------------------------------------------
local function rankFor(s, time, deaths)
	local allGems = s.gemCount >= #s.gemParts
	if allGems and deaths == 0 and time <= s.parTime then
		return "S"
	elseif time <= s.parTime * 1.5 and deaths <= 2 then
		return "A"
	elseif time <= s.parTime * 2.5 then
		return "B"
	end
	return "C"
end

local RANK_BONUS = { S = 25, A = 15, B = 8, C = 0 }

local function completeLevel(s)
	local finished = {}
	for p in s.players do
		table.insert(finished, p)
	end
	for _, p in finished do
		local st = stateOf(p)
		local time = now() - st.entryTime
		local rank = rankFor(s, time, st.deaths)
		local coins = 10 + s.gemCount * 3 + s.contrabandCount * 15 + RANK_BONUS[rank]
		Data.addCoins(p, coins)
		if not s.level:GetAttribute("Custom") then -- custom levels never move main-game progress
			Data.unlock(p, s.index + 1)
		end
		local newBest = Data.recordResult(p, s.index, rank, time)

		s.players[p] = nil
		st.sessionIndex = nil
		st.resultsLevel = s.index
		p:SetAttribute("Frozen", true)
		Interact.clear(p)

		Remotes.LevelResults:FireClient(p, {
			levelIndex = s.index,
			levelName = s.name,
			time = time,
			parTime = s.parTime,
			deaths = st.deaths,
			gems = s.gemCount,
			gemsTotal = #s.gemParts,
			contraband = s.contrabandCount,
			contrabandTotal = #s.contrabandParts,
			rank = rank,
			coins = coins,
			newBest = newBest,
			hasNext = levelsByIndex[s.index + 1] ~= nil,
		})
		-- keep showing the level behind the results card (InLevel stays set while frozen)
	end
	resetSession(s)
end

-- Results screen buttons
function Sessions.choice(player, choice)
	local st = stateOf(player)
	local last = st.resultsLevel
	if not last then
		return
	end
	if choice == "Next" and levelsByIndex[last + 1] then
		Sessions.enter(player, last + 1)
	elseif choice == "Replay" then
		Sessions.enter(player, last)
	else
		Sessions.toLobby(player)
	end
end

------------------------------------------------------------------------
-- Per-tick objective checks (server-validated by distance)
------------------------------------------------------------------------
local function within(root, part, radius)
	local d = root.Position - part.Position
	return Vector3.new(d.X, d.Y, 0).Magnitude <= radius
end

-- taking a gem / contraband (from the tick below, or straight away when the
-- player's own client says they touched it)
local function takeGem(s, gem)
	s.collected[gem] = true
	gem.Transparency = 1
	s.gemCount += 1
	if not s.exitOpen and s.gemCount >= s.gemsRequired then
		setExitOpen(s, true)
		for q in s.players do
			notify(q, "The exit is open!")
		end
	end
	pushHudAll(s)
end
local function takeItem(s, p, item)
	s.collected[item] = true
	item.Transparency = 1
	s.contrabandCount += 1
	for q in s.players do
		notify(q, p.DisplayName .. " found contraband!")
	end
	pushHudAll(s)
end

local EXIT_WALK_TIME = 3.05 -- the walk into the exit door, before the results
local function tickSession(s)
	for p in s.players do
		if p:GetAttribute("Frozen") then
			continue
		end
		local root = rootOf(p)
		if not root then
			continue
		end
		local st = stateOf(p)

		for _, gem in s.gemParts do
			if not s.collected[gem] and within(root, gem, Config.PICKUP_RADIUS) then
				takeGem(s, gem)
			end
		end

		for _, item in s.contrabandParts do
			if not s.collected[item] and within(root, item, Config.PICKUP_RADIUS) then
				takeItem(s, p, item)
			end
		end

		for _, cp in s.checkpoints do
			if st.checkpointPart ~= cp and within(root, cp, 4) then
				st.checkpointPart = cp
				st.checkpoint = CFrame.new(cp.Position.X, cp.Position.Y - cp.Size.Y / 2 + 3.5, Config.LANE_Z)
					* CFrame.Angles(0, -math.pi / 2, 0)
				cp.Color = OPEN_COLOR
				notify(p, "Checkpoint!")
			end
		end

		if s.exitOpen and not s.exiting then
			for _, e in s.exits do
				if within(root, e, 3.2) then
					-- walk in through the exit door first (drawn on the clients, like the
					-- lobby doors), then finish the level for everyone
					s.exiting = true
					local key = "X" .. s.index
					p:SetAttribute("DoorX", e.Position.X)
					p:SetAttribute("DoorEnter", key)
					task.delay(EXIT_WALK_TIME, function()
						if s.exiting then
							s.exiting = false
							if next(s.players) then
								completeLevel(s)
							end
						end
						if p.Parent and p:GetAttribute("DoorEnter") == key then
							p:SetAttribute("DoorEnter", nil)
						end
					end)
					return
				end
			end
		end
	end
end

------------------------------------------------------------------------
-- Character lifecycle
------------------------------------------------------------------------
function Sessions.onCharacterAdded(player, character)
	local st = stateOf(player)
	local s = st.sessionIndex and sessions[st.sessionIndex]
	player:SetAttribute("ProtectedUntil", now() + Config.SPAWN_PROTECTION)
	if not s then
		if st.resultsLevel then
			-- died while looking at results: respawn in the lobby, results stay up
			player:SetAttribute("InLevel", 0)
			player:SetAttribute("Frozen", true)
		end
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root then
		return
	end
	task.defer(function()
		if st.sessionIndex == s.index and character.Parent then
			character:PivotTo(st.checkpoint)
			Blocks.lowerWater(s.level, st.checkpoint.Position.Y - 12)
		end
	end)
end

function Sessions.onDied(player)
	local st = stateOf(player)
	local s = st.sessionIndex and sessions[st.sessionIndex]
	if s then
		st.deaths += 1
		Sessions.pushHud(player)
	end
end

function Sessions.onPlayerRemoving(player)
	removeFromSession(player)
	states[player] = nil
end

------------------------------------------------------------------------
function Sessions.init(deps)
	Data, Blocks, Interact = deps.Data, deps.Blocks, deps.Interact

	for _, level in workspace:WaitForChild("Levels"):GetChildren() do
		local idx = level:GetAttribute("LevelIndex")
		if idx then
			levelsByIndex[idx] = level
			maxLevel = math.max(maxLevel, idx)
		end
	end

	-- Lobby doors: any part with a LevelIndex attribute and a ProximityPrompt
	local lobby = workspace:WaitForChild("Lobby")
	for _, d in lobby:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Parent:GetAttribute("LevelIndex") then
			local idx = d.Parent:GetAttribute("LevelIndex")
			d.Triggered:Connect(function(player)
				Sessions.enterViaDoor(player, idx, d.Parent)
			end)
		end
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 / 20 then
			return
		end
		acc = 0
		for _, s in sessions do
			if next(s.players) then
				tickSession(s)
			end
		end
	end)
end

-- the client touched a gem / contraband: take it now instead of waiting for the
-- next tick. Checked against the server's own position, with some room for lag.
function Sessions.pickup(player, part)
	local st = stateOf(player)
	local s = st.sessionIndex and sessions[st.sessionIndex]
	if not s or s.collected[part] or player:GetAttribute("Frozen") then
		return
	end
	local root = rootOf(player)
	if not root or not within(root, part, Config.PICKUP_RADIUS + 5) then
		return
	end
	if table.find(s.gemParts, part) then
		takeGem(s, part)
	elseif table.find(s.contrabandParts, part) then
		takeItem(s, player, part)
	end
end

-- adds a level built after startup (custom levels from the Level Editor)
function Sessions.registerLevel(level)
	local idx = level:GetAttribute("LevelIndex")
	if idx then
		levelsByIndex[idx] = level
	end
end

Sessions.maxLevel = function()
	return maxLevel
end

return Sessions
