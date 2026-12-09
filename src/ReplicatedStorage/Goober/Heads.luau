--[[
	Heads: every collectible goober head.

	A head is purely cosmetic: the body, rig, hitbox and collision never change,
	only the drawing on top of the neck. To add a head, append a table to DEFS:

	  id      unique string (saved in player data, never rename)
	  name    display name
	  rarity  one of Style.Rarities ids
	  blurb   short funny description for the collection card
	  w, h    drawn size in studs (keep within ~2.2..3.6 so the proportions hold)
	  skin    colour of the face surface (eyelids match it); nil = goober body colour
	  eyes    optional list of { x, y, size, lid, k } (scale of head; size is of width)
	  mouth   optional { x, y, w, hs } (hs = mouth height multiplier)
	  face    "derpy" (default: googly eyes, buck tooth) or "simple" (solid ink
	          oval eyes and an open D-shaped smile, like the notebook sketch)
	  build(head, c)   draws the shape into `head` (a transparent frame). c has
	                   th (outline px), col (body colour), skin. Return a table of
	                   parts you want back in update. Return parts.antenna to get
	                   a floppy, physics-driven antenna pivot.
	  update(parts, t) optional per-frame animation

	Layer guide inside a head: 0 behind the silhouette, 1-2 silhouette
	(Draw.blob), 3-6 surface details, 7+ the derpy face (added automatically).
]]
local Style = require(script.Parent.Style)
local Draw = require(script.Parent.Draw)
local box, round, corner, stroke, blob = Draw.box, Draw.round, Draw.corner, Draw.stroke, Draw.blob
local INK, WHITE = Style.INK, Style.WHITE

local DEFAULT_EYES = {
	{ x = 0.29, y = 0.42, size = 0.28, lid = 0.42, k = 9 }, -- small and sleepy
	{ x = 0.66, y = 0.38, size = 0.38, lid = 0, k = 6.5 }, -- huge and alarmed
}
local DEFAULT_MOUTH = { x = 0.55, y = 0.76, w = 0.4 }

local DEFS = {}

------------------------------------------------------------------------
-- Common: the standard-issue goober
------------------------------------------------------------------------
table.insert(DEFS, {
	id = "goob",
	name = "Standard Misfit",
	rarity = "Common",
	blurb = "Standard-issue misfit. Has never once been right about anything.",
	w = 3.0,
	h = 2.7,
	face = "line",
	skin = Color3.fromRGB(226, 190, 158), -- inmate skin tone
	-- the face sits toward the side he's looking, so it mirrors when he turns
	mirror = true,
	-- two small upright oval eyes and a short flat mouth
	eyes = {
		{ x = 0.54, y = 0.42, size = 0.08, lid = 0, k = 9, aspect = 2.5, pw = 0.8, ph = 0.85 },
		{ x = 0.77, y = 0.42, size = 0.08, lid = 0, k = 8, aspect = 2.5, pw = 0.8, ph = 0.85 },
	},
	mouth = { x = 0.66, y = 0.66, w = 0.18, hs = 0.3 },
	build = function(head, c)
		-- a flat-fronted block head with softly rounded corners and a slightly
		-- darker band down the far edge for a touch of depth
		local shade = Draw.darker(c.skin, 0.12)
		local function variant(flip)
			local holder = box(head, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1 })
			blob(holder, { { 0.5, 0.5, 0.97, 0.97, r = 0.08 } }, c.skin, c.th, 1)
			local band = box(holder, { AnchorPoint = Vector2.new(flip and 0 or 1, 0.5), Position = UDim2.fromScale(flip and 0.02 or 0.98, 0.5), Size = UDim2.fromScale(0.09, 0.9), BackgroundColor3 = shade, ZIndex = 4 })
			corner(band, UDim.new(0.3, 0))
			return holder
		end
		local right = variant(false)
		local left = variant(true)
		left.Visible = false
		return {
			setFacing = function(f)
				right.Visible = f >= 0
				left.Visible = f < 0
			end,
		}
	end,
})

------------------------------------------------------------------------
-- Uncommon: a slice of toast with delusions of grandeur
------------------------------------------------------------------------
local CRUST = Color3.fromRGB(196, 124, 56)
local BREAD = Color3.fromRGB(255, 220, 156)
table.insert(DEFS, {
	id = "toast",
	name = "Lord Crumbsworth",
	rarity = "Uncommon",
	blurb = "Insists he is 'artisanal'. Was found in a vending machine.",
	w = 3,
	h = 2.9,
	skin = BREAD,
	eyes = {
		{ x = 0.3, y = 0.48, size = 0.26, lid = 0.3, k = 9 },
		{ x = 0.66, y = 0.45, size = 0.34, lid = 0, k = 6.5 },
	},
	mouth = { x = 0.52, y = 0.78, w = 0.36 },
	build = function(head, c)
		-- crust silhouette: a loaf with two lumpy shoulders
		blob(head, {
			{ 0.5, 0.6, 1, 0.8, r = 0.2 },
			{ 0.27, 0.24, 0.56, 0.48 },
			{ 0.73, 0.24, 0.56, 0.48 },
		}, CRUST, c.th)
		-- soft bread inside
		for _, p in { { 0.5, 0.61, 0.84, 0.66, r = 0.16 }, { 0.29, 0.28, 0.42, 0.36 }, { 0.71, 0.28, 0.42, 0.36 }, { 0.5, 0.38, 0.6, 0.3, r = 0.2 } } do
			local f = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromScale(p[3], p[4]), BackgroundColor3 = BREAD, ZIndex = 3 })
			corner(f, UDim.new(p.r or 0.5, 0))
		end
		-- burn marks
		for _, p in { { 0.2, 0.66, 0.12 }, { 0.82, 0.7, 0.09 }, { 0.42, 0.9, 0.07 } } do
			local m = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(p[1], p[2]), Size = UDim2.fromScale(p[3], p[3] * 0.7), BackgroundColor3 = CRUST, BackgroundTransparency = 0.25, ZIndex = 4 })
			round(m)
		end
		-- a pat of butter sliding off the top
		local butter = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.36, 0.2), Size = UDim2.fromScale(0.3, 0.17), Rotation = -14, BackgroundColor3 = Color3.fromRGB(255, 238, 120), ZIndex = 5 })
		corner(butter, UDim.new(0.25, 0))
		stroke(butter, c.th * 0.8)
		local shine = box(butter, { Position = UDim2.fromScale(0.12, 0.15), Size = UDim2.fromScale(0.35, 0.2), BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, ZIndex = 6 })
		round(shine)
		local drip = box(head, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.47, 0.25), Size = UDim2.fromScale(0.07, 0.14), BackgroundColor3 = Color3.fromRGB(255, 238, 120), ZIndex = 4 })
		round(drip)
		return { butter = butter, drip = drip }
	end,
	update = function(parts, t)
		-- the drip slowly stretches, snaps back, repeats forever
		local k = (t * 0.4) % 1
		parts.drip.Size = UDim2.fromScale(0.07, 0.1 + k * 0.16)
	end,
})

------------------------------------------------------------------------
-- Rare: a lumpy pickle
------------------------------------------------------------------------
local PICKLE = Color3.fromRGB(122, 190, 64)
table.insert(DEFS, {
	id = "pickle",
	name = "Big Dill",
	rarity = "Rare",
	blurb = "Doing time for impersonating a cucumber. Feels no remorse.",
	w = 2.4,
	h = 3.5,
	skin = PICKLE,
	eyes = {
		{ x = 0.3, y = 0.32, size = 0.34, lid = 0.5, k = 9 },
		{ x = 0.7, y = 0.28, size = 0.46, lid = 0.05, k = 6 },
	},
	mouth = { x = 0.5, y = 0.6, w = 0.5 },
	build = function(head, c)
		local fills = blob(head, {
			{ 0.5, 0.5, 1, 1 },
			{ 0.04, 0.42, 0.2, 0.1 },
			{ 0.97, 0.6, 0.2, 0.11 },
			{ 0.05, 0.75, 0.16, 0.08 },
			{ 0.94, 0.25, 0.16, 0.08 },
		}, PICKLE, c.th)
		-- stripes and bumps
		for _, x in { 0.32, 0.68 } do
			local s = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.5), Size = UDim2.fromScale(0.08, 0.8), BackgroundColor3 = Draw.lighter(PICKLE, 0.2), ZIndex = 3 })
			round(s)
		end
		local rng = Random.new(7)
		for _ = 1, 9 do
			local b = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(rng:NextNumber(0.15, 0.85), rng:NextNumber(0.1, 0.92)), Size = UDim2.fromScale(0.07, 0.05), BackgroundColor3 = Draw.darker(PICKLE, 0.3), ZIndex = 4 })
			round(b)
		end
		-- little stem nub, slightly bent
		local stem = box(head, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.42, 0.04), Size = UDim2.fromScale(0.16, 0.08), Rotation = -20, BackgroundColor3 = Color3.fromRGB(150, 110, 60), ZIndex = 0 })
		corner(stem, UDim.new(0.3, 0))
		stroke(stem, c.th * 0.8)
		return { fills = fills }
	end,
})

------------------------------------------------------------------------
-- Epic: a light bulb that is, sadly, not very bright
------------------------------------------------------------------------
local GLASS = Color3.fromRGB(255, 246, 168)
table.insert(DEFS, {
	id = "bulb",
	name = "Dim Dennis",
	rarity = "Epic",
	blurb = "Had one idea in 1998. Still running on it. Flickers when nervous.",
	w = 2.9,
	h = 3.4,
	skin = GLASS,
	eyes = {
		{ x = 0.32, y = 0.36, size = 0.26, lid = 0.35, k = 9 },
		{ x = 0.66, y = 0.33, size = 0.36, lid = 0, k = 6.5 },
	},
	mouth = { x = 0.52, y = 0.58, w = 0.36 },
	build = function(head, c)
		local glow = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromScale(1.55, 1.3), BackgroundColor3 = Color3.fromRGB(255, 240, 120), BackgroundTransparency = 0.7, ZIndex = -1 })
		round(glow)
		local fills = blob(head, {
			{ 0.5, 0.38, 1, 0.76 },
			{ 0.5, 0.74, 0.52, 0.3, r = 0.25 },
		}, GLASS, c.th)
		-- filament squiggle behind the face
		for i = 0, 3 do
			local seg = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.4 + i * 0.065, 0.66), Size = UDim2.fromScale(0.035, 0.1), Rotation = i % 2 == 0 and 25 or -25, BackgroundColor3 = Color3.fromRGB(255, 140, 40), ZIndex = 3 })
			round(seg)
		end
		-- screw base with ridges
		local base = box(head, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromScale(0.46, 0.2), BackgroundColor3 = Color3.fromRGB(170, 176, 196), ZIndex = 4 })
		corner(base, UDim.new(0.2, 0))
		stroke(base, c.th)
		for i = 1, 2 do
			box(base, { Position = UDim2.fromScale(0, i / 3), Size = UDim2.new(1, 0, 0, math.max(2, c.th * 0.6)), BackgroundColor3 = INK, ZIndex = 5 })
		end
		local tip = box(head, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.98), Size = UDim2.fromScale(0.16, 0.07), BackgroundColor3 = INK, ZIndex = 3 })
		round(tip)
		local glint = box(head, { Position = UDim2.fromScale(0.16, 0.1), Size = UDim2.fromScale(0.12, 0.22), BackgroundColor3 = WHITE, BackgroundTransparency = 0.2, Rotation = 20, ZIndex = 3 })
		round(glint)
		return { glow = glow, fills = fills }
	end,
	update = function(parts, t)
		-- gentle hum, then a nervous flicker every few seconds
		local flicker = (t % 3.7) < 0.22 and math.floor(t * 30) % 2 == 0
		parts.glow.BackgroundTransparency = flicker and 1 or (0.65 + math.sin(t * 5) * 0.1)
		local col = flicker and Color3.fromRGB(200, 196, 170) or GLASS
		for _, f in parts.fills do
			f.BackgroundColor3 = col
		end
	end,
})

------------------------------------------------------------------------
-- Legendary: a fishbowl with a tiny fish who is the real brains
------------------------------------------------------------------------
local BOWL = Color3.fromRGB(214, 242, 255)
table.insert(DEFS, {
	id = "fishbowl",
	name = "Professor Bubbles",
	rarity = "Legendary",
	blurb = "The misfit is just a costume. The fish is the mastermind. Nobody has noticed.",
	w = 3.2,
	h = 3.2,
	skin = BOWL,
	eyes = {
		{ x = 0.3, y = 0.36, size = 0.22, lid = 0.4, k = 9 },
		{ x = 0.64, y = 0.33, size = 0.32, lid = 0, k = 6.5 },
	},
	mouth = { x = 0.5, y = 0.56, w = 0.32 },
	build = function(head, c)
		blob(head, {
			{ 0.5, 0.54, 1, 0.92 },
			{ 0.5, 0.08, 0.6, 0.14, r = 0.5 },
		}, BOWL, c.th)
		-- water: same round shape, top part faded out with a hard edge
		local water = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.9, 0.84), BackgroundColor3 = Color3.fromRGB(80, 170, 245), ZIndex = 3 })
		round(water)
		Draw.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.43, 0.15), NumberSequenceKeypoint.new(1, 0.05),
		}) }, water)
		-- pebbles
		for i, col in { Color3.fromRGB(255, 120, 120), Color3.fromRGB(255, 220, 90), Color3.fromRGB(160, 120, 255), Color3.fromRGB(110, 230, 140) } do
			local p = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.3 + i * 0.09, 0.9 - (i % 2) * 0.02), Size = UDim2.fromScale(0.1, 0.07), BackgroundColor3 = col, ZIndex = 4 })
			round(p)
			stroke(p, c.th * 0.5)
		end
		-- the fish (the real goober)
		local fish = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.76), Size = UDim2.fromScale(0.22, 0.13), BackgroundTransparency = 1, ZIndex = 5 })
		local fbody = box(fish, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.42, 0.5), Size = UDim2.fromScale(0.75, 1), BackgroundColor3 = Color3.fromRGB(255, 140, 40), ZIndex = 2 })
		round(fbody)
		stroke(fbody, c.th * 0.6)
		local tail = box(fish, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.9, 0.5), Size = UDim2.fromScale(0.3, 0.55), SizeConstraint = Enum.SizeConstraint.RelativeYY, Rotation = 45, BackgroundColor3 = Color3.fromRGB(255, 110, 40), ZIndex = 1 })
		corner(tail, UDim.new(0.2, 0))
		stroke(tail, c.th * 0.6)
		local fe = box(fbody, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.25, 0.4), Size = UDim2.fromScale(0.2, 0.35), BackgroundColor3 = INK, ZIndex = 3 })
		round(fe)
		local bubbles = {}
		for i = 1, 3 do
			local b = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.06, 0.06), SizeConstraint = Enum.SizeConstraint.RelativeXX, BackgroundColor3 = WHITE, BackgroundTransparency = 0.3, ZIndex = 4 })
			round(b)
			stroke(b, math.max(1, c.th * 0.4))
			bubbles[i] = b
		end
		local glint = box(head, { Position = UDim2.fromScale(0.12, 0.2), Size = UDim2.fromScale(0.1, 0.26), BackgroundColor3 = WHITE, BackgroundTransparency = 0.15, Rotation = 18, ZIndex = 6 })
		round(glint)
		return { fish = fish, bubbles = bubbles }
	end,
	update = function(parts, t)
		-- fish paces back and forth, plotting; bubbles rise from it
		local x = 0.5 + math.sin(t * 0.9) * 0.2
		local dir = math.cos(t * 0.9) > 0 and -1 or 1
		parts.fish.Position = UDim2.fromScale(x, 0.76 + math.sin(t * 3) * 0.015)
		parts.fish.Rotation = dir > 0 and 0 or 180
		for i, b in parts.bubbles do
			local k = (t * 0.6 + i / 3) % 1
			b.Position = UDim2.fromScale(x + math.sin(k * 12 + i) * 0.03, 0.72 - k * 0.3)
			b.BackgroundTransparency = 0.3 + k * 0.7
		end
	end,
})

------------------------------------------------------------------------
-- registry + builder
------------------------------------------------------------------------
local Heads = { list = DEFS, byId = {}, DEFAULT = Style.Goober.defaultHead }
for _, d in DEFS do
	assert(Style.RarityById[d.rarity], "unknown rarity on head " .. d.id)
	Heads.byId[d.id] = d
end

function Heads.get(id)
	return Heads.byId[id] or Heads.byId[Heads.DEFAULT]
end

-- builds the derpy face on top of any head
local function buildFace(head, def, c)
	local th = c.th
	-- "line": thin upright line eyes and a flat line mouth (a variant of simple)
	local lineFace = def.face == "line"
	local simple = def.face == "simple" or lineFace
	local eyes = {}
	for _, d in def.eyes or DEFAULT_EYES do
		-- simple eyes: the "pupil" IS the whole solid ink oval, sliding a little
		-- inside an invisible socket; derpy eyes: white ball with a loose pupil
		local e = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(d.x, d.y), Size = UDim2.fromScale(d.size, d.size * (d.aspect or (lineFace and 2.6 or simple and 1.7 or 1))), SizeConstraint = Enum.SizeConstraint.RelativeXX, BackgroundColor3 = WHITE, BackgroundTransparency = simple and 1 or 0, ZIndex = 7, ClipsDescendants = true })
		if not simple then
			round(e)
			stroke(e, th * 0.85)
		end
		local pw, ph = simple and 0.78 or 0.4, simple and 0.8 or 0.4
		if lineFace then
			pw, ph = 0.6, 0.9
		end
		pw, ph = d.pw or pw, d.ph or ph
		local pu = box(e, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(pw, ph), BackgroundColor3 = INK, ZIndex = 8 })
		round(pu)
		local lid = box(e, { Size = UDim2.new(1, 0, d.lid, 0), BackgroundColor3 = c.skin, ZIndex = 9 })
		local line = box(lid, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, math.max(2, th * 0.7)), BackgroundColor3 = INK, ZIndex = 10, Visible = d.lid > 0.05 })
		table.insert(eyes, {
			frame = e, pupil = pu, lid = lid, lidLine = line, baseLid = d.lid, x = d.x, y = d.y, k = d.k,
			pw = pw, ph = ph, range = lineFace and 0.06 or simple and 0.14 or 0.5,
			pos = Vector2.new(0, 0.1), vel = Vector2.zero,
		})
	end
	local m = def.mouth or DEFAULT_MOUTH
	m.hs = m.hs or 1
	local mouth, tongue, tooth
	if simple then
		-- open D-shaped smile: an ink ellipse with its top half faded away
		-- (a gradient, not clipping, so it survives the rig tilting)
		mouth = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(m.x, m.y), Size = UDim2.fromScale(m.w, 0.12 * m.hs), Rotation = lineFace and 0 or -6, BackgroundColor3 = INK, ZIndex = 7 })
		round(mouth)
		-- line face: a flat bar that opens into a round "O" when scared or yawning
		if not lineFace then Draw.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.49, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0),
		}) }, mouth) end
		tongue = box(mouth, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.6, 0.97), Size = UDim2.fromScale(0.42, 0.3), BackgroundColor3 = Color3.fromRGB(255, 110, 130), ZIndex = 8, Visible = false })
		round(tongue)
		tooth = box(mouth, { Size = UDim2.fromScale(0, 0), Visible = false })
	else
		mouth = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(m.x, m.y), Size = UDim2.fromScale(m.w, 0.12), Rotation = -7, BackgroundColor3 = INK, ZIndex = 7 })
		round(mouth)
		tongue = box(mouth, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.78, 0.5), Size = UDim2.fromScale(0.3, 1.6), BackgroundColor3 = Color3.fromRGB(255, 110, 130), ZIndex = 7, Visible = false })
		corner(tongue, UDim.new(0.5, 0))
		stroke(tongue, th * 0.6)
		tooth = box(mouth, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.3, 0.05), Size = UDim2.fromScale(0.2, 1.25), BackgroundColor3 = WHITE, ZIndex = 9 })
		corner(tooth, UDim.new(0.25, 0))
		stroke(tooth, th * 0.5)
	end
	return eyes, mouth, tongue, tooth, m
end

-- rarity aura: two slowly turning star shapes behind the head
local function buildAura(head, def)
	local r = Style.RarityById[def.rarity]
	if not r.aura then
		return nil
	end
	local stars = {}
	for i = 1, 2 do
		local st = box(head, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.25, 1.25), SizeConstraint = Enum.SizeConstraint.RelativeXX, Rotation = i * 45, BackgroundColor3 = r.color, BackgroundTransparency = 0.55, ZIndex = -3 })
		corner(st, UDim.new(0.18, 0))
		table.insert(stars, st)
	end
	return stars
end

--[[
	Heads.build(def, parent, opts) -> ref
	opts: px (pixels per stud), th (outline px), col (body colour), z (ZIndex)
	The returned ref.frame is centred on its Position; size it with ref.w / ref.h.
]]
function Heads.build(def, parent, opts)
	def = type(def) == "string" and Heads.get(def) or def
	local px = opts.px
	local head = box(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(def.w * px, def.h * px), BackgroundTransparency = 1, ZIndex = opts.z or 1 })
	local c = { th = opts.th, col = opts.col or Style.Goober.color, skin = def.skin or opts.col or Style.Goober.color }
	local aura = buildAura(head, def)
	local parts = def.build(head, c) or {}
	local eyes, mouth, tongue, tooth, m = buildFace(head, def, c)
	return {
		frame = head, def = def, w = def.w, h = def.h, parts = parts, aura = aura,
		eyes = eyes, mouth = mouth, tongue = tongue, tooth = tooth, mouthDef = m,
		antenna = parts.antenna,
	}
end

-- per-frame cosmetic animation (head's own update + rarity aura)
function Heads.animate(ref, t)
	if ref.def.update then
		ref.def.update(ref.parts, t)
	end
	if ref.aura then
		for i, st in ref.aura do
			st.Rotation = i * 45 + t * (i == 1 and 25 or -18)
			st.BackgroundTransparency = 0.55 + math.sin(t * 3 + i) * 0.12
		end
	end
end

return Heads
