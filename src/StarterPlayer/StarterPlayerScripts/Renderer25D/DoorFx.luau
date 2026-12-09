-- DoorFx: walking in through a lobby door. The bars slide up out of the way, the
-- goober walks to the doorway (PlatformerController does the walking) and steps
-- into the cell, shrinking into the dark, while the screen fades to black to cover
-- the trip to the level, then fades back in. Driven by the player attributes
-- DoorEnter (level index) and DoorX (the doorway) that the server sets.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

return function(env)
	local new, RIG_SCALE = env.new, env.RIG_SCALE
	local M = {}

	local function ease(x)
		x = math.clamp(x, 0, 1)
		return x * x * (3 - 2 * x)
	end

	-- a lobby door's bars slide up into the frame while someone walks in, and drop
	-- back down once they've gone
	local cells = {} -- level index -> the door's cell picture and the goober drawn in it
	function M.door(rec, cd, idx)
		cells[idx] = cells[idx] or {}
		local ghost = new("ImageLabel", { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Stretch, Visible = false, ZIndex = 3 }, cd.cell)
		table.insert(cells[idx], { ghost = ghost, w = 5.4, h = 6.48 }) -- the cell picture is 90% x 72% of the 6 x 9 door
		local bars = {}
		for _, b in cd.bars do
			table.insert(bars, { f = b, pos = b.Position })
		end
		local o, last = 0, os.clock()
		local prev = rec.update
		rec.update = function(r, t, dt)
			if prev then
				prev(r, t, dt)
			end
			local now = os.clock()
			local step = now - last
			last = now
			local busy = false
			for _, plr in Players:GetPlayers() do
				if plr:GetAttribute("DoorEnter") == idx then
					busy = true
					break
				end
			end
			if not busy and ghost.Visible then
				ghost.Visible = false -- whoever walked in has gone
			end
			if o == (busy and 1 or 0) then
				return
			end
			o = math.clamp(o + (busy and step / 0.4 or -step / 0.5), 0, 1)
			cd.cell.ClipsDescendants = o > 0
			local e = ease(o)
			for i, b in bars do
				local rattle = (o > 0 and o < 1) and math.sin(now * 70 + i * 1.7) * 0.008 or 0
				b.f.Position = b.pos + UDim2.fromScale(rattle, -1.08 * e)
			end
		end
	end

	-- a level's exit door: its bars slide up out of the way when the exit opens (and
	-- back down when it closes), and the goober can walk in like at a lobby door
	function M.exit(rec, frame, bars, part)
		local lvl = part:FindFirstAncestorWhichIsA("Model")
		while lvl and not lvl:GetAttribute("LevelIndex") do
			lvl = lvl.Parent and lvl.Parent:FindFirstAncestorWhichIsA("Model")
		end
		local key = "X" .. tostring(lvl and lvl:GetAttribute("LevelIndex") or part:GetFullName())
		cells[key] = cells[key] or {}
		local ghost = new("ImageLabel", { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Stretch, Visible = false, ZIndex = 3 }, frame)
		table.insert(cells[key], { ghost = ghost, w = part.Size.X, h = part.Size.Y })
		part:SetAttribute("DoorKey", key)
		local list = {}
		for _, b in bars do
			table.insert(list, { f = b, pos = b.Position })
		end
		local o, last = 0, os.clock()
		local prev = rec.update
		rec.update = function(r, t, dt)
			if prev then
				prev(r, t, dt)
			end
			local now = os.clock()
			local step = now - last
			last = now
			local busy = false
			for _, plr in Players:GetPlayers() do
				if plr:GetAttribute("DoorEnter") == key then
					busy = true
					break
				end
			end
			if not busy and ghost.Visible then
				ghost.Visible = false
			end
			local open = part:GetAttribute("Open") == true
			if o == (open and 1 or 0) then
				return
			end
			o = math.clamp(o + (open and step / 0.5 or -step / 0.4), 0, 1)
			frame.ClipsDescendants = o > 0
			local e = ease(o)
			for i, b in list do
				local rattle = (o > 0 and o < 1) and math.sin(now * 70 + i * 1.7) * 0.01 or 0
				b.f.Position = b.pos + UDim2.fromScale(rattle, -1.1 * e)
			end
		end
	end

	-- a lobby doorway (the arches and the cafeteria entrance): the goober walks in
	-- the same way, drawn inside the doorway's opening. key is "P" .. its x.
	function M.passage(hole, part, w, h, z)
		local key = "P" .. math.floor(part.Position.X + 0.5)
		cells[key] = cells[key] or {}
		hole.ClipsDescendants = true
		local ghost = new("ImageLabel", { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Stretch, Visible = false, ZIndex = z or 4 }, hole)
		table.insert(cells[key], { ghost = ghost, w = w, h = h })
	end

	-- the goober steps into the cell and walks off sideways. Once it reaches the
	-- doorway it is drawn inside the door's own cell picture (behind the frame,
	-- a touch smaller and darker for depth) instead of in front of the door, keeps
	-- walking the way it was going, slowly, and goes out of sight behind the cell's
	-- side wall. Put back to normal afterwards.
	-- (M.setFrame and M.run are filled in by Renderer25D once they exist.)
	local WALK_IN = 3 -- studs a second, walking in the cell
	local STEP = 0.15 -- seconds per picture of the walk
	local DEPTH = 0.9 -- a little smaller: it's further back, inside
	local SHADE = Color3.fromRGB(190, 170, 165)
	local function ghostsOf(idx, fn)
		for _, c in cells[idx] or {} do
			fn(c.ghost, c.w, c.h)
		end
	end
	function M.goober(g, plr, x)
		local sp = g.sprite
		local idx = plr:GetAttribute("DoorEnter")
		local doorX = idx and plr:GetAttribute("DoorX")
		if doorX then
			local now = os.clock()
			g.doorT0 = g.doorT0 or now
			if not g.doorIn and (math.abs(x - doorX) < 0.5 or now - g.doorT0 > 1.1) then
				g.doorIn, g.doorIdx = now, idx
				g.doorFace, g.doorX0 = g.face or 1, x
			end
			if g.doorIn and sp and M.setFrame and M.run then
				local e = now - g.doorIn
				local face = g.doorFace
				g.face = face
				local fr = M.run[math.floor(e / STEP) % #M.run + 1]
				M.setFrame(g, fr, 1)
				local ax = sp.AnchorPoint.X
				local wx = g.doorX0 + face * e * WALK_IN -- where it is now, in studs
				local w, h = fr.w * RIG_SCALE * DEPTH, fr.h * RIG_SCALE * DEPTH
				ghostsOf(idx, function(gh, CELL_W, CELL_H)
					gh.Image, gh.ImageRectOffset, gh.ImageRectSize = sp.Image, sp.ImageRectOffset, sp.ImageRectSize
					gh.AnchorPoint = Vector2.new(ax, 1)
					gh.Size = UDim2.fromScale(w / CELL_W, h / CELL_H)
					gh.Position = UDim2.fromScale((wx - (doorX - CELL_W / 2)) / CELL_W, 0.99)
					gh.ImageColor3 = Color3.new(1, 1, 1):Lerp(SHADE, math.clamp(e / 0.4, 0, 1))
					gh.Visible = true
				end)
				sp.ImageTransparency = 1 -- the one in front of the door is hidden meanwhile
			end
		elseif g.doorT0 then
			if g.doorIdx then
				ghostsOf(g.doorIdx, function(gh, _, _)
					gh.Visible = false
				end)
			end
			g.doorT0, g.doorIn, g.doorFace, g.doorIdx, g.doorX0 = nil, nil, nil, nil, nil
			if sp then
				sp.ImageColor3 = Color3.new(1, 1, 1)
				sp.ImageTransparency = 0
			end
		end
	end

	-- dynamic moves, made from the existing frames (no extra art): a spinning
	-- double jump, clinging and scraping down walls
	-- with dust, a stretchy kick off a wall, and flailing with speed lines when
	-- falling far. Worked out from each goober's own movement, right after its
	-- normal frame is picked. (M.setFrame, M.jump and M.s come from Renderer25D.)
	local SPIN = 0.34 -- seconds for the double jump's flip
	local KICK = 0.35 -- seconds of the wall-jump stretch
	local SLIDE_AFTER = 0.1 -- a wall slide shows once it has lasted this long
	local BUTT = 0.3 -- seconds sat on the butt after a big landing
	local WHITE = Color3.new(1, 1, 1)
	local DUST = Color3.fromRGB(225, 215, 200)
	local wallParams = RaycastParams.new()
	wallParams.FilterType = Enum.RaycastFilterType.Exclude

	local function outCubic(x)
		x = math.clamp(x, 0, 1)
		return 1 - (1 - x) ^ 3
	end

	local function wallSide(char, pos)
		wallParams.FilterDescendantsInstances = { char }
		for _, d in { 1, -1 } do
			for _, yo in { 0.3, -1.2 } do
				local hit = workspace:Raycast(pos + Vector3.new(0, yo, 0), Vector3.new(d * 1.9, 0, 0), wallParams)
				if hit and hit.Instance.CanCollide and not hit.Instance:HasTag("Crate") then
					return d
				end
			end
		end
		return 0
	end

	-- dust dots, a puff ring and speed lines, drawn on the goober's own card
	local function bitsOf(g)
		if g.fxBits and g.fxBits.ring.Parent then
			return g.fxBits
		end
		local dots, lines = {}, {}
		for k = 1, 6 do
			dots[k] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = DUST, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, g.rig)
			new("UICorner", { CornerRadius = UDim.new(1, 0) }, dots[k])
		end
		local ring = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 20 }, g.rig)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
		local rs = new("UIStroke", { Color = WHITE, Thickness = 3 }, ring)
		for k = 1, 3 do
			lines[k] = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, g.rig)
		end
		g.fxBits = { dots = dots, ring = ring, rs = rs, lines = lines }
		return g.fxBits
	end
	local function hideBits(b)
		for _, d in b.dots do
			d.BackgroundTransparency = 1
		end
		for _, l in b.lines do
			l.BackgroundTransparency = 1
		end
	end
	local function stretch(sp, sx, sy)
		sp.Size = UDim2.fromOffset(sp.Size.X.Offset * sx, sp.Size.Y.Offset * sy)
	end

	function M.moves(g, pos, grounded, dt)
		local sp = g.sprite
		local hrp = g.char and g.char:FindFirstChild("HumanoidRootPart")
		if not (sp and hrp and M.setFrame and M.jump and M.s) then
			return
		end
		sp.Rotation = 0
		local b = bitsOf(g)
		hideBits(b)
		if g.doorIn then
			b.ring.Visible = false
			return
		end
		local J = M.jump
		local U = M.s / RIG_SCALE -- card pixels per stud
		local now = os.clock()
		local v = hrp.AssemblyLinearVelocity
		local pvy, pGround = g.mvVy or v.Y, g.mvGround
		g.mvVy, g.mvGround = v.Y, grounded

		-- wall slide: falling slowly with a wall right beside
		local side = (not grounded and v.Y < -3 and v.Y > -18) and wallSide(g.char, pos) or 0
		if side ~= 0 then
			g.slideSince = g.slideSince or now
			g.slideSide = side
			g.lastSlide = now
		else
			g.slideSince = nil
		end
		if g.lastSlide and now - g.lastSlide < 0.2 and v.Y > 30 and pvy < 10 and math.sign(v.X) == -(g.slideSide or 0) then
			-- kicked off the wall
			g.wjAt, g.wjFace, g.wjWall = now, math.sign(v.X), g.slideSide
			g.lastSlide = nil
		elseif not grounded and pGround == false and (g.airT or 0) > 0.14 and v.Y > 30 and v.Y - pvy > 25 then
			-- jumped again in mid-air
			g.djAt, g.djFrom = now, pos
		end
		if grounded then
			g.djAt, g.wjAt = nil, nil
			-- landed from a proper fall: plonk down on the butt
			if pGround == false and pvy < -55 then
				g.buttAt = now
			end
		end
		local hspeed = math.abs(v.X)
		if g.buttAt and (not grounded or (now - g.buttAt > 0.14 and hspeed > 6)) then
			g.buttAt = nil -- running off (or jumping) gets straight back up
		end

		local feetY = sp.Position.Y.Offset

		if g.wjAt and now - g.wjAt < KICK then
			-- kick off the wall: stretched long, leaning into the jump, dust bursting off the wall
			local e = now - g.wjAt
			local k = 1 - e / KICK
			g.face = g.wjFace
			M.setFrame(g, e < 0.08 and J[2] or J[3], 1)
			stretch(sp, 1 - 0.22 * k, 1 + 0.28 * k)
			sp.Rotation = g.face * 18 * k
			for i, d in b.dots do
				local a = (i - 3.5) * 0.45
				local r = outCubic(e / KICK) * 1.4
				d.Position = UDim2.fromOffset((g.wjWall * 1.1 + math.cos(a) * r * -g.wjWall * 0.6) * U, feetY - (1.4 + math.sin(a) * r) * U)
				local z = 0.45 * (1 - e / KICK) * U
				d.Size = UDim2.fromOffset(z, z)
				d.BackgroundTransparency = 0.15 + 0.85 * (e / KICK)
			end
		elseif g.djAt and now - g.djAt < SPIN + 0.08 then
			-- double jump: tuck into a ball and flip all the way round, squashed at the start
			local e = now - g.djAt
			M.setFrame(g, e < SPIN and J[1] or J[3], 1)
			sp.Rotation = g.face * 360 * outCubic(e / SPIN)
			local sq = math.clamp(1 - e / 0.1, 0, 1)
			stretch(sp, 1 + 0.2 * sq, 1 - 0.2 * sq)
		elseif g.slideSince and now - g.slideSince >= SLIDE_AFTER then
			-- wall slide: back to the wall, arms up, leaning on it and scraping down
			g.face = -g.slideSide
			M.setFrame(g, J[5], 1)
			local shake = math.sin(now * 55) * 0.05
			sp.Position += UDim2.fromOffset((g.slideSide * 0.35 + shake) * U, 0)
			sp.Rotation = g.slideSide * 9
			for i, d in b.dots do
				local u = (now * 2.4 + i / #b.dots) % 1
				d.Position = UDim2.fromOffset((g.slideSide * (1.15 - u * 0.5)) * U, feetY - (0.4 + u * 1.6) * U)
				local z = 0.32 * (1 - u) * U
				d.Size = UDim2.fromOffset(z, z)
				d.BackgroundTransparency = 0.25 + 0.75 * u
			end
		elseif g.buttAt and now - g.buttAt < BUTT then
			-- landing after a fall: just bends the knees (deep crouch, then the landing
			-- frame) with a little dust out both sides; the body itself stays upright
			local e = now - g.buttAt
			M.setFrame(g, e < BUTT * 0.6 and J[1] or J[6], 1)
			for i, d in b.dots do
				local dir = i % 2 == 0 and 1 or -1
				local u = math.clamp(e / 0.35, 0, 1)
				local spread = outCubic(u) * (1.1 + (i % 3) * 0.35)
				d.Position = UDim2.fromOffset(dir * (0.7 + spread) * U, feetY - (0.15 + (i % 3) * 0.18 + u * 0.3) * U)
				local z = (0.42 - (i % 3) * 0.06) * (1 - u) * U
				d.Size = UDim2.fromOffset(z, z)
				d.BackgroundTransparency = 0.1 + 0.9 * u
			end
		elseif not grounded and v.Y < -30 and (g.airT or 0) > 0.3 then
			-- falling far: the falling frame, with speed lines streaming up past
			-- (the body stays as drawn: no tilting or stretching)
			local k = math.clamp((-v.Y - 30) / 60, 0, 1)
			M.setFrame(g, J[5], 1)
			local headY = feetY - sp.Size.Y.Offset
			for i, l in b.lines do
				local u = (now * 3 + i * 0.37) % 1
				l.Size = UDim2.fromOffset(math.max(2, 0.09 * U), (0.6 + 1.3 * k) * U)
				l.Position = UDim2.fromOffset((i - 2) * 0.8 * U, headY - (0.2 + u * 1.6) * U)
				l.BackgroundTransparency = 1 - (0.55 * k + 0.15) * (1 - u)
			end
		end
	end

	-- pushing a crate: the goober leans hard into it (legs still stepping) and digs
	-- in a little lower, easing in and out. Called right after the sprite's frame
	-- is picked, for every goober.
	local CollectionService = game:GetService("CollectionService")
	local LEAN, SQUAT = 16, 0.12 -- degrees, and studs lower
	function M.push(g, pos, grounded, speed, dt)
		M.moves(g, pos, grounded, dt)
		local sp = g.sprite
		if not sp then
			return
		end
		local pushing = false
		if grounded and speed > 2 and not g.doorIn then
			for _, c in CollectionService:GetTagged("Crate") do
				if c:IsA("BasePart") and not c:GetAttribute("CarriedBy") then
					local off = c.Position - pos
					if math.sign(off.X) == g.face and math.abs(off.X) <= c.Size.X / 2 + 2.2 and math.abs(off.Y) <= c.Size.Y / 2 + 1.2 then
						pushing = true
						break
					end
				end
			end
		end
		g.pushK = (g.pushK or 0) + ((pushing and 1 or 0) - (g.pushK or 0)) * math.min(1, dt * 12)
		local k = g.pushK
		if k < 0.01 then
			return
		end
		-- a little shove rhythm on top of the lean
		local shove = math.sin(os.clock() * 9) * 2.5 * k
		sp.Rotation = g.face * (LEAN * k + shove)
		local perStud = sp.Size.Y.Offset / 4.75
		sp.Position += UDim2.fromOffset(0, SQUAT * k * perStud)
	end

	-- the screen fade (your own trip through a door only)
	local gui = new("ScreenGui", { Name = "DoorFade", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 20 }, player:WaitForChild("PlayerGui"))
	local black = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
	local t0, outAt
	local fadeAfter = 2.5
	player:GetAttributeChangedSignal("DoorEnter"):Connect(function()
		local key = player:GetAttribute("DoorEnter")
		if key then
			t0, outAt = os.clock(), nil
			-- doorways in the lobby are a shorter walk than going into a level
			fadeAfter = (type(key) == "string" and key:sub(1, 1) == "P") and 1.85 or 2.5
		elseif t0 then
			outAt = os.clock() + 0.2 -- a moment in the dark while the camera settles in the level
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not t0 then
			return
		end
		local now = os.clock()
		if outAt then
			local k = (now - outAt) / 0.45
			black.BackgroundTransparency = math.clamp(k, 0, 1)
			if k >= 1 then
				t0, outAt = nil, nil
			end
		else
			black.BackgroundTransparency = 1 - ease((now - t0 - fadeAfter) / 0.45)
		end
	end)

	-- every lobby door shows a small floating key letter (the door's key, E) above it,
	-- only while you're close enough to press it. Locked doors show it greyed out.
	-- Tapping it works on touch screens.
	do
		local TweenService = game:GetService("TweenService")
		local PPS = game:GetService("ProximityPromptService")
		local GOLD = Color3.fromRGB(255, 200, 60)
		local GREY = Color3.fromRGB(120, 116, 124)
		local INK_K = Color3.fromRGB(20, 14, 12)
		local keyGuis = {}
		local function isDoor(prompt)
			return prompt.Parent and prompt.Parent:IsA("BasePart") and prompt.Parent:GetAttribute("LevelIndex") ~= nil
		end
		M.isDoorPrompt = isDoor
		local function paint(k)
			local locked = k.prompt.ActionText == "Locked"
			k.cap.BackgroundColor3 = locked and GREY or GOLD
			local alpha = locked and 0.35 or 0
			k.cap.BackgroundTransparency = alpha
			k.letter.TextTransparency = alpha
			k.stroke.Transparency = alpha
			local was = k.gui.Enabled
			k.gui.Enabled = k.near
			if k.near and not was then
				k.scale.Scale = 0.4 -- pops in
				TweenService:Create(k.scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
		local function add(prompt)
			if keyGuis[prompt] or not isDoor(prompt) then
				return
			end
			local part = prompt.Parent
			local up = part.Size.Y / 2 + 1.6
			local bb = new("BillboardGui", { Name = "DoorKey", Enabled = false, Adornee = part, Size = UDim2.fromOffset(44, 44), StudsOffset = Vector3.new(0, up, 3), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 400, ResetOnSpawn = false, Active = true })
			local scale = new("UIScale", { Scale = 0.8 }, bb)
			local cap = new("TextButton", { AutoButtonColor = false, Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, bb)
			new("UICorner", { CornerRadius = UDim.new(0, 8) }, cap)
			local st = new("UIStroke", { Thickness = 3, Color = INK_K, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cap)
			local letter = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = prompt.KeyboardKeyCode.Name, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = INK_K }, cap)
			new("UIPadding", { PaddingTop = UDim.new(0.14, 0), PaddingBottom = UDim.new(0.14, 0) }, letter)
			cap.Activated:Connect(function()
				prompt:InputHoldBegin()
				task.wait()
				prompt:InputHoldEnd()
			end)
			-- a gentle bob
			TweenService:Create(bb, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { StudsOffset = Vector3.new(0, up + 0.35, 3) }):Play()
			local kk = { prompt = prompt, gui = bb, cap = cap, letter = letter, stroke = st, scale = scale, near = false }
			keyGuis[prompt] = kk
			prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
				paint(kk)
			end)
			prompt.Destroying:Connect(function()
				keyGuis[prompt] = nil
				bb:Destroy()
			end)
			paint(kk)
			local pg = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")
			bb.Parent = pg
		end
		for _, d in workspace:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				task.spawn(add, d)
			end
		end
		workspace.DescendantAdded:Connect(function(d)
			if d:IsA("ProximityPrompt") then
				task.defer(add, d)
			end
		end)
		PPS.PromptShown:Connect(function(prompt)
			local kk = keyGuis[prompt]
			if kk then
				kk.near = true
				paint(kk)
			end
		end)
		PPS.PromptHidden:Connect(function(prompt)
			local kk = keyGuis[prompt]
			if kk then
				kk.near = false
				paint(kk)
			end
		end)
	end
	-- the same floating key cap as the lobby doors' E, for anything else (the lobby
	-- doorways): returns show(near), which pops it in or hides it
	function M.keyCap(adornee, letter)
		local TweenService = game:GetService("TweenService")
		local INK_K = Color3.fromRGB(20, 14, 12)
		local bb = new("BillboardGui", { Name = "DoorKey", Enabled = false, Adornee = adornee, Size = UDim2.fromOffset(44, 44), StudsOffset = Vector3.new(0, 0, 3), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 400, ResetOnSpawn = false })
		local scale = new("UIScale", { Scale = 1 }, bb)
		local cap = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Color3.fromRGB(255, 200, 60), BorderSizePixel = 0 }, bb)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, cap)
		new("UIStroke", { Thickness = 3, Color = INK_K, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cap)
		local lbl = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = letter, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = INK_K }, cap)
		new("UIPadding", { PaddingTop = UDim.new(0.14, 0), PaddingBottom = UDim.new(0.14, 0) }, lbl)
		TweenService:Create(bb, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { StudsOffset = Vector3.new(0, 0.35, 3) }):Play()
		bb.Parent = player:WaitForChild("PlayerGui")
		adornee.Destroying:Connect(function()
			bb:Destroy()
		end)
		return function(near)
			if near and not bb.Enabled then
				scale.Scale = 0.4 -- pops in
				TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			bb.Enabled = near
		end
	end
	return M
end
