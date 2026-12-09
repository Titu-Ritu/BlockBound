-- PropStyle: pressure plates, clouds and spikes drawn in the goober sprite's style
-- (thick dark ink outlines, soft shading and a highlight) instead of plain 3D parts.
-- Drawn by Renderer25D, which passes its helpers in.
return function(env)
	local s, INK, WHITE = env.s, env.INK, env.WHITE
	local box, corner, round, stroke, new = env.box, env.corner, env.round, env.stroke, env.new
	local surface, decorPart, lighter, darker, blockedAt = env.surface, env.decorPart, env.lighter, env.darker, env.blockedAt
	local M = {}
	local INK_W = math.max(3, s * 0.2) -- the outline thickness the sprite uses
	local STEEL = Color3.fromRGB(122, 124, 140)

	local function shade(f, top, bottom)
		return new("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom) }, f)
	end
	local function card(name, x, y, z, w, h)
		local p = decorPart({ Name = name, Size = Vector3.new(w, h, 0.05), Transparency = 1, CastShadow = false, CFrame = CFrame.new(x, y, z) })
		return p, surface(p, Enum.NormalId.Back, { light = 0.2 })
	end

	-- spikes: a row of steel teeth along the top (or underside) of a hazard block,
	-- drawn on a card just inside the block so only the points show above it
	function M.spikes(rec, part)
		local p, sz = part.Position, part.Size
		local up = not blockedAt(p.X, p.Y + sz.Y / 2 + 1, part)
		local edgeY = up and (p.Y + sz.Y / 2) or (p.Y - sz.Y / 2)
		local H = 2.4
		local _, g = card("SpikeRow", p.X, edgeY, p.Z + sz.Z / 2 - 0.35, sz.X, H)
		local n = math.max(2, math.round(sz.X / 4) * 2)
		local d = 1.35 * s -- each tooth is a square turned on its point
		for i = 0, n - 1 do
			local cx = (i + 0.5) / n
			local tooth = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(cx, 0.5), Size = UDim2.fromOffset(d, d), Rotation = 45, BackgroundColor3 = Color3.fromRGB(226, 228, 238), ZIndex = 2 })
			corner(tooth, UDim.new(0, s * 0.12))
			stroke(tooth, INK_W)
			new("UIGradient", { Rotation = up and -45 or 135, Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 152, 170)) }, tooth)
			-- a glint on the lit side
			local gl = box(tooth, { Position = UDim2.fromScale(0.12, 0.12), Size = UDim2.fromScale(0.22, 0.22), BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, ZIndex = 3 })
			round(gl)
		end
		-- the card sits inside the block: the block's own face hides the lower halves
	end

	-- pressure plates: a steel housing with a big coloured button (the plate's own
	-- colour) that sinks and glows while something stands on it
	function M.plate(rec, part)
		part.Material = Enum.Material.SmoothPlastic
		part.LocalTransparencyModifier = 1
		local p, sz = part.Position, part.Size
		local floorY = p.Y - sz.Y / 2
		local W, H = sz.X + 0.8, 0.9
		local view, g = card("PlateView", p.X, floorY + H / 2 - 0.05, p.Z + sz.Z / 2 - 0.05, W, H) -- (just behind a crate's face, so a crate sat on it stays in front)
		local col = part.Color
		-- housing
		local house = box(g, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(1, 0.45), BackgroundColor3 = STEEL, ZIndex = 3 })
		corner(house, UDim.new(0, s * 0.18))
		stroke(house, INK_W)
		shade(house, Color3.fromRGB(176, 178, 194), Color3.fromRGB(84, 86, 100))
		for _, x in { 0.07, 0.93 } do
			local r = box(house, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromOffset(s * 0.18, s * 0.18), BackgroundColor3 = Color3.fromRGB(60, 60, 72), ZIndex = 4 })
			round(r)
		end
		-- button
		local btn = box(g, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(0.82, 0.5), BackgroundColor3 = col, ZIndex = 2 })
		corner(btn, UDim.new(0, s * 0.2))
		stroke(btn, INK_W)
		shade(btn, lighter(col, 0.35), darker(col, 0.25))
		local hl = box(btn, { Position = UDim2.fromScale(0.08, 0.14), Size = UDim2.fromScale(0.4, 0.2), BackgroundColor3 = WHITE, BackgroundTransparency = 0.35, ZIndex = 3 })
		round(hl)
		local glow = box(g, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromScale(1.05, 0.9), BackgroundColor3 = lighter(col, 0.4), BackgroundTransparency = 1, ZIndex = 1 })
		round(glow)
		-- the top of the button, seen from above
		local _, top = nil, surface(view, Enum.NormalId.Top, { light = 0.25 })
		local cap = box(top, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = lighter(col, 0.15) })
		stroke(cap, INK_W)
		local k = 0
		local last = os.clock()
		rec.update = function()
			local now = os.clock()
			local dt = now - last
			last = now
			local pressed = part:GetAttribute("Pressed") == true
			local goal = pressed and 1 or 0
			if k == goal then
				return
			end
			k = goal > k and math.min(1, k + dt / 0.08) or math.max(0, k - dt / 0.15)
			btn.Position = UDim2.fromScale(0.5, 0.62 + 0.3 * k)
			glow.Position = btn.Position
			glow.BackgroundTransparency = 1 - 0.55 * k
			hl.BackgroundTransparency = 0.35 + 0.4 * k
		end
	end

	-- clouds: puffy cartoon clouds with one ink outline round the whole shape (the
	-- outline puffs are drawn first and the white ones over them, so the inner edges vanish)
	function M.cloud(rec, part)
		part.LocalTransparencyModifier = 1
		local p, sz = part.Position, part.Size
		local W, H = sz.X + 1.6, 4.4
		local CY = p.Y + 0.35
		local _, g = card("CloudView", p.X, CY, p.Z + sz.Z / 2 + 0.1, W, H)
		local rng = Random.new(math.floor(p.X * 7 + p.Y * 13))
		local n = math.max(3, math.floor(sz.X / 2))
		local puffs = {}
		local function puff(x, y, d)
			table.insert(puffs, { x = x, y = y, d = d })
		end
		-- a low row along the bottom, then bigger lumps on top, never evenly spaced
		for k = 0, n - 1 do
			local x = (k + 0.5) / n + rng:NextNumber(-0.02, 0.02)
			puff(x, 0.62 + rng:NextNumber(-0.03, 0.03), rng:NextNumber(2.1, 2.5))
		end
		local x = rng:NextNumber(0.08, 0.16)
		while x < 0.92 do
			local d = rng:NextNumber(2.4, 3.3)
			puff(x, 0.46 - (d - 2.4) * 0.06, d)
			x += rng:NextNumber(0.14, 0.26) * (12 / math.max(sz.X, 6))
		end
		local inkPx = INK_W
		for layer = 1, 2 do
			for _, pf in puffs do
				local d = pf.d * s + (layer == 1 and inkPx * 2 or 0)
				local c = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(pf.x * (sz.X / W) + (1 - sz.X / W) / 2, pf.y), Size = UDim2.fromOffset(d, d), BackgroundColor3 = layer == 1 and INK or WHITE, ZIndex = layer })
				round(c)
				if layer == 2 then
					shade(c, WHITE, Color3.fromRGB(198, 214, 246))
				end
			end
			-- a flat underside so it reads as something to stand on
			local base = box(g, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.new(sz.X / W, layer == 1 and inkPx * 2 or 0, 0.3, layer == 1 and inkPx or 0), BackgroundColor3 = layer == 1 and INK or Color3.fromRGB(206, 220, 248), ZIndex = layer })
			corner(base, UDim.new(0.5, 0))
		end
		-- a couple of shines
		for k = 1, 2 do
			local sh = box(g, { Position = UDim2.fromScale(0.12 + k * 0.28, 0.33), Size = UDim2.fromOffset(s * 0.7, s * 0.25), BackgroundColor3 = WHITE, ZIndex = 3 })
			round(sh)
		end
		-- drifts gently
		local x0 = p.X
		local ph = rng:NextNumber(0, 6)
		local holder = g.Adornee
		rec.update = function(_, t)
			holder.CFrame = CFrame.new(x0, CY + math.sin(t * 1.4 + ph) * 0.08, p.Z + sz.Z / 2 + 0.1)
		end
	end

	return M
end
