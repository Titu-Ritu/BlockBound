-- LobbyProps: the cafeteria's entrance on the cell block's ground floor (a stone
-- and steel front with a lit sign, a hazard-striped lintel and a half-raised
-- security shutter) and, right above it on the top floor, the locked kitchen
-- door (a huge frozen vault door: beacons, chains, padlock, lock wheel, frost).
-- Drawn by Renderer25D (BUILD.prop), which passes its helpers in.
return function(env)
	local s, INK = env.s, env.INK
	local box, corner, round, stroke, new, text = env.box, env.corner, env.round, env.stroke, env.new, env.text
	local PROP, player, worldCone = env.PROP, env.player, env.worldCone

	local function at(parent, x, y, w, h, props)
		props = props or {}
		props.Position = UDim2.fromScale(x, y)
		props.Size = UDim2.fromScale(w, h)
		return box(parent, props)
	end
	local function grad(o, c1, c2, rot)
		return new("UIGradient", { Rotation = rot or 90, Color = ColorSequence.new(c1, c2) }, o)
	end
	local function hrp()
		local c = player and player.Character
		return c and c:FindFirstChild("HumanoidRootPart")
	end
	local function rivet(parent, x, y, size, col)
		local r = box(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.new(0, size or s * 0.22, 0, size or s * 0.22), BackgroundColor3 = col or Color3.fromRGB(176, 166, 160), ZIndex = parent.ZIndex + 1 })
		round(r)
		stroke(r, 1.5)
		return r
	end
	-- yellow and ink warning stripes
	local function hazard(parent, x, y, w, h, z)
		local hz = at(parent, x, y, w, h, { BackgroundColor3 = Color3.fromRGB(170, 134, 38), ClipsDescendants = true, ZIndex = z })
		stroke(hz, 2)
		for k = -3, 24 do
			box(hz, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, k * s * 0.7, 0.5, 0), Size = UDim2.new(0, s * 0.3, 4, 0), Rotation = 35, BackgroundColor3 = INK, ZIndex = z })
		end
		return hz
	end

	-- the lobby's own colours: warm stone, steel, brass, orange and cream
	local STONE = Color3.fromRGB(74, 64, 62)
	local STEEL = Color3.fromRGB(58, 54, 62)
	local DARK = Color3.fromRGB(30, 26, 30)
	local ORANGE = Color3.fromRGB(172, 82, 34)
	local CREAM = Color3.fromRGB(210, 200, 184)
	local AMBER = Color3.fromRGB(224, 160, 74)
	local AMBER_OFF = Color3.fromRGB(120, 84, 50)
	local GOLD = Color3.fromRGB(170, 124, 46)
	local ICE = Color3.fromRGB(108, 126, 144)

	------------------------------------------------------------------
	-- the cafeteria entrance (ground floor)
	------------------------------------------------------------------
	PROP.cafeEntrance = function(f, part)
		-- stone front, laid in blocks, with steel corner posts
		local front = at(f, 0.03, 0.3, 0.94, 0.7, { BackgroundColor3 = STONE, ZIndex = 1 })
		corner(front, UDim.new(0, s * 0.3))
		stroke(front, 4)
		grad(front, Color3.fromRGB(220, 214, 214), Color3.fromRGB(110, 100, 104))
		local rows = 7
		for r = 1, rows - 1 do
			at(front, 0, r / rows, 1, 0, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = DARK, BackgroundTransparency = 0.55, ZIndex = 1 })
		end
		for r = 0, rows - 1 do
			for c = 0, 4 do
				local x = (c + (r % 2) * 0.5) / 4.5
				if x > 0.02 and x < 0.98 then
					box(front, { Position = UDim2.fromScale(x, r / rows), Size = UDim2.new(0, 2, 1 / rows, 0), BackgroundColor3 = DARK, BackgroundTransparency = 0.55, ZIndex = 1 })
				end
			end
		end
		for _, x in { 0, 0.955 } do
			local post = at(front, x, 0, 0.045, 1, { BackgroundColor3 = STEEL, ZIndex = 2 })
			stroke(post, 2)
			for k = 1, 6 do
				rivet(post, 0.5, k / 7)
			end
		end
		hazard(front, 0, 0, 1, 0.07, 2)

		-- the doorway: warm light inside, a serving counter, a hanging lamp
		local door = at(f, 0.25, 0.42, 0.5, 0.58, { Name = "Doorway", BackgroundColor3 = Color3.fromRGB(255, 200, 130), ZIndex = 3 })
		stroke(door, 4)
		grad(door, Color3.fromRGB(178, 132, 84), Color3.fromRGB(46, 28, 24))
		at(door, 0.495, 0.28, 0.01, 0.16, { BackgroundColor3 = DARK, ZIndex = 4 })
		local lamp = at(door, 0.4, 0.42, 0.2, 0.06, { BackgroundColor3 = AMBER, ZIndex = 4 })
		corner(lamp, UDim.new(0.5, 0))
		stroke(lamp, 2)
		local counter = at(door, 0.06, 0.7, 0.88, 0.3, { BackgroundColor3 = Color3.fromRGB(86, 70, 64), ZIndex = 4 })
		stroke(counter, 3)
		at(counter, 0, 0, 1, 0.18, { BackgroundColor3 = Color3.fromRGB(116, 110, 116), ZIndex = 5 })
		for k, x in { 0.2, 0.5, 0.8 } do
			local pot = at(door, x - 0.07, 0.6, 0.14, 0.1, { BackgroundColor3 = (k == 2) and ORANGE or Color3.fromRGB(100, 100, 108), ZIndex = 4 })
			corner(pot, UDim.new(0, s * 0.08))
			stroke(pot, 2)
		end
		-- a security shutter, rolled half way up
		local shutter = at(door, 0, 0, 1, 0.26, { BackgroundColor3 = Color3.fromRGB(150, 146, 154), ZIndex = 6 })
		stroke(shutter, 3)
		grad(shutter, Color3.fromRGB(150, 146, 154), Color3.fromRGB(70, 66, 74))
		for k = 1, 4 do
			at(shutter, 0, k / 5, 1, 0, { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = INK, BackgroundTransparency = 0.4, ZIndex = 6 })
		end
		local handle = at(shutter, 0.36, 0.84, 0.28, 0.16, { BackgroundColor3 = ORANGE, ZIndex = 7 })
		corner(handle, UDim.new(0.5, 0))
		stroke(handle, 2)
		-- steel door posts
		for _, x in { 0.225, 0.75 } do
			local jamb = at(f, x, 0.42, 0.025, 0.58, { BackgroundColor3 = STEEL, ZIndex = 5 })
			stroke(jamb, 2)
		end

		-- left: today's menu on a chalkboard in a steel frame
		local board = at(f, 0.065, 0.46, 0.15, 0.3, { BackgroundColor3 = Color3.fromRGB(42, 52, 48), ZIndex = 3 })
		corner(board, UDim.new(0, s * 0.1))
		stroke(board, 4, DARK)
		new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Enum.Font.GothamBlack, Text = "TODAY", TextColor3 = AMBER, Position = UDim2.fromScale(0.1, 0.06), Size = UDim2.fromScale(0.8, 0.2), ZIndex = 4 }, board)
		for k, item in { "LOAF?", "GRUEL", "MORE GRUEL" } do
			new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Enum.Font.GothamBold, Text = item, TextColor3 = Color3.fromRGB(232, 230, 220), Position = UDim2.fromScale(0.1, 0.12 + k * 0.22), Size = UDim2.fromScale(0.8, 0.16), ZIndex = 4 }, board)
		end
		-- right: a warning plate and a stack of trays
		local rule = at(f, 0.785, 0.46, 0.15, 0.16, { BackgroundColor3 = Color3.fromRGB(170, 134, 38), ZIndex = 3 })
		corner(rule, UDim.new(0, s * 0.1))
		stroke(rule, 3)
		new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Enum.Font.GothamBlack, Text = "NO FOOD\nFIGHTS", TextColor3 = INK, Position = UDim2.fromScale(0.08, 0.08), Size = UDim2.fromScale(0.84, 0.84), ZIndex = 4 }, rule)
		for k = 0, 3 do
			local tray = at(f, 0.785, 0.84 - k * 0.028, 0.15, 0.024, { BackgroundColor3 = (k % 2 == 0) and ORANGE or Color3.fromRGB(150, 150, 160), ZIndex = 3 })
			corner(tray, UDim.new(0.4, 0))
			stroke(tray, 2)
		end

		-- the sign hangs from two short chains
		for _, x in { 0.2, 0.8 } do
			for k = 0, 2 do
				local link = at(f, x - 0.008, 0.25 + k * 0.017, 0.016, 0.022, { BackgroundTransparency = 1, ZIndex = 7 })
				corner(link, UDim.new(0.5, 0))
				stroke(link, 2.5, Color3.fromRGB(140, 136, 146))
			end
		end
		-- the sign: a riveted steel box, an orange inner rim, amber bulbs that chase
		local sign = at(f, 0.05, 0.01, 0.9, 0.25, { BackgroundColor3 = DARK, ZIndex = 8 })
		corner(sign, UDim.new(0, s * 0.3))
		stroke(sign, 4)
		grad(sign, Color3.fromRGB(200, 196, 200), Color3.fromRGB(120, 112, 120))
		local panel = at(sign, 0.07, 0.25, 0.86, 0.5, { BackgroundColor3 = Color3.fromRGB(34, 30, 36), ZIndex = 9 })
		corner(panel, UDim.new(0, s * 0.15))
		stroke(panel, 3, ORANGE)
		local name = text(panel, { Text = "CAFETERIA", TextColor3 = CREAM, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.68, 0.8), ZIndex = 10 })
		local fork = at(panel, 0.04, 0.14, 0.07, 0.72, { BackgroundTransparency = 1, ZIndex = 10 })
		at(fork, 0.42, 0.45, 0.16, 0.55, { BackgroundColor3 = ORANGE, ZIndex = 10 })
		at(fork, 0.05, 0.3, 0.9, 0.18, { BackgroundColor3 = ORANGE, ZIndex = 10 })
		for _, x in { 0.05, 0.42, 0.79 } do
			at(fork, x, 0, 0.16, 0.36, { BackgroundColor3 = ORANGE, ZIndex = 10 })
		end
		local spoon = at(panel, 0.89, 0.14, 0.07, 0.72, { BackgroundTransparency = 1, ZIndex = 10 })
		at(spoon, 0.42, 0.4, 0.16, 0.6, { BackgroundColor3 = ORANGE, ZIndex = 10 })
		local bowl = at(spoon, 0.05, 0, 0.9, 0.46, { BackgroundColor3 = ORANGE, ZIndex = 10 })
		corner(bowl, UDim.new(0.5, 0))
		for _, x in { 0.025, 0.975 } do
			for _, y in { 0.2, 0.8 } do
				rivet(sign, x, y)
			end
		end
		-- grime and rust running down the stone
		for _, st in { { 0.12, 0.5 }, { 0.2, 0.3 }, { 0.8, 0.45 }, { 0.9, 0.25 }, { 0.5, 0.12 } } do
			local streak = at(front, st[1], 0.07, 0.012, st[2], { BackgroundColor3 = Color3.fromRGB(70, 34, 20), ZIndex = 2 })
			new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.3, 1) }, streak)
		end

		-- a weak glow from the doorway onto the floor
		local p, sz = part.Position, part.Size
		if worldCone then
			pcall(worldCone, p.X, p.Y + sz.Y / 2 - sz.Y * 0.45, p.Z + 0.5, { topW = sz.X * 0.45, maxW = sz.X * 0.8, spread = 0.25, color = Color3.fromRGB(200, 140, 80), a0 = 0.9, a1 = 0.97 })
		end

		-- the lamp inside flickers now and then
		local LAMP_ON, LAMP_OFF = lamp.BackgroundColor3, Color3.fromRGB(70, 50, 36)
		return function(t)
			local c = t % 5.3
			local off = (c > 4.6 and c < 4.7) or (c > 4.8 and c < 4.95)
			lamp.BackgroundColor3 = off and LAMP_OFF or LAMP_ON
		end
	end

	------------------------------------------------------------------
	-- the locked kitchen door (top floor, right above the cafeteria)
	------------------------------------------------------------------
	PROP.lockedDoor = function(f, part)
		-- the header: an orange plate with a chef's hat, flanked by warning beacons
		local plate = at(f, 0.14, 0.005, 0.72, 0.16, { BackgroundColor3 = ORANGE, ZIndex = 4 })
		corner(plate, UDim.new(0, s * 0.25))
		stroke(plate, 4)
		grad(plate, Color3.fromRGB(220, 210, 204), Color3.fromRGB(140, 120, 112))
		text(plate, { Text = "KITCHEN", TextColor3 = CREAM, Position = UDim2.fromScale(0.24, 0.06), Size = UDim2.fromScale(0.62, 0.58), ZIndex = 5 })
		local strip = at(plate, 0.24, 0.66, 0.62, 0.26, { BackgroundColor3 = DARK, ZIndex = 5 })
		corner(strip, UDim.new(0, s * 0.08))
		new("TextLabel", { BackgroundTransparency = 1, TextScaled = true, Font = Enum.Font.GothamBlack, Text = "STAFF ONLY", TextColor3 = AMBER, Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.9, 0.8), ZIndex = 6 }, strip)
		-- chef's hat
		local hat = at(plate, 0.05, 0.12, 0.15, 0.76, { BackgroundTransparency = 1, ZIndex = 5 })
		for _, c in { { 0.0, 0.05 }, { 0.32, 0.0 }, { 0.6, 0.05 } } do
			local puff = at(hat, c[1], c[2], 0.42, 0.5, { BackgroundColor3 = CREAM, ZIndex = 5 })
			round(puff)
			stroke(puff, 2)
		end
		local band = at(hat, 0.12, 0.5, 0.76, 0.42, { BackgroundColor3 = CREAM, ZIndex = 6 })
		corner(band, UDim.new(0, s * 0.06))
		stroke(band, 2)
		-- beacons
		local beacons = {}
		for _, x in { 0.02, 0.88 } do
			local holder = at(f, x, 0.02, 0.1, 0.14, { BackgroundTransparency = 1, ZIndex = 4 })
			local glow = box(holder, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(1.0, 0.9), BackgroundColor3 = AMBER, BackgroundTransparency = 0.6, ZIndex = 4 })
			round(glow)
			local dome = at(holder, 0.18, 0.08, 0.64, 0.62, { BackgroundColor3 = AMBER, ZIndex = 5 })
			corner(dome, UDim.new(0.5, 0))
			stroke(dome, 2.5)
			local shine = at(dome, 0.2, 0.15, 0.22, 0.3, { BackgroundColor3 = Color3.fromRGB(255, 248, 220), ZIndex = 6 })
			round(shine)
			local base = at(holder, 0.08, 0.68, 0.84, 0.28, { BackgroundColor3 = STEEL, ZIndex = 6 })
			corner(base, UDim.new(0, s * 0.06))
			stroke(base, 2.5)
			table.insert(beacons, { glow = glow, dome = dome })
		end

		-- the frame: thick riveted steel with a hazard-striped lintel
		local frame = at(f, 0, 0.18, 1, 0.82, { BackgroundColor3 = STEEL, ZIndex = 1 })
		corner(frame, UDim.new(0, s * 0.4))
		stroke(frame, 5)
		grad(frame, Color3.fromRGB(210, 206, 214), Color3.fromRGB(110, 106, 116))
		hazard(frame, 0.05, 0.025, 0.9, 0.075, 2)
		for _, x in { 0.035, 0.965 } do
			for k = 1, 7 do
				rivet(frame, x, 0.12 + k * 0.11, s * 0.26)
			end
		end
		-- the opening, and the two frozen leaves of the vault door
		local inner = at(frame, 0.075, 0.12, 0.85, 0.88, { BackgroundColor3 = Color3.fromRGB(26, 24, 32), ZIndex = 2 })
		stroke(inner, 3)
		for _, lx in { 0.015, 0.505 } do
			local leaf = at(inner, lx, 0.02, 0.48, 0.98, { BackgroundColor3 = ICE, ZIndex = 3 })
			stroke(leaf, 3)
			grad(leaf, Color3.fromRGB(220, 224, 230), Color3.fromRGB(96, 104, 120))
			for _, rx in { 0.2, 0.7 } do
				local rust = at(leaf, rx, 0.42, 0.04, 0.4, { BackgroundColor3 = Color3.fromRGB(110, 50, 24), ZIndex = 4 })
				new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.25, 1) }, rust)
			end
			local port = box(leaf, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.17), Size = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(70, 96, 116), ZIndex = 4 })
			new("UIAspectRatioConstraint", { AspectRatio = 1 }, port)
			round(port)
			stroke(port, 5, Color3.fromRGB(96, 100, 116))
			grad(port, Color3.fromRGB(130, 156, 172), Color3.fromRGB(24, 36, 52))
			local glint = at(port, 0.2, 0.18, 0.22, 0.22, { BackgroundColor3 = Color3.fromRGB(170, 190, 204), BackgroundTransparency = 0.4, ZIndex = 5 })
			round(glint)
			for _, y in { 0.36, 0.86 } do
				local b = at(leaf, 0, y, 1, 0.06, { BackgroundColor3 = Color3.fromRGB(100, 104, 122), ZIndex = 4 })
				stroke(b, 2)
				for k = 0, 3 do
					rivet(b, 0.14 + k * 0.24, 0.5, s * 0.2, Color3.fromRGB(206, 210, 224))
				end
			end
			local frost = at(leaf, 0, 0.66, 1, 0.34, { BackgroundColor3 = Color3.fromRGB(170, 188, 202), ZIndex = 4 })
			new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.1) }, frost)
		end
		-- big locking bolts shot across both leaves into the frame
		local bolt = at(frame, 0.02, 0.6, 0.96, 0.06, { BackgroundColor3 = GOLD, ZIndex = 6 })
		corner(bolt, UDim.new(0.5, 0))
		stroke(bolt, 3)
		grad(bolt, Color3.fromRGB(255, 244, 190), Color3.fromRGB(196, 128, 30))
		for _, x in { 0.2, 0.8 } do
			local clamp = at(frame, x - 0.035, 0.57, 0.07, 0.12, { BackgroundColor3 = STEEL, ZIndex = 7 })
			corner(clamp, UDim.new(0, s * 0.08))
			stroke(clamp, 2.5)
		end
		-- the lock wheel, in the middle of the seam
		local wheel = box(frame, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.3, 0.3), BackgroundTransparency = 1, ZIndex = 7 })
		new("UIAspectRatioConstraint", { AspectRatio = 1 }, wheel)
		local rim = box(wheel, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 7 })
		round(rim)
		stroke(rim, s * 0.3, Color3.fromRGB(126, 38, 32))
		for k = 0, 3 do
			box(wheel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, s * 0.22), Rotation = k * 45, BackgroundColor3 = Color3.fromRGB(92, 28, 24), ZIndex = 7 })
		end
		local hub = box(wheel, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.3), BackgroundColor3 = GOLD, ZIndex = 8 })
		round(hub)
		stroke(hub, 2.5)
		-- icicles off the lintel and a drift of frost along the floor
		for k, h in { 0.05, 0.09, 0.04, 0.07, 0.1, 0.05, 0.08 } do
			local ic = at(frame, 0.1 + (k - 1) * 0.13, 0.1, 0.025, h, { BackgroundColor3 = Color3.fromRGB(170, 190, 204), ZIndex = 5 })
			corner(ic, UDim.new(0.5, 0))
			new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.7) }, ic)
		end
		for _, c in { { 0.02, 0.3 }, { 0.26, 0.5 }, { 0.62, 0.36 } } do
			local drift = at(f, c[1], 0.95, c[2], 0.1, { BackgroundColor3 = Color3.fromRGB(160, 178, 192), ZIndex = 9 })
			corner(drift, UDim.new(0.5, 0))
			stroke(drift, 2, Color3.fromRGB(150, 180, 210))
		end
		-- card reader (left) and keypad (right)
		local reader = at(frame, 0.006, 0.36, 0.055, 0.14, { BackgroundColor3 = DARK, ZIndex = 4 })
		corner(reader, UDim.new(0, s * 0.06))
		stroke(reader, 2)
		at(reader, 0.25, 0.2, 0.5, 0.45, { BackgroundColor3 = INK, ZIndex = 5 })
		local pad = at(frame, 0.94, 0.36, 0.055, 0.14, { BackgroundColor3 = DARK, ZIndex = 4 })
		corner(pad, UDim.new(0, s * 0.06))
		stroke(pad, 2)
		local led = box(pad, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.new(0, s * 0.16, 0, s * 0.16), BackgroundColor3 = Color3.fromRGB(255, 60, 50), ZIndex = 5 })
		round(led)

		-- chains crossed over the whole door, padlocked where they meet
		local W, H = part.Size.X * s, part.Size.Y * s
		local dx, dy = W * 0.78, H * 0.5
		local len = math.sqrt(dx * dx + dy * dy)
		local ang = math.deg(math.atan2(dy, dx))
		for _, sg in { 1, -1 } do
			local chain = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.new(0, len, 0, s * 0.5), Rotation = ang * sg, BackgroundTransparency = 1, ZIndex = 10 })
			local n = math.floor(len / (s * 0.55))
			for k = 0, n - 1 do
				local link = box(chain, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(k / n, 0.5), Size = (k % 2 == 0) and UDim2.new(1.4 / n, 0, 1, 0) or UDim2.new(1.4 / n, 0, 0.3, 0), BackgroundTransparency = 1, ZIndex = 10 + k % 2 })
				corner(link, UDim.new(0.5, 0))
				stroke(link, 3.5, Color3.fromRGB(108, 106, 116))
			end
		end
		local lock = box(f, { AnchorPoint = Vector2.new(0.5, 0.2), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.new(0, s * 2.8, 0, s * 3.2), BackgroundTransparency = 1, ZIndex = 12 })
		local shackle = box(lock, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.62, 0.62), BackgroundTransparency = 1, ZIndex = 12 })
		corner(shackle, UDim.new(0.5, 0))
		stroke(shackle, s * 0.34, Color3.fromRGB(118, 120, 130))
		local body = at(lock, 0, 0.4, 1, 0.6, { BackgroundColor3 = GOLD, ZIndex = 13 })
		corner(body, UDim.new(0, s * 0.3))
		stroke(body, 3)
		grad(body, Color3.fromRGB(255, 240, 180), Color3.fromRGB(200, 130, 30))
		local hole = box(body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.new(0, s * 0.5, 0, s * 0.5), BackgroundColor3 = INK, ZIndex = 14 })
		round(hole)
		box(body, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.new(0, s * 0.2, 0, s * 0.6), BackgroundColor3 = INK, ZIndex = 14 })

		-- cold air curling out from under the door
		local puffs = {}
		for k = 1, 4 do
			local pf = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, s * 1.6, 0, s * 0.9), BackgroundColor3 = Color3.fromRGB(150, 168, 182), BackgroundTransparency = 1, ZIndex = 9 })
			round(pf)
			table.insert(puffs, pf)
		end

		-- walk up to it: the lock rattles, the beacons go red, LOCKED
		local stamp = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromScale(0.6, 0.1), Rotation = -8, BackgroundColor3 = Color3.fromRGB(220, 40, 40), Visible = false, ZIndex = 16 })
		corner(stamp, UDim.new(0, s * 0.15))
		stroke(stamp, 3)
		text(stamp, { Text = "LOCKED", TextColor3 = CREAM, Position = UDim2.fromScale(0.06, 0.1), Size = UDim2.fromScale(0.88, 0.8), ZIndex = 17 })

		local p = part.Position
		local floorY = p.Y - part.Size.Y / 2
		local nearSince
		local RED_ON, RED_DIM = Color3.fromRGB(255, 70, 50), Color3.fromRGB(110, 30, 26)
		return function(t)
			local r = hrp()
			local near = r and math.abs(r.Position.X - p.X) < part.Size.X / 2 + 1 and r.Position.Y > floorY - 1 and r.Position.Y - floorY < 8
			if near and not nearSince then
				nearSince = t
			elseif not near then
				nearSince = nil
			end
			local since = nearSince and (t - nearSince) or 99
			stamp.Visible = near and true or false
			if near then
				local pop = math.max(0, 0.3 - since)
				stamp.Size = UDim2.fromScale(0.6 + pop * 0.6, 0.1 + pop * 0.1)
			end
			lock.Rotation = since < 0.6 and math.sin(since * 40) * 12 * (1 - since / 0.6) or math.sin(t * 1.3) * 2
			wheel.Rotation = since < 0.6 and math.sin(since * 30) * 6 or 0
			-- beacons: a slow amber pulse, fast red while you're at the door
			for k, b in beacons do
				local ph = near and (math.floor(t * 8 + k) % 2 == 0) or (math.sin(t * 3 + k * math.pi) > 0)
				local on = near and RED_ON or Color3.fromRGB(170, 44, 34)
				local off = near and RED_DIM or Color3.fromRGB(60, 20, 18)
				b.dome.BackgroundColor3 = ph and on or off
				b.glow.BackgroundColor3 = on
				b.glow.BackgroundTransparency = ph and 0.55 or 1
			end
			led.BackgroundColor3 = (math.floor(t * (near and 6 or 1.2)) % 2 == 0) and RED_ON or RED_DIM
			for k, pf in puffs do
				local ph = (t * 0.35 + k / #puffs) % 1
				local dir = (k % 2 == 0) and 1 or -1
				pf.Position = UDim2.fromScale(0.5 + dir * (0.08 + ph * 0.42), 0.95 - ph * 0.08)
				pf.BackgroundTransparency = 0.45 + ph * 0.55
			end
		end
	end
end
