-- Shared tuning values for Goober Breakout. Change numbers here to retune the game feel.
local Config = {
	-- world
	LANE_Z = 0, -- every player and crate is locked to this Z plane (2.5D)
	CELL = 4, -- size of one level grid cell in studs
	LEVEL_SPACING = 1000, -- levels are laid out along X, this far apart
	GRAVITY = 240, -- was 170

	-- movement
	WALK_SPEED = 28, -- was 22
	PUSH_SPEED = 15, -- walking into a crate shoves it along at this (slower) speed
	JUMP_VELOCITY = 69, -- was 58
	DOUBLE_JUMP_VELOCITY = 59, -- was 50
	MAX_JUMPS = 2,
	JUMP_CUT = 0.5, -- releasing jump early multiplies upward speed by this
	COYOTE_TIME = 0.12,
	JUMP_BUFFER = 0.12,
	WALL_CHECK_DIST = 0.8,
	WALL_JUMP_VELOCITY = Vector2.new(43, 67), -- was (34, 56)
	WALL_JUMP_LOCK = 0.18,
	WALL_SLIDE_SPEED = 14,
	MAX_FALL_SPEED = 113, -- was 95
	ICE_ACCEL = 1.8, -- lower = slipperier
	BOUNCE_DEFAULT = 105, -- was 88

	-- interactions
	PUNCH_RANGE = 6,
	PUNCH_COOLDOWN = 0.35,
	PUNCH_KNOCKBACK = Vector2.new(65, 38),
	GRAB_RANGE = 6.5,
	THROW_VELOCITY = Vector2.new(71, 74),
	STUN_TIME = 0.4,
	THROW_LOCK = 0.45,
	SPAWN_PROTECTION = 1.5,

	-- levels
	RESPAWN_TIME = 1,

	-- music
	LOBBY_MUSIC_ID = 110569350248699, -- Roblox audio asset id for the lobby background music (0 = none)
	LOBBY_MUSIC_VOLUME = 0.35,
	LEVEL_MUSIC_ID = 80125825541521, -- music inside the levels ("Breakout!"; 0 = none)
	LEVEL_MUSIC_VOLUME = 0.3,
	ACID_RESPAWN_TIME = 2.6, -- dying in acid plays the melt-and-sink animation first
	DEFAULT_GEMS_REQUIRED = 3,
	DEFAULT_PAR_TIME = 60,
	PICKUP_RADIUS = 3.6,
	TELEPORT_COOLDOWN = 1,

	-- 3D camera (hidden behind the 2D renderer, kept near the player)
	CAMERA_DISTANCE = 68,
	CAMERA_HEIGHT = 4,
	CAMERA_FOV = 50,
}

-- CollectionService tags. Tag any part with one of these and it gets that behaviour.
Config.Tags = {
	Ice = "Ice", -- slippery floor
	Bounce = "Bounce", -- launches players up (attribute Power)
	Hazard = "Hazard", -- kills on touch
	Water = "Water", -- kills on touch
	Crumble = "Crumble", -- vanishes after being stood on (Delay, RespawnTime)
	Conveyor = "Conveyor", -- moves things standing on it (Speed, +X is right)
	TNT = "TNT", -- explodes after being touched (Fuse, Radius, RespawnTime)
	Breakable = "Breakable", -- destroyed by TNT, restored on level reset
	Crate = "Crate", -- unanchored movable block, can be carried and thrown
	Teleporter = "Teleporter", -- pairs with the other Teleporter sharing its Pair attribute
	Cloud = "Cloud", -- one-way platform, jump up through it, press down to drop
	Laser = "Laser", -- timed hazard (OnTime, OffTime, Offset)
	Gem = "Gem", -- collect GemsRequired of these to open the exit
	Contraband = "Contraband", -- optional secret collectible
	Exit = "Exit",
	Checkpoint = "Checkpoint",
	PressurePlate = "PressurePlate", -- held down by players or crates (Channel)
	Door = "Door", -- opens when every plate on its Channel is pressed (HoldTime)
	LevelStart = "LevelStart",
	RisingWater = "RisingWater", -- finale flood (Speed, Delay, MaxTop)
}

Config.HazardTags = { "Hazard", "Water", "Laser", "RisingWater" }

return Config
