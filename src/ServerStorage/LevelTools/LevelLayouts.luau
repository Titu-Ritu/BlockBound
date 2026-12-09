--[[
	LevelLayouts: the 10 levels, as rectangle ops on a cell grid.
	See LevelBuilder for the cell legend.

	Each op is { char, x1, y1 [, x2, y2] [, {attributes}] }  (cells, inclusive).
	x = 0 is the left wall, y = 0 is the floor row. A border (floor, walls, ceiling)
	is added automatically; use "." to carve holes (in the border that makes pits).

	Levels 1-9 are compact block rooms (36 x 22 cells): islands, ledges, overhangs
	and climbs with more than one way through, gems tucked into tricky spots (3
	needed) and a hidden secret. Level 10 is a tall tower built from catwalk tiers.

	Design rules (one cell = 4 studs, the goober is ~1.3 cells tall):
	  * a full jump needs 4 empty cells above where you take off, or you bonk
	  * walking under something needs 2 empty cells
	  * single jump ~ 2.5 cells up / ~3.5 across, double ~ 4 up / ~6 across,
	    bounce pad ~ 5.5 up
	Check every level with:  require(game.ServerStorage.LevelTools.LevelCheck).report()
]]

local TIER = { 5, 10, 15, 20, 25, 30, 35 }
local function T(k, o)
	return (k == 0 and 0 or TIER[k]) + (o or 0)
end

-- a prison block: `tiers` stacked catwalks in a room `w` cells wide. Odd tiers
-- hang off the left wall (gap on the right), even tiers off the right wall.
local function block(name, gems, par, opts, extra)
	local w, tiers = opts.w or 36, opts.tiers or 4
	local h = T(tiers, 0) + 6
	local ops = {}
	for k = 1, tiers do
		if k % 2 == 1 then
			table.insert(ops, { "#", 1, T(k), w - 6, T(k) })
		else
			table.insert(ops, { "#", 5, T(k), w - 2, T(k) })
		end
	end
	-- stairs from tier k-1 up to tier k (two stairs: 2 and 3 cells tall)
	for k = 1, tiers do
		local b = T(k - 1)
		if k % 2 == 1 then -- climb at the right end
			table.insert(ops, { "#", w - 5, b + 1, w - 4, b + 2 })
			table.insert(ops, { "#", w - 3, b + 1, w - 2, b + 3 })
		else -- climb at the left end
			table.insert(ops, { "#", 3, b + 1, 4, b + 2 })
			table.insert(ops, { "#", 1, b + 1, 2, b + 3 })
		end
	end
	table.insert(ops, { "P", 2, 1 })
	if tiers % 2 == 0 then
		table.insert(ops, { "E", w - 4, T(tiers, 1) })
	else
		table.insert(ops, { "E", 3, T(tiers, 1) })
	end
	for _, op in extra do
		table.insert(ops, op)
	end
	local def = { name = name, width = w, height = h, gemsRequired = gems, parTime = par, ops = ops }
	for k, v in opts do
		if k ~= "w" and k ~= "tiers" then
			def[k] = v
		end
	end
	return def
end

-- a compact block room: border only, everything else is the level's own ops
local function room(name, gems, par, ops, opts)
	local def = { name = name, width = 36, height = 22, gemsRequired = gems, parTime = par, ops = ops }
	for k, v in opts or {} do
		def[k] = v
	end
	return def
end

return {
	-- 1. Movement and jumping: a climb up the right side, then back across the top
	room("Cell Block A", 3, 60, {
		{ "P", 2, 1 },
		{ "#", 6, 1, 7, 1 }, { "G", 6, 3 }, -- bump
		{ ".", 11, 0, 13, 0 }, { "G", 12, 2 }, -- pit
		{ "#", 16, 1, 19, 2 },
		{ "#", 22, 1, 25, 4 }, { "G", 24, 6 },
		{ "#", 29, 1, 34, 6 }, { "c", 31, 7 },
		{ "#", 23, 9, 27, 9 },
		{ "#", 17, 11, 20, 11 }, { "G", 18, 13 },
		{ "#", 11, 13, 14, 13 },
		{ "#", 5, 15, 8, 15 },
		{ "#", 1, 17, 2, 17 }, { "S", 1, 20 },
		{ "#", 11, 17, 15, 17 },
		{ "#", 19, 17, 34, 17 }, { "G", 26, 18 },
		{ "E", 32, 18 },
	}),

	-- 2. Dangerous surfaces: goo floor with pillars, spiky ledges zig-zagging up
	room("Hot Floor", 3, 70, {
		{ "P", 2, 1 },
		{ "~", 8, 0, 27, 0 },
		{ "#", 11, 0, 12, 2 },
		{ "#", 16, 0, 17, 3 }, { "G", 16, 6 },
		{ "#", 21, 0, 22, 2 },
		{ "#", 25, 0, 26, 1 },
		{ "^", 30, 1 },
		{ "#", 32, 1, 34, 3 },
		{ "#", 26, 5, 30, 5 }, { "^", 28, 5 },
		{ "#", 18, 7, 22, 7 }, { "^", 20, 8 }, { "G", 20, 10 },
		{ "c", 12, 10 }, { "#", 10, 9, 14, 9 },
		{ "#", 3, 11, 7, 11 }, { "G", 5, 13 }, { "S", 1, 15 },
		{ "#", 10, 14, 13, 14 }, { "G", 12, 16 },
		{ "#", 17, 16, 20, 16 },
		{ "#", 24, 16, 34, 16 }, { "^", 28, 16 }, { "G", 30, 18 },
		{ "E", 32, 17 },
	}),

	-- 3. Bounce pads over a goo pit
	room("Spring Loaded", 3, 70, {
		{ "P", 2, 1 },
		{ "~", 6, 0, 30, 0 },
		{ "#", 9, 0 }, { "B", 9, 1 }, { "G", 9, 5 },
		{ "#", 12, 7, 15, 7 }, { "B", 16, 7 }, { "G", 13, 9 },
		{ "#", 20, 0 }, { "B", 20, 1 }, -- safety spring under the first ledge
		{ "#", 22, 12, 25, 12 }, { "B", 26, 12 },
		{ "#", 29, 9, 33, 9 }, { "B", 34, 9 }, { "G", 31, 11 },
		{ "#", 31, 1, 34, 1 }, { "#", 33, 2, 34, 4 }, -- dry ground on the far side
		{ "#", 14, 16, 20, 16 }, { "G", 17, 18 },
		{ "#", 2, 16, 9, 16 }, { "G", 5, 19 },
		{ "S", 33, 17 },
		{ "E", 3, 17 },
	}),

	-- 4. Switches and doors: two locked rooms (crates for solo, friends for co-op)
	room("Lockdown", 3, 90, {
		{ "P", 2, 1 },
		{ "K", 5, 1 }, { "_", 10, 1 }, { "G", 8, 4 },
		{ "#", 1, 9, 28, 9 }, -- roof of the first room / floor of the second
		{ "D", 14, 1, 14, 4 }, { "#", 14, 5, 14, 8 },
		{ "G", 18, 2 },
		{ "#", 22, 1, 24, 2 },
		{ "#", 27, 1, 29, 4 },
		{ "#", 31, 1, 34, 6 },
		{ "K", 24, 10 }, { "K", 21, 10 }, { ",", 16, 10 }, { ",", 12, 10 }, -- hold both plates
		{ "d", 8, 10, 8, 13 }, { "#", 8, 14, 8, 17 }, { "#", 1, 18, 8, 18 },
		{ "G", 5, 10 }, { "S", 2, 15 },
		{ "#", 30, 12, 31, 12 }, -- stepping block up from the end of the second floor
		{ "#", 24, 15, 28, 15 }, { "G", 26, 17 },
		{ "#", 17, 15, 20, 15 }, { "G", 18, 17 },
		{ "c", 26, 10 },
		{ "E", 3, 10 },
	}),

	-- 5. Ice, conveyors and a crumbling bridge
	room("Slippery Slope", 3, 70, {
		{ "P", 2, 1 },
		{ "I", 1, 0, 14, 0 }, { "^", 15, 1 }, { "G", 10, 2 },
		{ ">", 17, 0, 26, 0 }, { "G", 22, 3 },
		{ "#", 30, 1, 34, 3 },
		{ "#", 26, 6, 29, 6 },
		{ "C", 6, 8, 24, 8 }, { "G", 15, 10 },
		{ "#", 1, 10, 5, 10 }, { "S", 4, 13 },
		{ "c", 3, 11 },
		{ "<", 7, 12, 20, 12 }, { "G", 14, 14 },
		{ "#", 22, 14, 23, 14 },
		{ "I", 25, 15, 34, 15 }, { "^", 28, 16 }, { "G", 28, 18 },
		{ "E", 33, 16 },
	}),

	-- 6. Buddy System: walls too tall to hop (stand on a crate, a friend, or nail a double jump)
	room("Buddy System", 3, 90, {
		{ "P", 2, 1 },
		{ "K", 6, 1 },
		{ "#", 12, 1, 13, 3 }, { "G", 12, 5 },
		{ "K", 17, 1 }, { "G", 20, 2 },
		{ "#", 24, 1, 25, 3 },
		{ "#", 28, 1, 29, 2 },
		{ "#", 30, 1, 31, 4 },
		{ "#", 32, 1, 34, 6 },
		{ "#", 1, 8, 29, 8 },
		{ "c", 22, 9 }, { "K", 18, 9 },
		{ "#", 9, 9, 10, 11 }, { "G", 9, 13 },
		{ "S", 2, 9 },
		{ "#", 11, 14, 16, 14 }, { "G", 13, 16 },
		{ "#", 20, 16, 26, 16 },
		{ "G", 29, 18 },
		{ "E", 24, 17 },
	}),

	-- 7. Timing: laser corridors, then a timed door at the end of a long run
	room("Timing Is Everything", 3, 80, {
		{ "P", 2, 1 },
		{ "#", 1, 5, 30, 5 }, -- roof of the laser corridor / first floor
		{ "l", 9, 1, 9, 4, { Offset = 0 } },
		{ "l", 13, 1, 13, 4, { Offset = 1 } },
		{ "l", 17, 1, 17, 4, { Offset = 2 } },
		{ "G", 11, 1 }, { "G", 15, 1 },
		{ "#", 31, 1, 32, 2 }, { "#", 33, 1, 34, 3 }, -- stairs up
		{ "c", 29, 6 }, { "_", 27, 6 },
		{ "l", 18, 6, 18, 9, { Offset = 0.5, OnTime = 1, OffTime = 1 } },
		{ "l", 13, 6, 13, 9, { Offset = 1.5, OnTime = 1, OffTime = 1 } },
		{ "G", 15, 6 },
		{ "D", 8, 6, 8, 9, { HoldTime = 4 } }, -- run from the plate before it shuts
		{ "#", 3, 6, 4, 7 }, { "#", 1, 6, 2, 8 }, -- stairs up
		{ "#", 5, 10, 34, 10 },
		{ "c", 6, 11 },
		{ "l", 20, 11, 20, 14, { Offset = 1 } }, { "G", 26, 11 },
		{ "#", 31, 11, 32, 12 }, { "#", 33, 11, 34, 13 }, -- stairs up
		{ "#", 1, 15, 30, 15 },
		{ "G", 16, 16 },
		{ "S", 34, 20 },
		{ "E", 3, 16 },
	}),

	-- 8. Chain Reaction: blow your way through, climb the clouds, warp up top
	room("Chain Reaction", 3, 90, {
		{ "P", 2, 1 },
		{ "T", 8, 1 }, { "X", 10, 1, 10, 2 }, { "#", 10, 3, 10, 8 }, { "#", 1, 9, 10, 9 },
		{ "G", 6, 4 },
		{ "=", 14, 4, 18, 4 }, { "G", 16, 6 },
		{ "=", 20, 7, 24, 7 }, { "G", 22, 9 },
		{ "=", 14, 10, 18, 10 },
		{ "=", 20, 13, 24, 13 }, { "G", 16, 12 },
		{ "O", 31, 1 },
		{ "#", 1, 16, 13, 16 }, { "O", 3, 17 },
		{ "#", 18, 16, 34, 16 }, { "G", 22, 18 },
		{ "T", 26, 17 }, { "X", 28, 17, 28, 18 }, { "#", 28, 19, 28, 20 },
		{ "S", 1, 12 },
		{ "E", 32, 17 },
	}),

	-- 9. Yard Time: everything at once
	room("Yard Time", 3, 100, {
		{ "P", 2, 1 },
		{ "I", 3, 0, 12, 0 }, { "^", 13, 1 },
		{ "G", 22, 2 },
		{ "B", 17, 1 },
		{ "#", 12, 7, 16, 7 }, { "G", 14, 9 },
		{ "C", 19, 7, 26, 7 },
		{ "#", 27, 9, 34, 9 }, { "c", 33, 10 },
		{ "l", 30, 10, 30, 13, { Offset = 0 } }, { "G", 28, 10 },
		{ "<", 13, 12, 25, 12 }, { "G", 20, 14 },
		{ "#", 4, 14, 10, 14 }, { "G", 7, 16 },
		{ "S", 1, 20 },
		{ "#", 12, 17, 20, 17 },
		{ "E", 17, 18 },
	}),

	-- 10. Finale: climb the tower before the flood catches you
	block("The Great Escape", 3, 100, { w = 24, tiers = 7, rising = { speed = 2, delay = 5 } }, {
		{ "C", 6, T(1), 14, T(1) }, { "G", 10, T(1, 2) },
		{ "c", 10, T(2, 1) }, { "I", 5, T(2), 22, T(2) }, { "^", 12, T(2, 1) }, { "G", 16, T(2, 2) },
		{ "=", 6, T(3), 12, T(3) }, { "G", 8, T(3, 2) },
		{ "c", 10, T(4, 1) }, { "l", 12, T(4, 1), 12, T(4, 4), { Offset = 0 } },
		{ "C", 6, T(5), 14, T(5) }, { "G", 14, T(5, 2) },
		{ "c", 10, T(6, 1) }, { "^", 9, T(6, 1) }, { "^", 15, T(6, 1) }, { "G", 12, T(6, 2) },
		{ "S", 21, T(7, 3) },
	}),
}
