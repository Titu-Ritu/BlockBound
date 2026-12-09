-- HudController: prison-themed HUD (look comes from Goober.Ui).
-- Gem tracker, timer, deaths, coins, pop-up notifications, results card, lobby door locks.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ActionRemote = Remotes:WaitForChild("Action")
local Ui = require(ReplicatedStorage:WaitForChild("Goober"):WaitForChild("Ui"))
local C = Ui.C

local player = Players.LocalPlayer

local gui = Ui.new("ScreenGui", { Name = "GooberHud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

-- only the shard canisters show while playing: turn off Roblox's own on-screen UI as well
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function()
			game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		end) then
			break
		end
		task.wait(0.5)
	end
end)

------------------------------------------------------------------------
-- Shard canisters (top middle): one canister per gem, a shard appears in
-- each as you pick the gems up. The picture holds three canisters.
------------------------------------------------------------------------
local CANISTERS = "rbxassetid://119459942823431" -- three empty canisters joined by cables
local SHARD = "rbxassetid://84423496016791" -- the same gem picture the levels use
local SHARD_SLOTS = { 0.0184, 0.3685, 0.7155 } -- left edge of each canister's glass, as a fraction of the picture
local canisterBar = Ui.new("ImageLabel", { Name = "ShardCanisters", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(170, 81), BackgroundTransparency = 1, Image = CANISTERS, ScaleType = Enum.ScaleType.Stretch, Visible = false }, gui)
local shardSlots = {}
for i, x in SHARD_SLOTS do
	-- the glass area of canister i
	local glass = Ui.new("Frame", { Position = UDim2.fromScale(x, 0.3133), Size = UDim2.fromScale(0.2815, 0.4614), BackgroundTransparency = 1, ZIndex = 2 }, canisterBar)
	-- soft blue glow that lights the glass once the gem is in
	local glow = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.9), BackgroundColor3 = Color3.fromRGB(120, 190, 255), BackgroundTransparency = 1, ZIndex = 2 }, glass)
	Ui.new("UICorner", { CornerRadius = UDim.new(0.3, 0) }, glow)
	local gem = Ui.new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.85, 0.85), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundTransparency = 1, Image = SHARD, ScaleType = Enum.ScaleType.Fit, Visible = false, ZIndex = 3 }, glass)
	shardSlots[i] = { glass = glass, glow = glow, gem = gem, filled = false }
end
game:GetService("ContentProvider"):PreloadAsync({ canisterBar, shardSlots[1].gem })

-- the gem drops in from above the canister, bounces to rest, the glass flashes,
-- then the gem keeps gently bobbing and the glow pulses
local function fillSlot(slot, animate)
	slot.filled = true
	slot.gem.Visible = true
	slot.settleAt = os.clock() + (animate and 0.6 or 0)
	if not animate then
		slot.gem.Position = UDim2.fromScale(0.5, 0.5)
		slot.gem.Rotation = 0
		slot.glow.BackgroundTransparency = 0.7
		return
	end
	slot.gem.Position = UDim2.fromScale(0.5, -1.4)
	slot.gem.Rotation = -25
	slot.glow.BackgroundTransparency = 1
	TweenService:Create(slot.gem, TweenInfo.new(0.55, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	TweenService:Create(slot.gem, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	task.delay(0.3, function()
		if slot.filled then
			slot.glow.BackgroundTransparency = 0.15
			TweenService:Create(slot.glow, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.7 }):Play()
		end
	end)
	local barScale = canisterBar:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", { Scale = 1 }, canisterBar)
	task.delay(0.3, function()
		barScale.Scale = 1.08
		TweenService:Create(barScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
end
local function emptySlot(slot)
	slot.filled = false
	slot.gem.Visible = false
	slot.glow.BackgroundTransparency = 1
end
local firstFill = true
RunService.RenderStepped:Connect(function()
	if not canisterBar.Visible then
		return
	end
	local t = os.clock()
	for i, slot in shardSlots do
		if slot.filled and t >= (slot.settleAt or 0) then
			slot.gem.Position = UDim2.new(0.5, 0, 0.5, math.sin(t * 2.4 + i) * 1.5)
		end
	end
end)

local function hex(c)
	return string.format("#%02x%02x%02x", math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255))
end

------------------------------------------------------------------------
-- Level card + gem tracker (top-left)
------------------------------------------------------------------------
local topLeft = Ui.panel(gui, { Position = UDim2.new(0.075, 0, 0, 58), Size = UDim2.fromOffset(300, 108), Visible = false })

local levelTag = Ui.box(topLeft, { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(46, 30), BackgroundColor3 = C.ORANGE })
Ui.corner(levelTag, UDim.new(0, 6))
Ui.stroke(levelTag, 2)
local levelNum = Ui.label(levelTag, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.new(1, -8, 0.66, 0), Text = "01", TextColor3 = C.INK })
local levelLabel = Ui.label(topLeft, { Position = UDim2.fromOffset(66, 13), Size = UDim2.new(1, -78, 0, 24), Text = "", TextXAlignment = Enum.TextXAlignment.Left })
Ui.box(topLeft, { Position = UDim2.fromOffset(10, 48), Size = UDim2.new(1, -20, 0, 2), BackgroundColor3 = C.EDGE })

local gemRow = Ui.box(topLeft, { Position = UDim2.fromOffset(12, 55), Size = UDim2.new(1, -24, 0, 24), BackgroundTransparency = 1 })
Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, gemRow)

local infoRow = Ui.label(topLeft, {
	Position = UDim2.fromOffset(12, 83),
	Size = UDim2.new(1, -24, 0, 16),
	Font = Ui.BODY,
	TextColor3 = C.MUTED,
	TextXAlignment = Enum.TextXAlignment.Left,
	RichText = true,
	Text = "",
})

-- timer (top centre)
local timerBadge = Ui.panel(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(156, 44), Visible = false })
local timerLabel = Ui.label(timerBadge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -20, 0, 26), FontFace = Ui.MONO, Text = "0:00.00", TextColor3 = C.YELLOW })

-- coins (top right)
local coinBox = Ui.panel(gui, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.925, 0, 0, 58), Size = UDim2.fromOffset(140, 44) })
local coinIcon = Ui.box(coinBox, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = C.GOLD })
Ui.corner(coinIcon, UDim.new(1, 0))
Ui.stroke(coinIcon, 2.5)
local coinInner = Ui.box(coinIcon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.55, 0.55), BackgroundTransparency = 1 })
Ui.corner(coinInner, UDim.new(1, 0))
Ui.stroke(coinInner, 2, Color3.fromRGB(200, 140, 20))
local coinLabel = Ui.label(coinBox, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 46, 0.5, 0), Size = UDim2.new(1, -56, 0, 24), Text = "0", TextXAlignment = Enum.TextXAlignment.Left })
coinBox.Visible = false
local function refreshCoins()
	coinLabel.Text = tostring(player:GetAttribute("Coins") or 0)
end
player:GetAttributeChangedSignal("Coins"):Connect(function()
	refreshCoins()
	TweenService:Create(coinLabel, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 1, true), { TextColor3 = C.YELLOW }):Play()
end)
refreshCoins()

local lobbyButton = Ui.button(gui, "Lobby", C.STEEL, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.925, 0, 0, 112), Size = UDim2.fromOffset(140, 42), Visible = false })
local restartButton = Ui.button(gui, "Restart", C.ORANGE, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.925, 0, 0, 162), Size = UDim2.fromOffset(140, 42), Visible = false })
lobbyButton.Activated:Connect(function()
	ActionRemote:FireServer("Lobby")
end)
restartButton.Activated:Connect(function()
	ActionRemote:FireServer("Restart")
end)

------------------------------------------------------------------------
-- Pop-up notifications: a dark pill under the timer
------------------------------------------------------------------------
local noteGroup = Ui.new("CanvasGroup", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(0, 56), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Visible = false, GroupTransparency = 0 }, gui)
Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, noteGroup) -- room for the outline inside the group
local notePill = Ui.box(noteGroup, { Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.PANEL })
Ui.corner(notePill, UDim.new(0, 10))
Ui.stroke(notePill, 3)
Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 22) }, notePill)
local note = Ui.label(notePill, { Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextScaled = false, TextSize = 24, Text = "", TextColor3 = C.YELLOW })
local noteScale = Ui.new("UIScale", { Scale = 1 }, noteGroup)
local noteToken = 0
local function showNote(text)
	noteToken += 1
	local token = noteToken
	note.Text = string.upper(text)
	noteGroup.Visible = true
	noteGroup.GroupTransparency = 0
	noteScale.Scale = 0.85
	TweenService:Create(noteScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.8, function()
		if token == noteToken then
			TweenService:Create(noteGroup, TweenInfo.new(0.3), { GroupTransparency = 1 }):Play()
			task.delay(0.32, function()
				if token == noteToken then
					noteGroup.Visible = false
				end
			end)
		end
	end)
end
-- pop-up notifications are switched off: only the shard canisters show while playing
local _ = showNote

------------------------------------------------------------------------
-- HUD state
------------------------------------------------------------------------
local hud = { inLevel = false }
local results -- created below

local function formatTime(t)
	t = math.max(0, t)
	return string.format("%d:%05.2f", math.floor(t / 60), t % 60)
end

local EMPTY = Color3.fromRGB(70, 68, 92)
local gemIcons = {}
local function render()
	topLeft.Visible = false
	timerBadge.Visible = false
	lobbyButton.Visible = false
	restartButton.Visible = false
	canisterBar.Visible = hud.inLevel
	if not hud.inLevel then
		return
	end
	for i, slot in shardSlots do
		local want = i <= (hud.gems or 0)
		if want and not slot.filled then
			fillSlot(slot, not firstFill)
		elseif not want and slot.filled then
			emptySlot(slot)
		end
	end
	firstFill = false
	do
		return -- the old gem row / info text is no longer shown
	end
	levelNum.Text = hud.levelIndex >= 51 and utf8.char(0x2605) or string.format("%02d", hud.levelIndex) -- 51+ = inmate (custom) levels
	levelLabel.Text = string.upper(hud.levelName)

	-- one gem per gem in the level; the ones you still need have a solid rim
	if #gemIcons ~= hud.gemsTotal then
		for _, g in gemIcons do
			g.holder:Destroy()
		end
		gemIcons = {}
		for i = 1, hud.gemsTotal do
			local holder = Ui.box(gemRow, { Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, LayoutOrder = i })
			local d, st, facet = Ui.gem(holder, 15, EMPTY, 2)
			gemIcons[i] = { holder = holder, d = d, st = st, facet = facet }
		end
	end
	for i, g in gemIcons do
		local filled = i <= hud.gems
		local col = filled and C.GEM or EMPTY
		g.d.BackgroundColor3 = col
		g.facet.BackgroundColor3 = filled and col:Lerp(Color3.new(1, 1, 1), 0.45) or EMPTY:Lerp(Color3.new(1, 1, 1), 0.08)
		g.st.Color = C.INK
		g.st.Transparency = (i <= hud.gemsRequired or filled) and 0 or 0.55
	end

	local parts = {}
	if hud.exitOpen then
		table.insert(parts, string.format('<font color="%s">EXIT OPEN</font>', hex(C.GREEN)))
	else
		table.insert(parts, string.format('<font color="%s">NEED %d</font>', hex(C.CREAM), hud.gemsRequired - hud.gems))
	end
	if hud.contrabandTotal > 0 then
		table.insert(parts, string.format('<font color="%s">%s %d/%d</font>', hex(C.YELLOW), utf8.char(0x2605), hud.contraband, hud.contrabandTotal))
	end
	table.insert(parts, "DEATHS " .. hud.deaths)
	infoRow.Text = table.concat(parts, "   ·   ")
end

Remotes:WaitForChild("HudUpdate").OnClientEvent:Connect(function(state)
	local prevGems = hud.gems
	hud = state
	if hud.inLevel and results then
		results.Visible = false
	end
	render()
	if hud.inLevel and prevGems and hud.gems > prevGems and gemIcons[hud.gems] then
		local d = gemIcons[hud.gems].d
		d.Size = UDim2.fromOffset(22, 22)
		TweenService:Create(d, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(15, 15) }):Play()
	end
end)

RunService.Heartbeat:Connect(function()
	if hud.inLevel and hud.entryTime then
		timerLabel.Text = formatTime(workspace:GetServerTimeNow() - hud.entryTime)
	end
end)

------------------------------------------------------------------------
-- Results card
------------------------------------------------------------------------
local W, H = 440, 470
local dim = Ui.box(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Visible = false, ZIndex = 10 })

-- The results card is a sheet of prison paperwork: an inmate progress report,
-- typed up, clipped together and stamped with your grade.
local PAPER = Color3.fromRGB(244, 236, 214)
local PAPER_DARK = Color3.fromRGB(222, 208, 176)
local PEN = Color3.fromRGB(40, 36, 52) -- typewriter ink
local RULE = Color3.fromRGB(150, 176, 214) -- ruled lines
local MARGIN = Color3.fromRGB(214, 96, 96)
local STAMP_RED = Color3.fromRGB(196, 40, 44)

results = Ui.box(gui, { Name = "Results", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(W, H), Rotation = -1.5, BackgroundColor3 = PAPER, Visible = false, ZIndex = 11 })
Ui.corner(results, UDim.new(0, 3))
Ui.stroke(results, 2.5)
Ui.new("UIGradient", { Rotation = 60, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.7, Color3.fromRGB(246, 242, 236)), ColorSequenceKeypoint.new(1, Color3.fromRGB(222, 214, 200)) }) }, results)
local resScale = Ui.new("UIScale", { Scale = 1 }, results)
results:GetPropertyChangedSignal("Visible"):Connect(function()
	dim.Visible = results.Visible
end)
-- a second sheet peeking out underneath
local under = Ui.box(results, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 6, 0.5, 6), Size = UDim2.fromScale(1, 1), Rotation = 2.5, BackgroundColor3 = PAPER_DARK, ZIndex = 10 })
Ui.corner(under, UDim.new(0, 3))
Ui.stroke(under, 2.5)
-- ruled lines and the red margin
for y = 150, H - 100, 26 do
	Ui.box(results, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = RULE, BackgroundTransparency = 0.45, ZIndex = 11 })
end
Ui.box(results, { Position = UDim2.fromOffset(44, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = MARGIN, BackgroundTransparency = 0.35, ZIndex = 11 })
-- punched holes down the left
for _, y in { 0.2, 0.5, 0.8 } do
	local hole = Ui.box(results, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 22, y, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromRGB(70, 66, 80), ZIndex = 12 })
	Ui.corner(hole, UDim.new(1, 0))
	Ui.stroke(hole, 1.5)
end
-- a paper clip over the top edge
local clip = Ui.box(results, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -70, 0, -18), Size = UDim2.fromOffset(22, 58), Rotation = 6, BackgroundTransparency = 1, ZIndex = 14 })
Ui.corner(clip, UDim.new(1, 0))
Ui.stroke(clip, 4, Color3.fromRGB(150, 156, 172))
local clipIn = Ui.box(clip, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.new(0, 10, 1, -14), BackgroundTransparency = 1, ZIndex = 14 })
Ui.corner(clipIn, UDim.new(1, 0))
Ui.stroke(clipIn, 3, Color3.fromRGB(150, 156, 172))

-- the letterhead
Ui.label(results, { Position = UDim2.fromOffset(60, 18), Size = UDim2.new(1, -150, 0, 14), Text = "MISFIT STATE PENITENTIARY", FontFace = Ui.MONO, TextColor3 = PEN, TextTransparency = 0.25, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
Ui.label(results, { Position = UDim2.fromOffset(60, 36), Size = UDim2.new(1, -150, 0, 26), Text = "INMATE PROGRESS REPORT", FontFace = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Heavy), TextColor3 = PEN, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
Ui.box(results, { Position = UDim2.fromOffset(60, 68), Size = UDim2.new(1, -84, 0, 2), BackgroundColor3 = PEN, ZIndex = 12 })
Ui.label(results, { Position = UDim2.fromOffset(60, 80), Size = UDim2.new(0, 70, 0, 16), Text = "SUBJECT:", FontFace = Ui.MONO, TextColor3 = PEN, TextTransparency = 0.35, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
Ui.label(results, { Position = UDim2.fromOffset(134, 80), Size = UDim2.new(1, -250, 0, 16), Text = string.upper(player.DisplayName), FontFace = Ui.MONO, TextColor3 = PEN, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
Ui.label(results, { Position = UDim2.fromOffset(60, 104), Size = UDim2.new(0, 70, 0, 16), Text = "CLEARED:", FontFace = Ui.MONO, TextColor3 = PEN, TextTransparency = 0.35, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
local resTitle = Ui.label(results, { Position = UDim2.fromOffset(134, 102), Size = UDim2.new(1, -250, 0, 20), Text = "LEVEL", FontFace = Ui.MONO, TextColor3 = PEN, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })

-- the grade: a red rubber stamp, slammed on at an angle
local badge = Ui.box(results, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -72, 0, 106), Size = UDim2.fromOffset(96, 96), Rotation = 12, BackgroundTransparency = 1, ZIndex = 15 })
local badgeScale = Ui.new("UIScale", { Scale = 1 }, badge)
local stampRing = Ui.box(badge, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 15 })
Ui.corner(stampRing, UDim.new(1, 0))
local stampStroke = Ui.stroke(stampRing, 5, STAMP_RED)
local stampIn = Ui.box(badge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1, ZIndex = 15 })
Ui.corner(stampIn, UDim.new(1, 0))
local stampStroke2 = Ui.stroke(stampIn, 2, STAMP_RED)
local stampTop = Ui.label(badge, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.new(0.6, 0, 0, 12), Text = "GRADE", FontFace = Ui.MONO, TextColor3 = STAMP_RED, ZIndex = 16 })
local resRank = Ui.label(badge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromScale(0.5, 0.5), Text = "A", Font = Ui.TITLE, TextColor3 = STAMP_RED, ZIndex = 16 })
local stampInk = { stampTop, resRank }
local badgeParts = {} -- (kept for the rank colouring below; the stamp is always red ink)

-- the typed stat lines, sitting on the ruled lines
local statBox = Ui.box(results, { Position = UDim2.fromOffset(60, 152), Size = UDim2.new(1, -84, 0, 136), BackgroundTransparency = 1, ZIndex = 12 })
Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, statBox)
local statRows = {}
-- pencil marks: a line that draws itself from a point, at an angle (0 = right, -90 = up)
local PENCIL = Color3.fromRGB(78, 76, 90)
local writeToken = 0
local writeAt = 0 -- when the next pencil stroke starts (seconds after the sheet appears)
local function pencilLine(parent, x, y, angle, len, z)
	local holder = Ui.box(parent, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(0, 0), Rotation = angle, BackgroundTransparency = 1, ZIndex = z })
	local line = Ui.box(holder, { AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(0, 3), BackgroundColor3 = PENCIL, BackgroundTransparency = 0.12, ZIndex = z })
	Ui.corner(line, UDim.new(1, 0))
	local token, at, dur = writeToken, writeAt, 0.06 + len / 260
	writeAt += dur + 0.05
	task.delay(at, function()
		if token == writeToken then
			TweenService:Create(line, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(len, 3) }):Play()
		end
	end)
end
-- pencil words fade in as if written
local function pencilWord(parent, props)
	props.Font = Enum.Font.Kalam
	props.TextScaled = false
	props.TextColor3 = PENCIL
	props.TextTransparency = 1
	local l = Ui.label(parent, props)
	local token, at = writeToken, writeAt
	writeAt += 0.25
	task.delay(at, function()
		if token == writeToken then
			TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 0.1 }):Play()
		end
	end)
	return l
end
-- tally marks for n things out of total, then a tick if you got them all
local function writeTally(f, n, total)
	local GROUP = 40
	local w = 4
	local marks = Ui.box(f, { LayoutOrder = 3, Size = UDim2.fromOffset(10, 22), BackgroundTransparency = 1, ZIndex = 14 })
	if n == 0 then
		pencilLine(marks, 2, 13, 0, 12, 15) -- a dash for none
		w = 18
	end
	for i = 1, n do
		local grp, k = (i - 1) // 5, (i - 1) % 5
		local x0 = grp * GROUP
		if k < 4 then
			local x = x0 + k * 8 + 4
			pencilLine(marks, x + (i % 2), 21, -90 + (i % 3 - 1) * 4, 18, 15)
			w = math.max(w, x + 10)
		else
			pencilLine(marks, x0, 17, -24, 34, 16) -- the fifth one strikes through the four
		end
	end
	marks.Size = UDim2.fromOffset(w, 22)
	pencilWord(f, { LayoutOrder = 4, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Text = " of " .. total, TextSize = 19, ZIndex = 14 })
	local box = Ui.box(f, { LayoutOrder = 5, Size = UDim2.fromOffset(30, 22), BackgroundTransparency = 1, ZIndex = 14 })
	if total > 0 and n >= total then
		-- checked off: a quick tick
		pencilLine(box, 10, 12, 45, 8, 15)
		pencilLine(box, 15, 18, -58, 20, 15)
	end
end
local function setStats(rows)
	for _, r in statRows do
		r:Destroy()
	end
	statRows = {}
	writeToken += 1
	writeAt = 0.85 -- after the sheet lands and the grade is stamped
	for i, row in rows do
		local f = Ui.box(statBox, { Size = UDim2.new(1, -8, 0, 22), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 13 })
		-- WORD . . . . . . value  (the dots stretch to fill the gap)
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }, f)
		Ui.label(f, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Text = row[1] .. " ", FontFace = Ui.MONO, TextScaled = false, TextSize = 18, TextColor3 = PEN, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 14 })
		local dots = Ui.label(f, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 20), Text = string.rep(". ", 40), FontFace = Ui.MONO, TextScaled = false, TextSize = 14, TextColor3 = PEN, TextTransparency = 0.65, TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, ZIndex = 13 })
		Ui.new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }, dots)
		if row.tally then
			writeTally(f, row.tally[1], row.tally[2])
		else
		Ui.label(f, { LayoutOrder = 3, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Text = " " .. row[2], RichText = true, FontFace = Ui.MONO, TextScaled = false, TextSize = 18, TextColor3 = row[3] or PEN, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 14 })
		end
		table.insert(statRows, f)
	end
end

-- a signature line at the bottom
Ui.box(results, { Position = UDim2.new(0, 60, 1, -96), Size = UDim2.fromOffset(150, 2), BackgroundColor3 = PEN, BackgroundTransparency = 0.3, ZIndex = 12 })
Ui.label(results, { Position = UDim2.new(0, 60, 1, -92), Size = UDim2.fromOffset(150, 12), Text = "WARDEN", FontFace = Ui.MONO, TextColor3 = PEN, TextTransparency = 0.45, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12 })
local SIG_INK = Color3.fromRGB(40, 60, 140)
-- the warden's signature, in joined-up cursive (a picture, tinted with the ink colour)
Ui.new("ImageLabel", { Position = UDim2.new(0, 62, 1, -140), Size = UDim2.fromOffset(134, 39), Image = "rbxassetid://119095752027494", ImageColor3 = SIG_INK, ScaleType = Enum.ScaleType.Fit, BackgroundTransparency = 1, Rotation = -6, ZIndex = 12 }, results)
-- the pen flourish trailing off under the name
local swoosh = Ui.box(results, { Position = UDim2.new(0, 70, 1, -101), Size = UDim2.fromOffset(110, 2), Rotation = -7, BackgroundColor3 = SIG_INK, ZIndex = 12 })
Ui.corner(swoosh, UDim.new(1, 0))
Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, swoosh)

local BW = 112
local CARD = Color3.fromRGB(236, 224, 196)
local nextButton = Ui.button(results, "Next", C.ORANGE, { Position = UDim2.new(0, 56, 1, -62), Size = UDim2.fromOffset(BW, 44), ZIndex = 12 })
local replayButton = Ui.button(results, "Replay", CARD, { Position = UDim2.new(0.5, -BW / 2 + 16, 1, -62), Size = UDim2.fromOffset(BW, 44), ZIndex = 12 })
local homeButton = Ui.button(results, "Lobby", CARD, { Position = UDim2.new(1, -24 - BW, 1, -62), Size = UDim2.fromOffset(BW, 44), ZIndex = 12 })

local function choose(choice)
	results.Visible = false
	ActionRemote:FireServer("Choice", choice)
end
nextButton.Activated:Connect(function()
	choose("Next")
end)
replayButton.Activated:Connect(function()
	choose("Replay")
end)
homeButton.Activated:Connect(function()
	choose("Lobby")
end)

-- stamp ink per grade: S gets gold-brown, the rest red
local RANK_COLORS = {
	S = Color3.fromRGB(190, 130, 20),
	A = STAMP_RED,
	B = STAMP_RED,
	C = STAMP_RED,
}
local PEN_GEM = Color3.fromRGB(20, 130, 110)
local PEN_GOLD = Color3.fromRGB(170, 110, 10)

Remotes:WaitForChild("LevelResults").OnClientEvent:Connect(function(r)
	resTitle.Text = string.upper(r.levelName)
	resRank.Text = r.rank
	local ink = RANK_COLORS[r.rank] or STAMP_RED
	stampStroke.Color, stampStroke2.Color = ink, ink
	for _, l in stampInk do
		l.TextColor3 = ink
	end
	local rows = {
		{ "TIME", string.format('%s <font color="%s">/ par %s</font>', formatTime(r.time), hex(Color3.fromRGB(120, 114, 130)), formatTime(r.parTime)) },
		{ "GEMS", "", nil, tally = { r.gems, r.gemsTotal } },
		{ "DEATHS", tostring(r.deaths) },
	}
	if r.contrabandTotal > 0 then
		table.insert(rows, { "CONTRABAND", "", nil, tally = { r.contraband, r.contrabandTotal } })
	end
	table.insert(rows, { r.newBest and "NEW BEST!" or "COINS", string.format("+%d", r.coins), PEN_GOLD })
	setStats(rows)
	statBox.Size = UDim2.new(1, -84, 0, #rows * 26)
	nextButton.Visible = r.hasNext

	results.Visible = true
	-- the sheet slides up into view
	resScale.Scale = 1
	results.Position = UDim2.new(0.5, 0, 0.52, 60)
	results.Rotation = -5
	TweenService:Create(results, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.52), Rotation = -1.5 }):Play()
	-- then the grade is stamped on
	badge.Visible = false
	task.delay(0.45, function()
		badge.Visible = true
		badgeScale.Scale = 2.2
		TweenService:Create(badgeScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 }):Play()
		task.delay(0.14, function()
			-- the thump shakes the paper a little
			local p = results.Position
			results.Position = p + UDim2.fromOffset(0, 4)
			TweenService:Create(results, TweenInfo.new(0.12), { Position = p }):Play()
		end)
	end)
end)

------------------------------------------------------------------------
-- Inmate levels picker: levels made in the Level Editor place
------------------------------------------------------------------------
local CustomRemote = Remotes:WaitForChild("CustomLevels")
local picker = nil
local function closePicker()
	if picker then
		picker:Destroy()
		picker = nil
	end
end

local RANK_TEXT = { S = "S", A = "A", B = "B", C = "C" }
local function openPicker(list, loading)
	closePicker()
	local root = Ui.box(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, ZIndex = 20 })
	picker = root
	local PH = math.clamp(150 + math.max(#list, 1) * 64, 270, 560)
	local panel = Ui.panel(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(520, PH), ZIndex = 21 })
	local pscale = Ui.new("UIScale", { Scale = 0.85 }, panel)
	TweenService:Create(pscale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local head = Ui.box(panel, { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.ORANGE, ZIndex = 22 })
	Ui.corner(head)
	Ui.box(head, { Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = C.ORANGE, ZIndex = 22 })
	Ui.label(head, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 22, 0.5, 0), Size = UDim2.new(0.7, 0, 0, 28), Text = "INMATE LEVELS", TextColor3 = C.INK, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 23 })
	Ui.hazard(panel, { Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 8), ZIndex = 22 })

	local listFrame = Ui.new("ScrollingFrame", { Position = UDim2.fromOffset(16, 80), Size = UDim2.new(1, -32, 1, -152), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = C.MUTED, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 22 }, panel)
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
	if #list == 0 then
		Ui.label(listFrame, {
			Size = UDim2.new(1, -10, 0, 44),
			TextWrapped = true,
			Text = loading and "Still loading, try again in a moment." or "No inmate levels yet. Build one in the Level Editor and switch it to In game.",
			Font = Ui.BODY,
			TextColor3 = C.MUTED,
			ZIndex = 23,
		})
	end
	for i, e in list do
		local row = Ui.box(listFrame, { Size = UDim2.new(1, -10, 0, 56), BackgroundColor3 = C.PANEL2, LayoutOrder = i, ZIndex = 23 })
		Ui.corner(row)
		Ui.stroke(row, 2)
		Ui.label(row, { Position = UDim2.fromOffset(14, 9), Size = UDim2.new(1, -150, 0, 20), Text = tostring(e.name), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 24 })
		local best = player:GetAttribute("Best_" .. e.index)
		Ui.label(row, { Position = UDim2.fromOffset(14, 33), Size = UDim2.new(1, -150, 0, 14), Text = string.format("%d x %d%s", e.width, e.height, best and ("   ·   best " .. (RANK_TEXT[best] or tostring(best))) or ""), Font = Ui.BODY, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 24 })
		local play = Ui.button(row, "Play", C.ORANGE, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(110, 40), ZIndex = 24 })
		play.Activated:Connect(function()
			closePicker()
			CustomRemote:FireServer("Enter", e.index)
		end)
	end
	local close = Ui.button(panel, "Close", C.STEEL, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(140, 44), ZIndex = 23 })
	close.Activated:Connect(closePicker)
end

CustomRemote.OnClientEvent:Connect(function(action, list, loading)
	if action == "Open" and type(list) == "table" then
		openPicker(list, loading)
	end
end)
player:GetAttributeChangedSignal("InLevel"):Connect(function()
	if (player:GetAttribute("InLevel") or 0) ~= 0 then
		closePicker()
	end
end)

------------------------------------------------------------------------
-- Lobby doors: show which levels this player has unlocked
------------------------------------------------------------------------
local function refreshDoors()
	local lobby = workspace:FindFirstChild("Lobby")
	if not lobby then
		return
	end
	local unlocked = player:GetAttribute("Unlocked") or 1
	for _, d in lobby:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("LevelIndex") then
			local idx = d:GetAttribute("LevelIndex")
			local open = idx <= unlocked
			d.Color = open and Color3.fromRGB(80, 205, 110) or Color3.fromRGB(130, 125, 145)
			local prompt = d:FindFirstChildWhichIsA("ProximityPrompt")
			if prompt then
				prompt.ActionText = open and "Enter" or "Locked"
			end
		end
	end
end
player:GetAttributeChangedSignal("Unlocked"):Connect(refreshDoors)
task.defer(refreshDoors)
