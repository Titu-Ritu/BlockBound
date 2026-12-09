--[[
	CustomLevels: levels built in the Level Editor place (same experience).

	The editor saves to DataStore "GooberCustomLevels_v1":
	  "Index"      -> { { id, name, width, height, published, updated }, ... }
	  "Level_<id>" -> { name, width, height, gemsRequired, parTime, published, rows = { top row ... floor row } }
	Every level switched to "In game" (published) is built at server start with
	LevelBuilder.buildFromDef as level 51, 52, ... They're always open, don't change
	main-game progress, and are reached through the "Inmate levels" door upstairs.
]]
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Remotes = ReplicatedStorage.Remotes
local Builder = require(ServerStorage.LevelTools.LevelBuilder)

local STORE_NAME = "GooberCustomLevels_v1"
local BASE_INDEX = 51 -- custom levels are 51, 52, ... (main levels stay 1-50)
local MAX_LEVELS = 40
local ALLOWED = ".#IB^~C><TXKO=lGSEPc_D,d"

local CustomLevels = {}
local list = {} -- { index, name, width, height } sent to the picker
local loading = true

local allowed = {}
for i = 1, #ALLOWED do
	allowed[string.sub(ALLOWED, i, i)] = true
end

local function valid(lvl)
	if type(lvl) ~= "table" or type(lvl.rows) ~= "table" then
		return false
	end
	local W, H = tonumber(lvl.width), tonumber(lvl.height)
	if not W or not H or W < 10 or W > 200 or H < 8 or H > 60 or #lvl.rows ~= H then
		return false
	end
	for _, r in lvl.rows do
		if type(r) ~= "string" or #r ~= W then
			return false
		end
		for j = 1, W do
			if not allowed[string.sub(r, j, j)] then
				return false
			end
		end
	end
	return true
end

-- editor rows (top row first) -> a LevelLayouts-style def with one op per run of cells
local function toDef(lvl)
	local ops = {}
	local W, H = lvl.width, lvl.height
	for row, r in lvl.rows do
		local y = H - row
		local x = 0
		while x < W do
			local ch = string.sub(r, x + 1, x + 1)
			if ch == "." then
				x += 1
			else
				local x2 = x
				while x2 + 1 < W and string.sub(r, x2 + 2, x2 + 2) == ch do
					x2 += 1
				end
				table.insert(ops, { ch, x, y, x2, y })
				x = x2 + 1
			end
		end
	end
	return {
		name = tostring(lvl.name or "Untitled"),
		width = W,
		height = H,
		gemsRequired = tonumber(lvl.gemsRequired) or 3,
		parTime = tonumber(lvl.parTime) or 60,
		border = false, -- the editor grid already has its walls
		ops = ops,
	}
end

local function loadAll(Sessions)
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if not ok then
		warn("[CustomLevels] DataStore unavailable: " .. tostring(store))
		loading = false
		return
	end
	local okI, index = pcall(store.GetAsync, store, "Index")
	if not okI then
		warn("[CustomLevels] couldn't read the level list: " .. tostring(index))
		loading = false
		return
	end
	local n = 0
	for _, e in index or {} do
		if n >= MAX_LEVELS then
			break
		end
		if type(e) == "table" and e.published and type(e.id) == "string" then
			local okL, lvl = pcall(store.GetAsync, store, "Level_" .. e.id)
			if okL and valid(lvl) and lvl.published then
				local idx = BASE_INDEX + n
				local okB, model = pcall(Builder.buildFromDef, toDef(lvl), idx)
				if okB and model then
					model:SetAttribute("Custom", true)
					model:SetAttribute("CustomId", e.id)
					model.Parent = workspace.Levels
					Sessions.registerLevel(model)
					table.insert(list, { index = idx, name = lvl.name, width = lvl.width, height = lvl.height })
					n += 1
				else
					warn("[CustomLevels] couldn't build '" .. tostring(lvl.name) .. "': " .. tostring(model))
				end
			end
		end
	end
	loading = false
	if n > 0 then
		print(string.format("[CustomLevels] added %d inmate level(s)", n))
	end
end

-- the "Inmate levels" door takes the right-most sealed door slot upstairs
local function makeDoor()
	local lobby = workspace:FindFirstChild("Lobby")
	local doors = lobby and lobby:FindFirstChild("Doors")
	local decor = lobby and lobby:FindFirstChild("Decor")
	local template = doors and doors:FindFirstChildWhichIsA("BasePart")
	if not (template and decor) then
		return nil
	end
	local spot
	for _, p in decor:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Prop") == "sealedDoor" and (not spot or p.Position.X > spot.Position.X) then
			spot = p
		end
	end
	if not spot then
		warn("[CustomLevels] no free door slot in the lobby for the Inmate levels door")
		return nil
	end
	local door = template:Clone()
	door.Name = "InmateLevels"
	door.Position = Vector3.new(spot.Position.X, spot.Position.Y, template.Position.Z)
	door:SetAttribute("LevelIndex", 0) -- 0 = no level of its own; drawn as an open cell door
	door:SetAttribute("Label", utf8.char(0x2605))
	local prompt = door:FindFirstChildWhichIsA("ProximityPrompt")
	prompt.ObjectText = "Inmate levels"
	prompt.ActionText = "Browse"
	local sg = door:FindFirstChildWhichIsA("SurfaceGui")
	if sg then
		if sg:FindFirstChild("Number") then
			sg.Number.Text = utf8.char(0x2605)
		end
		if sg:FindFirstChild("Title") then
			sg.Title.Text = "Inmate levels"
		end
	end
	spot:Destroy()
	door.Parent = doors
	return door
end

function CustomLevels.init(deps)
	local Sessions = deps.Sessions
	local remote = Remotes:FindFirstChild("CustomLevels")
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = "CustomLevels"
		remote.Parent = Remotes
	end

	local door = makeDoor()
	if door then
		door:FindFirstChildWhichIsA("ProximityPrompt").Triggered:Connect(function(player)
			if (player:GetAttribute("InLevel") or 0) == 0 then
				remote:FireClient(player, "Open", list, loading)
			end
		end)
	end

	remote.OnServerEvent:Connect(function(player, action, idx)
		if action ~= "Enter" or type(idx) ~= "number" or (player:GetAttribute("InLevel") or 0) ~= 0 then
			return
		end
		for _, e in list do
			if e.index == idx then
				Sessions.enter(player, idx)
				return
			end
		end
	end)

	task.spawn(loadAll, Sessions)
end

return CustomLevels
