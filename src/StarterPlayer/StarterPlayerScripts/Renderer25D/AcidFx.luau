-- AcidFx: dying in acid (or the rising water). The goober flops in nearly flat with a splash, sinks deep,
-- thrashes and melts down to a skeleton while sinking, then the bones go under
-- with one hand reaching up last. Drawn by Renderer25D, which passes its helpers in.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

return function(env)
	local s, PPS, CUT_Z, INK, WHITE = env.s, env.PPS, env.CUT_Z, env.INK, env.WHITE
	local box, corner, round, stroke, new = env.box, env.corner, env.round, env.stroke, env.new
	local lighter, darker, decorPart, surface = env.lighter, env.darker, env.decorPart, env.surface
	local cutoutFolder = env.cutoutFolder

local BONE = Color3.fromRGB(240, 234, 212)
-- timeline (seconds): splash and sink to the waist, melt to the bones while still
-- sinking, then the skeleton goes under with one hand reaching up last
local ACID_SHOW = 1.05 -- the goober's own drawing is gone by now
local ACID_SINK = 1.15 -- the bare skeleton takes this long to go under
local ACID_END = ACID_SHOW + ACID_SINK + 0.45
local liquidParams = OverlapParams.new()
liquidParams.FilterType = Enum.RaycastFilterType.Include

-- the pool of acid (or rising water) this spot is in, if any
local function liquidAt(pos)
	local list = {}
	for _, tag in { "Water", "RisingWater" } do
		for _, p in CollectionService:GetTagged(tag) do
			if p:IsA("BasePart") then
				table.insert(list, p)
			end
		end
	end
	liquidParams.FilterDescendantsInstances = list
	return workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, -0.6, 0)), Vector3.new(2.8, 5.8, 12), liquidParams)[1]
end

-- every transparency in a drawing, so it can be faded and put back exactly
local function fadeList(root)
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("GuiObject") then
			local e = { d = d, bg = d.BackgroundTransparency }
			if d:IsA("TextLabel") then
				e.tx = d.TextTransparency
			elseif d:IsA("ImageLabel") then
				e.im = d.ImageTransparency
			end
			table.insert(list, e)
		elseif d:IsA("UIStroke") then
			table.insert(list, { d = d, st = d.Transparency })
		end
	end
	return list
end

local function applyFade(list, k)
	for _, e in list do
		local d = e.d
		if e.bg then
			d.BackgroundTransparency = e.bg + (1 - e.bg) * k
		end
		if e.tx then
			d.TextTransparency = e.tx + (1 - e.tx) * k
		end
		if e.im then
			d.ImageTransparency = e.im + (1 - e.im) * k
		end
		if e.st then
			d.Transparency = e.st + (1 - e.st) * k
		end
	end
end

-- one bone, in studs relative to the skeleton's feet (y up)
local function bone(parent, x, y, w, h, rot)
	local f = box(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x * s, -y * s), Size = UDim2.fromOffset(w * s, h * s), Rotation = rot or 0, BackgroundColor3 = BONE })
	corner(f, UDim.new(0.5, 0))
	stroke(f, 2)
	return f
end

local function buildSkeleton(parent)
	local sk = box(parent, { Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 })
	local arms = {}
	for _, sx in { -1, 1 } do
		-- each arm swings from a pivot at the shoulder
		local pivot = box(sk, { Position = UDim2.fromOffset(sx * 0.68 * s, -2.95 * s), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Rotation = sx * 16 })
		bone(pivot, 0, -0.55, 0.15, 1.15)
		bone(pivot, 0, -1.2, 0.26, 0.24) -- hand
		arms[sx] = pivot
		bone(sk, sx * 0.32, 0.66, 0.17, 1.12) -- leg
		bone(sk, sx * 0.32, 1.2, 0.27, 0.22) -- hip joint
		bone(sk, sx * 0.4, 0.1, 0.44, 0.2) -- foot
	end
	bone(sk, 0, 1.36, 1.0, 0.36) -- pelvis
	bone(sk, 0, 2.3, 0.18, 1.85) -- spine
	for k, w in { 1.3, 1.16, 0.98, 0.76 } do
		bone(sk, 0, 3.02 - (k - 1) * 0.27, w, 0.15) -- ribs
	end
	local skull = bone(sk, 0, 3.98, 1.8, 1.5)
	skull:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.42, 0)
	for _, ex in { 0.3, 0.7 } do
		local eye = box(skull, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(ex, 0.45), Size = UDim2.fromScale(0.26, 0.32), BackgroundColor3 = INK })
		corner(eye, UDim.new(0.5, 0))
	end
	box(skull, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromOffset(0.13 * s, 0.13 * s), Rotation = 45, BackgroundColor3 = INK })
	local jaw = bone(sk, 0, 3.17, 0.98, 0.34)
	jaw:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.3, 0)
	for _, tx in { 0.3, 0.5, 0.7 } do
		box(jaw, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(tx, 0.5), Size = UDim2.new(0, 2, 0.75, 0), BackgroundColor3 = INK })
	end
	return sk, arms, jaw
end

local function easeOut(x)
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) * (1 - x)
end

-- returns the goober's saved transparencies (restored once it is hidden)
local function acidMelt(g, pos, feetY, liquid)
	local col = liquid.Color
	local psz = liquid.Size
	local surfY = liquid.Position.Y + psz.Y / 2 -- top of the pool
	local poolL, poolR, poolB = liquid.Position.X - psz.X / 2, liquid.Position.X + psz.X / 2, liquid.Position.Y - psz.Y / 2
	-- the pool's own drawing numbers (see BUILD.water), so the slice drawn in front matches it
	local wp = (psz.X * psz.Y > 2000) and 8 or PPS
	local AMP = math.max(4, wp * 0.3) / wp -- in studs
	local TOP = lighter(col, 0.15)
	local bodyTop = surfY - AMP * 2
	local cx = pos.X
	local W, HUP = 14, 9
	local cardL, cardTop = cx - W / 2, surfY + HUP
	local cardH = cardTop - poolB
	local function px(x)
		return (x - cardL) * s
	end
	local function py(y)
		return (cardTop - y) * s
	end
	local cardCF = CFrame.new(cx, poolB + cardH / 2, 0)

	-- behind the goober: the skeleton (shown as the goober fades)
	local back = decorPart({ Name = "AcidBones", Size = Vector3.new(W, cardH, 0.05), Transparency = 1, CastShadow = false, CFrame = cardCF + Vector3.new(0, 0, CUT_Z - 0.03) }, cutoutFolder)
	local bgui = surface(back, Enum.NormalId.Back, { light = 0.15, keep = true })
	local holder = box(bgui, { Position = UDim2.fromOffset(px(cx), py(feetY)), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 })
	local MID = 2.2 -- studs above the feet: the point the body tips over around
	local pivot = box(holder, { Position = UDim2.fromOffset(0, -MID * s), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1 })
	local sk, arms, jaw = buildSkeleton(pivot)
	sk.Position = UDim2.fromOffset(0, MID * s)
	local face = g.face or 1
	local LIE = 3.3 -- studs from the turning point to the top of the head
	local roomR, roomL = poolR - cx, cx - poolL
	local ahead, behind = (face > 0 and roomR or roomL), (face > 0 and roomL or roomR)
	if ahead < LIE and behind > ahead then
		face = -face -- not enough acid ahead to lie down in: fall back the other way
	end
	local room = face > 0 and roomR or roomL
	local TIP = math.deg(math.asin(math.clamp((room - 0.4) / LIE, 0, 1))) -- as flat as the pool allows
	TIP = math.min(TIP, 80)
	-- sink the lying body to about the middle of the pool's depth
	local SINK = math.clamp(2.4 + (surfY - poolB) / 2, 3.7, 6.5)
	local bones = fadeList(sk)
	applyFade(bones, 1)

	-- in front of the goober: a slice of the pool itself (so whatever sinks really goes
	-- under), plus the splash, ripples and bubbles
	local front = decorPart({ Name = "AcidFront", Size = Vector3.new(W, cardH, 0.05), Transparency = 1, CastShadow = false, CFrame = cardCF + Vector3.new(0, 0, CUT_Z + 0.12) }, cutoutFolder)
	local fgui = surface(front, Enum.NormalId.Back, { light = 0.1, keep = true })
	local sl, sr = math.max(cardL, poolL), math.min(cardL + W, poolR)
	local slice = box(fgui, { Position = UDim2.fromOffset(px(sl), py(bodyTop)), Size = UDim2.fromOffset((sr - sl) * s, (bodyTop - poolB) * s), BackgroundColor3 = WHITE, ZIndex = 2 })
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(TOP, darker(col, 0.5)) }, slice)
	local COLW = 4 / wp -- studs
	local cols = {}
	local foamPx = math.max(2, math.floor(wp * 0.1)) * s / wp
	for k = math.max(0, math.floor((sl - poolL) / COLW)), math.ceil((sr - poolL) / COLW) do
		local x = poolL + k * COLW
		if x >= sl - COLW and x <= sr then
			local c = box(fgui, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(px(math.max(x, sl)), py(bodyTop) + 1), Size = UDim2.fromOffset(COLW * s + 1, AMP * s), BackgroundColor3 = TOP, ZIndex = 2 })
			box(c, { Size = UDim2.new(1, 0, 0, math.max(2, foamPx)), BackgroundColor3 = lighter(col, 0.6), ZIndex = 3 })
			table.insert(cols, { f = c, x = k * COLW })
		end
	end

	local rng = Random.new()
	local function dot(d, colr)
		local f = box(fgui, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(d * s, d * s), BackgroundColor3 = colr, BackgroundTransparency = 1, ZIndex = 4 })
		round(f)
		local st = stroke(f, 1.5, darker(col, 0.35))
		st.Transparency = 1
		return f, st
	end
	-- splash: droplets thrown up from where the goober went in
	local drops = {}
	for i = 1, 12 do
		local f, st = dot(rng:NextNumber(0.18, 0.4), lighter(col, 0.25))
		drops[i] = { f = f, st = st, x = rng:NextNumber(-0.9, 0.9), vx = rng:NextNumber(-5, 5), vy = rng:NextNumber(8, 15) }
	end
	-- ripple rings on the surface: one on the way in, one when the bones go under
	local rings = {}
	for i, at in { 0, ACID_SHOW + ACID_SINK * 0.7 } do
		local f = box(fgui, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(s, s * 0.3), BackgroundTransparency = 1, ZIndex = 4 })
		round(f)
		local st = stroke(f, 2, lighter(col, 0.65))
		st.Transparency = 1
		rings[i] = { f = f, st = st, at = at }
	end
	-- bubbles: fizzing off the melting body, then a few big glugs at the end
	local fizz = {}
	for i = 1, 22 do
		local glug = i > 16
		local f, st = dot(glug and rng:NextNumber(0.3, 0.5) or rng:NextNumber(0.12, 0.3), lighter(col, 0.4))
		fizz[i] = { f = f, st = st, glug = glug, x = rng:NextNumber(-1, 1), y0 = rng:NextNumber(-2.2, 1.6), speed = rng:NextNumber(1.6, 3.2), ph = rng:NextNumber() }
	end

	local flesh = fadeList(g.gui)
	local cardBase = g.card.CFrame
	g.shadow.Transparency = 1
	local t0 = os.clock()
	local fleshGone = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = os.clock() - t0
		local t = os.clock()
		-- keep the slice's wave in step with the pool behind it
		for _, c in cols do
			local h = 0.5 + 0.32 * math.sin(c.x * 1.4 - t * 2.2) + 0.18 * math.sin(c.x * 3.1 + t * 1.3)
			c.f.Size = UDim2.fromOffset(COLW * s + 1, AMP * s * (0.4 + h * 1.4))
		end
		-- the goober drops in to the waist, then keeps slipping down as it melts
		local sink = SINK * (0.65 * easeOut(k / 0.3) + 0.35 * math.clamp((k - 0.3) / 0.7, 0, 1))
		local tip = face * TIP * easeOut(k / 0.3) -- tips over as it hits the surface
		-- after that the bare skeleton goes under
		local u = math.clamp((k - ACID_SHOW) / ACID_SINK, 0, 1)
		local under = u * u * 6
		local m = math.clamp((k - 0.2) / 0.8, 0, 1) -- how melted
		if not fleshGone and g.flesh == flesh then -- (stops once the goober is hidden and restored)
			g.card.CFrame = cardBase - Vector3.new(0, sink, 0)
			g.rig.Rotation = tip + math.sin(k * 24) * 12 * (1 - m) -- lying in it, thrashing, weaker as it melts
			applyFade(flesh, m * m)
			fleshGone = m >= 1
		end
		applyFade(bones, 1 - math.clamp((k - 0.15) / 0.5, 0, 1))
		pivot.Position = UDim2.fromOffset(0, (-MID + sink + under) * s)
		pivot.Rotation = tip + math.sin(k * 7) * (2 + 5 * u)
		-- one arm reaches up as it goes under; the jaw drops open
		local reach = easeOut((k - ACID_SHOW) / 0.4)
		arms[1].Rotation = 16 + (-172 - 16) * reach + math.sin(k * 14) * 8 * reach
		arms[-1].Rotation = -16 - 20 * reach
		jaw.Position = UDim2.fromOffset(0, (-3.17 + 0.18 * reach) * s)
		-- splash
		for _, d in drops do
			local x = cx + d.x + d.vx * k
			local y = surfY + d.vy * k - 30 * k * k
			local on = k < 0.7 and y > surfY - 0.2
			d.f.Position = UDim2.fromOffset(px(x), py(y))
			d.f.BackgroundTransparency = on and 0.1 or 1
			d.st.Transparency = on and 0.2 or 1
		end
		-- ripple rings
		for _, rg in rings do
			local rk = (k - rg.at) / 0.7
			local on = rk >= 0 and rk <= 1
			local wdt = 1 + 4 * math.max(rk, 0)
			rg.f.Size = UDim2.fromOffset(wdt * s, wdt * 0.18 * s)
			rg.f.Position = UDim2.fromOffset(px(cx), py(surfY - 0.1))
			rg.st.Transparency = on and (0.2 + 0.8 * math.clamp(rk, 0, 1)) or 1
		end
		-- bubbles
		for _, bb in fizz do
			local on, x, y
			if not bb.glug then
				on = k > 0.1 and k < ACID_SHOW + ACID_SINK * 0.8
				local p = (k * bb.speed / 3 + bb.ph) % 1
				x, y = cx + bb.x, surfY + bb.y0 + p * 1.6
			else
				local gk = k - ACID_SHOW - ACID_SINK * 0.6 - bb.ph * 0.6
				on = gk > 0 and gk < 0.45
				x, y = cx + bb.x * 0.6, surfY - 0.6 + math.max(gk, 0) * 1.8
			end
			bb.f.Position = UDim2.fromOffset(px(x), py(y))
			bb.f.BackgroundTransparency = on and 0.2 or 1
			bb.st.Transparency = on and 0.25 or 1
		end
		if k >= ACID_END then
			conn:Disconnect()
			back:Destroy()
			front:Destroy()
		end
	end)
	return flesh
end

	return { liquidAt = liquidAt, applyFade = applyFade, acidMelt = acidMelt, ACID_SHOW = ACID_SHOW }
end
