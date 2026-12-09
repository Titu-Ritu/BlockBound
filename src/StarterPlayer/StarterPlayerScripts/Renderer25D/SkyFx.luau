-- SkyFx: depth behind the levels. The dark grey outside becomes a far-off prison
-- wall: big dim stone blocks that scroll slower than the level (parallax), a few
-- barred windows with cold light, and two searchlight beams slowly sweeping across.
-- Kept dark and low-contrast so it never competes with the level itself.
local RunService = game:GetService("RunService")

return function(skyGui, skyPart)
	local W, H = 1800, 900 -- the sky card, in pixels (1 per stud)
	local BASE = Color3.fromRGB(38, 38, 42)
	local BLOCK = Color3.fromRGB(46, 46, 52)
	local function frame(props, parent)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		for k, v in props do
			f[k] = v
		end
		f.Parent = parent
		return f
	end
	local function corner(f, r)
		local c = Instance.new("UICorner")
		c.CornerRadius = r
		c.Parent = f
	end

	-- the wall: a strip of blocks a tile wider than the sky on each side, shifted
	-- with the camera at a fraction of its speed
	local TW, TH = 64, 34
	local wall = frame({ Size = UDim2.fromOffset(W + TW * 4, H), BackgroundTransparency = 1, ZIndex = 2 }, skyGui)
	for r = 0, math.ceil(H / TH) do
		for c = -1, math.ceil((W + TW * 4) / TW) do
			local b = frame({ Position = UDim2.fromOffset(c * TW + (r % 2) * TW / 2 + 3, r * TH + 3), Size = UDim2.fromOffset(TW - 6, TH - 6), BackgroundColor3 = BLOCK, BackgroundTransparency = 0.35, ZIndex = 2 }, wall)
			corner(b, UDim.new(0, 5))
		end
	end
	-- barred windows high up, every so often
	local WIN_GAP = 320
	local wins = frame({ Size = UDim2.fromOffset(W + WIN_GAP * 2, H), BackgroundTransparency = 1, ZIndex = 3 }, skyGui)
	for k = 0, math.ceil((W + WIN_GAP * 2) / WIN_GAP) do
		local w = frame({ Position = UDim2.fromOffset(k * WIN_GAP + 120, 210), Size = UDim2.fromOffset(54, 70), BackgroundColor3 = Color3.fromRGB(120, 140, 170), BackgroundTransparency = 0.78, ZIndex = 3 }, wins)
		corner(w, UDim.new(0, 6))
		for b = 1, 3 do
			frame({ Position = UDim2.fromOffset(b * 54 / 4 - 2, 0), Size = UDim2.fromOffset(4, 70), BackgroundColor3 = BASE, ZIndex = 4 }, w)
		end
		-- a faint spill of light below it
		local spill = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(90, 160), BackgroundColor3 = Color3.fromRGB(120, 140, 170), ZIndex = 3 }, w)
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.93), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = spill
	end
	-- searchlights: long soft beams swinging slowly from below
	local beams = {}
	for k, x in { 0.3, 0.72 } do
		local pivot = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 1.05), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 5 }, skyGui)
		local beam = frame({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(150, 1100), BackgroundColor3 = Color3.fromRGB(255, 236, 180), ZIndex = 5 }, pivot)
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.92), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = beam
		beams[k] = { pivot = pivot, speed = 0.13 + k * 0.04, ph = k * 2.1 }
	end
	-- darker towards the bottom and top so the middle (where the level is) reads best
	local shade = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(14, 14, 18), ZIndex = 8 }, skyGui)
	local sg = Instance.new("UIGradient")
	sg.Rotation = 90
	sg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.35, 1), NumberSequenceKeypoint.new(0.7, 1), NumberSequenceKeypoint.new(1, 0.3) })
	sg.Parent = shade

	RunService.RenderStepped:Connect(function()
		local cx = skyPart.Position.X
		local cy = skyPart.Position.Y
		-- the far wall moves at 40% of the camera's speed, the windows at 30%
		wall.Position = UDim2.fromOffset(-((cx * 0.4) % TW) - TW * 2, ((cy * 0.3) % TH) - TH)
		wins.Position = UDim2.fromOffset(-((cx * 0.3) % WIN_GAP) - WIN_GAP, math.clamp(-cy * 0.3, -150, 150))
		local t = os.clock()
		for _, b in beams do
			b.pivot.Rotation = math.sin(t * b.speed + b.ph) * 28
		end
	end)
end
