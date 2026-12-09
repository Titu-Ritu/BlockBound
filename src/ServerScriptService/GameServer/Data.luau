-- Data: persistent player progress (coins, unlocked levels, best ranks).
-- Falls back to session-only data when DataStores are unavailable (unpublished place,
-- or Studio API access disabled), so the game always runs.
local DataStoreService = game:GetService("DataStoreService")

local Data = {}

local STORE_NAME = "GooberBreakout_v1"
local RANK_ORDER = { S = 4, A = 3, B = 2, C = 1 }

local store
pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)

local profiles = {}

local function defaultData()
	return { Coins = 0, Unlocked = 1, Best = {}, Heads = { goob = true }, Equipped = "goob" }
end

function Data.load(player)
	local data
	if store then
		local ok, result = pcall(function()
			return store:GetAsync("p_" .. player.UserId)
		end)
		if ok and type(result) == "table" then
			data = result
		end
	end
	data = data or defaultData()
	data.Coins = data.Coins or 0
	data.Unlocked = data.Unlocked or 1
	data.Best = data.Best or {}
	data.Heads = data.Heads or { goob = true }
	data.Heads.goob = true
	data.Equipped = data.Equipped or "goob"
	profiles[player] = data

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.Coins
	coins.Parent = leaderstats
	leaderstats.Parent = player

	player:SetAttribute("Unlocked", data.Unlocked)
	player:SetAttribute("Coins", data.Coins)
	-- best rank per level, so the lobby doors can show stars (Best_3 = "A")
	for key, best in data.Best do
		if type(best) == "table" and best.Rank then
			player:SetAttribute("Best_" .. key, best.Rank)
		end
	end
	return data
end

function Data.get(player)
	return profiles[player]
end

function Data.addCoins(player, amount)
	local data = profiles[player]
	if not data then
		return
	end
	data.Coins += amount
	player:SetAttribute("Coins", data.Coins)
	local ls = player:FindFirstChild("leaderstats")
	if ls and ls:FindFirstChild("Coins") then
		ls.Coins.Value = data.Coins
	end
end

-- cosmetic heads (see ReplicatedStorage.Goober.Heads)
function Data.ownsHead(player, id)
	local data = profiles[player]
	return data ~= nil and data.Heads[id] == true
end

-- returns true if the head is new for this player
function Data.grantHead(player, id)
	local data = profiles[player]
	if not data then
		return false
	end
	local isNew = not data.Heads[id]
	data.Heads[id] = true
	return isNew
end

function Data.setEquipped(player, id)
	local data = profiles[player]
	if data and data.Heads[id] then
		data.Equipped = id
		return true
	end
	return false
end

function Data.unlock(player, levelIndex)
	local data = profiles[player]
	if data and levelIndex > data.Unlocked then
		data.Unlocked = levelIndex
		player:SetAttribute("Unlocked", levelIndex)
	end
end

-- Returns true when this is a new best rank or time for the level.
function Data.recordResult(player, levelIndex, rank, time)
	local data = profiles[player]
	if not data then
		return false
	end
	local key = tostring(levelIndex)
	local best = data.Best[key]
	if not best then
		data.Best[key] = { Rank = rank, Time = time }
		player:SetAttribute("Best_" .. key, rank)
		return true
	end
	local improved = false
	if RANK_ORDER[rank] > (RANK_ORDER[best.Rank] or 0) then
		best.Rank = rank
		player:SetAttribute("Best_" .. key, rank)
		improved = true
	end
	if time < (best.Time or math.huge) then
		best.Time = time
		improved = true
	end
	return improved
end

function Data.save(player)
	local data = profiles[player]
	if not (store and data) then
		return
	end
	local ok, err = pcall(function()
		store:SetAsync("p_" .. player.UserId, data)
	end)
	if not ok then
		warn("[Data] save failed:", err)
	end
end

function Data.release(player)
	Data.save(player)
	profiles[player] = nil
end

function Data.saveAll()
	for player in profiles do
		Data.save(player)
	end
end

return Data
