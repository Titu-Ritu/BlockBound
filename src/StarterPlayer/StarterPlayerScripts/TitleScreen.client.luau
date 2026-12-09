-- TitleScreen: shown once when you join. A dark cell-block wall behind prison bars,
-- the GOOBER BREAKOUT marquee with chasing bulbs and a goober bobbing beside it.
-- A bar fills while the game's pictures load, then "PRESS ANY KEY" blinks; pressing
-- a key (or tapping) slams the bars up out of the way and fades into the lobby.
-- Your goober can't move until then.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local INK = Color3.fromRGB(28, 20, 40)
local GOLD = Color3.fromRGB(255, 200, 50)
local CREAM = Color3.fromRGB(255, 246, 224)
local PURPLE = Color3.fromRGB(60, 24, 70)
local STEEL = Color3.fromRGB(92, 94, 106)

local function new(cls, props, parent)
	local o = Instance.new(cls)
	for k, v in props or {} do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local function round(o, r)
	new("UICorner", { CornerRadius = r or UDim.new(0, 12) }, o)
end
local function outline(o, t, c)
	return new("UIStroke", { Thickness = t, Color = c or INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end

-- hold the goober still while the title is up
player:SetAttribute("Frozen", true)

local gui = new("ScreenGui", { Name = "TitleScreen", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 100, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local root = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(30, 30, 34), BorderSizePixel = 0 }, gui)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(58, 56, 64), Color3.fromRGB(22, 22, 26)) }, root)

-- the back wall: faint blocks
for r = 0, 11 do
	for c = 0, 9 do
		local b = new("Frame", { Position = UDim2.fromScale((c + (r % 2) * 0.5) / 9 - 0.05, r / 11), Size = UDim2.new(1 / 9, -6, 1 / 11, -6), BackgroundColor3 = Color3.fromRGB(70, 68, 78), BackgroundTransparency = 0.82, BorderSizePixel = 0 }, root)
		round(b, UDim.new(0, 6))
	end
end
-- a soft warm glow behind the sign
for k, sz in { 1.25, 0.95, 0.65 } do
	local glow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(sz, sz * 0.9), BackgroundColor3 = Color3.fromRGB(255, 214, 140), BackgroundTransparency = 0.93 - k * 0.01, BorderSizePixel = 0, ZIndex = 1 }, root)
	round(glow, UDim.new(0.5, 0))
end

-- the marquee
local shadow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.506, 0.415), Size = UDim2.fromScale(0.62, 0.26), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 4 }, root)
new("UIAspectRatioConstraint", { AspectRatio = 3.4 }, shadow)
new("UICorner", { CornerRadius = UDim.new(0.12, 0) }, shadow)
local sign = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.62, 0.26), BackgroundColor3 = PURPLE, ZIndex = 5 }, root)
new("UIAspectRatioConstraint", { AspectRatio = 3.4 }, sign)
round(sign, UDim.new(0.12, 0))
outline(sign, 6, GOLD)
local logo = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.86, 0.5), BackgroundTransparency = 1, Text = "MISFIT BREAKOUT", Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.fromRGB(255, 220, 90), ZIndex = 7 }, sign)
new("UIStroke", { Thickness = 5, Color = INK }, logo)
local sub = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromScale(0.6, 0.14), BackgroundTransparency = 1, Text = "A CO-OP PRISON ESCAPE", Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = CREAM, ZIndex = 7 }, sign)
new("UIStroke", { Thickness = 2, Color = INK }, sub)
-- chasing bulbs round the edge
local bulbs = {}
local function bulb(x, y)
	local b = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(0.022, 0.075), BackgroundColor3 = GOLD, ZIndex = 6 }, sign)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, b)
	round(b, UDim.new(0.5, 0))
	outline(b, 2)
	table.insert(bulbs, b)
end
for k = 0, 15 do
	bulb(0.04 + k * 0.92 / 15, 0.08)
end
for k = 1, 3 do
	bulb(0.96, 0.08 + k * 0.84 / 4)
end
for k = 15, 0, -1 do
	bulb(0.04 + k * 0.92 / 15, 0.92)
end
for k = 3, 1, -1 do
	bulb(0.04, 0.08 + k * 0.84 / 4)
end

-- a goober beside it
local goober = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.83, 0.62), Size = UDim2.fromScale(0.1, 0.3), BackgroundTransparency = 1, Image = "rbxassetid://74368290578431", ImageRectOffset = Vector2.new(0, 0), ImageRectSize = Vector2.new(149, 235), ScaleType = Enum.ScaleType.Fit, ZIndex = 8 }, root)
new("UIAspectRatioConstraint", { AspectRatio = 149 / 235 }, goober)

-- loading bar, then the prompt
local barBack = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(0.3, 0.028), BackgroundColor3 = Color3.fromRGB(40, 38, 46), ZIndex = 5 }, root)
round(barBack, UDim.new(0.5, 0))
outline(barBack, 3)
local barFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, ZIndex = 6 }, barBack)
round(barFill, UDim.new(0.5, 0))
local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local prompt = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.fromScale(0.3, 0.07), BackgroundTransparency = 0.25, BackgroundColor3 = Color3.fromRGB(26, 24, 30), Text = touch and "TAP TO START" or "PRESS ANY KEY", Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = CREAM, Visible = false, ZIndex = 6 }, root)
new("UIStroke", { Thickness = 3, Color = INK }, prompt)
round(prompt, UDim.new(0.5, 0))
new("UIPadding", { PaddingTop = UDim.new(0.18, 0), PaddingBottom = UDim.new(0.18, 0) }, prompt)

-- prison bars behind the sign and the goober
local bars = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, root)
local NB = 9
for k = 1, NB do
	local b = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(k / (NB + 1), 0), Size = UDim2.new(0, 18, 1, 0), BackgroundColor3 = STEEL, ZIndex = 3 }, bars)
	outline(b, 3)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 72, 84)), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(180, 184, 196)), ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 62, 72)) }) }, b)
end
for _, y in { 0.12, 0.88 } do
	local rail = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 16), BackgroundColor3 = STEEL, ZIndex = 4 }, bars)
	outline(rail, 3)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(170, 174, 186), Color3.fromRGB(64, 66, 76)) }, rail)
end

-- intro: the marquee drops in
local signScale = new("UIScale", { Scale = 0.6 }, sign)
TweenService:Create(signScale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

local t0 = os.clock()
local conn = RunService.RenderStepped:Connect(function()
	local t = os.clock() - t0
	for i, b in bulbs do
		local on = math.floor(t * 8 - i) % 3 == 0
		b.BackgroundColor3 = on and Color3.fromRGB(255, 244, 180) or Color3.fromRGB(150, 110, 30)
	end
	goober.Position = UDim2.fromScale(0.83, 0.62 + math.abs(math.sin(t * 3)) * -0.015)
	goober.Rotation = math.sin(t * 3) * 3
	logo.Rotation = math.sin(t * 1.3) * 1.2
	if prompt.Visible then
		prompt.TextTransparency = 0.15 + 0.5 * (0.5 + 0.5 * math.sin(t * 5))
	end
end)

-- load the main pictures, filling the bar as they come in
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local assets = {
	"rbxassetid://74368290578431", "rbxassetid://87519276101705", -- the goober
	"rbxassetid://84423496016791", "rbxassetid://118473558741708", -- gem, contraband
	"rbxassetid://119459942823431", -- canisters
}
local done = 0
local list = {}
for _, id in assets do
	table.insert(list, new("ImageLabel", { Image = id }))
end
task.spawn(function()
	for _, img in list do
		ContentProvider:PreloadAsync({ img })
		done += 1
		TweenService:Create(barFill, TweenInfo.new(0.25), { Size = UDim2.fromScale(done / #list, 1) }):Play()
	end
end)
local waitStart = os.clock()
while done < #list and os.clock() - waitStart < 8 do
	task.wait(0.05)
end
task.wait(math.max(0, 1.2 - (os.clock() - t0))) -- always show the title for a moment
barBack.Visible = false
prompt.Visible = true

-- any key, click or tap starts
local started = false
local function start()
	if started then
		return
	end
	started = true
	prompt.Visible = false
	local clank = new("Sound", { SoundId = "rbxassetid://9114885622", Volume = 0.5 }, SoundService)
	clank:Play()
	game:GetService("Debris"):AddItem(clank, 3)
	-- bars slam up, then everything fades into the lobby
	TweenService:Create(bars, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = UDim2.fromScale(0, -1.15) }):Play()
	TweenService:Create(signScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
	shadow.Visible = false
	task.wait(0.45)
	local fade = TweenInfo.new(0.6)
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
			if d:IsA("TextLabel") then
				TweenService:Create(d, fade, { TextTransparency = 1 }):Play()
			elseif d:IsA("ImageLabel") then
				TweenService:Create(d, fade, { ImageTransparency = 1 }):Play()
			end
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, fade, { Transparency = 1 }):Play()
		end
	end
	TweenService:Create(root, fade, { BackgroundTransparency = 1 }):Play()
	if player:GetAttribute("Frozen") == true then
		player:SetAttribute("Frozen", false)
	end
	task.wait(0.65)
	conn:Disconnect()
	gui:Destroy()
end
local c1 = UserInputService.InputBegan:Connect(function(input)
	local ty = input.UserInputType
	if ty == Enum.UserInputType.Keyboard or ty == Enum.UserInputType.MouseButton1 or ty == Enum.UserInputType.Touch or ty.Name:find("Gamepad") then
		start()
	end
end)
gui.Destroying:Connect(function()
	c1:Disconnect()
end)
