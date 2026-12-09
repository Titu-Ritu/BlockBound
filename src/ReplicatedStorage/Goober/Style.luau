--[[
	Goober Prison: the one place for the game's look.

	Colours, outline weight, camera framing, rarities and machine prices live here so
	the renderer, the UI and the level builder all draw from the same palette.
	Rules of the style (colourful but polished):
	  * clean, steady dark ink outlines (no line boil, nothing tilted)
	  * flat, saturated colours, at most one flat cel-shade step, no realistic textures
	  * gameplay pieces are bright, backgrounds are muted purples
	  * clean rounded-sans type (Gotham), not bubbly cartoon lettering
]]
local Style = {}

-- core inks
Style.INK = Color3.fromRGB(28, 20, 40) -- every outline
Style.WHITE = Color3.new(1, 1, 1)
Style.CREAM = Color3.fromRGB(255, 246, 224) -- paper, UI panels
Style.GOLD = Color3.fromRGB(255, 200, 50) -- coins, highlights
Style.DANGER = Color3.fromRGB(232, 62, 62)
Style.WARNING = Color3.fromRGB(255, 214, 60)

-- backgrounds stay darker and less saturated than anything you can touch
Style.Background = {
	wall = Color3.fromRGB(64, 60, 78), -- grey-purple prison stone
	farWall = Color3.fromRGB(78, 48, 112),
	skyline = Color3.fromRGB(58, 34, 88),
}

-- gameplay blocks: each kind gets its own colour AND its own symbol in the renderer
Style.Blocks = {
	solid = Color3.fromRGB(108, 106, 122), -- riveted steel plate
	ice = Color3.fromRGB(165, 228, 255),
	bounce = Color3.fromRGB(255, 205, 45),
	hazard = Color3.fromRGB(232, 62, 62),
	water = Color3.fromRGB(96, 220, 60), -- toxic goo
	girder = Color3.fromRGB(64, 62, 78), -- support legs and braces under platforms
	railing = Color3.fromRGB(240, 196, 40), -- safety-yellow handrails
	crumble = Color3.fromRGB(214, 152, 92),
	conveyor = Color3.fromRGB(72, 72, 96),
	tnt = Color3.fromRGB(236, 72, 52),
	breakable = Color3.fromRGB(226, 198, 140),
	cloud = Color3.fromRGB(250, 250, 255),
	laser = Color3.fromRGB(255, 50, 80),
	doorA = Color3.fromRGB(255, 150, 40),
	doorB = Color3.fromRGB(40, 200, 230),
}

-- outlines (in SurfaceGui pixels per stud units)
Style.Outline = {
	scale = 0.24, -- outline thickness = stud pixels * scale
	min = 2,
	boilRate = 0.11, -- seconds between "line boil" frames
	boilAmount = 0, -- +/- thickness wobble
}

-- mostly-2D camera: side-on and nearly orthographic, with just a little tilt
-- and perspective so block tops peek out and the scene keeps some depth.
-- fov 5 + pitch 0 = completely flat; fov 20 + pitch 6 = the old, more 3D look
Style.Camera = {
	viewStuds = 40, -- studs visible top to bottom at the play lane (lobby, minimum)
	levelViewStuds = 56, -- in levels: studs visible top to bottom while following the goober (bigger = more zoomed out)
	fov = 12,
	pitch = 3.5, -- degrees looking down (0 = perfectly side-on)
	followSpeed = 7,
}

-- goobers
Style.Goober = {
	color = Color3.fromRGB(246, 245, 240), -- body colour
	rigScale = 1.3,
	defaultHead = "goob",
}

Style.Fonts = {
	title = Enum.Font.GothamBlack,
	body = Enum.Font.GothamBold,
}

-- rarities, rarest last. weight = relative chance from the Goob-O-Matic
Style.Rarities = {
	{ id = "Common", color = Color3.fromRGB(190, 196, 210), weight = 50, aura = false },
	{ id = "Uncommon", color = Color3.fromRGB(110, 220, 110), weight = 28, aura = false },
	{ id = "Rare", color = Color3.fromRGB(70, 160, 255), weight = 14, aura = false },
	{ id = "Epic", color = Color3.fromRGB(190, 90, 255), weight = 6, aura = true },
	{ id = "Legendary", color = Color3.fromRGB(255, 190, 40), weight = 1.8, aura = true },
	{ id = "Mythical", color = Color3.fromRGB(255, 70, 150), weight = 0.2, aura = true },
}
Style.RarityById = {}
for i, r in Style.Rarities do
	r.rank = i
	Style.RarityById[r.id] = r
end

Style.GoobOMatic = {
	cost = 10, -- coins per spin
	duplicateRefund = 4, -- coins back when you roll a head you already own
	freeInStudio = true, -- Studio playtests spin for free when you can't afford it
	revealDelay = 1.6, -- seconds of machine shaking before the reveal
}

Style.Music = {
	-- Lobby track. Swap this for your own uploaded audio id (e.g. your Hard Hat Cumbia upload).
	-- Stand-in: "Cumbia Tribal A" (APM Music, licensed for Roblox).
	lobby = "rbxassetid://9048582508",
	lobbyVolume = 0.45,
	level = "", -- optional in-level track; empty = silence in levels
	levelVolume = 0.35,
	fade = 1.2, -- seconds to crossfade
}

return Style
