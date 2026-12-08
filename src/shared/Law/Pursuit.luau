--!strict

local Roads = require("../World/Roads")

export type Path = { Points: { number }, Marks: { number }, Length: number }

local Pursuit = {}
local steps = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function linked(map: Roads.Map, i: number, k: number, di: number, dk: number): boolean
	if di ~= 0 then
		return Roads.Class(map, 0, if di > 0 then i + 1 else i, k) > 0
	end
	return Roads.Class(map, 1, i, if dk > 0 then k + 1 else k) > 0
end

local function arms(map: Roads.Map, i: number, k: number): number
	local count = 0
	for _, step in steps do
		count += if linked(map, i, k, step[1], step[2]) then 1 else 0
	end
	return count
end

function Pursuit.Node(map: Roads.Map, x: number, z: number, reach: number?): (number?, number?)
	local cell = map.Cell
	local i, k = math.floor(x / cell), math.floor(z / cell)
	local best, bi, bk = math.huge, nil :: number?, nil :: number?
	local ring = reach or 2
	for di = -ring, ring do
		for dk = -ring, ring do
			local ni, nk = i + di, k + dk
			if math.max(math.abs(ni), math.abs(nk)) <= map.Radius and arms(map, ni, nk) > 0 then
				local gap = ((ni + 0.5) * cell - x) ^ 2 + ((nk + 0.5) * cell - z) ^ 2
				if gap < best then
					best, bi, bk = gap, ni, nk
				end
			end
		end
	end
	return bi, bk
end

local function id(i: number, k: number): number
	return (i + 512) * 1024 + k + 512
end

local function search(
	map: Roads.Map,
	si: number,
	sk: number,
	ti: number,
	tk: number,
	limit: number
): { number }?
	if si == ti and sk == tk then
		return { si, sk }
	end
	local open: { number } = { id(si, sk) }
	local cost: { [number]: number } = { [open[1]] = 0 }
	local from: { [number]: number } = {}
	local shut: { [number]: boolean } = {}
	local goal = id(ti, tk)
	local best, bestGap = open[1], math.abs(si - ti) + math.abs(sk - tk)
	local seen = 0
	while #open > 0 and seen < limit do
		local pick, score = 1, math.huge
		for index, node in open do
			local i, k = node // 1024 - 512, node % 1024 - 512
			local value = cost[node] + math.abs(i - ti) + math.abs(k - tk)
			if value < score then
				pick, score = index, value
			end
		end
		local node = open[pick]
		open[pick] = open[#open]
		open[#open] = nil
		if node == goal then
			best = node
			break
		end
		shut[node] = true
		seen += 1
		local i, k = node // 1024 - 512, node % 1024 - 512
		local gap = math.abs(i - ti) + math.abs(k - tk)
		if gap < bestGap then
			best, bestGap = node, gap
		end
		for _, step in steps do
			local ni, nk = i + step[1], k + step[2]
			local nextNode = id(ni, nk)
			if
				shut[nextNode]
				or math.max(math.abs(ni), math.abs(nk)) > map.Radius
				or not linked(map, i, k, step[1], step[2])
			then
				continue
			end
			local value = cost[node] + 1
			local known = cost[nextNode]
			if known == nil or value < known then
				if known == nil then
					table.insert(open, nextNode)
				end
				cost[nextNode], from[nextNode] = value, node
			end
		end
	end
	local chain: { number } = {}
	local at: number? = best
	while at do
		table.insert(chain, 1, at % 1024 - 512)
		table.insert(chain, 1, at // 1024 - 512)
		at = from[at]
	end
	return chain
end

local function onto(
	ax: number,
	az: number,
	bx: number,
	bz: number,
	x: number,
	z: number
): (number, number, number)
	local dx, dz = bx - ax, bz - az
	local size = dx * dx + dz * dz
	local t = if size > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / size, 0, 1) else 0
	return ax + dx * t, az + dz * t, t
end

function Pursuit.Route(
	map: Roads.Map,
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	limit: number?
): { number }?
	local si, sk = Pursuit.Node(map, fromX, fromZ)
	local ti, tk = Pursuit.Node(map, toX, toZ)
	if not si or not sk or not ti or not tk then
		return nil
	end
	local chain = search(map, si, sk, ti, tk, limit or 400)
	if not chain then
		return nil
	end
	local cell = map.Cell
	local points: { number } = {}
	for index = 1, #chain, 2 do
		table.insert(points, (chain[index] + 0.5) * cell)
		table.insert(points, (chain[index + 1] + 0.5) * cell)
	end
	local count = #points
	local li, lk = chain[#chain - 1], chain[#chain]
	local lx, lz = points[count - 1], points[count]
	local bestX, bestZ, bestGap, back = lx, lz, (lx - toX) ^ 2 + (lz - toZ) ^ 2, false
	for _, step in steps do
		if linked(map, li, lk, step[1], step[2]) then
			local ex, ez = lx + step[1] * cell, lz + step[2] * cell
			local px, pz = onto(lx, lz, ex, ez, toX, toZ)
			local gap = (px - toX) ^ 2 + (pz - toZ) ^ 2
			if gap < bestGap - 1 then
				local previous = count >= 4
					and chain[#chain - 3] == li + step[1]
					and chain[#chain - 2] == lk + step[2]
				bestX, bestZ, bestGap, back = px, pz, gap, previous
			end
		end
	end
	if back then
		points[count - 1], points[count] = bestX, bestZ
	elseif bestX ~= lx or bestZ ~= lz then
		table.insert(points, bestX)
		table.insert(points, bestZ)
	end
	local headX, headZ = points[1], points[2]
	if (headX - fromX) ^ 2 + (headZ - fromZ) ^ 2 > 4 then
		local skip = false
		if #points >= 4 then
			local px, pz, t = onto(headX, headZ, points[3], points[4], fromX, fromZ)
			skip = t > 0.02 and (px - fromX) ^ 2 + (pz - fromZ) ^ 2 < 30 ^ 2
		end
		if skip then
			points[1], points[2] = fromX, fromZ
		else
			table.insert(points, 1, fromZ)
			table.insert(points, 1, fromX)
		end
	end
	return points
end

function Pursuit.Shorten(points: { number }, by: number): { number }
	local count = #points
	if count < 4 or by <= 0 then
		return points
	end
	local ax, az, bx, bz = points[count - 3], points[count - 2], points[count - 1], points[count]
	local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	if length <= by + 1 then
		if count >= 6 then
			points[count], points[count - 1] = nil, nil
		end
		return points
	end
	local t = (length - by) / length
	points[count - 1], points[count] = ax + (bx - ax) * t, az + (bz - az) * t
	return points
end

function Pursuit.Round(points: { number }, radius: number): { number }
	local count = #points
	if count < 6 then
		return points
	end
	local out: { number } = { points[1], points[2] }
	for index = 3, count - 3, 2 do
		local ax, az = points[index - 2], points[index - 1]
		local bx, bz = points[index], points[index + 1]
		local cx, cz = points[index + 2], points[index + 3]
		local inX, inZ, outX, outZ = bx - ax, bz - az, cx - bx, cz - bz
		local inSize, outSize = math.sqrt(inX * inX + inZ * inZ), math.sqrt(outX * outX + outZ * outZ)
		local straight = inSize < 1e-3
			or outSize < 1e-3
			or (inX * outX + inZ * outZ) / (inSize * outSize) > 0.98
		local cut = math.min(radius, inSize * 0.45, outSize * 0.45)
		if straight or cut < 0.5 then
			table.insert(out, bx)
			table.insert(out, bz)
			continue
		end
		local sx, sz = bx - inX / inSize * cut, bz - inZ / inSize * cut
		local ex, ez = bx + outX / outSize * cut, bz + outZ / outSize * cut
		for step = 0, 4 do
			local u = step / 4
			local v = 1 - u
			table.insert(out, v * v * sx + 2 * v * u * bx + u * u * ex)
			table.insert(out, v * v * sz + 2 * v * u * bz + u * u * ez)
		end
	end
	table.insert(out, points[count - 1])
	table.insert(out, points[count])
	return out
end

function Pursuit.Path(points: { number }): Path
	local marks: { number } = { 0 }
	local total = 0
	for index = 3, #points, 2 do
		total += math.sqrt(
			(points[index] - points[index - 2]) ^ 2 + (points[index + 1] - points[index - 1]) ^ 2
		)
		table.insert(marks, total)
	end
	return { Points = points, Marks = marks, Length = total }
end

function Pursuit.Sample(path: Path, distance: number): (number, number, number, number)
	local points, marks = path.Points, path.Marks
	local count = #marks
	if count < 2 then
		return points[1], points[2], 0, 1
	end
	local s = math.clamp(distance, 0, path.Length)
	local low, high = 1, count - 1
	while low < high do
		local middle = (low + high) // 2
		if marks[middle + 1] < s then
			low = middle + 1
		else
			high = middle
		end
	end
	local index = low * 2 - 1
	local ax, az, bx, bz = points[index], points[index + 1], points[index + 2], points[index + 3]
	local span = marks[low + 1] - marks[low]
	local t = if span > 0 then (s - marks[low]) / span else 0
	local hx, hz = bx - ax, bz - az
	local size = math.sqrt(hx * hx + hz * hz)
	if size < 1e-4 then
		return ax, az, 0, 1
	end
	return ax + hx * t, az + hz * t, hx / size, hz / size
end

function Pursuit.Tail(path: Path, from: number): Path
	local points, marks = path.Points, path.Marks
	local x, z = Pursuit.Sample(path, from)
	local out = { x, z }
	for index = 2, #marks do
		if marks[index] > from + 0.5 then
			table.insert(out, points[index * 2 - 1])
			table.insert(out, points[index * 2])
		end
	end
	return Pursuit.Path(out)
end

function Pursuit.Locate(path: Path, x: number, z: number, from: number?): number
	local points, marks = path.Points, path.Marks
	local floor = from or 0
	local best, gap = floor, math.huge
	for index = 1, #marks - 1 do
		if marks[index + 1] < floor then
			continue
		end
		local at = index * 2 - 1
		local ax, az = points[at], points[at + 1]
		local dx, dz = points[at + 2] - ax, points[at + 3] - az
		local size = dx * dx + dz * dz
		local t = if size > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / size, 0, 1) else 0
		local px, pz = ax + dx * t - x, az + dz * t - z
		local distance = px * px + pz * pz
		if distance < gap then
			best, gap = marks[index] + (marks[index + 1] - marks[index]) * t, distance
		end
	end
	return math.max(best, floor)
end

function Pursuit.Encode(points: { number }, scale: number): string
	local out = table.create(#points)
	for index, value in points do
		out[index] = string.format("%d", math.round(value * scale))
	end
	return table.concat(out, ",")
end

function Pursuit.Decode(text: string): { number }
	local points: { number } = {}
	for value in string.gmatch(text, "-?%d+") do
		table.insert(points, tonumber(value) :: number)
	end
	if #points % 2 == 1 then
		points[#points] = nil
	end
	return points
end

return Pursuit
