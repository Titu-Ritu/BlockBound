-- CheckpointFx: prison checkpoints. A steel pole on a hazard-striped base with a
-- warning siren on top, and a grey-striped guard flag hanging low with a locked
-- padlock on it. Reach it and the alarm goes off: the siren flashes and its beams
-- spin, the flag is yanked to the top of the pole and turns inmate orange, its
-- padlock pops open and scraps of paper fly. The cloth is cut into strips that
-- ripple, so it really waves. A level reset puts the guard flag back.
return function(env)
	local s, INK = env.s, env.INK
	local decorPart, surface, box, corner, round, stroke, new = env.decorPart, env.surface, env.box, env.corner, env.round, env.stroke, env.new

	local FW, FH, N = 2.8, 1.8, 12 -- flag size in studs, and how many strips it waves in
	local GUARD = { a = Color3.fromRGB(64, 68, 88), b = Color3.fromRGB(190, 192, 204), lock = Color3.fromRGB(140, 140, 152) }
	local INMATE = { a = Color3.fromRGB(255, 128, 36), b = Color3.fromRGB(255, 238, 214), lock = Color3.fromRGB(255, 206, 64) }
	local SIREN_OFF = Color3.fromRGB(110, 34, 38)
	local RED, ORANGE = Color3.fromRGB(255, 50, 50), Color3.fromRGB(255, 160, 40)
	local ALARM = 3 -- seconds the alarm goes off for

	local function clamp01(x)
		return math.clamp(x, 0, 1)
	end
	local function ease(x)
		x = clamp01(x)
		return x * x * (3 - 2 * x)
	end
	local function overshoot(x) -- yanked up, overshoots a little and settles
		x = clamp01(x) - 1
		return 1 + 2.9 * x * x * x + 1.9 * x * x
	end
	local rng = Random.new(31)

	return function(rec, part)
		local p, sz = part.Position, part.Size
		part.LocalTransparencyModifier = 1
		local W, H = 7.4, sz.Y + 1.6
		local PX = 2.6 -- the pole, studs from the card's left edge
		local left, bottom = p.X - PX, p.Y - sz.Y / 2
		local card = decorPart({ Name = "CheckpointCard", Size = Vector3.new(W, H, 0.05), Transparency = 1, CastShadow = false, CFrame = CFrame.new(left + W / 2, bottom + H / 2, p.Z + 0.5) })
		local g = surface(card, Enum.NormalId.Back, { light = 0.2 })
		local function at(x, y) -- studs from the card's bottom-left
			return UDim2.fromOffset(x * s, (H - y) * s)
		end
		local topY = sz.Y + 0.3

		-- siren light: glow and two spinning beams (behind everything)
		local glow = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = at(PX, topY + 0.3), Size = UDim2.fromOffset(2.6 * s, 2.6 * s), BackgroundColor3 = ORANGE, BackgroundTransparency = 1, ZIndex = 1 })
		round(glow)
		local beams = {}
		for k = 1, 2 do
			local bm = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = at(PX, topY + 0.3), Size = UDim2.fromOffset(7 * s, 0.7 * s), BackgroundColor3 = Color3.fromRGB(255, 180, 70), BackgroundTransparency = 1, ZIndex = 1 })
			new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 0.55), NumberSequenceKeypoint.new(0.5, 0.15), NumberSequenceKeypoint.new(0.58, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, bm)
			beams[k] = bm
		end

		-- the pole, on a hazard-striped base
		local pole = box(g, { AnchorPoint = Vector2.new(0.5, 1), Position = at(PX, 0), Size = UDim2.fromOffset(0.32 * s, topY * s), BackgroundColor3 = Color3.fromRGB(124, 126, 142), ZIndex = 2 })
		corner(pole, UDim.new(0.5, 0))
		stroke(pole, 2.5)
		box(pole, { Position = UDim2.fromScale(0.15, 0), Size = UDim2.fromScale(0.25, 1), BackgroundColor3 = Color3.fromRGB(170, 172, 186), ZIndex = 3 })
		local base = box(g, { AnchorPoint = Vector2.new(0.5, 1), Position = at(PX, 0), Size = UDim2.fromOffset(1.4 * s, 0.5 * s), BackgroundColor3 = Color3.fromRGB(255, 196, 40), ClipsDescendants = true, ZIndex = 4 })
		corner(base, UDim.new(0.2, 0))
		stroke(base, 2.5)
		for k = -1, 3 do
			box(base, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(k * 0.3 + 0.05, 0.5), Size = UDim2.fromScale(0.13, 2), Rotation = 35, BackgroundColor3 = INK, ZIndex = 5 })
		end

		-- the siren on top
		local siren = box(g, { AnchorPoint = Vector2.new(0.5, 1), Position = at(PX, topY + 0.02), Size = UDim2.fromOffset(0.85 * s, 0.62 * s), BackgroundColor3 = SIREN_OFF, ZIndex = 5 })
		corner(siren, UDim.new(0.5, 0))
		stroke(siren, 2.5)
		local shine = box(siren, { Position = UDim2.fromScale(0.2, 0.18), Size = UDim2.fromScale(0.25, 0.35), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.6, ZIndex = 6 })
		corner(shine, UDim.new(0.5, 0))
		local cap = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = at(PX, topY), Size = UDim2.fromOffset(1.05 * s, 0.2 * s), BackgroundColor3 = Color3.fromRGB(90, 92, 106), ZIndex = 6 })
		corner(cap, UDim.new(0.3, 0))
		stroke(cap, 2)

		-- the flag: strips, each showing its slice of the full flag picture
		local flag = box(g, { Size = UDim2.fromOffset(FW * s, FH * s), BackgroundTransparency = 1, ZIndex = 3 })
		local sw = FW / N
		local paintA, paintB, paintLock, shackles = {}, {}, {}, {}
		local strips = {}
		for i = 0, N - 1 do
			local st = box(flag, { Position = UDim2.fromOffset(i * sw * s, 0), Size = UDim2.fromOffset(sw * s + 1, FH * s), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 })
			local art = box(st, { Position = UDim2.fromOffset(-i * sw * s, 0), Size = UDim2.fromOffset(FW * s, FH * s), BackgroundColor3 = GUARD.a, ZIndex = 3 })
			stroke(art, 2.5)
			table.insert(paintA, art)
			-- prison-uniform stripes
			for _, y in { 0.2, 0.6 } do
				table.insert(paintB, box(art, { Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = GUARD.b, ZIndex = 3 }))
			end
			-- padlock badge
			local d = FH * 0.66 * s
			local badge = box(art, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(d, d), BackgroundColor3 = GUARD.a, ZIndex = 4 })
			round(badge)
			stroke(badge, 2.5)
			table.insert(paintA, badge)
			local shackle = box(badge, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromScale(0.36, 0.4), BackgroundTransparency = 1, ZIndex = 5 })
			corner(shackle, UDim.new(0.5, 0))
			local shSt = stroke(shackle, 3.5, GUARD.lock)
			table.insert(shackles, { f = shackle, st = shSt })
			local body = box(badge, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(0.52, 0.36), BackgroundColor3 = GUARD.lock, ZIndex = 6 })
			corner(body, UDim.new(0.18, 0))
			stroke(body, 2)
			table.insert(paintLock, body)
			local hole = box(body, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.16, 0.45), BackgroundColor3 = INK, ZIndex = 7 })
			corner(hole, UDim.new(0.5, 0))
			-- light and shade rolling across the ripples
			local shade = box(st, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 8 })
			strips[i + 1] = { f = st, shade = shade }
		end
		local function paint(pal)
			for _, f in paintA do
				f.BackgroundColor3 = pal.a
			end
			for _, f in paintB do
				f.BackgroundColor3 = pal.b
			end
			for _, f in paintLock do
				f.BackgroundColor3 = pal.lock
			end
			for _, sh in shackles do
				sh.st.Color = pal.lock
			end
		end

		-- scraps of paper thrown out when it's taken
		local bits = {}
		for k = 1, 12 do
			local b = box(g, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0.24 * s, 0.16 * s), BackgroundColor3 = k % 3 == 0 and INMATE.a or Color3.fromRGB(245, 240, 225), Visible = false, ZIndex = 9 })
			stroke(b, 1.5)
			bits[k] = { f = b, vx = rng:NextNumber(-3.5, 3.5), vy = rng:NextNumber(4, 8.5), spin = rng:NextNumber(-500, 500) }
		end

		local LOW, HIGH = 0.9, topY - 0.32 - FH -- bottom of the flag, lowered and raised
		local claimedAt, wasClaimed = nil, false
		rec.update = function(r, t)
			local c = part.Color
			local claimed = not (c.R > 0.85 and c.G > 0.85 and c.B > 0.85) -- the server turns it green when reached
			if claimed ~= wasClaimed then
				wasClaimed = claimed
				claimedAt = claimed and t or nil
				paint(claimed and INMATE or GUARD)
			end
			local e = claimedAt and (t - claimedAt) or 0

			-- hoist
			local fy = LOW + (HIGH - LOW) * (claimed and overshoot(e / 0.75) or 0)
			flag.Position = at(PX + 0.16, fy + FH)

			-- wave: limp and slow while lowered, snapping hard right after it's taken
			local amp = claimed and (0.14 + 0.22 * math.clamp(1 - (e - 0.6) / 1.2, 0, 1)) or 0.05
			local speed = claimed and 8.5 or 3.2
			for i, st in strips do
				local u = (i - 1) / (N - 1)
				local ph = t * speed - i * 0.55 + p.X
				st.f.Position = UDim2.fromOffset((i - 1) * sw * s, math.sin(ph) * amp * (0.2 + u) * s)
				st.shade.BackgroundTransparency = 0.86 - 0.12 * math.cos(ph) * math.min(1, amp * 6)
			end

			-- padlock pops open
			local open = claimed and ease((e - 0.45) / 0.25) or 0
			for _, sh in shackles do
				sh.f.Position = UDim2.fromScale(0.5 + 0.12 * open, 0.52 - 0.12 * open)
				sh.f.Rotation = 35 * open
			end

			-- siren
			if not claimed then
				siren.BackgroundColor3 = SIREN_OFF
				glow.BackgroundTransparency = 1
				for _, bm in beams do
					bm.BackgroundTransparency = 1
				end
			else
				local alarm = e < ALARM
				local flash = alarm and (math.sin(t * 22) > 0) or false
				siren.BackgroundColor3 = alarm and (flash and RED or ORANGE) or ORANGE
				glow.BackgroundColor3 = siren.BackgroundColor3
				glow.BackgroundTransparency = alarm and (flash and 0.45 or 0.6) or (0.72 + math.sin(t * 3) * 0.06)
				local beamK = alarm and 1 or math.max(0, 1 - (e - ALARM) / 0.5)
				for k, bm in beams do
					bm.Rotation = t * 300 + (k - 1) * 90
					bm.BackgroundTransparency = 1 - 0.75 * beamK
				end
			end

			-- paper scraps
			for _, b in bits do
				local on = claimed and e < 1.5
				b.f.Visible = on
				if on then
					b.f.Position = at(PX + 0.16 + FW / 2 + b.vx * e, fy + FH / 2 + b.vy * e - 8 * e * e)
					b.f.Rotation = b.spin * e
				end
			end
		end
	end
end
