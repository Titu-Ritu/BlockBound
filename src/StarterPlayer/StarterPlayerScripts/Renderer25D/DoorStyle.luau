-- DoorStyle: the doorways between the cafeteria, the machine room and the cell
-- blocks, drawn as heavy prison security doors: a riveted steel frame with worn
-- hazard stripes, a lit sign in the destination's colour (it sputters now and
-- then), a status light that turns green when you step up, and a barred gate that
-- slides up into the frame as you approach. The opening keeps the old size and
-- name ("Doorway") so the walk-through animation still lines up.
local Players = game:GetService("Players")

return function(env)
	local INK, box, corner, round, stroke, new = env.INK, env.box, env.corner, env.round, env.stroke, env.new
	local TITLE = env.titleFont
	local STEEL = Color3.fromRGB(86, 88, 104)
	local YELLOW = Color3.fromRGB(240, 196, 40)

	-- per destination: sign light, the room glimpsed through the door, an icon
	local THEMES = {
		CAFETERIA = { sign = Color3.fromRGB(255, 168, 70), top = Color3.fromRGB(80, 52, 40), bottom = Color3.fromRGB(214, 160, 104), icon = "cutlery" },
		MAINTENANCE = { sign = Color3.fromRGB(240, 196, 90), top = Color3.fromRGB(30, 32, 30), bottom = Color3.fromRGB(96, 104, 90), icon = "coin" },
	}
	local CELLS = { sign = Color3.fromRGB(150, 214, 255), top = Color3.fromRGB(26, 34, 52), bottom = Color3.fromRGB(84, 112, 150), icon = "bars" }

	local function shade(f, a, b, rot)
		return new("UIGradient", { Rotation = rot or 90, Color = ColorSequence.new(a, b) }, f)
	end

	-- a post of yellow/ink hazard stripes. Each stripe is a stepped slant (three
	-- offset slices), so it stays inside the post with no rotation to clip
	local function hazard(parent, props)
		props.BackgroundColor3 = INK
		props.BorderSizePixel = 0
		props.ClipsDescendants = true
		local g = new("Frame", props, parent)
		local z = props.ZIndex
		local STEP, GAP = 22, 0
		for y = -STEP, 300, STEP do
			for k = 0, 2 do
				box(g, { Position = UDim2.new(k / 3, 0, 0, y + (2 - k) * 4), Size = UDim2.new(1 / 3, 1, 0, 10), BackgroundColor3 = YELLOW, ZIndex = z })
			end
		end
		-- worn: scuffs where the paint has rubbed off
		for _, y in { 0.3, 0.72 } do
			local sc = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.9, 0.06), BackgroundColor3 = Color3.fromRGB(60, 58, 70), BackgroundTransparency = 0.35, ZIndex = z })
			round(sc)
		end
		stroke(g, 3)
		return g
	end

	return function(f, part)
		local text = part:GetAttribute("Text") or ""
		local th = THEMES[text] or CELLS
		local px = part.Size.X * env.s -- the canvas width in pixels

		-- the steel frame
		local frame = box(f, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = STEEL, ZIndex = 1 })
		corner(frame, UDim.new(0.05, 0))
		stroke(frame, 4)
		shade(frame, Color3.fromRGB(196, 198, 214), Color3.fromRGB(110, 110, 128))
		-- rivets round the frame
		for _, x in { 0.05, 0.95 } do
			for y = 0.08, 0.96, 0.11 do
				local rv = box(frame, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Color3.fromRGB(150, 152, 168), ZIndex = 2 })
				round(rv)
				stroke(rv, 1.5)
			end
		end
		-- hazard posts either side of the opening
		for _, x in { 0.065, 0.935 } do
			hazard(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 1), Size = UDim2.fromScale(0.07, 0.6), ZIndex = 3 })
		end

		-- the room beyond
		local hole = box(f, { Name = "Doorway", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.74, 0.62), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2 })
		corner(hole, UDim.new(0.04, 0))
		stroke(hole, 4)
		shade(hole, th.top, th.bottom)
		-- a lamp light falling into the room
		local spill = box(hole, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.7, 1), BackgroundColor3 = th.sign, ZIndex = 2 })
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.6, 1) }, spill)
		if th.icon == "cutlery" then
			-- tables and stools
			for _, x in { 0.28, 0.72 } do
				box(hole, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.84), Size = UDim2.fromScale(0.34, 0.06), BackgroundColor3 = Color3.fromRGB(46, 30, 26), ZIndex = 3 })
				box(hole, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.82), Size = UDim2.fromScale(0.05, 0.18), BackgroundColor3 = Color3.fromRGB(46, 30, 26), ZIndex = 3 })
			end
		elseif th.icon == "coin" then
			-- the glow of a machine round the corner
			local m = box(hole, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.72, 1), Size = UDim2.fromScale(0.34, 0.62), BackgroundColor3 = Color3.fromRGB(34, 38, 34), ZIndex = 3 })
			corner(m, UDim.new(0.08, 0))
			local scr = box(m, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.14), Size = UDim2.fromScale(0.64, 0.3), BackgroundColor3 = Color3.fromRGB(255, 190, 90), ZIndex = 4 })
			corner(scr, UDim.new(0.15, 0))
		else
			-- a corridor of cell doors
			for k, x in { 0.2, 0.5, 0.8 } do
				local cd = box(hole, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.92), Size = UDim2.fromScale(0.18 - k * 0.02, 0.5 - k * 0.06), BackgroundColor3 = Color3.fromRGB(20, 26, 40), ZIndex = 3 })
				for b = 1, 3 do
					box(cd, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(b / 4, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = Color3.fromRGB(90, 110, 140), ZIndex = 4 })
				end
			end
		end
		-- the floor of the room
		box(hole, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.1), BackgroundColor3 = Color3.fromRGB(20, 16, 24), BackgroundTransparency = 0.3, ZIndex = 3 })

		-- the barred gate, raised while someone stands at the door
		local gate = box(hole, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8 })
		for b = 1, 6 do
			local bar = box(gate, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(b / 7, 0), Size = UDim2.new(0, 7, 1, 0), BackgroundColor3 = Color3.fromRGB(120, 122, 138), ZIndex = 8 })
			stroke(bar, 2)
			shade(bar, Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 165), 0)
		end
		for _, y in { 0.06, 0.55 } do
			local cross = box(gate, { Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(104, 106, 122), ZIndex = 9 })
			stroke(cross, 2)
		end

		-- threshold plate
		local sill = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(0.8, 0, 0, 8), BackgroundColor3 = Color3.fromRGB(70, 70, 84), ZIndex = 10 })
		stroke(sill, 2)

		-- the lit sign: a dark lightbox, letters glowing in the room's colour
		local sign = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.fromScale(0.82, 0.19), BackgroundColor3 = Color3.fromRGB(24, 22, 32), ZIndex = 4 })
		corner(sign, UDim.new(0.12, 0))
		stroke(sign, 4)
		local glow = box(sign, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.96, 0.84), BackgroundColor3 = th.sign, BackgroundTransparency = 0.82, ZIndex = 5 })
		corner(glow, UDim.new(0.12, 0))
		local hasIcon = th.icon ~= "bars"
		local label = new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = TITLE, Text = text, TextColor3 = th.sign, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(hasIcon and 0.24 or 0.07, 0.52), Size = UDim2.fromScale(hasIcon and 0.7 or 0.86, 0.6), ZIndex = 6 }, sign)
		new("UIStroke", { Thickness = 1.5, Color = Color3.new(1, 1, 1), Transparency = 0.6 }, label)
		local icon = box(sign, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.13, 0.5), Size = UDim2.fromScale(0.16, 0.7), BackgroundTransparency = 1, ZIndex = 6 })
		if th.icon == "cutlery" then
			for _, rot in { -25, 25 } do
				local u = box(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 1), Rotation = rot, BackgroundColor3 = th.sign, ZIndex = 6 })
				corner(u, UDim.new(0.5, 0))
			end
		elseif th.icon == "coin" then
			local c = box(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1, ZIndex = 6 })
			new("UIAspectRatioConstraint", { AspectRatio = 1 }, c)
			round(c)
			new("UIStroke", { Thickness = 3, Color = th.sign }, c)
			new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = TITLE, Text = "$", TextColor3 = th.sign, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, c)
		end
		-- sign brackets
		for _, x in { 0.25, 0.75 } do
			box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, 0.1), Size = UDim2.fromScale(0.03, 0.04), BackgroundColor3 = INK, ZIndex = 4 })
		end

		-- status light in a wire cage, top right of the opening
		local lampHolder = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.86, 0.335), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, ZIndex = 6 })
		local lampGlow = box(lampHolder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(2.6, 2.6), BackgroundColor3 = Color3.fromRGB(255, 60, 60), BackgroundTransparency = 0.7, ZIndex = 5 })
		round(lampGlow)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, lampGlow)
		local lamp = box(lampHolder, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 60, 60), ZIndex = 6 })
		round(lamp)
		stroke(lamp, 2.5)
		for _, x in { 0.33, 0.67 } do
			box(lampHolder, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = INK, ZIndex = 7 })
		end

		-- a rust streak running down from the sign
		local rust = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.3, 0.29), Size = UDim2.fromOffset(6, 30), BackgroundColor3 = Color3.fromRGB(140, 72, 40), ZIndex = 2 })
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.2, 1) }, rust)

		-- animation: gate rises / falls with the player's distance; the sign sputters
		local open = 0
		local seed = (part.Position.X % 7) * 1.3
		local RED, GREEN = Color3.fromRGB(255, 60, 60), Color3.fromRGB(80, 240, 120)
		local p, sz = part.Position, part.Size
		local floorY = p.Y - sz.Y / 2
		return function(t, dt)
			dt = dt or 1 / 60
			local plr = Players.LocalPlayer
			local hrp = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			local near = hrp and math.abs(hrp.Position.X - p.X) < 7 and hrp.Position.Y - floorY < 8 and hrp.Position.Y > floorY - 1
			local goal = near and 1 or 0
			open += (goal - open) * math.min(1, dt * (near and 7 or 4))
			gate.Position = UDim2.fromScale(0, -1.02 * open)
			local col = near and GREEN or RED
			lamp.BackgroundColor3, lampGlow.BackgroundColor3 = col, col
			-- a tired sign: every so often it stutters off for a moment
			local c = (t + seed) % 6.5
			local on = not (c < 0.5 and math.floor(t * 18) % 3 == 0)
			label.TextTransparency = on and 0 or 0.75
			glow.BackgroundTransparency = on and 0.82 or 0.95
		end
	end
end
