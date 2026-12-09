--[[
	GoobCollection: the Goob-O-Matic reveal and the head closet.

	  * GoobReveal (server -> client): dramatic card reveal after the machine's tantrum
	  * CLOSET button / C key (lobby only): every head as a card; click an owned one to
	    wear it, locked ones show as mystery silhouettes
	All drawing comes from Goober.Style / Goober.Draw / Goober.Heads.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GooberLib = ReplicatedStorage:WaitForChild("Goober")
local Style = require(GooberLib:WaitForChild("Style"))
local Draw = require(GooberLib:WaitForChild("Draw"))
local Heads = require(GooberLib:WaitForChild("Heads"))
local Ui = require(GooberLib:WaitForChild("Ui"))
local C = Ui.C
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local box, corner, round, stroke, text = Draw.box, Draw.corner, Draw.round, Draw.stroke, Draw.text
local INK, WHITE, CREAM, GOLD = Style.INK, Style.WHITE, Style.CREAM, Style.GOLD

local gui = Draw.new("ScreenGui", { Name = "GoobCollection", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

local animated = {} -- head refs to animate each frame
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for ref in animated do
		if ref.frame.Parent then
			Heads.animate(ref, t)
		else
			animated[ref] = nil
		end
	end
end)

local function chunkyButton(parent, label, color, props)
	return (Ui.button(parent, label, color, props))
end

local function ownedSet()
	local set = {}
	for id in string.gmatch(player:GetAttribute("OwnedHeads") or "", "[^,]+") do
		set[id] = true
	end
	return set
end

-- draws a head preview centred in `holder`, sized to fit
local function preview(holder, def, sizePx, silhouette)
	local ref = Heads.build(def, holder, { px = sizePx / math.max(def.w, def.h), th = math.max(3, sizePx * 0.035), col = Style.Goober.color, z = 3 })
	ref.frame.Position = UDim2.fromScale(0.5, 0.52)
	if silhouette then
		-- locked: flat dark shape with a question mark
		for _, d in ref.frame:GetDescendants() do
			if d:IsA("Frame") then
				d.BackgroundColor3 = Color3.fromRGB(62, 60, 84)
			end
		end
		text(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.5), Text = "?", TextColor3 = C.MUTED, ZIndex = 20 }, false)
	else
		animated[ref] = true
	end
	return ref
end

local function rarityTag(parent, rarity, props)
	local r = Style.RarityById[rarity]
	return Ui.tag(parent, string.upper(r.id), r.color, props)
end

------------------------------------------------------------------------
-- reveal
------------------------------------------------------------------------
local revealOpen = nil

local function closeReveal()
	if revealOpen then
		local r = revealOpen
		revealOpen = nil
		TweenService:Create(r.scale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		TweenService:Create(r.dim, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
		task.delay(0.22, function()
			r.root:Destroy()
		end)
	end
end

local function showReveal(id, isNew, refund, free)
	closeReveal()
	local def = Heads.get(id)
	local rr = Style.RarityById[def.rarity]
	local root = box(gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 50 })
	local dim = box(root, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 1, ZIndex = 50 })
	TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 0.35 }):Play()

	-- spinning rays in the rarity colour
	local rays = box(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(900, 900), BackgroundTransparency = 1, ZIndex = 51 })
	for i = 0, 11 do
		local ray = box(rays, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 70, 1, 0), Rotation = i * 15, BackgroundColor3 = i % 2 == 0 and rr.color or Draw.lighter(rr.color, 0.5), BackgroundTransparency = 0.8, ZIndex = 51 })
		Draw.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, ray)
	end

	-- the card
	local card = Ui.panel(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 470), ZIndex = 52 })
	local scale = Draw.new("UIScale", { Scale = 0 }, card)
	local banner = box(card, { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = rr.color, ZIndex = 54 })
	corner(banner, Ui.RADIUS)
	box(banner, { Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = rr.color, ZIndex = 54 })
	Ui.label(banner, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -40, 0, 28), Text = isNew and "NEW MISFIT" or "DUPLICATE", TextColor3 = Ui.inkFor(rr.color), ZIndex = 55 })
	Ui.hazard(card, { Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 8), ZIndex = 54 })
	local slot = box(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 80), Size = UDim2.fromOffset(280, 190), BackgroundColor3 = C.SLOT, ZIndex = 53 })
	corner(slot, Ui.RADIUS)
	local holder = box(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 76), Size = UDim2.fromOffset(240, 200), BackgroundTransparency = 1, ZIndex = 53 })
	preview(holder, def, 160, false)
	rarityTag(card, def.rarity, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 282), Size = UDim2.fromOffset(130, 28), ZIndex = 54 })
	Ui.label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 318), Size = UDim2.fromOffset(300, 30), Text = def.name, ZIndex = 54 })
	local blurb = Ui.label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 354), Size = UDim2.fromOffset(290, 44), Text = def.blurb, Font = Ui.BODY, TextColor3 = C.MUTED, ZIndex = 54 })
	blurb.TextWrapped = true
	local note = isNew and "Now wearing it. Looking great. Probably." or string.format("You already had this. Here's %d coins back.", refund)
	if free then
		note = "(free Studio test spin) " .. note
	end
	Ui.label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 402), Size = UDim2.fromOffset(300, 16), Text = note, Font = Ui.BODY, TextColor3 = C.YELLOW, ZIndex = 54 })
	local ok = chunkyButton(card, isNew and "Sick!" or "OK fine", C.ORANGE, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 24), Size = UDim2.fromOffset(160, 48), ZIndex = 55 })
	ok.Activated:Connect(closeReveal)

	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	revealOpen = { root = root, dim = dim, scale = scale }
	local t0 = os.clock()
	task.spawn(function()
		while root.Parent do
			local t = os.clock() - t0
			rays.Rotation = t * 12
			holder.Position = UDim2.new(0.5, 0, 0, 76 + math.sin(t * 3) * 5)
			RunService.RenderStepped:Wait()
		end
	end)
end

Remotes:WaitForChild("GoobReveal").OnClientEvent:Connect(function(id, isNew, refund, free)
	if type(id) ~= "string" then
		return
	end
	-- let the machine throw its tantrum first
	task.delay(Style.GoobOMatic.revealDelay, function()
		showReveal(id, isNew, refund or 0, free)
	end)
end)

------------------------------------------------------------------------
-- closet
------------------------------------------------------------------------
local closet = nil

local function closeCloset()
	if closet then
		closet:Destroy()
		closet = nil
	end
end

local function openCloset()
	closeCloset()
	local owned = ownedSet()
	local equipped = player:GetAttribute("Head") or Heads.DEFAULT
	local count = 0
	for _ in owned do
		count += 1
	end

	local root = box(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.4, ZIndex = 30 })
	closet = root
	local cols = math.min(#Heads.list, 5)
	local rows = math.ceil(#Heads.list / cols)
	local CW, CH, GAP = 170, 230, 18
	local panel = Ui.panel(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(cols * (CW + GAP) + GAP + 20, rows * (CH + GAP) + 160), ZIndex = 31 })
	local sc = Draw.new("UIScale", { Scale = 0.85 }, panel)
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local title = box(panel, { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.ORANGE, ZIndex = 33 })
	corner(title, Ui.RADIUS)
	box(title, { Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = C.ORANGE, ZIndex = 33 })
	Ui.label(title, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 22, 0.5, 0), Size = UDim2.new(0.5, 0, 0, 28), Text = "HEAD CLOSET", TextColor3 = C.INK, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 34 })
	Ui.label(title, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -22, 0.5, 0), Size = UDim2.new(0.45, 0, 0, 18), Text = string.format("%d / %d COLLECTED", count, #Heads.list), Font = Ui.BODY, TextColor3 = C.INK, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 34 })
	Ui.hazard(panel, { Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 8), ZIndex = 33 })
	Ui.label(panel, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -74), Size = UDim2.fromOffset(500, 16), Text = "Win more heads from the machine in Maintenance", Font = Ui.BODY, TextColor3 = C.MUTED, ZIndex = 33 })

	for i, def in Heads.list do
		local col = (i - 1) % cols
		local row = math.floor((i - 1) / cols)
		local has = owned[def.id]
		local rr = Style.RarityById[def.rarity]
		local c = Draw.new("TextButton", { AutoButtonColor = false, Text = "", BorderSizePixel = 0, Position = UDim2.fromOffset(GAP + 10 + col * (CW + GAP), 84 + row * (CH + GAP)), Size = UDim2.fromOffset(CW, CH), BackgroundColor3 = has and C.PANEL2 or C.SLOT, ZIndex = 32 }, panel)
		corner(c, Ui.RADIUS)
		local isOn = def.id == equipped
		stroke(c, isOn and 4 or 3, isOn and C.YELLOW or C.INK)
		local band = box(c, { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = has and rr.color or C.EDGE, ZIndex = 33 })
		corner(band, UDim.new(0, 3))
		local holder = box(c, { Position = UDim2.fromOffset(10, 12), Size = UDim2.new(1, -20, 0, 126), BackgroundTransparency = 1, ZIndex = 33 })
		preview(holder, def, 104, not has)
		rarityTag(c, def.rarity, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 144), Size = UDim2.fromOffset(104, 24), ZIndex = 40 })
		Ui.label(c, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 176), Size = UDim2.new(1, -16, 0, 22), Text = has and def.name or "???", TextColor3 = has and C.CREAM or C.MUTED, ZIndex = 40 })
		if isOn then
			Ui.tag(c, "WEARING", C.YELLOW, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(96, 22), ZIndex = 41 })
		elseif has then
			Ui.label(c, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, 14), Text = "CLICK TO WEAR", Font = Ui.BODY, TextColor3 = C.MUTED, ZIndex = 40 })
		end
		local csc = Draw.new("UIScale", { Scale = 1 }, c)
		c.MouseEnter:Connect(function()
			TweenService:Create(csc, TweenInfo.new(0.08), { Scale = 1.04 }):Play()
		end)
		c.MouseLeave:Connect(function()
			TweenService:Create(csc, TweenInfo.new(0.08), { Scale = 1 }):Play()
		end)
		c.Activated:Connect(function()
			if has and def.id ~= equipped then
				Remotes.Action:FireServer("Equip", def.id)
				closeCloset()
			elseif not has then
				-- locked cards wobble "no"
				TweenService:Create(c, TweenInfo.new(0.05, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true), { Position = c.Position + UDim2.fromOffset(5, 0) }):Play()
			end
		end)
	end
	local close = chunkyButton(panel, "Done", C.ORANGE, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(150, 46), ZIndex = 40 })
	close.Activated:Connect(closeCloset)
end

-- closet button (lobby only)
local closetBtn = chunkyButton(gui, "Closet", C.STEEL, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.925, 0, 0, 112), Size = UDim2.fromOffset(140, 42), ZIndex = 5 })
closetBtn.Activated:Connect(function()
	if closet then
		closeCloset()
	else
		openCloset()
	end
end)

local function refreshButton()
	local inLobby = (player:GetAttribute("InLevel") or 0) == 0
	closetBtn.Visible = inLobby
	if not inLobby then
		closeCloset()
	end
end
player:GetAttributeChangedSignal("InLevel"):Connect(refreshButton)
player:GetAttributeChangedSignal("OwnedHeads"):Connect(function()
	if closet then
		openCloset()
	end
end)
player:GetAttributeChangedSignal("Head"):Connect(function()
	if closet then
		openCloset()
	end
end)
refreshButton()

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.C and (player:GetAttribute("InLevel") or 0) == 0 then
		if closet then
			closeCloset()
		else
			openCloset()
		end
	end
end)
