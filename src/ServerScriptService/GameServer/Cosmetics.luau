--[[
	Cosmetics: collectible heads and the Goob-O-Matic.

	Player attributes (read by the renderer and the collection UI):
	  Head        equipped head id
	  OwnedHeads  comma-separated list of owned head ids
	All rolls, prices and ownership checks happen here on the server.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Style = require(ReplicatedStorage.Goober.Style)
local Heads = require(ReplicatedStorage.Goober.Heads)
local Remotes = ReplicatedStorage.Remotes

local Cosmetics = {}
local Data
local busy = {}
local rng = Random.new()

local function publish(player)
	local data = Data.get(player)
	if not data then
		return
	end
	local owned = {}
	for _, def in Heads.list do
		if data.Heads[def.id] then
			table.insert(owned, def.id)
		end
	end
	if not Heads.byId[data.Equipped] then
		data.Equipped = Heads.DEFAULT
	end
	player:SetAttribute("OwnedHeads", table.concat(owned, ","))
	player:SetAttribute("Head", data.Equipped)
end

-- weighted rarity roll, only over rarities that actually have heads
local function rollHead()
	local pools, total = {}, 0
	for _, r in Style.Rarities do
		local pool = {}
		for _, def in Heads.list do
			if def.rarity == r.id then
				table.insert(pool, def)
			end
		end
		if #pool > 0 then
			table.insert(pools, { weight = r.weight, pool = pool })
			total += r.weight
		end
	end
	local pick = rng:NextNumber() * total
	for _, p in pools do
		pick -= p.weight
		if pick <= 0 then
			return p.pool[rng:NextInteger(1, #p.pool)]
		end
	end
	local last = pools[#pools].pool
	return last[#last]
end

function Cosmetics.spin(player, machine)
	local data = Data.get(player)
	if not data or busy[player] then
		return
	end
	local cost = Style.GoobOMatic.cost
	local free = false
	if data.Coins < cost then
		if Style.GoobOMatic.freeInStudio and RunService:IsStudio() then
			free = true
		else
			Remotes.Notify:FireClient(player, string.format("The machine demands %d coins. It is very rude about it.", cost))
			return
		end
	end
	busy[player] = true
	if not free then
		Data.addCoins(player, -cost)
	end
	local def = rollHead()
	local isNew = Data.grantHead(player, def.id)
	local refund = 0
	if not isNew then
		refund = Style.GoobOMatic.duplicateRefund
		Data.addCoins(player, refund)
	end
	-- everyone in the lobby sees the machine throw a fit
	if machine then
		machine:SetAttribute("SpinRarity", def.rarity)
		machine:SetAttribute("LastSpin", (machine:GetAttribute("LastSpin") or 0) + 1)
	end
	Remotes.GoobReveal:FireClient(player, def.id, isNew, refund, free)
	-- the new head appears on the goober right as the card is revealed
	task.delay(Style.GoobOMatic.revealDelay, function()
		if player.Parent then
			if isNew then
				Data.setEquipped(player, def.id)
			end
			publish(player)
		end
		busy[player] = nil
	end)
end

function Cosmetics.equip(player, id)
	if type(id) ~= "string" or not Heads.byId[id] then
		return
	end
	if Data.setEquipped(player, id) then
		publish(player)
	end
end

function Cosmetics.onPlayerAdded(player)
	publish(player)
end

function Cosmetics.onPlayerRemoving(player)
	busy[player] = nil
end

function Cosmetics.init(deps)
	Data = deps.Data
	task.spawn(function()
		local lobby = workspace:WaitForChild("Lobby")
		local machine = lobby:WaitForChild("GoobOMatic", 30)
		if not machine then
			warn("[Cosmetics] no Lobby.GoobOMatic part found; run LevelBuilder.buildLobby()")
			return
		end
		local prompt = machine:WaitForChild("ProximityPrompt")
		prompt.Triggered:Connect(function(player)
			Cosmetics.spin(player, machine)
		end)
	end)
end

return Cosmetics
