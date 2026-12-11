--!strict

local Boats = require("../Config/Boats")
local Planet = require("../Config/Planet")
local Layout = require("./CityLayout")
local Marina = require("./Marina")

local Water = {}
local scale, size = Planet.SurfaceScale, Planet.Cell
local seed, radius = Planet.Cities[1].Seed, Planet.CityRadius
local tuning = Boats.Water
local reach = size / 2
local bound = (radius + tuning.Margin + 0.5) * size
local legs = { -32, 0, 32 }

Water.Level = Planet.RenderHeight + Planet.SeaLevel * scale
Water.Bound = bound * scale

local cache: { [number]: { number } } = {}

local function add(
	out: { number },
	x: number,
	z: number,
	side: number,
	a0: number,
	r0: number,
	a1: number,
	r1: number
)
	local px, pz = Layout.Turn(side, a0, r0)
	local qx, qz = Layout.Turn(side, a1, r1)
	local cx, cz = x * size, z * size
	table.move(
		{ cx + math.min(px, qx), cz + math.min(pz, qz), cx + math.max(px, qx), cz + math.max(pz, qz) },
		1,
		4,
		#out + 1,
		out
	)
end

local function bridge(out: { number }, site: Layout.Site, side: number, inner: number)
	local x, z = site.X, site.Z
	for _, at in legs do
		add(out, x, z, side, at - 1.2, inner + 4, at + 1.2, inner + 8)
	end
	local index, count, style = site.Deck[side + 1], site.Deck[side + 2], site.Deck[5 + side // 2]
	if style == 1 and count >= 4 and (index == 2 or index == count - 1) then
		add(out, x, z, side, -2.5, inner + 0.5, 2.5, inner + 3.5)
		add(out, x, z, side, -2.5, reach - 1.2, 2.5, reach)
	end
end

local function coast(out: { number }, site: Layout.Site)
	local x, z = site.X, site.Z
	for side = 0, 3 do
		local after = (side + 1) % 4
		local half = site.Half[side + 1]
		if half > 0 then
			local inner = reach - half - site.Walk[side + 1]
			if site.Open[side + 1] and side % 2 == 0 and site.Deck[side + 2] > 0 then
				bridge(out, site, side, inner)
			else
				add(out, x, z, side, -reach, inner, reach, reach)
			end
		elseif site.Half[after + 1] <= 0 then
			local a, r = reach - site.Reach[2 * side + 1], reach - site.Reach[2 * after + 2]
			local wide, deep = site.Stride[2 * side + 1], site.Stride[2 * after + 2]
			if a < reach and r < reach and wide > 0 and deep > 0 then
				add(out, x, z, side, a - wide, r - deep, reach, reach)
			end
		end
	end
	local side, centre, wide, long = Marina.Pier(site)
	if side then
		local inner = reach - site.Half[side + 1] - site.Walk[side + 1]
		add(out, x, z, side, centre - wide / 2, inner - long, centre + wide / 2, inner)
	end
	local dock = Marina.Of(site)
	if dock then
		for _, box in { dock.Landing, dock.Gangway, dock.Pontoon } do
			add(out, x, z, dock.Side, box[1], box[2], box[3], box[4])
		end
	end
end

function Water.Land(x: number, z: number): { number }
	local key = (x + 512) * 1024 + z + 512
	local found = cache[key]
	if found then
		return found
	end
	local out: { number } = {}
	if math.abs(x) <= radius and math.abs(z) <= radius then
		local kind = Layout.Kind(x, z, seed, radius)
		local site = if kind == "Water" then Layout.Describe(x, z, seed, radius, size) else nil
		if not site or site.Landmark > 0 then
			add(out, x, z, 0, -reach, -reach, reach, reach)
		else
			coast(out, site)
		end
	end
	cache[key] = out
	return out
end

local function inside(rects: { number }, px: number, pz: number, margin: number): boolean
	for at = 1, #rects, 4 do
		if
			px >= rects[at] - margin
			and px <= rects[at + 2] + margin
			and pz >= rects[at + 1] - margin
			and pz <= rects[at + 3] + margin
		then
			return true
		end
	end
	return false
end

local function open(px: number, pz: number, margin: number): boolean
	if math.abs(px) > bound - margin or math.abs(pz) > bound - margin then
		return false
	end
	local cx, cz = math.round(px / size), math.round(pz / size)
	local fx, fz = px - cx * size, pz - cz * size
	local edge = reach - math.max(margin, 0) - 2
	local spanX = if fx > edge then 1 elseif fx < -edge then -1 else 0
	local spanZ = if fz > edge then 1 elseif fz < -edge then -1 else 0
	for dx = math.min(spanX, 0), math.max(spanX, 0) do
		for dz = math.min(spanZ, 0), math.max(spanZ, 0) do
			if inside(Water.Land(cx + dx, cz + dz), px, pz, margin) then
				return false
			end
		end
	end
	return true
end

function Water.Over(position: Vector3, margin: number?): boolean
	return open(position.X / scale, position.Z / scale, (margin or 0) / scale)
end

function Water.Shore(position: Vector3): number
	local px, pz = position.X / scale, position.Z / scale
	if not open(px, pz, 0) then
		return 0
	end
	local cx, cz = math.round(px / size), math.round(pz / size)
	local best = math.min(bound - math.abs(px), bound - math.abs(pz), size)
	for dx = -1, 1 do
		for dz = -1, 1 do
			local rects = Water.Land(cx + dx, cz + dz)
			for at = 1, #rects, 4 do
				local ex = math.max(rects[at] - px, 0, px - rects[at + 2])
				local ez = math.max(rects[at + 1] - pz, 0, pz - rects[at + 3])
				best = math.min(best, math.sqrt(ex * ex + ez * ez))
			end
		end
	end
	return best * scale
end

local function push(heap: { number }, node: number, score: { [number]: number })
	table.insert(heap, node)
	local at = #heap
	while at > 1 do
		local parent = at // 2
		if score[heap[parent]] <= score[node] then
			break
		end
		heap[at], heap[parent] = heap[parent], heap[at]
		at = parent
	end
end

local function pop(heap: { number }, score: { [number]: number }): number
	local top = heap[1]
	local last = table.remove(heap) :: number
	local count = #heap
	if count > 0 then
		heap[1] = last
		local at = 1
		while true do
			local left, right, smallest = at * 2, at * 2 + 1, at
			if left <= count and score[heap[left]] < score[heap[smallest]] then
				smallest = left
			end
			if right <= count and score[heap[right]] < score[heap[smallest]] then
				smallest = right
			end
			if smallest == at then
				break
			end
			heap[at], heap[smallest] = heap[smallest], heap[at]
			at = smallest
		end
	end
	return top
end

local function clear(ax: number, az: number, bx: number, bz: number, margin: number): boolean
	local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local steps = math.max(1, math.ceil(length / 6))
	for step = 1, steps do
		local t = step / steps
		if not open(ax + (bx - ax) * t, az + (bz - az) * t, margin) then
			return false
		end
	end
	return true
end

local function search(
	fx: number,
	fz: number,
	tx: number,
	tz: number,
	margin: number,
	grid: number,
	pad: number
): { { number } }?
	local i0, i1 = math.floor((math.min(fx, tx) - pad) / grid), math.ceil((math.max(fx, tx) + pad) / grid)
	local j0, j1 = math.floor((math.min(fz, tz) - pad) / grid), math.ceil((math.max(fz, tz) + pad) / grid)
	local width = i1 - i0 + 1
	local passable: { [number]: boolean } = {}
	local function key(i: number, j: number): number
		return (j - j0) * width + (i - i0)
	end
	local function free(i: number, j: number): boolean
		if i < i0 or i > i1 or j < j0 or j > j1 then
			return false
		end
		local k = key(i, j)
		local known = passable[k]
		if known == nil then
			known = open(i * grid, j * grid, margin)
			passable[k] = known
		end
		return known
	end
	local function snap(px: number, pz: number): number?
		local ci, cj = math.round(px / grid), math.round(pz / grid)
		local best, distance = nil, math.huge
		for di = -3, 3 do
			for dj = -3, 3 do
				local i, j = ci + di, cj + dj
				local d = (i * grid - px) ^ 2 + (j * grid - pz) ^ 2
				if d < distance and free(i, j) then
					best, distance = key(i, j), d
				end
			end
		end
		return best
	end
	local start, goal = snap(fx, fz), snap(tx, tz)
	if not start or not goal then
		return nil
	end
	local gi, gj = goal % width + i0, goal // width + j0
	local cost: { [number]: number } = { [start] = 0 }
	local score: { [number]: number } = {}
	local came: { [number]: number } = {}
	local closed: { [number]: boolean } = {}
	local function guess(i: number, j: number): number
		local di, dj = math.abs(i - gi), math.abs(j - gj)
		return math.max(di, dj) + 0.41421356 * math.min(di, dj)
	end
	score[start] = guess(start % width + i0, start // width + j0)
	local heap = { start }
	local expansions = 0
	while #heap > 0 do
		local node = pop(heap, score)
		if node == goal then
			break
		end
		if not closed[node] then
			closed[node] = true
			expansions += 1
			if expansions > tuning.Expansions then
				return nil
			end
			local i, j = node % width + i0, node // width + j0
			for di = -1, 1 do
				for dj = -1, 1 do
					if (di ~= 0 or dj ~= 0) and free(i + di, j + dj) then
						local diagonal = di ~= 0 and dj ~= 0
						if not diagonal or (free(i + di, j) and free(i, j + dj)) then
							local next = key(i + di, j + dj)
							local through = cost[node] + (if diagonal then 1.41421356 else 1)
							if not closed[next] and through < (cost[next] or math.huge) then
								cost[next], came[next] = through, node
								score[next] = through + guess(i + di, j + dj)
								push(heap, next, score)
							end
						end
					end
				end
			end
		end
	end
	if not came[goal] and goal ~= start then
		return nil
	end
	local chain: { number } = { goal }
	while chain[#chain] ~= start do
		table.insert(chain, came[chain[#chain]])
	end
	local points: { { number } } = { { fx, fz } }
	for index = #chain, 1, -1 do
		local node = chain[index]
		table.insert(points, { (node % width + i0) * grid, (node // width + j0) * grid })
	end
	if open(tx, tz, 0) then
		table.insert(points, { tx, tz })
	end
	return points
end

function Water.Route(from: Vector3, to: Vector3, clearance: number?): { Vector3 }?
	local margin = (clearance or tuning.Clearance * scale) / scale
	local fx, fz, tx, tz = from.X / scale, from.Z / scale, to.X / scale, to.Z / scale
	local points = search(fx, fz, tx, tz, margin, tuning.Grid, tuning.Pad * size)
		or search(fx, fz, tx, tz, margin, tuning.Grid * 2, bound)
	if not points then
		return nil
	end
	local route: { Vector3 } = {}
	local at = 1
	table.insert(route, Vector3.new(fx * scale, Water.Level, fz * scale))
	while at < #points do
		local reachable = at + 1
		for ahead = math.min(#points, at + tuning.Ahead), at + 2, -1 do
			if clear(points[at][1], points[at][2], points[ahead][1], points[ahead][2], margin * 0.6) then
				reachable = ahead
				break
			end
		end
		at = reachable
		table.insert(route, Vector3.new(points[at][1] * scale, Water.Level, points[at][2] * scale))
	end
	return route
end

return Water
