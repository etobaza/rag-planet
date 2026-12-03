--!strict

local Layout = require("./CityLayout")

local Roads = {
	Drive = 1,
	Cycle = 2,
	Free = 0,
	Sign = 1,
	Signal = 2,
	Go = 0,
	Slow = 1,
	Stop = 2,
	Straight = 0,
	Right = 1,
	Left = -1,
	Limits = table.freeze({ 0, 0, 10, 13, 14 }),
	Shoulders = table.freeze({ 0, 0, 7.9, 14.35, 13.9 }),
	Cycle0 = 30,
}

export type Lane = { Offset: number, Dir: number, Kind: number }
export type Node = { I: number, K: number, Control: number, Reach: { number }, Arms: { number } }
export type Exit = { Axis: number, A: number, B: number, Dir: number, Turn: number }
export type Leg = {
	Junction: boolean,
	Axis: number,
	A: number,
	B: number,
	Dir: number,
	Lane: number,
	Offset: number,
	Class: number,
	I: number,
	K: number,
	Turn: number,
	X0: number,
	Z0: number,
	CX: number,
	CZ: number,
	X1: number,
	Z1: number,
	Shift: number,
	Merge: number,
	Length: number,
	Limit: number,
}
export type Map = {
	Seed: number,
	Radius: number,
	Cell: number,
	Classes: { [number]: number },
	Nodes: { [number]: Node },
}

local street, wide, avenue = Layout.Street, Layout.Wide, Layout.Avenue
local sets: { [number]: { Lane } } = {}
local phases = { 12.5, 15, 16, 27, 29.5, 30 }

local function lane(offset: number, dir: number, kind: number): Lane
	return table.freeze({ Offset = offset, Dir = dir, Kind = kind })
end

local function build(class: number, axis: number, flow: number): { Lane }
	local right = if axis == 0 then flow else -flow
	if class == street then
		return {
			lane(-3.03, flow, Roads.Drive),
			lane(3.03, flow, Roads.Drive),
			lane(5.3 * right, flow, Roads.Cycle),
		}
	elseif class == avenue then
		return {
			lane(-9.12, flow, Roads.Drive),
			lane(-3.03, flow, Roads.Drive),
			lane(3.03, flow, Roads.Drive),
			lane(9.12, flow, Roads.Drive),
			lane(17.4, flow, Roads.Cycle),
		}
	elseif class == wide then
		local north = if axis == 0 then -1 else 1
		return {
			lane(-9.385, north, Roads.Drive),
			lane(-3.25, north, Roads.Drive),
			lane(3.25, -north, Roads.Drive),
			lane(9.385, -north, Roads.Drive),
			lane(-11.7, north, Roads.Cycle),
			lane(11.7, -north, Roads.Cycle),
		}
	end
	return {}
end

function Roads.New(seed: number, radius: number, cell: number): Map
	return { Seed = seed, Radius = radius, Cell = cell, Classes = {}, Nodes = {} }
end

local function key(axis: number, a: number, b: number): number
	return ((a + 512) * 1024 + b + 512) * 2 + axis
end

function Roads.Class(map: Map, axis: number, a: number, b: number): number
	local id = key(axis, a, b)
	local known = map.Classes[id]
	if known then
		return known
	end
	local class = if axis == 0
		then Layout.Parallel(a, b, map.Seed, map.Radius)
		else Layout.Meridian(a, b, map.Seed, map.Radius)
	if class < street then
		class = 0
	end
	map.Classes[id] = class
	return class
end

function Roads.Flow(axis: number, a: number, b: number): number
	local line = if axis == 0 then b else a
	return if line % 2 == 0 then 1 else -1
end

function Roads.Lanes(class: number, axis: number, a: number, b: number): { Lane }
	local flow = Roads.Flow(axis, a, b)
	local id = class * 4 + axis * 2 + (if flow > 0 then 1 else 0)
	local set = sets[id]
	if not set then
		set = table.freeze(build(class, axis, flow))
		sets[id] = set
	end
	return set
end

function Roads.Node(map: Map, i: number, k: number): Node
	local id = key(0, i, k)
	local known = map.Nodes[id]
	if known then
		return known
	end
	local west, east = Roads.Class(map, 0, i, k), Roads.Class(map, 0, i + 1, k)
	local north, south = Roads.Class(map, 1, i, k), Roads.Class(map, 1, i, k + 1)
	local across, along = math.max(north, south), math.max(west, east)
	local arms = 0
	for _, class in { west, east, north, south } do
		arms += if class > 0 then 1 else 0
	end
	local control = Roads.Free
	if arms >= 3 then
		control = if math.max(across, along) >= wide then Roads.Signal else Roads.Sign
	end
	local met = across > 0 and along > 0
	local node: Node = {
		I = i,
		K = k,
		Control = control,
		Reach = {
			if met then Layout.Half[across + 1] + Layout.Walk[across + 1] + 0.5 else 0,
			if met then Layout.Half[along + 1] + Layout.Walk[along + 1] + 0.5 else 0,
		},
		Arms = { west, east, north, south },
	}
	map.Nodes[id] = node
	return node
end

function Roads.Ends(axis: number, a: number, b: number, dir: number): (number, number, number, number)
	if axis == 0 then
		if dir > 0 then
			return a - 1, b, a, b
		end
		return a, b, a - 1, b
	elseif dir > 0 then
		return a, b - 1, a, b
	end
	return a, b, a, b - 1
end

function Roads.Phase(node: Node, axis: number, now: number): number
	if node.Control ~= Roads.Signal then
		return Roads.Go
	end
	local t = (now + node.I * 7 + node.K * 4) % phases[6]
	if axis == 1 then
		return if t < phases[1] then Roads.Go elseif t < phases[2] then Roads.Slow else Roads.Stop
	end
	if t < phases[3] or t >= phases[5] then
		return Roads.Stop
	end
	return if t < phases[4] then Roads.Go else Roads.Slow
end

function Roads.Clear(node: Node, axis: number, now: number): number
	if node.Control ~= Roads.Signal then
		return 0
	end
	local t = (now + node.I * 7 + node.K * 4) % phases[6]
	if axis == 1 then
		return if t < phases[1] then 0 else phases[6] - t
	elseif t >= phases[3] and t < phases[4] then
		return 0
	end
	return (phases[3] - t) % phases[6]
end

function Roads.Dawn(node: Node, axis: number): number
	return ((if axis == 1 then 0 else phases[3]) - node.I * 7 - node.K * 4) % phases[6]
end

local function arm(i: number, k: number, axis: number, dir: number): (number, number)
	if axis == 0 then
		return i + (if dir > 0 then 1 else 0), k
	end
	return i, k + (if dir > 0 then 1 else 0)
end

local function leaves(map: Map, axis: number, a: number, b: number, dir: number, kind: number): boolean
	local class = Roads.Class(map, axis, a, b)
	if class == 0 then
		return false
	end
	for _, option in Roads.Lanes(class, axis, a, b) do
		if option.Dir == dir and option.Kind == kind then
			return true
		end
	end
	return false
end

function Roads.Exits(map: Map, i: number, k: number, axis: number, dir: number, kind: number): { Exit }
	local list: { Exit } = {}
	local a, b = arm(i, k, axis, dir)
	if leaves(map, axis, a, b, dir, kind) then
		table.insert(list, { Axis = axis, A = a, B = b, Dir = dir, Turn = Roads.Straight })
	end
	local other = 1 - axis
	local right = if axis == 0 then dir else -dir
	for _, turn in { Roads.Right, Roads.Left } do
		local heading = right * turn
		local ta, tb = arm(i, k, other, heading)
		if leaves(map, other, ta, tb, heading, kind) then
			table.insert(list, { Axis = other, A = ta, B = tb, Dir = heading, Turn = turn })
		end
	end
	return list
end

function Roads.Side(axis: number, dir: number): number
	return if axis == 0 then dir else -dir
end

function Roads.Pick(
	map: Map,
	axis: number,
	a: number,
	b: number,
	dir: number,
	kind: number,
	turn: number,
	near: number?
): number
	local class = Roads.Class(map, axis, a, b)
	local side = Roads.Side(axis, dir)
	local best, score = 0, -math.huge
	for index, option in Roads.Lanes(class, axis, a, b) do
		if option.Dir ~= dir or option.Kind ~= kind then
			continue
		end
		local rightness = option.Offset * side
		local value = if turn == Roads.Right
			then rightness
			elseif turn == Roads.Left then -rightness
			elseif near then -math.abs(option.Offset - near)
			else 0
		if value > score then
			best, score = index, value
		end
	end
	return best
end

local function measure(leg: Leg): number
	local length = 0
	local px, pz = leg.X0, leg.Z0
	for step = 1, 8 do
		local u = step / 8
		local v = 1 - u
		local x = v * v * leg.X0 + 2 * v * u * leg.CX + u * u * leg.X1
		local z = v * v * leg.Z0 + 2 * v * u * leg.CZ + u * u * leg.Z1
		length += math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		px, pz = x, z
	end
	return length
end

function Roads.Stretch(map: Map, axis: number, a: number, b: number, index: number, from: number?): Leg
	local class = Roads.Class(map, axis, a, b)
	local option = Roads.Lanes(class, axis, a, b)[index]
	local dir = option.Dir
	local cell = map.Cell
	local i0, k0, i1, k1 = Roads.Ends(axis, a, b, dir)
	local back, front = Roads.Node(map, i0, k0), Roads.Node(map, i1, k1)
	local centre = ((if axis == 0 then b else a) + 0.5) * cell + option.Offset
	local low = ((if axis == 0 then i0 else k0) + 0.5) * cell + dir * back.Reach[axis + 1]
	local high = ((if axis == 0 then i1 else k1) + 0.5) * cell - dir * front.Reach[axis + 1]
	local x0, z0, x1, z1 = low, centre, high, centre
	if axis == 1 then
		x0, z0, x1, z1 = centre, low, centre, high
	end
	local length = math.abs(high - low)
	local shift = if from then from - option.Offset else 0
	return {
		Junction = false,
		Axis = axis,
		A = a,
		B = b,
		Dir = dir,
		Lane = index,
		Offset = option.Offset,
		Class = class,
		I = i1,
		K = k1,
		Turn = Roads.Straight,
		X0 = x0,
		Z0 = z0,
		CX = (x0 + x1) / 2,
		CZ = (z0 + z1) / 2,
		X1 = x1,
		Z1 = z1,
		Shift = shift,
		Merge = math.min(length, 12 + math.abs(shift) * 5),
		Length = length,
		Limit = if option.Kind == Roads.Cycle then 5 else Roads.Limits[class + 1],
	}
end

function Roads.Join(map: Map, from: Leg, exit: Exit, index: number): Leg
	local node = Roads.Node(map, from.I, from.K)
	local cell = map.Cell
	local class = Roads.Class(map, exit.Axis, exit.A, exit.B)
	local option = Roads.Lanes(class, exit.Axis, exit.A, exit.B)[index]
	local nx, nz = (node.I + 0.5) * cell, (node.K + 0.5) * cell
	local out = exit.Dir * node.Reach[exit.Axis + 1]
	local x1, z1 = nx + out, nz + option.Offset
	if exit.Axis == 1 then
		x1, z1 = nx + option.Offset, nz + out
	end
	local cx, cz = (from.X1 + x1) / 2, (from.Z1 + z1) / 2
	if exit.Axis ~= from.Axis then
		cx, cz = if from.Axis == 0 then x1 else from.X1, if from.Axis == 0 then from.Z1 else z1
	end
	local leg: Leg = {
		Junction = true,
		Axis = exit.Axis,
		A = exit.A,
		B = exit.B,
		Dir = exit.Dir,
		Lane = index,
		Offset = option.Offset,
		Class = math.max(from.Class, class),
		I = node.I,
		K = node.K,
		Turn = exit.Turn,
		X0 = from.X1,
		Z0 = from.Z1,
		CX = cx,
		CZ = cz,
		X1 = x1,
		Z1 = z1,
		Shift = 0,
		Merge = 0,
		Length = 0,
		Limit = if exit.Turn == Roads.Straight then from.Limit else math.min(from.Limit, 5.5),
	}
	leg.Length = measure(leg)
	return leg
end

function Roads.Point(leg: Leg, s: number): (number, number, number, number)
	local length = leg.Length
	if leg.Junction then
		local u = if length > 0 then math.clamp(s / length, 0, 1) else 1
		local v = 1 - u
		local x = v * v * leg.X0 + 2 * v * u * leg.CX + u * u * leg.X1
		local z = v * v * leg.Z0 + 2 * v * u * leg.CZ + u * u * leg.Z1
		local hx = v * (leg.CX - leg.X0) + u * (leg.X1 - leg.CX)
		local hz = v * (leg.CZ - leg.Z0) + u * (leg.Z1 - leg.CZ)
		local size = math.sqrt(hx * hx + hz * hz)
		if size < 1e-4 then
			hx, hz, size =
				leg.X1 - leg.X0, leg.Z1 - leg.Z0, math.sqrt((leg.X1 - leg.X0) ^ 2 + (leg.Z1 - leg.Z0) ^ 2)
		end
		if size < 1e-4 then
			return x, z, if leg.Axis == 0 then leg.Dir else 0, if leg.Axis == 0 then 0 else leg.Dir
		end
		return x, z, hx / size, hz / size
	end
	local t = if length > 0 then math.clamp(s / length, 0, 1) else 1
	local along = (if leg.Axis == 0 then leg.X0 else leg.Z0) + leg.Dir * length * t
	local side, slope = 0, 0
	if leg.Shift ~= 0 and s < leg.Merge then
		local m = s / leg.Merge
		side = leg.Shift * (1 - m * m * (3 - 2 * m))
		slope = -leg.Shift * 6 * m * (1 - m) / leg.Merge
	end
	local size = math.sqrt(1 + slope * slope)
	if leg.Axis == 0 then
		return along, leg.Z0 + side, leg.Dir / size, slope / size
	end
	return leg.X0 + side, along, slope / size, leg.Dir / size
end

function Roads.Nearest(map: Map, x: number, z: number, kind: number): (Leg?, number)
	local cell = map.Cell
	local best: Leg? = nil
	local at, gap = 0, math.huge
	local i, k = math.floor(x / cell), math.floor(z / cell)
	local function try(axis: number, a: number, b: number)
		local class = Roads.Class(map, axis, a, b)
		if class == 0 then
			return
		end
		for index, option in Roads.Lanes(class, axis, a, b) do
			if option.Kind ~= kind then
				continue
			end
			local leg = Roads.Stretch(map, axis, a, b, index)
			local along = if axis == 0 then (x - leg.X0) * leg.Dir else (z - leg.Z0) * leg.Dir
			local side = if axis == 0 then z - leg.Z0 else x - leg.X0
			local s = math.clamp(along, 0, leg.Length)
			local far = math.abs(side) + math.abs(along - s)
			if far < gap then
				best, at, gap = leg, s, far
			end
		end
	end
	for da = 0, 1 do
		try(0, i + da, k)
		try(0, i + da, k + 1 - 1)
		try(1, i, k + da)
		try(1, i - 1 + 1, k + da)
	end
	try(0, math.round(x / cell), math.round(z / cell) - 1)
	try(0, math.round(x / cell), math.round(z / cell))
	try(1, math.round(x / cell) - 1, math.round(z / cell))
	try(1, math.round(x / cell), math.round(z / cell))
	return best, at
end

return Roads
