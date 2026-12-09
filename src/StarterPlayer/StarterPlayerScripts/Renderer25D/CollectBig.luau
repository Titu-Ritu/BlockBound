-- CollectBig: the over-the-top shard pickup.
--  1. the shard squashes flat for a split second,
--  2. then springs up huge, with a white flash, a burst of light rays and two
--     shockwave rings, sparks spraying out and falling,
--  3. it hovers and spins like a coin while "SHARD!" bounces in above it,
--  4. then rockets straight up off the screen leaving a trail of ghosts.
return function(env)
	local billboard, box, round, new, WHITE, INK, titleFont = env.billboard, env.box, env.round, env.new, env.WHITE, env.INK, env.titleFont
	local W, H, OY = 26, 40, 7 -- billboard size in studs, raised so there's room to fly up
	local function P(x, y)
		return UDim2.fromScale(0.5 + x / W, 0.5 + (OY - y) / H)
	end
	local function S(w, h)
		return UDim2.fromScale(w / W, (h or w) / H)
	end
	local function clamp(u)
		return math.clamp(u, 0, 1)
	end
	local function ease(u)
		u = clamp(u)
		return 1 - (1 - u) ^ 3
	end
	local function back(u)
		u = clamp(u)
		local c = 2.4
		return 1 + (c + 1) * (u - 1) ^ 3 + c * (u - 1) ^ 2
	end
	local C = Vector2.new(0.5, 0.5)
	local DUR = 1.45
	local POP = 0.07 -- when it springs

	-- where the shard is at time e: x, y (studs), width, height (studs), rotation, transparency
	local function itemAt(e, st)
		if e < POP then
			local u = e / POP
			return 0, 0, st * (1 + u * 0.4), st * (1 - u * 0.4), 0, 0
		elseif e < 0.3 then
			local u = (e - POP) / (0.3 - POP)
			local k = ease(u)
			return 0, k * 1.6, st * (1.4 + k * 0.8), st * (0.6 + back(u) * 1.8), u * 25, 0
		elseif e < 0.6 then
			local u = (e - 0.3) / 0.3
			local s = st * (2.2 + math.sin(u * 14) * 0.2 * (1 - u))
			return 0, 1.6 + math.sin(u * math.pi) * 0.4, s * math.abs(math.cos(u * 12)) + st * 0.08, s, 25 - u * 25, 0
		else
			local u = clamp((e - 0.6) / 0.6)
			local s = st * 2.2 * (1 - u * 0.55)
			return math.sin(u * 9) * 0.3 * (1 - u), 2 + u * u * 26, s * math.abs(math.cos(u * 30)) + st * 0.08, s * (1 + u * 1.3), 0, u ^ 3
		end
	end

	return function(part, image, st, c1, c2)
		local fb = billboard(part, Vector2.new(W, H), { studsOffset = Vector3.new(0, OY, 0) })
		fb.Enabled = false
		fb.ClipsDescendants = false
		fb.AlwaysOnTop = true

		local rays = {}
		for k = 1, 6 do
			local r = box(fb, { AnchorPoint = C, Rotation = k * 30, BackgroundColor3 = k % 2 == 0 and c2 or WHITE, ZIndex = 1 })
			new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, r)
			rays[k] = r
		end
		local flash = box(fb, { AnchorPoint = C, BackgroundColor3 = WHITE, ZIndex = 2 })
		round(flash)
		local rings = {}
		for k, col in { c1, c2 } do
			local ring = box(fb, { AnchorPoint = C, BackgroundTransparency = 1, ZIndex = 3 })
			round(ring)
			rings[k] = { f = ring, s = new("UIStroke", { Color = col, Thickness = 8 }, ring), t0 = POP + (k - 1) * 0.1, dur = 0.5 + k * 0.05, to = 12 + k * 6 }
		end
		local sparks = {}
		for k = 1, 18 do
			local a = (k / 18) * math.pi * 2 + math.random() * 0.3
			local sp = math.random(14, 26)
			local f = box(fb, { AnchorPoint = C, Rotation = 45, BackgroundColor3 = (k % 3 == 0) and WHITE or (k % 2 == 0 and c2 or c1), ZIndex = 4 })
			sparks[k] = { f = f, vx = math.cos(a) * sp, vy = math.sin(a) * sp + 8, z = 0.5 + math.random() * 0.5 }
		end
		local ghosts = {}
		for k = 1, 4 do
			ghosts[k] = new("ImageLabel", { AnchorPoint = C, BackgroundTransparency = 1, Image = image, ScaleType = Enum.ScaleType.Fit, ImageColor3 = c1, ZIndex = 5 }, fb)
		end
		local item = new("ImageLabel", { AnchorPoint = C, BackgroundTransparency = 1, Image = image, ScaleType = Enum.ScaleType.Fit, ZIndex = 6 }, fb)
		local word = new("TextLabel", { AnchorPoint = C, BackgroundTransparency = 1, Text = "SHARD!", TextScaled = true, TextColor3 = WHITE, ZIndex = 7 }, fb)
		if typeof(titleFont) == "Font" then
			word.FontFace = titleFont
		else
			word.Font = titleFont or Enum.Font.FredokaOne
		end
		local wordStroke = new("UIStroke", { Color = INK, Thickness = 4 }, word)
		local wordGrad = new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, c1) }, word)

		local fx = { t0 = nil }
		function fx.play(t)
			fx.t0 = t
			fb.Enabled = true
		end
		function fx.stop()
			fx.t0 = nil
			fb.Enabled = false
		end
		local function place(img, e, extraT)
			local x, y, w, h, rot, tr = itemAt(math.max(0, e), st)
			img.Position = P(x, y)
			img.Size = S(w, h)
			img.Rotation = rot
			img.ImageTransparency = math.min(1, tr + extraT)
		end
		function fx.update(t)
			if not fx.t0 then
				return
			end
			local e = t - fx.t0
			if e > DUR then
				return fx.stop()
			end
			place(item, e, 0)
			-- afterimages trailing behind once it takes off
			for k, gimg in ghosts do
				if e > 0.6 then
					place(gimg, e - k * 0.035, 0.35 + k * 0.15)
				else
					gimg.ImageTransparency = 1
				end
			end
			local p = e - POP
			-- flash
			if p > 0 then
				local fu = p / 0.25
				local d = st * (1 + ease(fu) * 3.2)
				flash.Position = P(0, 1.2)
				flash.Size = S(d, d)
				flash.BackgroundTransparency = math.min(1, 0.05 + fu * 0.95)
			else
				flash.BackgroundTransparency = 1
			end
			-- light rays
			for k, r in rays do
				if p > 0 then
					local len = ease(p / 0.3) * (14 + (k % 2) * 6)
					r.Position = P(0, 1.6)
					r.Size = S(len, 0.55 + (k % 2) * 0.25)
					r.Rotation = k * 30 + e * 70
					r.BackgroundTransparency = clamp(0.15 + math.max(0, p - 0.3) / 0.45)
				else
					r.BackgroundTransparency = 1
				end
			end
			-- shockwaves
			for _, rg in rings do
				local u = (e - rg.t0) / rg.dur
				if u > 0 and u < 1 then
					local d = st + ease(u) * rg.to
					rg.f.Position = P(0, 1.2)
					rg.f.Size = S(d, d)
					rg.s.Transparency = u
					rg.s.Thickness = 10 * (1 - u) + 1
				else
					rg.s.Transparency = 1
				end
			end
			-- sparks: thrown out, then fall
			for _, sp in sparks do
				if p > 0 then
					local x = sp.vx * p * 0.6
					local y = 1.2 + sp.vy * p * 0.6 - 30 * p * p
					sp.f.Position = P(x, y)
					local z = sp.z * (1 - clamp(p / 0.95))
					sp.f.Size = S(z, z)
				else
					sp.f.Size = S(0, 0)
				end
			end
			-- "SHARD!" bounces in, floats, fades
			local wu = (e - 0.18) / 0.28
			if wu > 0 then
				local s = back(wu)
				word.Position = P(0, 9 + (e - 0.18) * 1.8)
				word.Size = S(9 * s, 2.6 * s)
				word.Rotation = math.sin(e * 9) * 6
				local fade = clamp((e - 1.05) / 0.35)
				word.TextTransparency = fade
				wordStroke.Transparency = fade
			else
				word.TextTransparency = 1
				wordStroke.Transparency = 1
			end
		end
		return fx
	end
end
