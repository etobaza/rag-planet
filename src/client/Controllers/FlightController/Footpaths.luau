--!strict

local Footing = require("./Kit/Footing")
local Ground = require("./Kit/Ground")
local Street = require("./Kit/Street")

export type Port = { DX: number, DZ: number, X: number, Z: number, Lane: number, Last: boolean, Gate: number }
export type Node = { X: number, Y: number, Z: number, Kind: number, Links: { Link }, Room: { number }? }
export type Link = { To: Node?, Port: Port?, Bend: { number }?, Kind: number }
export type Seat = { X: number, Y: number, Z: number, LookX: number, LookZ: number }
export type Allow = (paths: Paths, node: Node) -> boolean
export type Visit = (paths: Paths, x: number, y: number, z: number) -> ()
export type Paths = {
	X: number,
	Z: number,
	Size: number,
	Nodes: { Node },
	Starts: { [number]: Node },
	Ends: { [number]: Node },
	Gates: { [number]: Node },
	Seats: { [Node]: Seat },
}
export type Book = {
	Describe: (x: number, z: number) -> Ground.Cell,
	Furnished: boolean,
	Cache: { [number]: Paths },
	Order: { number },
	Limit: number,
}

local Footpaths = {
	Walk = 1,
	Cross = 2,
	Enter = 3,
	Sit = 4,
	Lane = 1,
	Corner = 2,
	Landing = 3,
	Gate = 4,
	Hub = 5,
	Seat = 6,
	End = 7,
	Clearance = 0.55,
	Breadth = 1.6,
	Path = 0.35,
}

type Box = { number }
type Option = { Paths: Paths, Node: Node, Link: Link, Total: number }
type Split = { Along: number, Found: (node: Node) -> () }
type Grid = {
	Costs: { number },
	X0: number,
	Z0: number,
	Columns: number,
	Rows: number,
	SX: number,
	SZ: number,
	Distance: { number },
	Previous: { number },
	Near: { [number]: { Box } },
}

local turn = Ground.Turn
local road = Ground.Road
local step = 2
local spacing = 0.5
local weights = { 1, 0.55, 0.6, 0.5 }
local seatLimit = 8
local path, sand, water, bloom, basin = 70, 86, 97, 85, 65
local grass = { [81] = true, [82] = true, [83] = true }
local diagonal = math.sqrt(2)
local facings = { 0, math.pi / 2, math.pi, -math.pi / 2 }

local function node(paths: Paths, x: number, y: number, z: number, kind: number): Node
	local made: Node = { X = x, Y = y, Z = z, Kind = kind, Links = {} }
	table.insert(paths.Nodes, made)
	return made
end

local function join(a: Node, b: Node, kind: number, bend: { number }?)
	table.insert(a.Links, { To = b, Kind = kind, Bend = bend })
	local back: { number }? = nil
	if bend then
		local reversed = table.create(#bend)
		for index = #bend - 2, 1, -3 do
			table.move(bend, index, index + 2, #reversed + 1, reversed)
		end
		back = reversed
	end
	table.insert(b.Links, { To = a, Kind = kind, Bend = back })
end

local function widen(spot: Node, dx: number, dz: number, low: number, high: number)
	local room = spot.Room or { -math.huge, math.huge, -math.huge, math.huge }
	spot.Room = room
	local at = if dx ~= 0 then 1 else 3
	if dx + dz < 0 then
		low, high = -high, -low
	end
	room[at], room[at + 1] = math.max(room[at], low), math.min(room[at + 1], high)
end

local function spread(spot: Node)
	local wide = Footpaths.Path
	spot.Room = { -wide, wide, -wide, wide }
end

local function port(from: Node, kind: number, target: Port, bend: { number }?)
	table.insert(from.Links, { Port = target, Kind = kind, Bend = bend })
end

local function level(rects: { number }, x: number, z: number): number
	local best = -math.huge
	for at = 1, #rects, 6 do
		if x >= rects[at] and x <= rects[at + 2] and z >= rects[at + 1] and z <= rects[at + 3] then
			best = math.max(best, rects[at + 4])
		end
	end
	return if best == -math.huge then road else best
end

local function open(cell: Ground.Cell): boolean
	if cell.Clear then
		return false
	end
	return cell.Kind == "Tower" or cell.Kind == "Park" or cell.Kind == "Plaza" or cell.Kind == "Water"
end

local function laned(cell: Ground.Cell, side: number): boolean
	return cell.Walk[side + 1] > 0 and not (cell.Kind == "Water" and cell.Open[side + 1])
end

local function framed(side: number, box: Box): (number, number, number, number)
	local pa, po = turn(4 - side, box[1], box[2])
	local qa, qo = turn(4 - side, box[3], box[4])
	local ra, ro = turn(4 - side, box[1], box[4])
	local sa, so = turn(4 - side, box[3], box[2])
	return math.min(pa, qa, ra, sa),
		math.min(po, qo, ro, so),
		math.max(pa, qa, ra, sa),
		math.max(po, qo, ro, so)
end

local function spin(x: number, z: number, angle: number): (number, number)
	local c, s = math.cos(angle), math.sin(angle)
	return x * c + z * s, -x * s + z * c
end

local function placed(
	px: number,
	pz: number,
	facing: number,
	sway: number,
	x: number,
	z: number
): (number, number)
	local mx, mz = 0.95, 0.35
	local sx, sz = spin(x - mx, z - mz, sway)
	local rx, rz = spin(sx + mx, sz + mz, facings[facing + 1])
	return px + rx, pz + rz
end

local function blocked(boxes: { Box }, x: number, z: number, pad: number): boolean
	for _, box in boxes do
		if x > box[1] - pad and x < box[3] + pad and z > box[2] - pad and z < box[4] + pad then
			return true
		end
	end
	return false
end

local function crosses(box: Box, ax: number, az: number, bx: number, bz: number, pad: number): boolean
	local enter, leave = 0, 1
	for axis = 0, 1 do
		local from = if axis == 0 then ax else az
		local delta = (if axis == 0 then bx else bz) - from
		local low, high = box[1 + axis] - pad, box[3 + axis] + pad
		if math.abs(delta) < 1e-9 then
			if from <= low or from >= high then
				return false
			end
		else
			local a, b = (low - from) / delta, (high - from) / delta
			enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
			if enter >= leave then
				return false
			end
		end
	end
	return true
end

local function free(grid: Grid, tile: number, ax: number, az: number, bx: number, bz: number): boolean
	local near = grid.Near[tile]
	if near then
		for _, box in near do
			if crosses(box, ax, az, bx, bz, 0.35) then
				return false
			end
		end
	end
	return true
end

local function furnish(cell: Ground.Cell, boxes: { Box }, benches: { number })
	Street.Visit(cell, function(name, x, y, z, facing, sway)
		local a, b, c, d = Street.Bounds(name, x, z, facing, sway)
		if a < c and b < d then
			table.insert(boxes, { a, b, c, d })
		end
		if name == "Bench" then
			table.move({ x, y, z, facing, sway }, 1, 5, #benches + 1, benches)
		end
	end)
end

local function centre(grid: Grid, tile: number): (number, number)
	local columns = grid.Columns
	return grid.X0 + ((tile - 1) % columns + 0.5) * grid.SX, grid.Z0 + ((tile - 1) // columns + 0.5) * grid.SZ
end

local function search(grid: Grid, start: number)
	local costs, columns, rows = grid.Costs, grid.Columns, grid.Rows
	local distance = table.create(columns * rows, math.huge)
	local previous = table.create(columns * rows, 0)
	local heapCost: { number } = {}
	local heapTile: { number } = {}
	local function swap(a: number, b: number)
		heapCost[a], heapCost[b] = heapCost[b], heapCost[a]
		heapTile[a], heapTile[b] = heapTile[b], heapTile[a]
	end
	local function push(cost: number, tile: number)
		table.insert(heapCost, cost)
		table.insert(heapTile, tile)
		local at = #heapCost
		while at > 1 and heapCost[at // 2] > heapCost[at] do
			swap(at, at // 2)
			at //= 2
		end
	end
	local function pop(): (number, number)
		local cost, tile = heapCost[1], heapTile[1]
		local last = #heapCost
		swap(1, last)
		table.remove(heapCost)
		table.remove(heapTile)
		last -= 1
		local at = 1
		while true do
			local best = at
			for child = at * 2, math.min(at * 2 + 1, last) do
				if heapCost[child] < heapCost[best] then
					best = child
				end
			end
			if best == at then
				return cost, tile
			end
			swap(at, best)
			at = best
		end
	end
	distance[start] = 0
	push(0, start)
	while #heapCost > 0 do
		local cost, tile = pop()
		if cost > distance[tile] then
			continue
		end
		local i, k = (tile - 1) % columns, (tile - 1) // columns
		for dk = -1, 1 do
			for di = -1, 1 do
				local ni, nk = i + di, k + dk
				if (di == 0 and dk == 0) or ni < 0 or nk < 0 or ni >= columns or nk >= rows then
					continue
				end
				local target = nk * columns + ni + 1
				local weight = costs[target]
				if weight == math.huge then
					continue
				end
				if di ~= 0 and dk ~= 0 then
					if
						costs[k * columns + ni + 1] == math.huge
						or costs[nk * columns + i + 1] == math.huge
					then
						continue
					end
					weight *= diagonal
				end
				if next(grid.Near) then
					local ax, az = centre(grid, tile)
					local bx, bz = centre(grid, target)
					if not free(grid, tile, ax, az, bx, bz) or not free(grid, target, ax, az, bx, bz) then
						continue
					end
				end
				local total = cost + weight
				if total < distance[target] then
					distance[target], previous[target] = total, tile
					push(total, target)
				end
			end
		end
	end
	grid.Distance, grid.Previous = distance, previous
end

local function sight(grid: Grid, a: number, b: number, limit: number): boolean
	local columns = grid.Columns
	local ai, ak = (a - 1) % columns + 0.5, (a - 1) // columns + 0.5
	local bi, bk = (b - 1) % columns + 0.5, (b - 1) // columns + 0.5
	local samples = math.max(1, math.ceil(math.max(math.abs(bi - ai), math.abs(bk - ak)) * 4))
	for index = 0, samples do
		local t = index / samples
		local tile = math.floor(ak + (bk - ak) * t) * columns + math.floor(ai + (bi - ai) * t) + 1
		if grid.Costs[tile] > limit then
			return false
		end
	end
	if next(grid.Near) then
		local ax, az = centre(grid, a)
		local bx, bz = centre(grid, b)
		for index = 0, samples do
			local t = index / samples
			local tile = math.floor(ak + (bk - ak) * t) * columns + math.floor(ai + (bi - ai) * t) + 1
			if not free(grid, tile, ax, az, bx, bz) then
				return false
			end
		end
	end
	return true
end

local function trail(grid: Grid, target: number): { number }
	local tiles: { number } = {}
	local cursor = target
	while cursor ~= 0 do
		table.insert(tiles, 1, cursor)
		cursor = grid.Previous[cursor]
	end
	local limit = 0
	for _, tile in tiles do
		limit = math.max(limit, grid.Costs[tile])
	end
	local bend: { number } = {}
	local from = 1
	while from < #tiles do
		local reach = from + 1
		for ahead = #tiles, from + 2, -1 do
			if sight(grid, tiles[from], tiles[ahead], limit) then
				reach = ahead
				break
			end
		end
		if reach < #tiles then
			local x, z = centre(grid, tiles[reach])
			table.move({ x, 0, z }, 1, 3, #bend + 1, bend)
		end
		from = reach
	end
	return bend
end

local function walkable(cell: Ground.Cell, furnished: boolean, boxes: { Box }): Grid
	local x0, z0, columns, rows, sx, sz = Ground.Grid(cell)
	local grid: Grid = {
		Costs = table.create(columns * rows, math.huge),
		X0 = x0,
		Z0 = z0,
		Columns = columns,
		Rows = rows,
		SX = sx,
		SZ = sz,
		Distance = {},
		Previous = {},
		Near = {},
	}
	if cell.Kind == "Plaza" and not furnished then
		return grid
	end
	local tiles = Ground.Tiles(cell)
	local costs = grid.Costs
	for k = 0, rows - 1 do
		for i = 0, columns - 1 do
			local code = tiles(i, k)
			costs[k * columns + i + 1] = if code == path
				then 1
				elseif code == sand then 1.4
				elseif code == water or code == bloom or code == basin then math.huge
				elseif grass[code] then (if furnished then 3 else math.huge)
				elseif cell.Kind == "Plaza" then 1
				else math.huge
		end
	end
	local mi, mk = Ground.Middle(cell)
	local style = Ground.Style(cell)
	if (cell.Kind == "Park" and style == 1) or (cell.Kind == "Plaza" and style == 3) then
		costs[mk * columns + mi + 1] = math.huge
	end
	if furnished then
		for tile = 1, columns * rows do
			if costs[tile] < math.huge then
				local x, z = centre(grid, tile)
				if blocked(boxes, x, z, 0.4) then
					costs[tile] = math.huge
					continue
				end
				for _, box in boxes do
					if
						box[1] < x + sx / 2 + 0.6
						and box[3] > x - sx / 2 - 0.6
						and box[2] < z + sz / 2 + 0.6
						and box[4] > z - sz / 2 - 0.6
					then
						local list = grid.Near[tile] or {}
						grid.Near[tile] = list
						table.insert(list, box)
					end
				end
			end
		end
	end
	return grid
end

local function split(splits: { [number]: { Split } }, side: number, along: number, found: (node: Node) -> ())
	splits[side] = splits[side] or {}
	table.insert(splits[side], { Along = along, Found = found })
end

local function crossing(cell: Ground.Cell, from: Node, side: number, along: number, out: number)
	local reach, half = cell.Size / 2, cell.Half[side + 1]
	local dx, dz = turn(side, 0, 1)
	local tx, tz = turn(side, along, out + 2 * half + cell.Walk[side + 1])
	local ax, az = turn(side, along, reach - half + 0.35)
	local bx, bz = turn(side, along, reach + half - 0.35)
	local target: Port = {
		DX = dx,
		DZ = dz,
		X = tx - dx * cell.Size,
		Z = tz - dz * cell.Size,
		Lane = -1,
		Last = false,
		Gate = -1,
	}
	port(from, Footpaths.Cross, target, { ax, road, az, bx, road, bz })
end

local function crossings(
	paths: Paths,
	cell: Ground.Cell,
	rects: { number },
	corners: { [number]: Node },
	splits: { [number]: { Split } }
)
	local reach = cell.Size / 2
	for side = 0, 3 do
		local after, before = (side + 1) % 4, (side + 3) % 4
		if not laned(cell, side) then
			continue
		end
		local out = reach - cell.Half[side + 1] - cell.Walk[side + 1] / 2
		if laned(cell, after) then
			local along = reach - cell.Half[after + 1] - cell.Walk[after + 1] / 2
			local x, z = turn(side, along, out)
			local corner = node(paths, x, level(rects, x, z), z, Footpaths.Corner)
			corners[side] = corner
			crossing(cell, corner, side, along, out)
			local afterAlong, afterOut = turn(4 - after, x, z)
			crossing(cell, corner, after, afterAlong, afterOut)
		end
		if cell.Kind == "Water" then
			continue
		end
		local function landing(along: number)
			split(splits, side, along, function(made: Node)
				made.Kind = Footpaths.Landing
				crossing(cell, made, side, along, out)
			end)
		end
		local curls = cell.Class[after + 1] < 2 and cell.Beyond[after * 2 + 2] == 0
		if not laned(cell, after) and cell.Beyond[side * 2 + 1] >= 2 and not curls then
			landing(reach - cell.Reach[side * 2 + 1] - cell.Stride[side * 2 + 1] / 2)
		end
		local curled = cell.Class[before + 1] < 2 and cell.Beyond[before * 2 + 1] == 0
		if not laned(cell, before) and cell.Beyond[side * 2 + 2] >= 2 and not curled then
			landing(cell.Reach[side * 2 + 2] + cell.Stride[side * 2 + 2] / 2 - reach)
		end
	end
end

local function lane(
	paths: Paths,
	cell: Ground.Cell,
	side: number,
	rects: { number },
	boxes: { Box },
	corners: { [number]: Node },
	wanted: { Split }
)
	local reach = cell.Size / 2
	local before, after = (side + 3) % 4, (side + 1) % 4
	local edge = reach - cell.Half[side + 1]
	local rail = if cell.Kind == "Water" then Ground.Rail else 0
	local inner = edge - cell.Walk[side + 1] + rail
	local center = (inner + edge) / 2
	local low, high = inner + (if rail > 0 then 0.9 else 1.8), edge - 1.1
	if high < low then
		low, high = center, center
	end
	local function bound(other: number, stride: number, last: boolean): (number, Port?, number)
		local half = cell.Half[other + 1]
		if laned(cell, other) then
			return reach - half - cell.Walk[other + 1] / 2, nil, 0
		elseif stride <= 0 then
			return reach - half - 1.5, nil, 0
		end
		local dx, dz = turn(other, 0, 1)
		local target: Port = { DX = dx, DZ = dz, X = 0, Z = 0, Lane = side, Last = last, Gate = -1 }
		return if half > 0 then reach - half - 0.8 else reach - 1, target, half
	end
	local a1, ahead, aheadHalf = bound(after, cell.Stride[after * 2 + 2], false)
	local a0, behind, behindHalf = bound(before, cell.Stride[before * 2 + 1], true)
	a0 = -a0
	if a1 - a0 < 1 then
		return
	end
	local near: { Box } = {}
	local pad = Footpaths.Clearance
	for _, box in boxes do
		local ba0, bo0, ba1, bo1 = framed(side, box)
		if bo1 > inner - 1 and bo0 < edge + 1 and ba1 > a0 - 2 and ba0 < a1 + 2 then
			table.insert(near, { ba0 - pad, bo0 - pad, ba1 + pad, bo1 + pad })
		end
	end
	local count = math.max(1, math.round((a1 - a0) / step))
	local width = (a1 - a0) / count
	local function clear(index: number, offset: number): boolean
		local from, to = a0 + index * width, a0 + (index + 1) * width
		for _, box in near do
			if box[1] < to and box[3] > from and box[2] < offset and box[4] > offset then
				return false
			end
		end
		return true
	end
	local offsets: { number } = table.create(count, math.huge)
	local previous = center
	for index = 0, count - 1 do
		local best, score = math.huge, math.huge
		local offset = low
		while offset <= high + 0.001 do
			local rating = math.abs(offset - previous) + 0.35 * math.abs(offset - center)
			if rating < score and clear(index, offset) then
				best, score = offset, rating
			end
			offset += spacing
		end
		offsets[index + 1] = best
		previous = if best < math.huge then best else center
	end
	local function lateral(along: number, from: number, to: number): boolean
		local offset = math.min(from, to)
		while offset <= math.max(from, to) + 0.001 do
			for _, box in near do
				if box[1] < along and box[3] > along and box[2] < offset and box[4] > offset then
					return false
				end
			end
			offset += spacing
		end
		return true
	end
	local function point(along: number, offset: number, kind: number): Node
		local x, z = turn(side, along, offset)
		return node(paths, x, level(rects, x, z), z, kind)
	end
	local function alley(offset: number, sign: number, half: number): { number }?
		if half <= 0 then
			return nil
		end
		local ax, az = turn(side, sign * (reach - half + 0.3), offset)
		local bx, bz = turn(side, sign * (reach + half - 0.3), offset)
		return { ax, road, az, bx, road, bz }
	end
	local outX, outZ = turn(side, 0, 1)
	local alongX, alongZ = turn(side, 1, 0)
	local function shoulder(from: number, to: number, offset: number): (number, number)
		local least, most = math.min(low, offset), math.max(high, offset)
		for _, box in near do
			if box[1] < to and box[3] > from then
				if box[2] >= offset then
					most = math.min(most, box[2])
				else
					least = math.max(least, box[4])
				end
			end
		end
		return math.clamp(least - offset, -Footpaths.Breadth, 0),
			math.clamp(most - offset, 0, Footpaths.Breadth)
	end
	local function apron(along: number, offset: number): number
		local wide = math.min(Footpaths.Breadth, along - a0, a1 - along)
		for _, box in near do
			if box[2] < offset and box[4] > offset then
				wide = math.min(wide, math.max(along - box[3], box[1] - along))
			end
		end
		return math.max(wide, 0)
	end
	local chain: Node? = nil
	local chainOffset = center
	local function attach(next: Node, offset: number)
		local last = chain
		if last then
			join(last, next, Footpaths.Walk)
			if offset == chainOffset then
				local from, to = turn(4 - side, last.X, last.Z), turn(4 - side, next.X, next.Z)
				local least, most = shoulder(from, to, offset)
				widen(last, outX, outZ, least, most)
				widen(next, outX, outZ, least, most)
			end
		end
		chain, chainOffset = next, offset
	end
	local function shift(along: number, offset: number)
		if not chain or offset == chainOffset then
			return
		elseif not lateral(along, chainOffset, offset) then
			chain = nil
			return
		end
		local current = chain :: Node
		if math.abs(along - turn(4 - side, current.X, current.Z)) > 0.05 then
			attach(point(along, chainOffset, Footpaths.Lane), chainOffset)
		end
		attach(point(along, offset, Footpaths.Lane), offset)
	end
	local start = offsets[1]
	if corners[before] and start < math.huge then
		chain = corners[before]
	elseif start < math.huge then
		local made = point(a0, start, Footpaths.End)
		chain, chainOffset = made, start
		if behind then
			port(made, Footpaths.Walk, behind, alley(start, -1, behindHalf))
		end
	end
	if chain then
		paths.Starts[side] = chain
	end
	table.sort(wanted, function(p, q)
		return p.Along < q.Along
	end)
	local cursor = 1
	for index = 0, count - 1 do
		local offset = offsets[index + 1]
		local from, to = a0 + index * width, a0 + (index + 1) * width
		if offset == math.huge then
			chain = nil
			while cursor <= #wanted and wanted[cursor].Along < to do
				cursor += 1
			end
			continue
		end
		shift(from, offset)
		if not chain then
			attach(point(from, offset, Footpaths.Lane), offset)
		end
		while cursor <= #wanted and wanted[cursor].Along < to do
			local wish = wanted[cursor]
			cursor += 1
			if offset < math.huge and wish.Along >= from then
				local made = point(wish.Along, offset, Footpaths.Lane)
				attach(made, offset)
				wish.Found(made)
				if made.Kind == Footpaths.Landing then
					local wide = apron(wish.Along, offset)
					widen(made, alongX, alongZ, -wide, wide)
				end
			end
		end
	end
	if not chain or offsets[count] == math.huge then
		return
	end
	local corner = corners[side]
	if corner then
		if chainOffset ~= center then
			if not lateral(a1, chainOffset, center) then
				return
			end
			attach(point(a1, chainOffset, Footpaths.Lane), chainOffset)
		end
		attach(corner, center)
		paths.Ends[side] = corner
		return
	end
	local made = point(a1, chainOffset, Footpaths.End)
	attach(made, chainOffset)
	paths.Ends[side] = made
	if ahead then
		port(made, Footpaths.Walk, ahead, alley(chainOffset, 1, aheadHalf))
	end
end

local function interior(
	paths: Paths,
	cell: Ground.Cell,
	furnished: boolean,
	boxes: { Box },
	benches: { number },
	splits: { [number]: { Split } }
)
	local reach = cell.Size / 2
	local hub: Node? = nil
	local grid: Grid? = nil
	if (cell.Kind == "Park" or cell.Kind == "Plaza") and cell.Landmark == 0 then
		local made = walkable(cell, furnished, boxes)
		local mi, mk = Ground.Middle(cell)
		local best, score = 0, math.huge
		for tile = 1, made.Columns * made.Rows do
			if made.Costs[tile] <= 1.4 then
				local i, k = (tile - 1) % made.Columns, (tile - 1) // made.Columns
				local gap = (i - mi) ^ 2 + (k - mk) ^ 2
				if gap < score then
					best, score = tile, gap
				end
			end
		end
		if best > 0 then
			search(made, best)
			local x, z = centre(made, best)
			local middle = node(paths, x, 0, z, Footpaths.Hub)
			spread(middle)
			hub, grid = middle, made
		end
	end
	if hub and grid then
		local mi, mk = Ground.Middle(cell)
		local columns, rows = grid.Columns, grid.Rows
		local gates = { (rows - 1) * columns + mi + 1, mk * columns + columns, mi + 1, mk * columns + 1 }
		for side = 0, 3 do
			local tile = gates[side + 1]
			if grid.Distance[tile] == math.huge or grid.Costs[tile] > 1.4 then
				continue
			end
			local x, z = centre(grid, tile)
			local gate = node(paths, x, 0, z, Footpaths.Gate)
			spread(gate)
			join(hub, gate, Footpaths.Enter, trail(grid, tile))
			paths.Gates[side] = gate
			if laned(cell, side) then
				local along = turn(4 - side, x, z)
				split(splits, side, along, function(made: Node)
					join(made, gate, Footpaths.Enter)
				end)
			elseif cell.Half[side + 1] <= 0 then
				local dx, dz = turn(side, 0, 1)
				local target: Port =
					{ DX = dx, DZ = dz, X = 0, Z = 0, Lane = -1, Last = false, Gate = (side + 2) % 4 }
				port(gate, Footpaths.Enter, target)
			end
		end
	end
	if not furnished then
		return
	end
	local seats = 0
	for at = 1, #benches, 5 do
		if seats >= seatLimit then
			break
		end
		local px, py, pz = benches[at], benches[at + 1], benches[at + 2]
		local facing, sway = benches[at + 3], benches[at + 4]
		local seatX, seatZ = placed(px, pz, facing, sway, 0.95, 0.37)
		local frontX, frontZ = placed(px, pz, facing, sway, 0.95, 1.25)
		local lookX, lookZ = frontX - seatX, frontZ - seatZ
		local size = math.sqrt(lookX * lookX + lookZ * lookZ)
		if size < 0.01 or blocked(boxes, frontX, frontZ, 0.05) then
			continue
		end
		local seat: Seat = { X = seatX, Y = py + 0.5, Z = seatZ, LookX = lookX / size, LookZ = lookZ / size }
		if hub and grid then
			local i, k = math.floor((frontX - grid.X0) / grid.SX), math.floor((frontZ - grid.Z0) / grid.SZ)
			local tile = k * grid.Columns + i + 1
			if
				i >= 0
				and k >= 0
				and i < grid.Columns
				and k < grid.Rows
				and grid.Distance[tile] < math.huge
			then
				local made = node(paths, frontX, py, frontZ, Footpaths.Seat)
				join(hub, made, Footpaths.Sit, trail(grid, tile))
				paths.Seats[made] = seat
				seats += 1
				continue
			end
		end
		for side = 0, 3 do
			local along, out = turn(4 - side, frontX, frontZ)
			local edge = reach - cell.Half[side + 1]
			if laned(cell, side) and out <= edge and out >= edge - cell.Walk[side + 1] then
				local made = node(paths, frontX, py, frontZ, Footpaths.Seat)
				paths.Seats[made] = seat
				seats += 1
				split(splits, side, along, function(spot: Node)
					join(spot, made, Footpaths.Sit)
				end)
				break
			end
		end
	end
end

function Footpaths.Build(cell: Ground.Cell, furnished: boolean): Paths
	local paths: Paths = {
		X = cell.X,
		Z = cell.Z,
		Size = cell.Size,
		Nodes = {},
		Starts = {},
		Ends = {},
		Gates = {},
		Seats = {},
	}
	if not open(cell) then
		return paths
	end
	local rects = Footing.Slabs(cell)
	local boxes: { Box } = {}
	local benches: { number } = {}
	if furnished then
		furnish(cell, boxes, benches)
	end
	local corners: { [number]: Node } = {}
	local splits: { [number]: { Split } } = {}
	crossings(paths, cell, rects, corners, splits)
	interior(paths, cell, furnished, boxes, benches, splits)
	for side = 0, 3 do
		if laned(cell, side) then
			lane(paths, cell, side, rects, boxes, corners, splits[side] or {})
		end
	end
	for _, made in paths.Nodes do
		local room = made.Room
		for at = 1, if room then 3 else 0, 2 do
			local span = room :: { number }
			if span[at] == -math.huge then
				span[at], span[at + 1] = 0, 0
			end
		end
	end
	return paths
end

function Footpaths.Book(
	describe: (x: number, z: number) -> Ground.Cell,
	furnished: boolean,
	limit: number
): Book
	return { Describe = describe, Furnished = furnished, Cache = {}, Order = {}, Limit = limit }
end

local function key(x: number, z: number): number
	return (x + 512) * 1024 + z + 512
end

function Footpaths.Peek(book: Book, x: number, z: number): Paths?
	return book.Cache[key(x, z)]
end

function Footpaths.Cell(book: Book, x: number, z: number): Paths
	local id = key(x, z)
	local found = book.Cache[id]
	if found then
		return found
	end
	local made = Footpaths.Build(book.Describe(x, z), book.Furnished)
	book.Cache[id] = made
	table.insert(book.Order, id)
	if #book.Order > book.Limit then
		book.Cache[table.remove(book.Order, 1) :: number] = nil
	end
	return made
end

function Footpaths.Resolve(book: Book, paths: Paths, link: Link, build: boolean): (Paths?, Node?)
	local to = link.To
	if to then
		return paths, to
	end
	local target = link.Port
	if not target then
		return nil, nil
	end
	local x, z = paths.X + target.DX, paths.Z + target.DZ
	local other = if build then Footpaths.Cell(book, x, z) else Footpaths.Peek(book, x, z)
	if not other then
		return nil, nil
	elseif target.Gate >= 0 then
		return other, other.Gates[target.Gate]
	elseif target.Lane >= 0 then
		return other, if target.Last then other.Ends[target.Lane] else other.Starts[target.Lane]
	end
	local best: Node?, score = nil, 4
	for _, candidate in other.Nodes do
		if candidate.Kind == Footpaths.Corner or candidate.Kind == Footpaths.Landing then
			local gap = (candidate.X - target.X) ^ 2 + (candidate.Z - target.Z) ^ 2
			if gap < score then
				best, score = candidate, gap
			end
		end
	end
	return other, best
end

function Footpaths.Choose(
	book: Book,
	paths: Paths,
	from: Node,
	came: Node?,
	random: Random,
	seats: boolean,
	build: boolean,
	allow: Allow?
): (Paths?, Node?, Link?)
	local total = 0
	local options: { Option } = {}
	for _, link in from.Links do
		if link.Kind == Footpaths.Sit and not seats and from.Kind ~= Footpaths.Seat then
			continue
		end
		local other, target = Footpaths.Resolve(book, paths, link, build)
		if other and target and (not allow or allow(other, target)) then
			total += weights[link.Kind] * (if target == came then 0.04 else 1)
			table.insert(options, { Paths = other, Node = target, Link = link, Total = total })
		end
	end
	if total <= 0 then
		return nil, nil, nil
	end
	local roll = random:NextNumber() * total
	for _, option in options do
		if roll <= option.Total then
			return option.Paths, option.Node, option.Link
		end
	end
	local last = options[#options]
	return last.Paths, last.Node, last.Link
end

function Footpaths.Aside(spot: Node, dx: number, dz: number, side: number): (number, number)
	local room = spot.Room
	local size = math.sqrt(dx * dx + dz * dz)
	if not room or size < 1e-3 then
		return 0, 0
	end
	return math.clamp(-dz / size * side, room[1], room[2]), math.clamp(dx / size * side, room[3], room[4])
end

function Footpaths.Trace(
	paths: Paths,
	from: Node,
	link: Link,
	other: Paths,
	target: Node,
	side: number,
	visit: Visit
)
	local ex, ez = (other.X - paths.X) * paths.Size, (other.Z - paths.Z) * paths.Size
	local bend = link.Bend or {}
	local count = #bend
	local first = if count > 0 then bend else { target.X + ex, 0, target.Z + ez }
	local x, z = from.X, from.Z
	local ox, oz = Footpaths.Aside(from, first[1] - x, first[3] - z, side)
	visit(paths, x + ox, from.Y, z + oz)
	local straight = link.Kind == Footpaths.Cross or link.Kind == Footpaths.Walk
	for at = 1, count, 3 do
		local dx, dz = bend[at] - x, bend[at + 2] - z
		x, z = bend[at], bend[at + 2]
		if not straight then
			local keep = math.min(side, Footpaths.Path) / math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
			ox, oz = -dz * keep, dx * keep
		end
		visit(paths, x + ox, bend[at + 1], z + oz)
	end
	ox, oz = Footpaths.Aside(target, target.X + ex - x, target.Z + ez - z, side)
	visit(other, target.X + ox, target.Y, target.Z + oz)
end

function Footpaths.Nearest(paths: Paths, x: number, z: number, except: Node?): (Node?, number)
	local best: Node?, score = nil, math.huge
	for _, candidate in paths.Nodes do
		if candidate.Kind ~= Footpaths.Seat and #candidate.Links > 0 and candidate ~= except then
			local gap = (candidate.X - x) ^ 2 + (candidate.Z - z) ^ 2
			if gap < score then
				best, score = candidate, gap
			end
		end
	end
	return best, math.sqrt(score)
end

return Footpaths
