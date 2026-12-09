-- Grime: makes the prison look run down. Extra wear on the steel plates and,
-- on the back walls: damp and mould, peeling paint, cobwebs, scrawled graffiti,
-- broken wires that spark, a leaking pipe dripping into a puddle, and rubble.
-- Everything stays in the flat, ink-outlined style; nothing here can be touched.
return function(env)
	local s, INK, WHITE = env.s, env.INK, env.WHITE
	local box, corner, round, stroke, new = env.box, env.corner, env.round, env.stroke, env.new
	local lighter, darker = env.lighter, env.darker
	local G = {}
	local RUST = Color3.fromRGB(140, 72, 40)
	local plateRng = Random.new(77)

	local function fade(f, rot, a0, a1)
		return new("UIGradient", { Rotation = rot or 90, Transparency = NumberSequence.new(a0 or 0, a1 or 1) }, f)
	end

	-- one steel plate tile (drawn on top of its rivets and rust)
	function G.plate(tile, col)
		local r = plateRng
		-- rust running down from a rivet
		if r:NextNumber() < 0.3 then
			local x = r:NextNumber() < 0.5 and 0.11 or 0.89
			for k = 0, r:NextInteger(1, 2) do
				local st = box(tile, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(x + (k - 0.5) * 0.04, 0.13), Size = UDim2.fromScale(r:NextNumber(0.03, 0.06), r:NextNumber(0.35, 0.8)), BackgroundColor3 = RUST, ZIndex = 1 })
				corner(st, UDim.new(1, 0))
				fade(st, 90, 0.15, 1)
			end
		end
		-- a dent: a dark hollow with a lit rim
		if r:NextNumber() < 0.14 then
			local d = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(r:NextNumber(0.3, 0.7), r:NextNumber(0.3, 0.65)), Size = UDim2.fromScale(r:NextNumber(0.22, 0.34), r:NextNumber(0.14, 0.22)), Rotation = r:NextNumber(-20, 20), BackgroundColor3 = darker(col, 0.5), BackgroundTransparency = 0.45, ZIndex = 1 })
			round(d)
			local rim = box(d, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromScale(0.8, 0.22), BackgroundColor3 = lighter(col, 0.45), BackgroundTransparency = 0.35, ZIndex = 1 })
			round(rim)
		end
		-- oily smear
		if r:NextNumber() < 0.22 then
			local o = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(r:NextNumber(0.2, 0.8), r:NextNumber(0.25, 0.75)), Size = UDim2.fromScale(r:NextNumber(0.3, 0.55), r:NextNumber(0.12, 0.25)), Rotation = r:NextNumber(-40, 40), BackgroundColor3 = Color3.fromRGB(26, 22, 30), BackgroundTransparency = 0.62, ZIndex = 1 })
			round(o)
		end
		-- chipped paint showing bare metal near an edge
		if r:NextNumber() < 0.18 then
			local cx = r:NextNumber() < 0.5 and r:NextNumber(0.15, 0.3) or r:NextNumber(0.7, 0.85)
			local chip = box(tile, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(cx, r:NextNumber(0.15, 0.3)), Size = UDim2.fromScale(r:NextNumber(0.1, 0.18), r:NextNumber(0.08, 0.14)), Rotation = r:NextNumber(0, 90), BackgroundColor3 = lighter(col, 0.55), BackgroundTransparency = 0.2, ZIndex = 1 })
			corner(chip, UDim.new(0.25, 0))
		end
	end

	-- the back wall. w: a table of the wall's helpers and layout
	-- { f, sz, px, rng, claim, anims, WALL, colXs, pipeY, light }
	function G.wall(w)
		local f, sz, px, rng, claim, anims, WALL = w.f, w.sz, w.px, w.rng, w.claim, w.anims, w.WALL
		local lt = math.max(1, px(0.12))
		local function line(x0, y0, x1, y1, th, col, z, tr)
			local dx, dy = x1 - x0, y1 - y0
			local len = math.sqrt(dx * dx + dy * dy)
			local l = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px((x0 + x1) / 2), px((y0 + y1) / 2)), Size = UDim2.fromOffset(px(len) + th, th), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = col, BackgroundTransparency = tr or 0, ZIndex = z })
			return l
		end

		-- damp: dark mould creeping up from the floor and down from the ceiling
		local MOLD = WALL:Lerp(Color3.fromRGB(30, 50, 30), 0.55)
		for _ = 1, math.floor(sz.X / 16) do
			local fromTop = rng:NextNumber() < 0.4
			local cx = rng:NextNumber(2, sz.X - 2)
			local cy = fromTop and rng:NextNumber(3.5, 6) or (sz.Y - rng:NextNumber(3.2, 4.5))
			-- many faint overlapping spots, so the edge is ragged and soft
			for _ = 1, rng:NextInteger(8, 14) do
				local d = rng:NextNumber(0.8, 3.2)
				local b = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(cx + rng:NextNumber(-3.5, 3.5)), px(cy + rng:NextNumber(-1.8, 1.8))), Size = UDim2.fromOffset(px(d * rng:NextNumber(1, 1.5)), px(d)), BackgroundColor3 = MOLD, BackgroundTransparency = rng:NextNumber(0.72, 0.86), ZIndex = 2 })
				round(b)
			end
		end

		-- peeling paint: patches of older, paler paint with a curling flap
		local PEEL = lighter(WALL, 0.1)
		for _ = 1, math.floor(sz.X / 20) do
			local x, y = rng:NextNumber(3, sz.X - 3), rng:NextNumber(6, math.max(7, sz.Y - 6))
			local wdt, hgt = rng:NextNumber(2, 4), rng:NextNumber(1.4, 2.6)
			if claim(x - wdt / 2, x + wdt / 2, y - hgt / 2, y + hgt / 2) then
				-- a ragged patch: a few overlapping chunks, each with a dark broken edge under it
				for k = 1, rng:NextInteger(3, 5) do
					local cw, ch = wdt * rng:NextNumber(0.35, 0.7), hgt * rng:NextNumber(0.4, 0.8)
					local ox, oy = rng:NextNumber(-wdt, wdt) * 0.3, rng:NextNumber(-hgt, hgt) * 0.3
					local edge = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x + ox), px(y + oy) + lt), Size = UDim2.fromOffset(px(cw) + lt * 2, px(ch) + lt * 2), Rotation = rng:NextNumber(-12, 12), BackgroundColor3 = darker(WALL, 0.4), BackgroundTransparency = 0.3, ZIndex = 2 })
					corner(edge, UDim.new(0.2, 0))
					local chunk = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x + ox), px(y + oy)), Size = UDim2.fromOffset(px(cw), px(ch)), Rotation = edge.Rotation, BackgroundColor3 = PEEL, ZIndex = 3 })
					corner(chunk, UDim.new(0.2, 0))
				end
				-- one paint flake curling away from the wall
				local flake = box(f, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(px(x + wdt * 0.3), px(y - hgt * 0.2)), Size = UDim2.fromOffset(px(0.9), px(0.45)), Rotation = -25, BackgroundColor3 = lighter(WALL, 0.3), ZIndex = 4 })
				corner(flake, UDim.new(0.5, 0))
				stroke(flake, math.max(1, lt - 1), darker(WALL, 0.5))
			end
		end

		-- cobwebs in the corners where the columns meet the ceiling
		local WEB = Color3.fromRGB(200, 200, 214)
		local function web(cx, cy, dir, size)
			local pts = {}
			for k = 0, 4 do
				local a = math.rad(k * 22.5)
				local ex, ey = cx + dir * math.cos(a) * size, cy + math.sin(a) * size
				line(cx, cy, ex, ey, math.max(1, lt - 1), WEB, 9, 0.45)
				pts[k] = a
			end
			for _, rr in { 0.35, 0.65, 0.95 } do
				for k = 0, 3 do
					local a0, a1 = pts[k], pts[k + 1]
					line(cx + dir * math.cos(a0) * size * rr, cy + math.sin(a0) * size * rr, cx + dir * math.cos(a1) * size * rr * 0.92, cy + math.sin(a1) * size * rr * 0.92, math.max(1, lt - 1), WEB, 9, 0.5)
				end
			end
		end
		for i, x in w.colXs do
			if i % 2 == 1 or rng:NextNumber() < 0.5 then
				local dir = (x < sz.X / 2) and 1 or -1
				if i > 2 then
					dir = rng:NextNumber() < 0.5 and 1 or -1
				end
				web(x + dir * 1.2, w.pipeY + 1.2, dir, rng:NextNumber(1.8, 3))
			end
		end

		-- graffiti scrawled by inmates
		if not w.light then
			local WORDS = { "GET OUT", "DAY 412", "NO HOPE", "DIG", "MISFIT WAS HERE", "X", "FREE US", "WARDEN STINKS" }
			for _ = 1, math.max(1, math.floor(sz.X / 45)) do
				local word = WORDS[rng:NextInteger(1, #WORDS)]
				local wd, hg = math.max(2.5, #word * 0.8), 1.8
				local x, y = rng:NextNumber(3, sz.X - 3), rng:NextNumber(sz.Y * 0.45, sz.Y - 3)
				if claim(x - wd / 2, x + wd / 2, y - hg / 2, y + hg / 2) then
					local red = rng:NextNumber() < 0.4
					new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.fromOffset(px(wd), px(hg)), Rotation = rng:NextNumber(-10, 10), BackgroundTransparency = 1, Text = word, TextScaled = true, Font = Enum.Font.PermanentMarker, TextColor3 = red and Color3.fromRGB(190, 60, 60) or Color3.fromRGB(220, 220, 228), TextTransparency = 0.45, ZIndex = 3 }, f)
				end
			end
		end

		-- broken wires hanging off the pipe, now and then spitting sparks
		for _ = 1, w.light and 0 or math.max(1, math.floor(sz.X / 60)) do
			local x = rng:NextNumber(5, sz.X - 5)
			local y0 = w.pipeY + 1
			local len = rng:NextNumber(3, 6)
			local sway = rng:NextNumber(-1, 1)
			local midX = x + sway * 0.6
			line(x, y0, midX, y0 + len * 0.55, math.max(2, px(0.16)), INK, 11)
			line(midX, y0 + len * 0.55, x + sway, y0 + len, math.max(2, px(0.16)), INK, 11)
			local tipX, tipY = x + sway, y0 + len
			-- frayed copper ends
			for _, a in { -30, 0, 30 } do
				local ex, ey = tipX + math.sin(math.rad(a)) * 0.35, tipY + math.cos(math.rad(a)) * 0.35
				line(tipX, tipY, ex, ey, math.max(1, px(0.08)), Color3.fromRGB(220, 140, 70), 12)
			end
			local sparks = {}
			for k = 1, 6 do
				local sp = box(f, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(px(tipX), px(tipY + 0.3)), Size = UDim2.fromOffset(px(rng:NextNumber(0.5, 1.1)), math.max(2, px(0.1))), Rotation = 20 + k * 25 + rng:NextNumber(-8, 8), BackgroundColor3 = Color3.fromRGB(255, 236, 120), Visible = false, ZIndex = 13 })
				corner(sp, UDim.new(1, 0))
				sparks[k] = sp
			end
			local glow = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(tipX), px(tipY + 0.3)), Size = UDim2.fromOffset(px(1.3), px(1.3)), BackgroundColor3 = Color3.fromRGB(255, 240, 180), BackgroundTransparency = 0.2, Visible = false, ZIndex = 12 })
			round(glow)
			new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }, glow)
			local ph = rng:NextNumber(0, 10)
			table.insert(anims, function(t)
				-- quick crackles every few seconds
				local c = (t + ph) % 3.7
				local on = c < 0.35 and math.floor(t * 24) % 2 == 0
				glow.Visible = on
				for _, sp in sparks do
					sp.Visible = on and math.noise(t * 30, sp.Rotation) > -0.1
				end
			end)
		end

		-- a leak: drips fall from the pipe into a puddle on the floor
		for _ = 1, w.light and 0 or math.max(1, math.floor(sz.X / 50)) do
			local x = rng:NextNumber(4, sz.X - 4)
			local yTop, yBot = w.pipeY + 1.3, sz.Y - 0.4
			local WATER = Color3.fromRGB(110, 150, 200)
			local stain = box(f, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(px(x), px(yTop)), Size = UDim2.fromOffset(px(1.2), px(math.min(10, yBot - yTop))), BackgroundColor3 = darker(WALL, 0.35), ZIndex = 2 })
			fade(stain, 90, 0.3, 1)
			local puddle = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(px(x), px(yBot + 0.3)), Size = UDim2.fromOffset(px(4), px(0.6)), BackgroundColor3 = WATER, BackgroundTransparency = 0.45, ZIndex = 9 })
			round(puddle)
			local ring = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px(x), px(yBot)), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 10 })
			round(ring)
			local ringStroke = stroke(ring, math.max(1, px(0.08)), Color3.fromRGB(200, 220, 255))
			local drop = box(f, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(px(0.3), px(0.45)), BackgroundColor3 = WATER, ZIndex = 10 })
			corner(drop, UDim.new(0.5, 0))
			local period = rng:NextNumber(1.6, 2.6)
			local ph = rng:NextNumber(0, period)
			local fallT = math.sqrt(2 * (yBot - yTop) / 60)
			table.insert(anims, function(t)
				local c = (t + ph) % period
				local grow = 0.5 -- the drop swells before it lets go
				if c < grow then
					drop.Visible = true
					drop.Position = UDim2.fromOffset(px(x), px(yTop))
					drop.Size = UDim2.fromOffset(px(0.3 * c / grow + 0.05), px(0.45 * c / grow + 0.05))
				elseif c < grow + fallT then
					local u = c - grow
					drop.Visible = true
					drop.Size = UDim2.fromOffset(px(0.3), px(0.5))
					drop.Position = UDim2.fromOffset(px(x), px(yTop + 30 * u * u))
				else
					drop.Visible = false
				end
				local rc = c - grow - fallT
				if rc >= 0 and rc < 0.5 then
					local k = rc / 0.5
					ring.Size = UDim2.fromOffset(px(0.6 + 3 * k), px(0.2 + 0.5 * k))
					ringStroke.Transparency = k
				else
					ringStroke.Transparency = 1
				end
			end)
		end

		-- rubble and scraps along the foot of the wall
		for _ = 1, math.floor(sz.X / 4) do
			local x = rng:NextNumber(1, sz.X - 1)
			local d = rng:NextNumber(0.3, 0.9)
			local paper = rng:NextNumber() < 0.2
			local c = box(f, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(px(x), px(sz.Y - 0.1)), Size = UDim2.fromOffset(px(d * (paper and 1.6 or 1.2)), px(paper and 0.15 or d * 0.7)), Rotation = rng:NextNumber(-25, 25), BackgroundColor3 = paper and Color3.fromRGB(200, 192, 170) or darker(WALL, rng:NextNumber(0.1, 0.4)), ZIndex = 9 })
			corner(c, UDim.new(0.3, 0))
			if not paper then
				stroke(c, math.max(1, lt - 1))
			end
		end
	end

	return G
end
