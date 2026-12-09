-- MachineStyle: the head machine in the back room. No name, no neon: an old
-- prison contraption bolted (and chained) to the floor. A riveted gunmetal
-- cabinet, a caged window with spare heads tumbling inside, a pressure gauge, a
-- crank wheel, a big pull lever, a smoke stack and a heavy prize-chute flap. The
-- only label is what inmates have scratched into the wall above it.
-- When someone pays (the part's LastSpin attribute changes) it shakes, clanks and
-- hisses for Style.GoobOMatic.revealDelay seconds, then dings.
return function(env)
	local s, INK, WHITE, Style = env.s, env.INK, env.WHITE, env.Style
	local box, corner, round, stroke, new = env.box, env.corner, env.round, env.stroke, env.new
	local surface, decorPart, burst, dust, sparkle = env.surface, env.decorPart, env.burst, env.dust, env.sparkle
	local GUN = Color3.fromRGB(92, 98, 88) -- old institutional green-grey steel
	local DARK = Color3.fromRGB(40, 42, 40)
	local RUST = Color3.fromRGB(140, 72, 40)
	local YELLOW = Color3.fromRGB(230, 186, 40)

	local function shade(f, a, b, rot)
		return new("UIGradient", { Rotation = rot or 90, Color = ColorSequence.new(a, b) }, f)
	end
	local function steel(parent, props, th)
		local f = box(parent, props)
		stroke(f, th or 4)
		shade(f, Color3.fromRGB(215, 220, 210), Color3.fromRGB(120, 124, 118))
		return f
	end
	local function rivetsAround(f, nx, ny)
		for i = 0, nx do
			for _, y in { 0.04, 0.96 } do
				local r = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.04 + i / nx * 0.92, y), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(160, 164, 156), ZIndex = f.ZIndex + 1 })
				round(r)
				stroke(r, 1.5)
			end
		end
		for j = 1, ny - 1 do
			for _, x in { 0.025, 0.975 } do
				local r = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.04 + j / ny * 0.92), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(160, 164, 156), ZIndex = f.ZIndex + 1 })
				round(r)
				stroke(r, 1.5)
			end
		end
	end
	local function rustStreak(parent, x, y, h, z)
		local st = box(parent, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, y), Size = UDim2.new(0, 5, h, 0), BackgroundColor3 = RUST, ZIndex = z })
		corner(st, UDim.new(1, 0))
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.15, 1) }, st)
	end

	-- words scratched into the wall above the machine
	local function scratchings(part)
		local p, sz = part.Position, part.Size
		local W, H = 22, 9
		local card = decorPart({ Name = "Scratchings", Size = Vector3.new(W, H, 0.05), Transparency = 1, CastShadow = false, CFrame = CFrame.new(p.X, p.Y + sz.Y / 2 + H / 2 - 1.5, p.Z - sz.Z / 2 - 0.45) }) -- just in front of the back wall
		local g = surface(card, Enum.NormalId.Back, { light = 0.3 })
		local SCR = Color3.fromRGB(176, 168, 160)
		local function scratch(txt, x, y, w, h, rot)
			for k = 0, 1 do
				-- a dark copy just under the light one makes it read as gouged into the stone
				new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, y, k == 0 and 2 or 0), Size = UDim2.fromScale(w, h), Rotation = rot, BackgroundTransparency = 1, Text = txt, TextScaled = true, Font = Enum.Font.IndieFlower, TextColor3 = k == 0 and Color3.fromRGB(20, 16, 18) or SCR, TextTransparency = k == 0 and 0.5 or 0.15, ZIndex = 2 + k }, g)
			end
		end
		scratch("NEW HEAD", 0.5, 0.2, 0.5, 0.26, -3)
		scratch(Style.GoobOMatic.cost .. " COINS", 0.5, 0.45, 0.36, 0.2, 2)
		scratch("pull it. it bites", 0.83, 0.72, 0.3, 0.13, -7)
		scratch("worth it", 0.16, 0.66, 0.24, 0.13, 6)
		-- a scratched arrow pointing down at it
		local A = SCR
		local function gouge(x, y, len, rot)
			local l = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.new(0, 4, len, 0), Rotation = rot, BackgroundColor3 = A, BackgroundTransparency = 0.15, ZIndex = 3 })
			corner(l, UDim.new(1, 0))
		end
		gouge(0.3, 0.62, 0.26, 4)
		gouge(0.285, 0.73, 0.12, -40)
		gouge(0.318, 0.73, 0.12, 40)
		-- tally marks: everyone who's tried
		for gi = 0, 2 do
			for k = 0, 3 do
				gouge(0.72 + gi * 0.07 + k * 0.012, 0.32, 0.16, 3)
			end
			gouge(0.738 + gi * 0.07, 0.32, 0.2, 60)
		end
	end

	return function(rec, part)
		part.LocalTransparencyModifier = 1
		local g = surface(part, Enum.NormalId.Back, { light = 0.2 })
		local root = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
		scratchings(part)

		-- smoke stack
		local stack = steel(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.74, 0.2), Size = UDim2.fromScale(0.09, 0.16), BackgroundColor3 = DARK, ZIndex = 2 }, 3)
		local cap = steel(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.74, 0.06), Size = UDim2.fromScale(0.14, 0.035), BackgroundColor3 = DARK, ZIndex = 3 }, 3)
		rustStreak(root, 0.72, 0.1, 0.08, 3)
		-- the hopper the heads get tipped into
		local hopper = steel(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.38, 0.2), Size = UDim2.fromScale(0.5, 0.08), BackgroundColor3 = GUN, ZIndex = 2 }, 4)
		corner(hopper, UDim.new(0.2, 0))

		-- cabinet
		local cab = steel(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.47, 0.19), Size = UDim2.fromScale(0.76, 0.69), BackgroundColor3 = GUN, ZIndex = 3 }, 5)
		corner(cab, UDim.new(0.04, 0))
		rivetsAround(cab, 6, 7)
		-- wear: rust from the rivets, a dent, chipped paint
		rustStreak(cab, 0.12, 0.06, 0.3, 4)
		rustStreak(cab, 0.9, 0.5, 0.25, 4)
		local dent = box(cab, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.25, 0.86), Size = UDim2.fromScale(0.18, 0.07), Rotation = -10, BackgroundColor3 = DARK, BackgroundTransparency = 0.55, ZIndex = 4 })
		round(dent)
		for _, c in { { 0.82, 0.12 }, { 0.6, 0.93 } } do
			local chip = box(cab, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(c[1], c[2]), Size = UDim2.fromScale(0.08, 0.04), Rotation = 20, BackgroundColor3 = Color3.fromRGB(180, 184, 176), BackgroundTransparency = 0.3, ZIndex = 4 })
			corner(chip, UDim.new(0.3, 0))
		end

		-- the caged window, spare heads tumbling about inside
		local win = box(cab, { Position = UDim2.fromScale(0.07, 0.07), Size = UDim2.fromScale(0.56, 0.38), BackgroundColor3 = Color3.fromRGB(26, 26, 30), ClipsDescendants = true, ZIndex = 5 })
		corner(win, UDim.new(0.05, 0))
		stroke(win, 4)
		local mystery = {}
		local HEADC = { Color3.fromRGB(226, 190, 150), Color3.fromRGB(160, 200, 120), Color3.fromRGB(150, 160, 220), Color3.fromRGB(220, 150, 150), Color3.fromRGB(230, 210, 120) }
		for i = 1, 5 do
			local hd = box(win, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.24, 0.34), BackgroundColor3 = HEADC[i], ZIndex = 6 })
			corner(hd, UDim.new(0.3, 0))
			stroke(hd, 2.5)
			for _, ex in { 0.32, 0.68 } do
				box(hd, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(ex, 0.45), Size = UDim2.fromScale(0.12, 0.2), BackgroundColor3 = INK, ZIndex = 7 })
			end
			table.insert(mystery, hd)
		end
		-- wire mesh over the glass
		for i = 1, 9 do
			box(win, { Position = UDim2.fromScale(i / 10, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = Color3.fromRGB(150, 154, 146), BackgroundTransparency = 0.2, ZIndex = 8 })
		end
		for j = 1, 5 do
			box(win, { Position = UDim2.fromScale(0, j / 6), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(150, 154, 146), BackgroundTransparency = 0.2, ZIndex = 8 })
		end
		local glare = box(win, { Position = UDim2.fromScale(0.06, 0.08), Size = UDim2.fromScale(0.1, 0.7), Rotation = 12, BackgroundColor3 = WHITE, BackgroundTransparency = 0.82, ZIndex = 9 })
		corner(glare, UDim.new(1, 0))

		-- pressure gauge
		local gauge = box(cab, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.82, 0.17), Size = UDim2.fromScale(0.22, 0.17), BackgroundColor3 = Color3.fromRGB(226, 220, 196), ZIndex = 5 })
		new("UIAspectRatioConstraint", { AspectRatio = 1 }, gauge)
		round(gauge)
		stroke(gauge, 4)
		local redZone = box(gauge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.74, 0.32), Size = UDim2.fromScale(0.24, 0.12), Rotation = 45, BackgroundColor3 = Color3.fromRGB(210, 50, 50), ZIndex = 6 })
		corner(redZone, UDim.new(1, 0))
		local needlePivot = box(gauge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0, 0), BackgroundTransparency = 1, ZIndex = 7 })
		box(needlePivot, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(3, 22), BackgroundColor3 = Color3.fromRGB(180, 30, 30), ZIndex = 7 })
		local hub = box(gauge, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = INK, ZIndex = 8 })
		round(hub)

		-- coin slot plate with the price stamped in
		local slot = steel(cab, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.82, 0.4), Size = UDim2.fromScale(0.22, 0.17), BackgroundColor3 = Color3.fromRGB(150, 140, 100), ZIndex = 5 }, 3)
		corner(slot, UDim.new(0.1, 0))
		box(slot, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), Size = UDim2.fromScale(0.12, 0.38), BackgroundColor3 = INK, ZIndex = 6 })
		new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.58), Size = UDim2.fromScale(0.8, 0.34), BackgroundTransparency = 1, Text = tostring(Style.GoobOMatic.cost) .. "c", TextScaled = true, Font = Enum.Font.SpecialElite, TextColor3 = Color3.fromRGB(50, 44, 30), ZIndex = 6 }, slot)

		-- a row of caged warning lamps
		local bulbs = {}
		for i = 1, 4 do
			local lamp = box(cab, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.13 + (i - 1) * 0.15, 0.53), Size = UDim2.fromScale(0.09, 0.07), BackgroundColor3 = Color3.fromRGB(150, 100, 60), ZIndex = 5 })
			round(lamp)
			stroke(lamp, 2.5)
			box(lamp, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = INK, ZIndex = 6 })
			box(lamp, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = INK, ZIndex = 6 })
			table.insert(bulbs, lamp)
		end

		-- prize chute with a heavy flap
		local chute = box(cab, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.36, 0.64), Size = UDim2.fromScale(0.42, 0.18), BackgroundColor3 = Color3.fromRGB(16, 16, 18), ClipsDescendants = true, ZIndex = 5 })
		corner(chute, UDim.new(0.08, 0))
		stroke(chute, 4)
		local flap = box(chute, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.9, 0.6), BackgroundColor3 = Color3.fromRGB(70, 74, 68), ZIndex = 6 })
		stroke(flap, 2)
		for _, x in { 0.2, 0.8 } do
			local hinge = box(flap, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(0.08, 0.3), BackgroundColor3 = DARK, ZIndex = 7 })
			corner(hinge, UDim.new(0.3, 0))
		end
		-- hazard stripes along the base
		local base = box(cab, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.99), Size = UDim2.fromScale(0.96, 0.08), BackgroundColor3 = INK, ClipsDescendants = true, ZIndex = 5 })
		for k = 0, 12 do
			for j = 0, 2 do
				box(base, { Position = UDim2.new(k / 12, j * 4, (2 - j) / 3, 0), Size = UDim2.new(0, 10, 1 / 3, 1), BackgroundColor3 = YELLOW, ZIndex = 6 })
			end
		end

		-- the crank wheel on the left side
		local wheel = box(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.08, 0.52), Size = UDim2.fromScale(0.15, 0.12), BackgroundTransparency = 1, ZIndex = 6 })
		new("UIAspectRatioConstraint", { AspectRatio = 1 }, wheel)
		local rim = box(wheel, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 })
		round(rim)
		stroke(rim, 6, Color3.fromRGB(150, 40, 40))
		for _, rot in { 0, 60, 120 } do
			box(wheel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -4, 0, 4), Rotation = rot, BackgroundColor3 = Color3.fromRGB(150, 40, 40), ZIndex = 6 })
		end
		local wheelHub = box(wheel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.3), BackgroundColor3 = DARK, ZIndex = 7 })
		round(wheelHub)
		local gear = wheel

		-- the big lever on the right side
		local leverBase = steel(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.88, 0.62), Size = UDim2.fromScale(0.08, 0.1), BackgroundColor3 = DARK, ZIndex = 6 }, 3)
		local leverPivot = box(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.88, 0.62), Size = UDim2.fromScale(0, 0), BackgroundTransparency = 1, ZIndex = 5 })
		local arm = box(leverPivot, { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(9, 100), BackgroundColor3 = Color3.fromRGB(170, 172, 164), ZIndex = 5 })
		stroke(arm, 3)
		local knob = box(arm, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Color3.fromRGB(200, 40, 40), ZIndex = 6 })
		round(knob)
		stroke(knob, 3)
		local shine = box(knob, { Position = UDim2.fromScale(0.2, 0.15), Size = UDim2.fromScale(0.3, 0.25), BackgroundColor3 = WHITE, BackgroundTransparency = 0.4, ZIndex = 7 })
		round(shine)
		local button = arm -- (kept the old name: it is what the spin animates)

		-- feet bolted down, and a chain to a floor ring
		for _, x in { 0.17, 0.77 } do
			local foot = steel(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x, 0.875), Size = UDim2.fromScale(0.16, 0.07), BackgroundColor3 = DARK, ZIndex = 4 }, 3)
			local bolt = box(foot, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = Color3.fromRGB(160, 164, 156), ZIndex = 5 })
			round(bolt)
		end
		for i = 0, 6 do
			local wide = i % 2 == 0
			local l = box(root, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.035 + i * 0.008, 0.7 + i * 0.035), Size = UDim2.fromOffset(wide and 12 or 5, 14), Rotation = -15, BackgroundTransparency = wide and 1 or 0, BackgroundColor3 = Color3.fromRGB(130, 132, 126), ZIndex = 7 })
			corner(l, UDim.new(0.5, 0))
			stroke(l, 3, Color3.fromRGB(130, 132, 126))
		end
		local ring = box(root, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.1, 0.97), Size = UDim2.fromOffset(16, 10), BackgroundTransparency = 1, ZIndex = 7 })
		round(ring)
		stroke(ring, 3, Color3.fromRGB(130, 132, 126))

		-- behaviour
		rec.lastSpin = part:GetAttribute("LastSpin")
		rec.shakeUntil = 0
		rec.nextNoise = 0
		rec.nextPuff = 0
		local gearAngle = 0
		local leverAngle = 20
		local NOISES = { "CLANK!", "HSSS!", "GRIND!", "KA-CHUNK!", "THUNK!" }
		rec.update = function(r, t, dt)
			local spin = part:GetAttribute("LastSpin")
			if spin ~= r.lastSpin then
				r.lastSpin = spin
				r.shakeUntil = t + Style.GoobOMatic.revealDelay
				r.rarity = part:GetAttribute("SpinRarity")
				r.wasShaking = true
			end
			local shaking = t < r.shakeUntil
			local fx = part.Position + Vector3.new(0, 2, 2)
			local stackTop = part.Position + Vector3.new(part.Size.X * 0.24, part.Size.Y * 0.47, 1.5)
			if shaking then
				root.Position = UDim2.new(0.5, math.random(-6, 6), 0.5, math.random(-4, 4))
				root.Rotation = math.random(-20, 20) / 10
				leverAngle += (160 - leverAngle) * math.min(1, dt * 14) -- yanked down
				if t > r.nextNoise then
					r.nextNoise = t + 0.35
					burst(fx + Vector3.new(math.random(-4, 4), math.random(-2, 4), 0), NOISES[math.random(1, #NOISES)], Color3.fromRGB(230, 200, 120), 4)
					dust(part.Position - Vector3.new(0, 7, -3), 3)
				end
				if t > r.nextPuff then
					r.nextPuff = t + 0.2
					dust(stackTop, 2) -- smoke out of the stack
				end
			else
				root.Position = UDim2.fromScale(0.5, 0.5)
				root.Rotation = 0
				leverAngle += (20 - leverAngle) * math.min(1, dt * 3)
				if r.wasShaking then
					r.wasShaking = false
					local rr = Style.RarityById[r.rarity or "Common"] or Style.Rarities[1]
					burst(fx + Vector3.new(0, 3, 0), "DING!", rr.color, 6)
					sparkle(fx, rr.color, 14)
					flap.Size = UDim2.fromScale(0.9, 0.15) -- the flap swings open
					task.delay(0.8, function()
						flap.Size = UDim2.fromScale(0.9, 0.6)
					end)
				end
				-- now and then a lazy puff from the stack
				if t > r.nextPuff then
					r.nextPuff = t + 4 + math.random() * 4
					dust(stackTop, 1)
				end
			end
			leverPivot.Rotation = leverAngle
			gearAngle += dt * (shaking and 700 or 25)
			gear.Rotation = gearAngle
			needlePivot.Rotation = shaking and (60 + math.sin(t * 40) * 20) or (-50 + math.noise(t * 0.8) * 25)
			for i, b in bulbs do
				local on
				if shaking then
					on = math.random() > 0.4
				else
					on = math.floor(t * 1.2 + i * 0.5) % 4 == 0
				end
				b.BackgroundColor3 = on and (shaking and Color3.fromRGB(255, 70, 50) or Color3.fromRGB(255, 190, 80)) or Color3.fromRGB(90, 70, 50)
			end
			for i, hd in mystery do
				local sp = shaking and 9 or 1.1
				hd.Position = UDim2.fromScale(0.5 + math.sin(t * sp + i * 1.7) * 0.32, 0.55 + math.cos(t * sp * 1.3 + i * 2.3) * 0.25)
				hd.Rotation = math.sin(t * sp + i) * 40
			end
		end
	end
end
