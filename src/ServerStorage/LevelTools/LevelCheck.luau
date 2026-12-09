--[[
	LevelCheck (edit-time tool): simulates the goober's jumps through each layout
	and reports whether the exit and enough gems are reachable.
	Run from the command bar: require(game.ServerStorage.LevelTools.LevelCheck).report()
]]
local A = {}
local CELL, WP, HP = 4, 2.2, 5.2
local G, JV, DJV, WS, MAXF, BOUNCE = 240, 69, 59, 28, 113, 105
local DT = 1 / 60
local SOLID = { ["#"] = true, I = true, B = true, ["^"] = true, C = true, [">"] = true, ["<"] = true, T = true }

function A.analyze(def, opts)
	opts = opts or {}
	local W, H = def.width, def.height
	local grid = {}
	for x = 0, W - 1 do grid[x] = {} end
	local function fill(ch, x1, y1, x2, y2)
		for x = math.min(x1, x2), math.max(x1, x2) do
			for y = math.min(y1, y2), math.max(y1, y2) do
				if grid[x] and y >= 0 and y < H then grid[x][y] = ch ~= "." and ch or nil end
			end
		end
	end
	if def.border ~= false then
		fill("#", 0, 0, W - 1, 0); fill("#", 0, H - 1, W - 1, H - 1); fill("#", 0, 0, 0, H - 1); fill("#", W - 1, 0, W - 1, H - 1)
	end
	for _, op in def.ops do
		local ch, x1, y1, x2, y2 = op[1], op[2], op[3], op[4], op[5]
		if type(x2) == "table" then x2, y2 = nil, nil end
		fill(ch, x1, y1, x2 or x1, y2 or y1)
	end
	local Ts, gems, secrets, exits, starts, tps = {}, {}, {}, {}, {}, {}
	for x = 0, W - 1 do
		for y = 0, H - 1 do
			local ch = grid[x][y]
			if ch == "T" then table.insert(Ts, { x, y }) end
			if ch == "G" then table.insert(gems, { x * CELL + 2, y * CELL + 2 }) end
			if ch == "S" then table.insert(secrets, { x * CELL + 2, y * CELL + 2 }) end
			if ch == "E" then table.insert(exits, { x, y }) end
			if ch == "P" then table.insert(starts, { x * CELL + 2, y * CELL }) end
		end
	end
	for y = 0, H - 1 do for x = 0, W - 1 do if grid[x][y] == "O" then table.insert(tps, { x * CELL + 2, y * CELL + 2 }) end end end
	local function xOpen(x, y)
		for _, t in Ts do
			if math.sqrt((t[1] - x) ^ 2 + (t[2] - y) ^ 2) * CELL <= 11 then return true end
		end
		return false
	end
	local function solidCell(cx, cy)
		if cx < 0 or cx >= W or cy >= H then return true end
		if cy < 0 then return false end
		local ch = grid[cx][cy]
		if not ch then return false end
		if SOLID[ch] then return true end
		if ch == "X" then return not xOpen(cx, cy) end
		if (ch == "D" or ch == "d") and opts.doorsClosed then return true end
		return false
	end
	local function overlap(x, y)
		local x0, x1 = math.floor((x - WP / 2) / CELL), math.floor((x + WP / 2 - 1e-6) / CELL)
		local y0, y1 = math.floor(y / CELL), math.floor((y + HP - 1e-6) / CELL)
		for cx = x0, x1 do for cy = y0, y1 do if solidCell(cx, cy) then return true end end end
		return false
	end
	local function cloudHit(x, yOld, yNew)
		local x0, x1 = math.floor((x - WP / 2) / CELL), math.floor((x + WP / 2 - 1e-6) / CELL)
		for cx = x0, x1 do
			if cx >= 0 and cx < W then
				for cy = math.max(0, math.floor(yNew / CELL) - 1), math.min(H - 1, math.floor(yOld / CELL)) do
					if grid[cx][cy] == "=" then
						local T = (cy + 1) * CELL
						if yOld >= T - 0.6 and yNew < T then return true end
					end
				end
			end
		end
		return false
	end
	local function deadly(x, y)
		if y < -6 then return true end
		local x0, x1 = math.floor((x - 1.15) / CELL), math.floor((x + 1.15) / CELL)
		local y0, y1 = math.floor((y - 0.2) / CELL), math.floor((y + HP) / CELL)
		for cx = x0, x1 do for cy = y0, y1 do
			if cx >= 0 and cx < W and cy >= 0 and cy < H then
				local ch = grid[cx][cy]
				if ch == "^" or ch == "~" then return true end
			end
		end end
		return false
	end
	local function groundUnder(x, y)
		local x0, x1 = math.floor((x - WP / 2) / CELL), math.floor((x + WP / 2 - 1e-6) / CELL)
		local cy = math.floor((y - 0.1) / CELL)
		local kind = nil
		for cx = x0, x1 do
			if solidCell(cx, cy) then
				kind = kind or "solid"
				if cx >= 0 and cx < W and cy >= 0 and grid[cx][cy] == "B" then kind = "B" end
			elseif cx >= 0 and cx < W and cy >= 0 and cy < H and grid[cx][cy] == "=" and math.abs((cy + 1) * CELL - y) < 0.01 then
				kind = kind or "solid"
			end
		end
		return kind
	end
	local gotGem, gotSecret, gotExit = {}, {}, false
	local function touch(x, y)
		local rx, ry = x, y + 3
		for i, g in gems do if (g[1] - rx) ^ 2 + (g[2] - ry) ^ 2 < 3.6 ^ 2 then gotGem[i] = true end end
		for i, g in secrets do if (g[1] - rx) ^ 2 + (g[2] - ry) ^ 2 < 3.6 ^ 2 then gotSecret[i] = true end end
		for _, e in exits do
			if x + WP / 2 > e[1] * CELL and x - WP / 2 < e[1] * CELL + CELL and y + HP > e[2] * CELL and y < e[2] * CELL + 2 * CELL then gotExit = true end
		end
	end
	local function sim(x, y, vy, d1, tS, d2, tD)
		local t, doubled = 0, tD == nil
		for _ = 1, 360 do
			local dir = t >= tS and d2 or d1
			if not doubled and t >= tD then vy = DJV; doubled = true end
			local nx = x + dir * WS * DT
			if not overlap(nx, y) then x = nx end
			vy = math.max(vy - G * DT, -MAXF)
			local ny = y + vy * DT
			local hit = overlap(x, ny)
			if not hit and vy < 0 then hit = cloudHit(x, y, ny) end
			if hit then
				if vy < 0 then
					local ly = math.floor(y / CELL + 1e-6) * CELL
					if deadly(x, ly) then return nil end
					return x, ly
				end
				vy = 0
			else
				y = ny
			end
			if deadly(x, y) then return nil end
			touch(x, y)
			t += DT
		end
		return nil
	end
	local PLANS = {}
	for _, d1 in { -1, 0, 1 } do
		for _, sw in { { math.huge, 0 }, { 0.2, -1 }, { 0.2, 0 }, { 0.2, 1 }, { 0.4, -1 }, { 0.4, 1 } } do
			for _, tD in { false, 0.2, 0.4, 0.55 } do
				table.insert(PLANS, { d1, sw[1], sw[2], tD or nil })
			end
		end
	end
	local seen, queue, maxY = {}, {}, -1
	local function key(x, y) return math.floor(x * 2 + 0.5) .. "," .. math.floor(y + 0.5) end
	local function push(x, y)
		x = math.floor(x * 2 + 0.5) / 2
		local k = key(x, y)
		if seen[k] then return end
		seen[k] = true
		table.insert(queue, { x, y })
		touch(x, y)
		if y > maxY then maxY = y end
	end
	push(starts[1][1], starts[1][2])
	local head, sims = 1, 0
	while head <= #queue do
		local s = queue[head]; head += 1
		local x, y = s[1], s[2]
		local g = groundUnder(x, y)
		-- teleporters
		for i, tp in tps do
			if (tp[1] - x) ^ 2 + (tp[2] - (y + 3)) ^ 2 < 2.8 ^ 2 then
				local o = tps[i % 2 == 1 and i + 1 or i - 1]
				if o then
					local lx, ly = sim(o[1], o[2] + 1 - 3, 0, 0, math.huge, 0, nil)
					if lx then push(lx, ly) end
				end
			end
		end
		if g == "B" then
			for _, p in PLANS do
				local lx, ly = sim(x, y, BOUNCE, p[1], p[2], p[3], p[4])
				if lx then push(lx, ly) end
			end
		elseif g then
			for _, d in { -0.5, 0.5 } do
				local nx = x + d
				if not overlap(nx, y) and not deadly(nx, y) then
					if groundUnder(nx, y) then push(nx, y)
					else
						for _, p in PLANS do
							local lx, ly = sim(nx, y, 0, p[1] == 0 and (d > 0 and 1 or -1) or p[1], p[2], p[3], p[4])
							if lx then push(lx, ly) end
						end
					end
				end
			end
			for _, p in PLANS do
				local lx, ly = sim(x, y, JV, p[1], p[2], p[3], p[4])
				if lx then push(lx, ly) end
				sims += 1
				if sims % 400 == 0 then task.wait() end
			end
		end
	end
	local ng, ns = 0, 0
	for _ in gotGem do ng += 1 end
	for _ in gotSecret do ns += 1 end
	local missing = {}
	for i, gm in gems do if not gotGem[i] then table.insert(missing, string.format("(%d,%d)", (gm[1] - 2) / 4, (gm[2] - 2) / 4)) end end
	return { exit = gotExit, gems = ng, totalGems = #gems, secrets = ns, totalSecrets = #secrets, states = #queue, maxRow = maxY / CELL, missing = table.concat(missing, " ") }
end
-- prints whether every level's exit and enough gems can be reached
-- (simulates the goober's real jump arcs; crates, doors and lasers are assumed solved)
function A.report()
	local Layouts = require(script.Parent.LevelLayouts)
	local lines = {}
	for i, def in Layouts do
		local r = A.analyze(def)
		local ok = r.exit and r.gems >= (def.gemsRequired or 3)
		table.insert(lines, string.format("%s L%d %s: exit=%s gems %d/%d (need %d) secret %d/%d%s",
			ok and "OK  " or "FAIL", i, def.name, tostring(r.exit), r.gems, r.totalGems, def.gemsRequired or 3,
			r.secrets, r.totalSecrets, r.missing ~= "" and (" | unreachable gems: " .. r.missing) or ""))
		task.wait()
	end
	local text = table.concat(lines, "\n")
	print(text)
	return text
end

return A
