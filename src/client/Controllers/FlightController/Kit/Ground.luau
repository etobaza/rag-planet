--!strict
--!native

local Recipes = require("./Recipes")
local Landmarks = require("./Landmarks")
local Hull = require("./Hull")

local Ground = {
	Asphalt = 1,
	Paint = 2,
	Walk = 3,
	Stone = 4,
	Green = 5,
	Smooth = 6,
	Road = -0.15,
	Under = -0.19,
	Water = -12,
	Bed = -49,
	Rail = 0.35,
	Brim = 1,
	Harbor = table.freeze({ 6, 9 }),
	Gate = 8,
	Gates = table.freeze({
		table.freeze({ -523, -477, -427 }),
		table.freeze({ 1240, 1193, 1143 }),
		table.freeze({ -458, -495 }),
		table.freeze({ 1241 }),
	}),
	Materials = table.freeze({
		"Asphalt",
		"Asphalt",
		"Pavement",
		"Concrete",
		"Grass",
		"SmoothPlastic",
		"SmoothPlastic",
	}),
	Shine = table.freeze({ 0, 0, 0, 0, 0, 0, 0.32 }),
	Tones = table.freeze({
		{
			{ 74, 76, 80 },
			{ 65, 67, 71 },
			{ 83, 84, 87 },
			{ 58, 58, 61 },
			{ 68, 69, 72 },
			{ 86, 84, 80 },
			{ 64, 65, 68 },
			{ 148, 68, 54 },
			{ 66, 126, 86 },
			{ 60, 114, 98 },
			{ 166, 76, 62 },
			{ 136, 137, 138 },
		},
		{ { 228, 228, 222 }, { 230, 186, 50 }, { 180, 180, 176 }, { 54, 98, 172 } },
		{
			{ 178, 176, 170 },
			{ 158, 157, 152 },
			{ 194, 192, 186 },
			{ 142, 140, 136 },
			{ 224, 178, 52 },
			{ 166, 164, 158 },
		},
		{
			{ 152, 152, 150 },
			{ 200, 192, 176 },
			{ 134, 130, 126 },
			{ 158, 98, 80 },
			{ 122, 120, 116 },
			{ 192, 178, 152 },
			{ 96, 96, 98 },
			{ 184, 178, 166 },
			{ 178, 138, 120 },
			{ 120, 116, 108 },
			{ 104, 98, 90 },
			{ 84, 80, 76 },
		},
		{
			{ 94, 136, 76 },
			{ 76, 116, 66 },
			{ 110, 150, 86 },
			{ 150, 126, 96 },
			{ 178, 98, 122 },
			{ 208, 192, 152 },
			{ 70, 128, 70 },
			{ 86, 146, 80 },
		},
		{
			{ 54, 110, 130 },
			{ 172, 86, 68 },
			{ 64, 112, 152 },
			{ 206, 220, 222 },
			{ 72, 80, 88 },
			{ 84, 110, 104 },
			{ 150, 62, 44 },
			{ 40, 84, 140 },
			{ 52, 112, 84 },
			{ 204, 112, 40 },
			{ 170, 174, 178 },
			{ 220, 220, 214 },
			{ 176, 40, 36 },
			{ 40, 42, 46 },
			{ 222, 180, 40 },
			{ 128, 132, 134 },
			{ 176, 174, 168 },
			{ 104, 52, 42 },
			{ 138, 70, 54 },
			{ 196, 186, 164 },
			{ 30, 64, 128 },
			{ 236, 236, 232 },
			{ 62, 64, 68 },
			{ 112, 116, 120 },
			{ 78, 92, 108 },
			{ 255, 226, 160 },
			{ 118, 36, 40 },
			{ 200, 180, 140 },
			{ 96, 150, 190 },
			{ 46, 74, 62 },
			{ 222, 212, 186 },
			{ 24, 24, 26 },
			{ 34, 164, 92 },
		},
		{
			{ 58, 76, 92 },
			{ 40, 52, 64 },
			{ 84, 108, 120 },
			{ 112, 130, 140 },
			{ 255, 214, 140 },
			{ 70, 90, 84 },
		},
	}),
}

export type Cell = {
	Kind: string,
	X: number,
	Z: number,
	Seed: number,
	Size: number,
	Class: { number },
	Half: { number },
	Walk: { number },
	Solid: { boolean },
	Open: { boolean },
	Deck: { number },
	Beyond: { number },
	Reach: { number },
	Stride: { number },
	Tower: { number }?,
	Front: number,
	District: number,
	Landmark: number,
	Shore: number,
	Spot: { number },
	Clear: boolean?,
}
export type Emit = (
	layer: number,
	tone: number,
	normal: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	cx: number,
	cy: number,
	cz: number,
	dx: number,
	dy: number,
	dz: number
) -> ()
export type Piece = (
	layer: number,
	tone: number,
	normal: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	cx: number,
	cy: number,
	cz: number,
	dx: number,
	dy: number,
	dz: number,
	piece: number,
	owner: number
) -> ()
export type Yard = {
	Use: string,
	Side: number,
	A0: number,
	A1: number,
	R0: number,
	R1: number,
	Edge: number,
	T0: number,
	T1: number,
}
type Pick = (
	di: number,
	dk: number,
	ring: number,
	i: number,
	columns: number,
	rows: number,
	k: number,
	spine: boolean
) -> number
type Band = { number }

local noise = Recipes.Noise
local asphalt, paint, walk, stone, green =
	Ground.Asphalt, Ground.Paint, Ground.Walk, Ground.Stone, Ground.Green
local road = Ground.Road
local outward = { 2, 3, 4, 1 }
local cosine = { 1, 0, -1, 0 }
local sine = { 0, 1, 0, -1 }
local lane, park, dash, solid, plain = 1, 2, 3, 4, 5
local bike, bus = 16.1, 18.7
local bay, stall, aisle, drive = 3.6, 7, 8, 7
local sections: { { Band } } = {
	{},
	{
		{ 0, 0.07, dash, 1 },
		{ 0.07, 6, lane, 1 },
		{ 6, 6.1, solid, 3 },
		{ 6.1, 9.7, park, 5 },
		{ 9.7, 10, plain, 4 },
	},
	{
		{ 0, 0.1, plain, 1 },
		{ 0.1, 0.25, solid, 2 },
		{ 0.25, 6.25, lane, 1 },
		{ 6.25, 6.37, dash, 1 },
		{ 6.37, 12.4, lane, 1 },
		{ 12.4, 12.5, solid, 3 },
		{ 12.5, 16.2, park, 5 },
		{ 16.2, 16.5, plain, 4 },
	},
	{
		{ 0, 0.07, dash, 1 },
		{ 0.07, 6, lane, 1 },
		{ 6, 6.14, dash, 1 },
		{ 6.14, 12.1, lane, 1 },
		{ 12.1, 12.3, solid, 1 },
		{ 12.3, bus, plain, 8 },
		{ bus, 19, plain, 4 },
	},
	{
		{ 0, 0.07, dash, 1 },
		{ 0.07, 6, lane, 1 },
		{ 6, 6.14, dash, 1 },
		{ 6.14, 12.1, lane, 1 },
		{ 12.1, 12.2, solid, 3 },
		{ 12.2, 15.6, park, 5 },
		{ 15.6, 16, plain, 1 },
		{ 16, bike, solid, 1 },
		{ bike, bus, plain, 9 },
		{ bus, 19, plain, 4 },
	},
}
local halts = { 0, 6, 12.4, 12.1, 12.1 }

local function turn(side: number, along: number, out: number): (number, number)
	local c, s = cosine[side % 4 + 1], sine[side % 4 + 1]
	return along * c + out * s, out * c - along * s
end

Ground.Turn = turn

local function flat(
	emit: Emit,
	layer: number,
	tone: number,
	y: number,
	x0: number,
	z0: number,
	x1: number,
	z1: number
)
	if x1 - x0 > 0.004 and z1 - z0 > 0.004 then
		emit(layer, tone, 5, x0, y, z0, x0, y, z1, x1, y, z1, x1, y, z0)
	end
end

function Ground.Carve(rects: { number }, hx0: number, hz0: number, hx1: number, hz1: number): { number }
	local out: { number } = {}
	local function keep(x0: number, z0: number, x1: number, z1: number)
		if x1 - x0 > 0.01 and z1 - z0 > 0.01 then
			table.move({ x0, z0, x1, z1 }, 1, 4, #out + 1, out)
		end
	end
	for at = 1, #rects, 4 do
		local x0, z0, x1, z1 = rects[at], rects[at + 1], rects[at + 2], rects[at + 3]
		if hx0 >= x1 or hx1 <= x0 or hz0 >= z1 or hz1 <= z0 then
			keep(x0, z0, x1, z1)
			continue
		end
		local a, b = math.max(z0, hz0), math.min(z1, hz1)
		keep(x0, z0, x1, a)
		keep(x0, b, x1, z1)
		keep(x0, a, math.max(x0, hx0), b)
		keep(math.min(x1, hx1), a, x1, b)
	end
	return out
end

function Ground.Dig(rects: { number }, pits: { number }): { number }
	for at = 1, #pits, 5 do
		rects = Ground.Carve(rects, pits[at], pits[at + 1], pits[at + 2], pits[at + 3])
	end
	return rects
end

local function rect(
	emit: Emit,
	side: number,
	layer: number,
	tone: number,
	y: number,
	a0: number,
	a1: number,
	r0: number,
	r1: number
)
	local x0, z0 = turn(side, a0, r0)
	local x1, z1 = turn(side, a1, r1)
	flat(emit, layer, tone, y, math.min(x0, x1), math.min(z0, z1), math.max(x0, x1), math.max(z0, z1))
end

local tuck = 0

local function wall(
	emit: Emit,
	side: number,
	layer: number,
	tone: number,
	a0: number,
	a1: number,
	out: number,
	low: number,
	high: number
)
	if a1 - a0 < 0.004 then
		return
	end
	local ax, az = turn(side, a0, out - tuck)
	local bx, bz = turn(side, a1, out - tuck)
	emit(layer, tone, outward[side % 4 + 1], ax, low, az, bx, low, bz, bx, high, bz, ax, high, az)
end

local function ribbon(
	emit: Emit,
	side: number,
	across: boolean,
	layer: number,
	tone: number,
	y: number,
	a0: number,
	a1: number,
	r0: number,
	r1: number,
	marks: { number }
)
	local at, finish = if across then r0 else a0, if across then r1 else a1
	local function piece(from: number, to: number, kind: number, shade: number)
		if across then
			rect(emit, side, kind, shade, y, a0, a1, from, to)
		else
			rect(emit, side, kind, shade, y, from, to, r0, r1)
		end
	end
	for index = 1, #marks, 4 do
		local from, to = math.max(marks[index], at), math.min(marks[index + 1], finish)
		if to - from > 0.004 then
			piece(at, from, layer, tone)
			piece(from, to, marks[index + 2], marks[index + 3])
			at = to
		end
	end
	piece(at, finish, layer, tone)
end

local function mark(list: { number }, from: number, to: number, layer: number, tone: number)
	table.move({ from, to, layer, tone }, 1, 4, #list + 1, list)
end

local function gap(cell: Cell, side: number): number
	return cell.Half[side % 4 + 1] + cell.Walk[side % 4 + 1]
end

function Ground.Span(cell: Cell, side: number): (number, number)
	return gap(cell, side + 3) - cell.Size / 2, cell.Size / 2 - gap(cell, side + 1)
end

function Ground.Lot(cell: Cell): (number, number, number, number)
	local reach = cell.Size / 2
	return gap(cell, 3) - reach, gap(cell, 2) - reach, reach - gap(cell, 1), reach - gap(cell, 0)
end

function Ground.Room(cell: Cell): { number }
	local tower = assert(cell.Tower, "Only a tower lot has room around its tower")
	local x0, z0, x1, z1 = Ground.Lot(cell)
	return { z1 - tower[4], x1 - tower[2], tower[3] - z0, tower[1] - x0 }
end

local function line(cell: Cell, side: number): number
	return if side == 0
		then cell.Z
		elseif side == 1 then cell.X
		elseif side == 2 then cell.Z - 1
		else cell.X - 1
end

function Ground.Flow(cell: Cell, side: number): number
	if cell.Class[side + 1] == 3 then
		return -1
	end
	return (if line(cell, side) % 2 == 0 then 1 else -1) * (if side == 0 or side == 3 then 1 else -1)
end

function Ground.Pits(cell: Cell, side: number): { number }
	local list: { number } = {}
	local deck = cell.Kind == "Water" and cell.Open[side + 1]
	local bare = noise(line(cell, side), side % 2, cell.Seed + 51) > Ground.Planted[cell.District]
	if deck or bare or cell.Walk[side + 1] <= 0 then
		return list
	end
	local a0, a1 = Ground.Span(cell, side)
	local count = (a1 - a0 - 9) // 10.5
	local first = (a0 + a1 - count * 10.5) / 2
	for index = 0, count do
		local at = first + index * 10.5
		if not Ground.Driven(cell, side, at, 1.2) then
			table.insert(list, at)
		end
	end
	return list
end

local function wear(
	list: { number },
	cell: Cell,
	key: number,
	from: number,
	to: number,
	layer: number,
	fresh: number,
	old: number
)
	local span = (to - from - 4) / 2
	if span < 8 then
		return
	end
	for part = 0, 1 do
		local roll = noise(cell.X * 8 + key % 8, cell.Z * 64 + key // 8 * 2 + part, cell.Seed + 41)
		if roll < 0.3 then
			local length = 2 + roll * 14
			local slide = noise(cell.Z + part, cell.X * 64 + key, cell.Seed + 43)
			local start = from + 2 + part * span + (span - length) * slide
			mark(list, start, start + length, layer, if roll < 0.15 then fresh else old)
		end
	end
end

local function dashes(list: { number }, from: number, to: number)
	for index = math.ceil((from + 3) / 12), math.floor((to - 3) / 12) do
		mark(list, index * 12 - 1.5, index * 12 + 1.5, paint, 1)
	end
end

local function stripes(
	cell: Cell,
	side: number,
	index: number,
	band: Band,
	from: number,
	to: number,
	halt: number?
)
	local list: { number } = {}
	local kind = band[3]
	local stopped = halt and band[2] <= halts[cell.Class[side + 1]] + 0.001 and (kind == lane or kind == dash)
	if stopped and halt and halt < (from + to) / 2 then
		mark(list, halt - 0.2, halt + 0.2, paint, 1)
	end
	if kind == dash then
		dashes(list, from, to)
	elseif kind == lane then
		wear(list, cell, side + index * 8, from, to, asphalt, 2, 3)
	elseif kind == park then
		wear(list, cell, side + index * 8, from, to, asphalt, 4, 4)
	end
	if stopped and halt and halt >= (from + to) / 2 then
		mark(list, halt - 0.2, halt + 0.2, paint, 1)
	end
	return list
end

local function lanes(emit: Emit, cell: Cell, side: number, from: number, to: number, halt: number?)
	local class = cell.Class[side + 1]
	local reach = cell.Size / 2
	if to - from < 0.01 then
		return
	end
	if class == 1 then
		local list: { number } = {}
		wear(list, cell, side, from, to, asphalt, 2, 3)
		ribbon(emit, side, false, asphalt, 6, road, from, to, reach - cell.Half[side + 1], reach - 0.15, list)
		rect(emit, side, stone, 7, road, from, to, reach - 0.15, reach)
		return
	end
	local section = sections[if class == 4 and side == 3 then 5 else class]
	for index, band in section do
		local kind = band[3]
		local layer = if kind == solid then paint else asphalt
		local list = stripes(cell, side, index, band, from, to, halt)
		ribbon(emit, side, false, layer, band[4], road, from, to, reach - band[2], reach - band[1], list)
	end
end

local function crossing(emit: Emit, cell: Cell, side: number, from: number, to: number, cross: number)
	local class = cell.Class[side + 1]
	local reach, half = cell.Size / 2, cell.Half[side + 1]
	if to - from < 0.01 then
		return
	end
	if class == 1 then
		rect(emit, side, stone, 5, road, from, to, reach - half, reach)
		return
	end
	local list: { number } = {}
	if math.max(class, cross) < 3 then
		mark(list, from + 0.3, from + 0.55, paint, 1)
		mark(list, to - 0.55, to - 0.3, paint, 1)
		ribbon(emit, side, false, asphalt, 1, road, from, to, reach - half, reach, list)
		return
	end
	for index = (half - 1.2) // 1.2, 0, -1 do
		mark(list, reach - 0.9 - index * 1.2, reach - 0.3 - index * 1.2, paint, 1)
	end
	rect(emit, side, asphalt, 1, road, from, from + 0.4, reach - half, reach)
	rect(emit, side, asphalt, 1, road, to - 0.4, to, reach - half, reach)
	ribbon(emit, side, true, asphalt, 1, road, from + 0.4, to - 0.4, reach - half, reach, list)
end

local function carriage(emit: Emit, cell: Cell, side: number)
	local from, to = Ground.Span(cell, side)
	local class, reach = cell.Class[side + 1], cell.Size / 2
	local after, before = (side + 1) % 4, (side + 3) % 4
	local ahead, behind = cell.Class[after + 1], cell.Class[before + 1]
	local high, low = to, from
	local curls = ahead < 2 and cell.Beyond[after * 2 + 2] == 0
	local curled = behind < 2 and cell.Beyond[before * 2 + 1] == 0
	if class >= 2 and ahead < 2 and cell.Beyond[side * 2 + 1] >= 2 then
		local edge = reach - cell.Reach[side * 2 + 1]
		high = edge - cell.Stride[side * 2 + 1]
		if curls then
			rect(emit, side, asphalt, 1, road, high, edge, reach - cell.Half[side + 1], reach)
		else
			crossing(emit, cell, side, high, edge, cell.Beyond[side * 2 + 1])
		end
		rect(emit, side, asphalt, 1, road, edge, to, reach - cell.Half[side + 1], reach)
	end
	if class >= 2 and behind < 2 and cell.Beyond[side * 2 + 2] >= 2 then
		local edge = cell.Reach[side * 2 + 2] - reach
		low = edge + cell.Stride[side * 2 + 2]
		if curled then
			rect(emit, side, asphalt, 1, road, edge, low, reach - cell.Half[side + 1], reach)
		else
			crossing(emit, cell, side, edge, low, cell.Beyond[side * 2 + 2])
		end
		rect(emit, side, asphalt, 1, road, from, edge, reach - cell.Half[side + 1], reach)
	end
	local flow = Ground.Flow(cell, side)
	local met = if flow > 0
		then (if curls then 0 else math.max(ahead, cell.Beyond[side * 2 + 1]))
		else (if curled then 0 else math.max(behind, cell.Beyond[side * 2 + 2]))
	local halt: number? = nil
	if class >= 2 and met >= 2 then
		halt = if flow > 0 then high - 0.5 else low + 0.5
	end
	lanes(emit, cell, side, low, high, halt)
	crossing(emit, cell, side, to, to + cell.Walk[(side + 1) % 4 + 1], ahead)
	crossing(emit, cell, side, from - cell.Walk[(side + 3) % 4 + 1], from, behind)
end

local function pavement(emit: Emit, cell: Cell, side: number)
	local from, to = Ground.Span(cell, side)
	local width = cell.Walk[side + 1]
	local edge = cell.Size / 2 - cell.Half[side + 1]
	local pits: { number } = {}
	for _, at in Ground.Pits(cell, side) do
		mark(pits, at - 0.7, at + 0.7, green, 4)
	end
	local lip = if cell.Kind == "Water" then Ground.Rail else 0
	local function stretch(p: number, q: number)
		wall(emit, side, stone, 1, p, q, edge, road, 0)
		if width > 0 and q - p > 0.004 then
			rect(emit, side, stone, 1, 0, p, q, edge - 0.3, edge)
			ribbon(emit, side, false, walk, 4, 0, p, q, edge - 1.6, edge - 0.3, pits)
			rect(emit, side, walk, 1, 0, p, q, edge - width + lip, edge - 1.6)
		end
	end
	local at = from
	local drives = Ground.Drives(cell, side)
	for index = 1, #drives, 2 do
		local d0, d1 = drives[index], drives[index + 1]
		stretch(at, d0)
		if width > 0 then
			rect(emit, side, asphalt, 7, road, d0, d1, edge - width, edge)
			wall(emit, side + 1, stone, 1, -edge, width - edge, d0, road, 0)
			wall(emit, side + 3, stone, 1, edge - width, edge, -d1, road, 0)
			if cell.Landmark > 0 then
				wall(emit, side, stone, 1, d0, d1, edge - width, road, 0)
			end
		end
		at = d1
	end
	stretch(at, to)
	if width <= 0 then
		return
	end
	if cell.Class[(side + 1) % 4 + 1] == 1 then
		wall(emit, side + 1, stone, 1, -edge, width - edge, to, road, 0)
	end
	if cell.Class[(side + 3) % 4 + 1] == 1 then
		wall(emit, side + 3, stone, 1, edge - width, edge, -from, road, 0)
	end
end

local function corner(emit: Emit, cell: Cell, side: number)
	local after = (side + 1) % 4
	local half, width = cell.Half[side + 1], cell.Walk[side + 1]
	local halfAfter, widthAfter = cell.Half[after + 1], cell.Walk[after + 1]
	if half <= 0 or halfAfter <= 0 then
		return
	end
	local reach = cell.Size / 2
	local lanesOnly = cell.Class[side + 1] == 1 and cell.Class[after + 1] == 1
	rect(emit, side, asphalt, if lanesOnly then 6 else 1, road, reach - halfAfter, reach, reach - half, reach)
	if width <= 0 or widthAfter <= 0 then
		return
	end
	local a0, a1 = reach - halfAfter - widthAfter, reach - halfAfter
	local r0, r1 = reach - half - width, reach - half
	local along, out = (a0 + a1 - 0.9) / 2, (r0 + r1 - 0.9) / 2
	rect(emit, side, walk, 1, 0, a0, a1 - 0.9, r0, r1 - 0.9)
	ribbon(emit, side, true, walk, 1, 0, a1 - 0.9, a1 - 0.3, r0, r1 - 0.9, { out - 0.9, out + 0.9, walk, 5 })
	ribbon(
		emit,
		side,
		false,
		walk,
		1,
		0,
		a0,
		a1 - 0.9,
		r1 - 0.9,
		r1 - 0.3,
		{ along - 0.9, along + 0.9, walk, 5 }
	)
	rect(emit, side, walk, 1, 0, a1 - 0.9, a1 - 0.3, r1 - 0.9, r1 - 0.3)
	rect(emit, side, stone, 1, 0, a1 - 0.3, a1, r0, r1 - 0.3)
	rect(emit, side, stone, 1, 0, a0, a1, r1 - 0.3, r1)
	wall(emit, side, stone, 1, a0, a1, r1, road, 0)
	wall(emit, after, stone, 1, -r1, -r0, a1, road, 0)
end

local mixes = {
	{ 0, 0.15, 0.15, 0.55, 1 },
	{ 0.04, 0.25, 0.3, 0.55, 1 },
	{ 0.14, 0.4, 0.76, 0.76, 0.9 },
	{ 0.16, 0.42, 0.56, 0.9, 0.94 },
	{ 0.2, 0.3, 0.96, 1, 1 },
	{ 0, 0.5, 0.5, 0.8, 0.84 },
	{ 0, 0.55, 0.55, 0.85, 0.85 },
	{ 0.1, 0.5, 0.8, 0.86, 0.94 },
}
Ground.Planted = table.freeze({ 0.3, 0.42, 0.9, 0.25, 0.7, 0.15, 0, 0.5 })
Ground.Parked = table.freeze({ 0.3, 0.5, 0.75, 0.5, 0.6, 0.5, 0.25, 0.55 })

local function purpose(cell: Cell, slot: number, wide: number, deep: number): string
	local small, large = math.min(wide, deep), math.max(wide, deep)
	if small < 5 then
		return "Pave"
	end
	local roll = noise(cell.X, cell.Z * 4 + slot, cell.Seed + 57)
	local mix = mixes[cell.District]
	local parks = small >= stall + aisle
	if small >= 17 and large >= 30 and roll < mix[1] then
		return "Court"
	elseif parks and roll < mix[2] then
		return "Parking"
	elseif roll < mix[3] then
		return "Garden"
	elseif roll < mix[4] then
		return "Pave"
	end
	return if roll < mix[5] or small > 12 then "Terrace" else "Service"
end

function Ground.Yards(cell: Cell): { Yard }
	local yards: { Yard } = {}
	local tower = cell.Tower
	if not tower then
		return yards
	end
	local front = cell.Front
	local function frame(x0: number, z0: number, x1: number, z1: number): (number, number, number, number)
		local pa, pr = turn(4 - front, x0, z0)
		local qa, qr = turn(4 - front, x1, z1)
		return math.min(pa, qa), math.min(pr, qr), math.max(pa, qa), math.max(pr, qr)
	end
	local la0, lr0, la1, lr1 = frame(Ground.Lot(cell))
	local ta0, tr0, ta1 = frame(tower[1], tower[3], tower[2], tower[4])
	local function add(slot: number, a0: number, a1: number, r0: number, r1: number)
		if a1 - a0 > 0.05 and r1 - r0 > 0.05 then
			table.insert(yards, {
				Use = purpose(cell, slot, a1 - a0, r1 - r0),
				Side = front,
				A0 = a0,
				A1 = a1,
				R0 = r0,
				R1 = r1,
				Edge = if slot == 0 then 0 elseif slot == 1 then 1 else 3,
				T0 = if slot == 0 then ta0 else r0,
				T1 = if slot == 0 then ta1 else r1,
			})
		end
	end
	add(0, la0, la1, lr0, tr0)
	add(1, la0, ta0, tr0, lr1)
	add(2, ta1, la1, tr0, lr1)
	for _, yard in yards do
		local driven = yard.Use == "Parking" or yard.Use == "Service"
		if driven and not Ground.Entry(cell, yard) then
			yard.Use = if yard.Use == "Parking" then "Garden" else "Pave"
		end
	end
	return yards
end

local function bays(yard: Yard): (boolean, number, number, number, number, number, number)
	local across = yard.R1 - yard.R0 > yard.A1 - yard.A0
	local from, to = if across then yard.R0 else yard.A0, if across then yard.R1 else yard.A1
	local low, high = if across then yard.A0 else yard.R0, if across then yard.A1 else yard.R1
	local count = (high - low) // (stall * 2 + aisle)
	local width = if count > 0 then (high - low) / count - stall * 2 else high - low - stall
	return across, from, to, low, high, count, width
end

local function ranks(yard: Yard): { number }
	local _, _, _, low, high, count, width = bays(yard)
	local list = { low, low + stall, -1 }
	local at = low + stall
	for index = 1, count do
		at += width
		table.move({ at, at + stall, if index == count then 1 else 0 }, 1, 3, #list + 1, list)
		at += stall
		if index < count then
			table.move({ at, at + stall, 0 }, 1, 3, #list + 1, list)
			at += stall
		end
	end
	list[#list - 1] = if count > 0 then high else list[#list - 1]
	return list
end

local reaches = { [0] = { 2, 3, 1 }, [1] = { 0, 3 }, [3] = { 0, 1 } }

function Ground.Entry(cell: Cell, yard: Yard): (number?, number, number)
	if yard.Use ~= "Parking" and yard.Use ~= "Service" then
		return nil, 0, 0
	end
	local across, from, to, low, _, _, width = bays(yard)
	local best: number?, score = nil, math.huge
	for _, edge in reaches[yard.Edge] do
		local class = cell.Class[(yard.Side + edge) % 4 + 1]
		local rating = class * 2 + (if (edge % 2 == 0) == across then 0 else 1)
		if class >= 1 and rating < score then
			best, score = edge, rating
		end
	end
	if not best then
		return nil, 0, 0
	end
	local a, b = if best % 2 == 0 then yard.A0 else yard.R0, if best % 2 == 0 then yard.A1 else yard.R1
	if cell.Walk[(yard.Side + best) % 4 + 1] <= 0 then
		return best, a, b
	end
	local wide = if yard.Use == "Parking" then drive else math.min(4.5, b - a)
	local middle = (from + to) / 2
	if yard.Use ~= "Parking" then
		middle = (a + b) / 2
	elseif (best % 2 == 0) == across then
		middle = low + stall + width / 2
	end
	return best, middle - wide / 2, middle + wide / 2
end

local function openings(cell: Cell, side: number, kind: number?): { number }
	local list: { number } = {}
	if cell.Landmark == 0 or cell.Walk[side + 1] <= 0 then
		return list
	end
	local size, reach = cell.Size, cell.Size / 2
	local ox, oz = cell.Spot[1] * size + reach, cell.Spot[2] * size + reach
	local edge = reach - cell.Half[side + 1]
	local inner = edge - cell.Walk[side + 1]
	local from, to = Ground.Span(cell, side)
	local drives = Landmarks.Shape(cell.Landmark).Drives
	for at = 1, #drives, 5 do
		local style = drives[at + 4]
		if kind and style ~= kind then
			continue
		end
		local pa, pr = turn(4 - side, drives[at] - ox, drives[at + 1] - oz)
		local qa, qr = turn(4 - side, drives[at + 2] - ox, drives[at + 3] - oz)
		local a0, a1 = math.max(math.min(pa, qa), from), math.min(math.max(pa, qa), to)
		local depth = if style == Landmarks.Vehicle then edge else inner + Ground.Rail
		if math.min(pr, qr) <= inner + 0.01 and math.max(pr, qr) >= depth - 0.01 and a1 - a0 > 0.5 then
			local slot = #list + 1
			while slot > 1 and list[slot - 3] > a0 do
				slot -= 3
			end
			table.insert(list, slot, style)
			table.insert(list, slot, a1)
			table.insert(list, slot, a0)
		end
	end
	return list
end

function Ground.Gaps(cell: Cell, side: number): { number }
	local list = openings(cell, side, nil)
	local dock, middle, breadth = Ground.Pier(cell)
	if dock == side then
		table.move({ middle - breadth / 2, middle + breadth / 2, 0 }, 1, 3, #list + 1, list)
	end
	return list
end

local function gates(cell: Cell, side: number): { number }
	local list: { number } = {}
	if cell.Walk[side + 1] <= 0 then
		return list
	end
	local middle = (if side % 2 == 0 then cell.X else cell.Z) * cell.Size
	local sign = if side == 1 or side == 2 then -1 else 1
	for _, gate in Ground.Gates[side + 1] do
		local at = (gate - middle) * sign
		if math.abs(at) < cell.Size / 2 then
			table.move({ at - Ground.Gate / 2, at + Ground.Gate / 2 }, 1, 2, #list + 1, list)
		end
	end
	return list
end

function Ground.Drives(cell: Cell, side: number): { number }
	if cell.Clear then
		return gates(cell, side)
	end
	local list: { number } = {}
	if cell.Landmark > 0 then
		local found = openings(cell, side, Landmarks.Vehicle)
		for at = 1, #found, 3 do
			table.move(found, at, at + 1, #list + 1, list)
		end
		return list
	end
	for _, yard in Ground.Yards(cell) do
		local edge, a, b = Ground.Entry(cell, yard)
		if edge and (yard.Side + edge) % 4 == side then
			local from, to =
				if edge == 0 or edge == 3 then a else -b, if edge == 0 or edge == 3 then b else -a
			local at = #list + 1
			while at > 1 and list[at - 2] > from do
				at -= 2
			end
			table.insert(list, at, to)
			table.insert(list, at, from)
		end
	end
	return list
end

function Ground.Driven(cell: Cell, side: number, at: number, margin: number): boolean
	local drives = Ground.Drives(cell, side)
	for index = 1, #drives, 2 do
		if at > drives[index] - margin and at < drives[index + 1] + margin then
			return true
		end
	end
	return false
end

local function sunk(emit: Emit, cell: Cell, yard: Yard)
	local side = yard.Side
	local entry, e0, e1 = Ground.Entry(cell, yard)
	local function fence(edge: number, frame: number, p: number, q: number, out: number, flip: number)
		if entry == edge then
			local g0, g1 = if flip > 0 then e0 else -e1, if flip > 0 then e1 else -e0
			wall(emit, frame, stone, 1, p, g0, out, road, 0)
			wall(emit, frame, stone, 1, g1, q, out, road, 0)
		else
			wall(emit, frame, stone, 1, p, q, out, road, 0)
		end
	end
	fence(2, side, yard.A0, yard.A1, yard.R0, 1)
	fence(0, side + 2, -yard.A1, -yard.A0, -yard.R1, -1)
	fence(1, side + 3, yard.R0, yard.R1, -yard.A1, 1)
	fence(3, side + 1, -yard.R1, -yard.R0, yard.A0, -1)
end

local fills: { [string]: (emit: Emit, cell: Cell, yard: Yard) -> () } = {}

function fills.Pave(emit, _cell, yard)
	rect(emit, yard.Side, stone, 3, 0, yard.A0, yard.A1, yard.R0, yard.R1)
end

function fills.Service(emit, cell, yard)
	local across = yard.R1 - yard.R0 > yard.A1 - yard.A0
	local list: { number } = {}
	local from = if across then yard.R0 else yard.A0
	mark(list, from, from + 2.5, stone, 5)
	ribbon(emit, yard.Side, across, asphalt, 7, road, yard.A0, yard.A1, yard.R0, yard.R1, list)
	sunk(emit, cell, yard)
end

local function gate(cell: Cell, yard: Yard, rank: number): (boolean, number)
	local across = yard.R1 - yard.R0 > yard.A1 - yard.A0
	local entry, e0, e1 = Ground.Entry(cell, yard)
	local edge = if rank < 0
		then (if across then 3 else 2)
		elseif rank > 0 then (if across then 1 else 0)
		else -1
	return entry == edge, (e0 + e1) / 2
end

function Ground.Stalls(cell: Cell, yard: Yard): { number }
	local across, from, to = bays(yard)
	local count = (to - from - 1) // bay
	local first = (from + to - count * bay) / 2
	local list: { number } = {}
	local rows = ranks(yard)
	for at = 1, #rows, 3 do
		local open, middle = gate(cell, yard, rows[at + 2])
		local centre = (rows[at] + rows[at + 1]) / 2
		for index = 0, count - 1 do
			local along = first + (index + 0.5) * bay
			if not open or math.abs(along - middle) > drive / 2 + bay / 2 then
				if across then
					table.move({ centre, along, 1 }, 1, 3, #list + 1, list)
				else
					table.move({ along, centre, 0 }, 1, 3, #list + 1, list)
				end
			end
		end
	end
	return list
end

function fills.Parking(emit, cell, yard)
	local across, from, to = bays(yard)
	local count = (to - from - 1) // bay
	local first = (from + to - count * bay) / 2
	local function strip(p: number, q: number, marks: { number }, tone: number)
		if across then
			ribbon(emit, yard.Side, true, asphalt, tone, road, p, q, yard.R0, yard.R1, marks)
		else
			ribbon(emit, yard.Side, false, asphalt, tone, road, yard.A0, yard.A1, p, q, marks)
		end
	end
	local rows = ranks(yard)
	local last = rows[1]
	for at = 1, #rows, 3 do
		local open, middle = gate(cell, yard, rows[at + 2])
		local list: { number } = {}
		for index = 0, count do
			local along = first + index * bay
			if not open or math.abs(along - middle) > drive / 2 + 0.1 then
				mark(list, along - 0.08, along + 0.08, paint, 1)
			end
		end
		strip(last, rows[at], {}, 7)
		strip(rows[at], rows[at + 1], list, 2)
		last = rows[at + 1]
	end
	strip(last, if across then yard.A1 else yard.R1, {}, 7)
	sunk(emit, cell, yard)
end

function Ground.Parking(class: number, side: number): number?
	local section: { Band } = sections[if class == 4 and side == 3 then 5 else class] or {}
	for _, band in section do
		if band[3] == park then
			return (band[1] + band[2]) / 2
		end
	end
	return nil
end

function fills.Garden(emit, cell, yard)
	local across = yard.R1 - yard.R0 <= yard.A1 - yard.A0
	local from, to = if across then yard.R0 else yard.A0, if across then yard.R1 else yard.A1
	local list: { number } = {}
	local middle = (from + to) / 2
	if to - from > 6 then
		mark(list, middle - 0.9, middle + 0.9, stone, 6)
	end
	local tone = if noise(cell.X, cell.Z, cell.Seed + 59) < 0.5 then 1 else 3
	ribbon(emit, yard.Side, across, green, tone, 0, yard.A0, yard.A1, yard.R0, yard.R1, list)
end

function fills.Terrace(emit, cell, yard)
	local across = yard.R1 - yard.R0 > yard.A1 - yard.A0
	local from, to = if across then yard.R0 else yard.A0, if across then yard.R1 else yard.A1
	local list: { number } = {}
	local brick = noise(cell.Z, cell.X, cell.Seed + 61) < 0.4
	for index = 0, (to - from - 2.6) // 4.5 do
		mark(list, from + 2 + index * 4.5, from + 2.5 + index * 4.5, stone, if brick then 9 else 8)
	end
	ribbon(emit, yard.Side, across, stone, 2, 0, yard.A0, yard.A1, yard.R0, yard.R1, list)
end

function Ground.Court(yard: Yard): (boolean, number, number, number, number)
	local across = yard.R1 - yard.R0 > yard.A1 - yard.A0
	local from, to = if across then yard.R0 else yard.A0, if across then yard.R1 else yard.A1
	local low, high = if across then yard.A0 else yard.R0, if across then yard.A1 else yard.R1
	local long, short = math.min(28, to - from - 2), math.min(15, high - low - 2)
	local p0, q0 = (from + to - long) / 2, (low + high - short) / 2
	return across, p0, p0 + long, q0, q0 + short
end

function fills.Court(emit, _cell, yard)
	local across, p0, p1, q0, q1 = Ground.Court(yard)
	local from, to = if across then yard.R0 else yard.A0, if across then yard.R1 else yard.A1
	local low, high = if across then yard.A0 else yard.R0, if across then yard.A1 else yard.R1
	local function box(layer: number, tone: number, pa: number, pb: number, qa: number, qb: number)
		if across then
			rect(emit, yard.Side, layer, tone, 0, qa, qb, pa, pb)
		else
			rect(emit, yard.Side, layer, tone, 0, pa, pb, qa, qb)
		end
	end
	box(stone, 3, from, p0, low, high)
	box(stone, 3, p1, to, low, high)
	box(stone, 3, p0, p1, low, q0)
	box(stone, 3, p0, p1, q1, high)
	box(paint, 1, p0, p1, q0, q0 + 0.1)
	box(paint, 1, p0, p1, q1 - 0.1, q1)
	box(paint, 1, p0, p0 + 0.1, q0 + 0.1, q1 - 0.1)
	box(paint, 1, p1 - 0.1, p1, q0 + 0.1, q1 - 0.1)
	local middle = (p0 + p1) / 2
	local list: { number } = {}
	mark(list, p0 + 0.1, p0 + 5.8, asphalt, 11)
	mark(list, middle - 0.06, middle + 0.06, paint, 1)
	mark(list, p1 - 5.8, p1 - 0.1, asphalt, 11)
	if across then
		ribbon(emit, yard.Side, true, asphalt, 10, 0, q0 + 0.1, q1 - 0.1, p0 + 0.1, p1 - 0.1, list)
	else
		ribbon(emit, yard.Side, false, asphalt, 10, 0, p0 + 0.1, p1 - 0.1, q0 + 0.1, q1 - 0.1, list)
	end
end

function Ground.Grid(cell: Cell): (number, number, number, number, number, number)
	local x0, z0, x1, z1 = Ground.Lot(cell)
	local columns = math.clamp(math.round((x1 - x0) / 3), 1, 60)
	local rows = math.clamp(math.round((z1 - z0) / 3), 1, 60)
	return x0, z0, columns, rows, (x1 - x0) / columns, (z1 - z0) / rows
end

local lawn, shade, mown, path, water, sand, bloom = 81, 82, 83, 70, 97, 86, 85
local parks: { Pick } = {
	function(di, dk, _ring, _i, _columns, _rows, _k, spine)
		if spine then
			return path
		end
		return if di <= 2 and dk <= 2 then bloom else shade
	end,
	function(_di, _dk, ring, _i, _columns, _rows, _k, spine)
		if ring == 3 or (spine and ring < 3) then
			return path
		end
		return if ring > 3 then mown else shade
	end,
	function(di, dk, _ring, _i, columns, rows, _k, spine)
		local oval = (di / (columns * 0.26)) ^ 2 + (dk / (rows * 0.2)) ^ 2
		if oval < 1 then
			return water
		end
		if oval < 1.6 then
			return sand
		end
		return if oval < 2.5 or spine then path else shade
	end,
	function(di, dk, _ring, i, columns, rows, _k, spine)
		local wide, deep = columns * 0.28 // 1, rows * 0.2 // 1
		if di <= wide and dk <= deep then
			return if i % 2 == 0 then mown else lawn
		end
		local border = (di == wide + 1 and dk <= deep + 1) or (dk == deep + 1 and di <= wide + 1)
		return if border or spine then path else shade
	end,
	function(_di, _dk, _ring, _i, _columns, _rows, _k, spine)
		return if spine then path else shade
	end,
}
local squares: { Pick } = {
	function(di, dk, _ring, _i, _columns, _rows, k)
		if di <= 1 and dk <= 1 then
			return water
		end
		if di <= 2 and dk <= 2 then
			return 65
		end
		return if k % 5 == 0 then 72 else 66
	end,
	function(di, dk, ring)
		return if ring >= 2 and di >= 2 and dk >= 2 then lawn else 73
	end,
	function(di)
		return if di % 4 == 2 then 72 elseif di == 0 then 73 else 66
	end,
}

function Ground.Style(cell: Cell): number
	local count = if cell.Kind == "Park" then #parks else #squares
	return math.floor(noise(cell.X, cell.Z, cell.Seed + 63) * count) + 1
end

function Ground.Middle(cell: Cell): (number, number)
	local x0, z0, columns, rows, sx, sz = Ground.Grid(cell)
	return math.clamp(math.floor(-x0 / sx), 0, columns - 1), math.clamp(math.floor(-z0 / sz), 0, rows - 1)
end

function Ground.Tiles(cell: Cell): (i: number, k: number) -> number
	if cell.Clear then
		return function()
			return mown
		end
	end
	local _, _, columns, rows = Ground.Grid(cell)
	local mi, mk = Ground.Middle(cell)
	local pick = (if cell.Kind == "Park" then parks else squares)[Ground.Style(cell)]
	local arms, count = { false, false, false, false }, 0
	for side = 0, 3 do
		local x = if side == 3 then cell.X - 1 else cell.X
		local z = if side == 2 then cell.Z - 1 else cell.Z
		arms[side + 1] = cell.Class[side + 1] > 0 or noise(x * 2 + side % 2, z, cell.Seed + 65) < 0.6
		count += if arms[side + 1] then 1 else 0
	end
	local south, east, north, west =
		arms[1] or count < 2, arms[2] or count < 2, arms[3] or count < 2, arms[4] or count < 2
	return function(i, k)
		local ring = math.min(i, k, columns - 1 - i, rows - 1 - k)
		local upright = i == mi and ((k <= mk and north) or (k >= mk and south))
		local level = k == mk and ((i <= mi and west) or (i >= mi and east))
		return pick(math.abs(i - mi), math.abs(k - mk), ring, i, columns, rows, k, upright or level)
	end
end

local function mosaic(emit: Emit, cell: Cell, y: number)
	local x0, z0, columns, rows, sx, sz = Ground.Grid(cell)
	local pick = Ground.Tiles(cell)
	local open: { [number]: number } = {}
	for k = 0, rows do
		local seen: { [number]: boolean } = {}
		local start, code = 0, if k < rows then pick(0, k) else -1
		for i = 1, if k < rows then columns else 0 do
			local here = if i < columns then pick(i, k) else -1
			if here ~= code then
				local key = (start * 64 + i) * 256 + code
				seen[key] = true
				open[key] = open[key] or k
				start, code = i, here
			end
		end
		for key, first in open do
			if not seen[key] then
				local span, tint = key // 256, key % 256
				flat(
					emit,
					tint // 16,
					tint % 16,
					y,
					x0 + span // 64 * sx,
					z0 + first * sz,
					x0 + span % 64 * sx,
					z0 + k * sz
				)
				open[key] = nil
			end
		end
	end
end

local function daub(
	pieces: { number },
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	layer: number,
	tone: number
): { number }
	local out: { number } = {}
	local function keep(a: number, b: number, c: number, d: number, kind: number, hue: number)
		if c - a > 0.01 and d - b > 0.01 then
			table.move({ a, b, c, d, kind, hue }, 1, 6, #out + 1, out)
		end
	end
	for at = 1, #pieces, 6 do
		local a, b, c, d = pieces[at], pieces[at + 1], pieces[at + 2], pieces[at + 3]
		local kind, hue = pieces[at + 4], pieces[at + 5]
		if x0 >= c or x1 <= a or z0 >= d or z1 <= b then
			keep(a, b, c, d, kind, hue)
			continue
		end
		local low, high = math.max(b, z0), math.min(d, z1)
		keep(a, b, c, low, kind, hue)
		keep(a, high, c, d, kind, hue)
		keep(a, low, math.max(a, x0), high, kind, hue)
		keep(math.min(c, x1), low, c, high, kind, hue)
	end
	keep(x0, z0, x1, z1, layer, tone)
	return out
end

local pieces: { [string]: { number } } = {}

local function painted(cell: Cell, near: boolean): { number }
	local key = `{cell.Landmark}:{cell.Spot[1]}:{cell.Spot[2]}:{if near then 1 else 0}`
	local found = pieces[key]
	if found then
		return found
	end
	local size = cell.Size
	local ox, oz = cell.Spot[1] * size + size / 2, cell.Spot[2] * size + size / 2
	local lx0, lz0, lx1, lz1 = Ground.Lot(cell)
	local shape = Landmarks.Shape(cell.Landmark)
	local flats, holes = shape.Flats, shape.Holes
	local out: { number } = {}
	local function lay(ax: number, az: number, bx: number, bz: number, layer: number, tone: number)
		local x0, z0 = math.max(ax - ox, lx0), math.max(az - oz, lz0)
		local x1, z1 = math.min(bx - ox, lx1), math.min(bz - oz, lz1)
		if x1 - x0 > 0.01 and z1 - z0 > 0.01 then
			out = daub(out, x0, z0, x1, z1, layer, tone)
		end
	end
	for at = 1, #flats, 7 do
		local detail = flats[at + 6]
		if detail == 0 or (detail == 1) == near then
			lay(flats[at], flats[at + 1], flats[at + 2], flats[at + 3], flats[at + 4], flats[at + 5])
		end
	end
	if near then
		for at = 1, #holes, 4 do
			lay(holes[at], holes[at + 1], holes[at + 2], holes[at + 3], 0, 0)
		end
	end
	pieces[key] = out
	return out
end

local function landmark(emit: Emit, cell: Cell, y: number)
	local flats = painted(cell, y >= 0)
	for at = 1, #flats, 6 do
		if flats[at + 4] > 0 then
			flat(
				emit,
				flats[at + 4],
				flats[at + 5],
				y,
				flats[at],
				flats[at + 1],
				flats[at + 2],
				flats[at + 3]
			)
		end
	end
end

local works: Piece? = nil
local tag, owner, sink = 0, 0, 0

local relay: Emit = function(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
	(works :: Piece)(
		layer,
		tone,
		normal,
		ax,
		ay - sink,
		az,
		bx,
		by - sink,
		bz,
		cx,
		cy - sink,
		cz,
		dx,
		dy - sink,
		dz,
		tag,
		owner
	)
end

local function structure(cell: Cell, near: boolean)
	local size, reach = cell.Size, cell.Size / 2
	local column, row = cell.Spot[1], cell.Spot[2]
	local ox, oz = column * size + reach, row * size + reach
	local lx0, lz0, lx1, lz1 = Ground.Lot(cell)
	local quads = Landmarks.Shape(cell.Landmark).Quads
	local corners = table.create(12, 0)
	for _, at in Landmarks.Bucket(cell.Landmark, column, row, size) do
		local detail = quads[at + 15]
		if detail ~= 0 and (detail == 1) ~= near then
			continue
		end
		local low = math.huge
		for k = 0, 3 do
			local x, y, z = quads[at + k * 3], quads[at + k * 3 + 1], quads[at + k * 3 + 2]
			corners[k * 3 + 1], corners[k * 3 + 2], corners[k * 3 + 3] = x - ox, y, z - oz
			low = math.min(low, y)
		end
		local aloft = low >= 5.5
		tag = quads[at + 16]
		Hull.Clip(
			relay,
			tuck,
			quads[at + 13],
			quads[at + 14],
			quads[at + 12],
			corners,
			if aloft then -reach else lx0,
			if aloft then -reach else lz0,
			if aloft then reach else lx1,
			if aloft then reach else lz1
		)
	end
end

local function settle(out: { number }, cell: Cell)
	local size, reach = cell.Size, cell.Size / 2
	local ox, oz = cell.Spot[1] * size + reach, cell.Spot[2] * size + reach
	local lx0, lz0, lx1, lz1 = Ground.Lot(cell)
	local solids = Landmarks.Shape(cell.Landmark).Solids
	for at = 1, #solids, 9 do
		local ax, ay, az = solids[at] - ox, solids[at + 1], solids[at + 2] - oz
		local bx, by, bz = solids[at + 3] - ox, solids[at + 4], solids[at + 5] - oz
		local width, thick, piece = solids[at + 6], solids[at + 7], solids[at + 8]
		local square = ay == by and (ax == bx or az == bz)
		if not square then
			local mx, mz = (ax + bx) / 2, (az + bz) / 2
			if mx >= -reach and mx < reach and mz >= -reach and mz < reach then
				table.move({ ax, ay, az, bx, by, bz, width, thick, piece, 0 }, 1, 10, #out + 1, out)
			end
			continue
		end
		local alongX = az == bz
		local x0 = if alongX then math.min(ax, bx) else ax - width / 2
		local x1 = if alongX then math.max(ax, bx) else ax + width / 2
		local z0 = if alongX then az - width / 2 else math.min(az, bz)
		local z1 = if alongX then az + width / 2 else math.max(az, bz)
		local aloft = ay - thick >= 5.5
		x0, z0 = math.max(x0, if aloft then -reach else lx0), math.max(z0, if aloft then -reach else lz0)
		x1, z1 = math.min(x1, if aloft then reach else lx1), math.min(z1, if aloft then reach else lz1)
		if x1 - x0 > 0.05 and z1 - z0 > 0.05 then
			local mx = (x0 + x1) / 2
			table.move({ mx, ay, z0, mx, ay, z1, x1 - x0, thick, piece, 0 }, 1, 10, #out + 1, out)
		end
	end
end

local function estate(emit: Emit, cell: Cell)
	local tower = cell.Tower
	if cell.Landmark > 0 and cell.Kind == "Plaza" then
		landmark(emit, cell, 0)
	elseif cell.Kind == "Park" or cell.Kind == "Plaza" then
		mosaic(emit, cell, 0)
	elseif tower then
		flat(emit, stone, 5, 0, tower[1], tower[3], tower[2], tower[4])
		for _, yard in Ground.Yards(cell) do
			fills[yard.Use](emit, cell, yard)
		end
	end
end

local function bend(emit: Emit, cell: Cell, side: number, near: boolean)
	local after = (side + 1) % 4
	local reach, rail, brim = cell.Size / 2, Ground.Rail, Ground.Brim
	local a, r = reach - cell.Reach[2 * side + 1], reach - cell.Reach[2 * after + 2]
	local wide, deep = cell.Stride[2 * side + 1], cell.Stride[2 * after + 2]
	if a >= reach or r >= reach or wide <= 0 or deep <= 0 then
		return
	end
	local deck = if near then 0 else -0.04
	rect(emit, side, asphalt, 1, if near then road else Ground.Under, a, reach, r, reach)
	rect(emit, side, walk, 1, deck, a - wide + rail, a, r - deep + rail, reach)
	rect(emit, side, walk, 1, deck, a, reach, r - deep + rail, r)
	wall(emit, side + 2, stone, 3, -reach, wide - a, deep - r, Ground.Bed, brim)
	wall(emit, side + 3, stone, 3, r - deep, reach, wide - a, Ground.Bed, brim)
	if near then
		wall(emit, side, stone, 1, a, reach, r, road, 0)
		wall(emit, side + 1, stone, 1, -reach, -r, a, road, 0)
		rect(emit, side, stone, 3, brim, a - wide, a - wide + rail, r - deep, reach)
		rect(emit, side, stone, 3, brim, a - wide + rail, reach, r - deep, r - deep + rail)
		wall(emit, side, stone, 3, a - wide + rail, reach, r - deep + rail, 0, brim)
		wall(emit, side + 1, stone, 3, -reach, deep - r - rail, a - wide + rail, 0, brim)
	end
end

local function box(
	emit: Emit,
	side: number,
	layer: number,
	tone: number,
	a0: number,
	a1: number,
	r0: number,
	r1: number,
	low: number,
	high: number,
	shut: boolean
)
	wall(emit, side, layer, tone, a0, a1, r1, low, high)
	wall(emit, side + 2, layer, tone, -a1, -a0, -r0, low, high)
	wall(emit, side + 1, layer, tone, -r1, -r0, a1, low, high)
	wall(emit, side + 3, layer, tone, r0, r1, -a0, low, high)
	if shut then
		rect(emit, side, layer, tone, high - tuck, a0, a1, r0, r1)
	end
end

local function soffit(
	emit: Emit,
	side: number,
	layer: number,
	tone: number,
	y: number,
	a0: number,
	a1: number,
	r0: number,
	r1: number
)
	local x0, z0 = turn(side, a0, r0)
	local x1, z1 = turn(side, a1, r1)
	local lx, lz, hx, hz = math.min(x0, x1), math.min(z0, z1), math.max(x0, x1), math.max(z0, z1)
	emit(layer, tone, 6, lx, y, lz, hx, y, lz, hx, y, hz, lx, y, hz)
end

local tall, sag, moor = 58, 9, 1.4

local function hang(u: number, length: number, size: number): number
	local first, last = size * 1.5, length - size * 1.5
	if u < first then
		return moor + (tall - moor) * (u / first) ^ 1.5
	elseif u > last then
		return moor + (tall - moor) * ((length - u) / first) ^ 1.5
	end
	local middle, half = length / 2, (last - first) / 2
	return sag + (tall - sag) * ((u - middle) / half) ^ 2
end

local function cable(
	emit: Emit,
	cell: Cell,
	side: number,
	near: boolean,
	axis: number,
	index: number,
	count: number
)
	local reach, size = cell.Size / 2, cell.Size
	local length = count * size
	local steel, tone = Ground.Smooth, 5
	local step = size / 12
	local function level(along: number): number
		local across = if side == 0 then along + reach else reach - along
		return hang((index - 1) * size + across, length, size)
	end
	local from, to = Ground.Span(cell, side)
	local strand = tag
	tag = 0
	for _, tip in { from, to } do
		if math.abs(tip) < reach - 0.01 then
			local low, high =
				math.min(tip, tip - 2.4 * math.sign(tip)), math.max(tip, tip - 2.4 * math.sign(tip))
			box(emit, side, stone, 6, low, high, axis - 1.2, axis + 1.2, 0, level(tip) + 0.6, true)
		end
	end
	tag = strand
	for piece = 0, 11 do
		local a0, a1 = math.max(from, -reach + piece * step), math.min(to, -reach + (piece + 1) * step)
		if a1 - a0 < 0.5 then
			continue
		end
		local h0, h1 = level(a0) - tuck, level(a1) - tuck
		local w, drop = 0.35 - tuck, 0.7 - 2 * tuck
		local x0, z0 = turn(side, a0, axis - w)
		local x1, z1 = turn(side, a1, axis + w)
		local px, pz = turn(side, a0, axis + w)
		local qx, qz = turn(side, a1, axis - w)
		emit(steel, tone, 5, x0, h0, z0, px, h0, pz, x1, h1, z1, qx, h1, qz)
		local ax, az = turn(side + 2, -a1, w - axis)
		local bx, bz = turn(side + 2, -a0, w - axis)
		emit(
			steel,
			tone,
			outward[(side + 2) % 4 + 1],
			ax,
			h1 - drop,
			az,
			bx,
			h0 - drop,
			bz,
			bx,
			h0,
			bz,
			ax,
			h1,
			az
		)
		if near then
			local cx, cz = turn(side, a0, axis + 0.35)
			local dx, dz = turn(side, a1, axis + 0.35)
			emit(
				steel,
				tone,
				outward[side % 4 + 1],
				cx,
				h0 - 0.7,
				cz,
				dx,
				h1 - 0.7,
				dz,
				dx,
				h1,
				dz,
				cx,
				h0,
				cz
			)
			local at = (a0 + a1) / 2
			local top = level(at) - 0.7
			if top > Ground.Brim + 0.6 then
				wall(emit, side, steel, tone, at - 0.08, at + 0.08, axis, Ground.Brim, top)
				wall(emit, side + 2, steel, tone, -at - 0.08, -at + 0.08, -axis, Ground.Brim, top)
			end
		end
	end
end

local function member(
	emit: Emit,
	side: number,
	a0: number,
	y0: number,
	o0: number,
	a1: number,
	y1: number,
	o1: number,
	wide: number,
	deep: number,
	tone: number
)
	local x0, z0 = turn(side, a0, o0)
	local x1, z1 = turn(side, a1, o1)
	Hull.Beam(emit, x0, y0, z0, x1, y1, z1, wide, deep, Ground.Smooth, tone, true)
end

local function shared(cell: Cell, side: number): (number, number)
	local reach = cell.Size / 2
	local from, to = Ground.Span(cell, side)
	local start = if side == 0 then cell.Reach[2] + cell.Stride[2] else cell.Reach[6] + cell.Stride[6]
	local finish = if side == 0 then cell.Reach[1] + cell.Stride[1] else cell.Reach[5] + cell.Stride[5]
	return math.max(from, start - reach), math.min(to, reach - finish)
end

local function truss(emit: Emit, cell: Cell, side: number, near: boolean, axis: number)
	local reach = cell.Size / 2
	local steel, tone, top = Ground.Smooth, 6, 15
	local from, to = shared(cell, side)
	local points: { number } = {}
	for post = 0, 7 do
		local at = 6 - reach + post * 12
		if at >= from + 4 and at <= to - 4 then
			table.insert(points, at)
		end
	end
	if #points == 0 then
		return
	end
	local first = if from > 0.01 - reach then points[1] else from
	local last = if to < reach - 0.01 then points[#points] else to
	local head = if first > from then first - 0.6 else first
	local tail = if last < to then last + 0.6 else last
	local frame = if side == 0 then 8 else 10
	tag = frame
	box(emit, side, steel, tone, head, tail, axis - 0.5, axis + 0.5, top, top + 1.2, true)
	box(emit, side, steel, tone, from, to, axis - 0.45, axis + 0.45, 0, 1.1, true)
	if near then
		soffit(emit, side, steel, tone, top, head, tail, axis - 0.5, axis + 0.5)
	end
	for index, at in points do
		if not (near or index % 2 == 1) then
			continue
		end
		tag = frame
		box(emit, side, steel, tone, at - 0.35, at + 0.35, axis - 0.35, axis + 0.35, 1.1, top, false)
		tag = frame + 1
		box(emit, side, steel, tone, at - 0.35, at + 0.35, axis + 0.5, reach, top + 0.1, top + 1, true)
		if near then
			soffit(emit, side, steel, tone, top + 0.1, at - 0.35, at + 0.35, axis + 0.5, reach)
		end
	end
	if not near then
		return
	end
	tag = frame
	if first > from then
		member(emit, side, from + 0.7, 1.6, axis, first, top + 0.6, axis, 0.9, 1.1, tone)
	end
	if last < to then
		member(emit, side, to - 0.7, 1.6, axis, last, top + 0.6, axis, 0.9, 1.1, tone)
	end
	local flip = if side == 0 then 0 else 1
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		if a < first or b > last then
			continue
		end
		tag = frame
		local world = math.round((math.min(a, b) - 6 + reach) / 12)
		if (world + flip) % 2 == 0 then
			member(emit, side, a, 1.5, axis, b, top - 0.2, axis, 0.5, 0.75, tone)
		else
			member(emit, side, a, top - 0.2, axis, b, 1.5, axis, 0.5, 0.75, tone)
		end
		tag = frame + 1
		local middle = (a + b) / 2
		member(emit, side, a, top + 0.75, axis + 0.5, middle, top + 0.75, reach - 0.08, 0.4, 0.4, tone)
		member(emit, side, b, top + 0.75, axis + 0.5, middle, top + 0.75, reach - 0.08, 0.4, 0.4, tone)
		box(
			emit,
			side,
			steel,
			tone,
			middle - 0.5,
			middle + 0.5,
			reach - 0.7,
			reach,
			top + 0.45,
			top + 1.05,
			true
		)
		soffit(emit, side, steel, tone, top + 0.45, middle - 0.5, middle + 0.5, reach - 0.7, reach)
	end
	tag = frame + 1
	for _, at in { first, last } do
		if (at == first and first > from) or (at == last and last < to) then
			box(emit, side, steel, 5, at - 0.4, at + 0.4, axis + 0.5, reach, top - 2.6, top + 0.1, true)
			soffit(emit, side, steel, 5, top - 2.6, at - 0.4, at + 0.4, axis + 0.5, reach)
			member(emit, side, at, top - 6, axis + 0.4, at, top - 2.5, axis + 3.6, 0.4, 0.5, tone)
		end
	end
end

local function span(emit: Emit, cell: Cell, side: number, near: boolean)
	local reach, half, width = cell.Size / 2, cell.Half[side + 1], cell.Walk[side + 1]
	local inner = reach - half - width
	local index, count = cell.Deck[side + 1], cell.Deck[side + 2]
	local style = cell.Deck[5 + side // 2]
	local from, to = Ground.Span(cell, side)
	local lift = if near then 0 else tuck
	local first = if side == 0 then 0 else 3
	tag = 1
	wall(emit, side + 2, stone, 5, -to, -from, -inner, -1.6 + lift, Ground.Brim)
	soffit(emit, side, stone, 7, -1.6 + lift, from, to, inner, reach)
	tag = 0
	if from > 0.01 - reach then
		wall(emit, side + 1, stone, 3, -reach, -inner, from, Ground.Bed, Ground.Road)
	end
	if to < reach - 0.01 then
		wall(emit, side + 3, stone, 3, inner, reach, -to, Ground.Bed, Ground.Road)
	end
	local otherFrom = (if side == 0 then cell.Reach[2] + cell.Stride[2] else cell.Reach[6] + cell.Stride[6])
		- reach
	local otherTo = reach
		- (if side == 0 then cell.Reach[1] + cell.Stride[1] else cell.Reach[5] + cell.Stride[5])
	if from > otherFrom + 0.01 then
		wall(emit, side, stone, 3, otherFrom, from, reach, Ground.Bed, -1.6)
	end
	if to < otherTo - 0.01 then
		wall(emit, side, stone, 3, to, otherTo, reach, Ground.Bed, -1.6)
	end
	tag = 1
	if near then
		for _, out in { inner + 3, reach - 6 } do
			box(emit, side, stone, 7, from, to, out - 0.6, out + 0.6, -3.4, -1.6, false)
			soffit(emit, side, stone, 7, -3.4, from, to, out - 0.6, out + 0.6)
		end
	end
	for leg, at in { -32, 0, 32 } do
		tag = 1
		box(emit, side, stone, 3, at - 1.6, at + 1.6, inner + 0.8, reach, -3.6, -1.6, false)
		soffit(emit, side, stone, 3, -3.6 + lift, at - 1.6, at + 1.6, inner + 0.8, inner + 4)
		soffit(emit, side, stone, 3, -3.6 + lift, at - 1.6, at + 1.6, inner + 8, reach)
		soffit(emit, side, stone, 3, -3.6 + lift, at - 1.6, at - 1.2, inner + 4, inner + 8)
		soffit(emit, side, stone, 3, -3.6 + lift, at + 1.2, at + 1.6, inner + 4, inner + 8)
		tag = 1 + first + leg
		box(emit, side, stone, 3, at - 1.2, at + 1.2, inner + 4, inner + 8, Ground.Bed, -3.6, false)
	end
	tag = 0
	if count < 4 or style == 3 then
		return
	elseif style == 2 then
		truss(emit, cell, side, near, inner + 1.6)
		return
	end
	tag = if side == 0 then 8 else 9
	cable(emit, cell, side, near, inner + 2, index, count)
	if index ~= 2 and index ~= count - 1 then
		return
	end
	local shaft, crown = 38, tall + 2
	tag = if side == 0 then 10 else 12
	box(emit, side, stone, 6, -2.5, 2.5, inner + 0.5, inner + 3.5, Ground.Bed, shaft, false)
	tag = 14
	wall(emit, side + 2, stone, 6, -2.5, 2.5, 1.2 - reach, 0, shaft)
	wall(emit, side + 1, stone, 6, -reach, 1.2 - reach, 2.5, 0, shaft)
	wall(emit, side + 3, stone, 6, reach - 1.2, reach, 2.5, 0, shaft)
	tag = if side == 0 then 11 else 13
	wall(emit, side + 2, stone, 6, -2.5, 2.5, -inner - 0.5, shaft, crown)
	wall(emit, side + 1, stone, 6, -reach, -inner - 0.5, 2.5, shaft, crown)
	wall(emit, side + 3, stone, 6, inner + 0.5, reach, 2.5, shaft, crown)
	soffit(emit, side, stone, 3, shaft + lift, -2.5, 2.5, inner + 3.5, reach - 1.2)
	wall(emit, side + 2, stone, 2, -3.1, 3.1, -inner, crown, crown + 2.5)
	wall(emit, side + 1, stone, 2, -reach, -inner, 3.1, crown, crown + 2.5)
	wall(emit, side + 3, stone, 2, inner, reach, 3.1, crown, crown + 2.5)
	rect(emit, side, stone, 2, crown + 2.5 - tuck, -3.1, 3.1, inner, reach)
end

function Ground.Pier(cell: Cell): (number?, number, number, number)
	if cell.Kind ~= "Water" or cell.Landmark > 0 or cell.Shore > 0 then
		return nil, 0, 0, 0
	end
	local found: number? = nil
	for side = 0, 3 do
		if cell.Half[side + 1] > 0 then
			if found or cell.Open[side + 1] then
				return nil, 0, 0, 0
			end
			found = side
		end
	end
	local roll = noise(cell.X, cell.Z, cell.Seed + 151)
	if cell.X == Ground.Harbor[1] and cell.Z == Ground.Harbor[2] then
		roll = math.min(roll, 0.42)
	end
	if not found or roll > 0.42 then
		return nil, 0, 0, 0
	end
	return found, (noise(cell.Z, cell.X, cell.Seed + 153) - 0.5) * 30, 14 + roll * 14, 40 + roll * 40
end

local function pier(emit: Emit, cell: Cell, side: number, near: boolean, inner: number)
	local _, centre, wide, long = Ground.Pier(cell)
	local a0, a1, tip = centre - wide / 2, centre + wide / 2, inner - long
	local deck = if near then 0 else -0.04
	rect(emit, side, stone, 1, deck, a0, a1, tip, inner)
	wall(emit, side + 2, stone, 3, -a1, -a0, -tip, Ground.Bed, deck)
	wall(emit, side + 1, stone, 3, -inner, -tip, a1, Ground.Bed, deck)
	wall(emit, side + 3, stone, 3, tip, inner, -a0, Ground.Bed, deck)
	if long > 58 then
		box(emit, side, stone, 4, a0 + 2.5, a1 - 2.5, tip + 6, inner - 14, deck, 7, true)
		box(emit, side, stone, 7, a0 + 2, a1 - 2, tip + 5.5, inner - 13.5, 7, 7.6, true)
	end
end

local function quay(emit: Emit, cell: Cell, near: boolean)
	local reach, rail, brim = cell.Size / 2, Ground.Rail, Ground.Brim
	local dock = Ground.Pier(cell)
	for side = 0, 3 do
		local after, before = (side + 1) % 4, (side + 3) % 4
		local half, width = cell.Half[side + 1], cell.Walk[side + 1]
		if half <= 0 then
			if cell.Half[after + 1] <= 0 then
				bend(emit, cell, side, near)
			end
			continue
		end
		local from, to = Ground.Span(cell, side)
		local inner = reach - half - width
		local bridged = cell.Open[side + 1] and side % 2 == 0 and cell.Deck[side + 2] > 0
		local gaps = if bridged then {} else Ground.Gaps(cell, side)
		if not bridged then
			if dock == side then
				pier(emit, cell, side, near, inner)
			end
			local at = from
			for index = 1, #gaps, 3 do
				wall(emit, side + 2, stone, 3, -gaps[index], -at, -inner, Ground.Bed, brim)
				at = gaps[index + 1]
			end
			wall(emit, side + 2, stone, 3, -to, -at, -inner, Ground.Bed, brim)
		end
		if near then
			local at = from
			for index = 1, #gaps + 1, 3 do
				local stop = if index <= #gaps then gaps[index] else to
				rect(emit, side, stone, 3, brim, at, stop, inner, inner + rail)
				wall(emit, side, stone, 3, at, stop, inner + rail, 0, brim)
				if index <= #gaps then
					local finish = gaps[index + 1]
					wall(emit, side + 1, stone, 3, -inner - rail, -inner, stop, 0, brim)
					wall(emit, side + 3, stone, 3, inner, inner + rail, -finish, 0, brim)
					if gaps[index + 2] ~= Landmarks.Vehicle then
						rect(emit, side, walk, 1, 0, stop, finish, inner, inner + rail)
					end
					at = finish
				end
			end
			if from > 0.01 - reach then
				wall(emit, side + 3, stone, 3, inner, inner + rail, -from, 0, brim)
			end
			if to < reach - 0.01 then
				wall(emit, side + 1, stone, 3, -inner - rail, -inner, to, 0, brim)
			end
			if cell.Half[after + 1] > 0 then
				box(emit, side, stone, 3, to, to + rail, inner, inner + rail, 0, brim + 0.02, true)
			end
		end
		if
			cell.Half[after + 1] <= 0
			and cell.Beyond[2 * after + 2] == 0
			and cell.Beyond[2 * side + 1] == 0
		then
			wall(emit, side + 1, stone, 3, -reach, -inner, reach, Ground.Bed, brim)
		end
		if
			cell.Half[before + 1] <= 0
			and cell.Beyond[2 * before + 1] == 0
			and cell.Beyond[2 * side + 2] == 0
		then
			wall(emit, side + 3, stone, 3, inner, reach, reach, Ground.Bed, brim)
		end
		local deck = cell.Open[side + 1] and side % 2 == 0 and cell.Deck[side + 2] > 0
		if not deck and cell.Half[after + 1] <= 0 and cell.Beyond[2 * after + 2] > 0 then
			wall(emit, side + 1, stone, 3, -reach, -inner, reach, Ground.Bed, Ground.Road)
		end
		if not deck and cell.Half[before + 1] <= 0 and cell.Beyond[2 * before + 1] > 0 then
			wall(emit, side + 3, stone, 3, inner, reach, reach, Ground.Bed, Ground.Road)
		end
	end
end

local function holed(pits: { number }, x0: number, z0: number, x1: number, z1: number): boolean
	for at = 1, #pits, 5 do
		if x0 < pits[at + 2] and pits[at] < x1 and z0 < pits[at + 3] and pits[at + 1] < z1 then
			return true
		end
	end
	return false
end

local function pitted(emit: Emit, pits: { number }): Emit
	return function(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		local x0, z0, x1, z1 = math.min(ax, cx), math.min(az, cz), math.max(ax, cx), math.max(az, cz)
		if normal ~= 5 or not holed(pits, x0, z0, x1, z1) then
			emit(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
			return
		end
		local rest = Ground.Dig({ x0, z0, x1, z1 }, pits)
		for at = 1, #rest, 4 do
			flat(emit, layer, tone, ay, rest[at], rest[at + 1], rest[at + 2], rest[at + 3])
		end
	end
end

local function lining(emit: Emit, cell: Cell, pits: { number })
	local reach, spare, top = cell.Size / 2, 0.05, -0.23
	for at = 1, #pits, 5 do
		local x0, z0, x1, z1, low = pits[at], pits[at + 1], pits[at + 2], pits[at + 3], pits[at + 4] - 0.15
		local west, east = x0 > -reach, x1 < reach
		local north, south = z0 > -reach, z1 < reach
		x0, x1 = if west then x0 - spare else x0, if east then x1 + spare else x1
		z0, z1 = if north then z0 - spare else z0, if south then z1 + spare else z1
		flat(emit, stone, 12, low, x0, z0, x1, z1)
		if north then
			wall(emit, 0, stone, 12, x0, x1, z0, low, top)
		end
		if west then
			wall(emit, 1, stone, 12, -z1, -z0, x0, low, top)
		end
		if south then
			wall(emit, 2, stone, 12, -x1, -x0, -z1, low, top)
		end
		if east then
			wall(emit, 3, stone, 12, z0, z1, -x1, low, top)
		end
	end
end

function Ground.Near(cell: Cell, emit: Emit, pits: { number }?)
	if pits and #pits > 0 then
		emit = pitted(emit, pits)
	end
	for side = 0, 3 do
		if cell.Class[side + 1] > 0 then
			carriage(emit, cell, side)
			pavement(emit, cell, side)
		end
		corner(emit, cell, side)
	end
	estate(emit, cell)
	if cell.Kind == "Water" then
		quay(emit, cell, true)
		if cell.Landmark > 0 then
			landmark(emit, cell, 0)
		end
	end
end

function Ground.Works(cell: Cell, target: Piece, near: boolean)
	if cell.Kind == "Wild" then
		return
	end
	works = target
	tuck, sink = if near then 0 else 0.15, if near then 0 else 0.06
	owner, tag = 0, 0
	if cell.Landmark > 0 then
		structure(cell, near)
	end
	if cell.Kind == "Water" then
		for side = 0, 2, 2 do
			if cell.Half[side + 1] > 0 and cell.Open[side + 1] and cell.Deck[side + 2] > 0 then
				owner = if side == 0 then 1 else 2
				span(relay, cell, side, near)
			end
		end
	end
	works, tuck, sink, owner, tag = nil, 0, 0, 0, 0
end

local function brace(out: { number }, cell: Cell, side: number)
	local reach = cell.Size / 2
	local inner = reach - cell.Half[side + 1] - cell.Walk[side + 1]
	local index, count, style = cell.Deck[side + 1], cell.Deck[side + 2], cell.Deck[5 + side // 2]
	local first = if side == 0 then 0 else 3
	local who = if side == 0 then 1 else 2
	local function put(
		a0: number,
		a1: number,
		r0: number,
		r1: number,
		low: number,
		high: number,
		piece: number
	)
		local ax, az = turn(side, a0, (r0 + r1) / 2)
		local bx, bz = turn(side, a1, (r0 + r1) / 2)
		table.move({ ax, high, az, bx, high, bz, r1 - r0, high - low, piece, who }, 1, 10, #out + 1, out)
	end
	for leg, at in { -32, 0, 32 } do
		put(at - 1.2, at + 1.2, inner + 4, inner + 8, Ground.Bed, -3.6, 1 + first + leg)
	end
	if count < 4 or style == 3 then
		return
	elseif style == 2 then
		local from, to = shared(cell, side)
		local axis = inner + 1.6
		local frame = if side == 0 then 8 else 10
		put(from, to, axis - 0.45, axis + 0.45, 0, 1.1, frame)
		for post = 0, 7 do
			local at = 6 - reach + post * 12
			if at >= from + 4 and at <= to - 4 then
				put(at - 0.35, at + 0.35, axis - 0.35, axis + 0.35, 0, 15, frame)
			end
		end
		return
	end
	if index ~= 2 and index ~= count - 1 then
		return
	end
	put(-2.5, 2.5, inner + 0.5, inner + 3.5, Ground.Bed, 38, if side == 0 then 10 else 12)
	put(-2.5, 2.5, reach - 1.2, reach, 0, 38, 14)
end

function Ground.Blocks(cell: Cell): { number }
	local out: { number } = {}
	if cell.Landmark > 0 then
		settle(out, cell)
	end
	if cell.Kind == "Water" then
		for side = 0, 2, 2 do
			if cell.Half[side + 1] > 0 and cell.Open[side + 1] and cell.Deck[side + 2] > 0 then
				brace(out, cell, side)
			end
		end
	end
	return out
end

local distant: { [string]: { number } } = {
	Parking = { 1, 7 },
	Service = { 1, 7 },
	Garden = { 5, 1 },
	Court = { 4, 3 },
	Terrace = { 4, 2 },
	Pave = { 4, 3 },
}

local function outline(emit: Emit, cell: Cell, side: number)
	local class, reach, half = cell.Class[side + 1], cell.Size / 2, cell.Half[side + 1]
	local from, to = Ground.Span(cell, side)
	local level = Ground.Under + 0.02
	if class == 4 then
		local inner = if side == 3 then bike else 12.3
		rect(emit, side, asphalt, if side == 3 then 9 else 8, level, from, to, reach - bus, reach - inner)
	end
	if class < 2 then
		return
	end
	local ahead, behind = cell.Class[(side + 1) % 4 + 1], cell.Class[(side + 3) % 4 + 1]
	if math.max(class, ahead) >= 3 and ahead >= 2 then
		rect(
			emit,
			side,
			asphalt,
			12,
			level,
			to + 0.4,
			to + cell.Walk[(side + 1) % 4 + 1] - 0.4,
			reach - half,
			reach
		)
	elseif
		ahead < 2
		and math.max(class, cell.Beyond[side * 2 + 1]) >= 3
		and cell.Beyond[side * 2 + 1] >= 2
	then
		local edge = reach - cell.Reach[side * 2 + 1]
		rect(
			emit,
			side,
			asphalt,
			12,
			level,
			edge - cell.Stride[side * 2 + 1] + 0.4,
			edge - 0.4,
			reach - half,
			reach
		)
	end
	if math.max(class, behind) >= 3 and behind >= 2 then
		rect(
			emit,
			side,
			asphalt,
			12,
			level,
			from - cell.Walk[(side + 3) % 4 + 1] + 0.4,
			from - 0.4,
			reach - half,
			reach
		)
	elseif
		behind < 2
		and math.max(class, cell.Beyond[side * 2 + 2]) >= 3
		and cell.Beyond[side * 2 + 2] >= 2
	then
		local edge = cell.Reach[side * 2 + 2] - reach
		rect(
			emit,
			side,
			asphalt,
			12,
			level,
			edge + 0.4,
			edge + cell.Stride[side * 2 + 2] - 0.4,
			reach - half,
			reach
		)
	end
end

local function shore(emit: Emit, cell: Cell)
	local reach = cell.Size / 2
	for side = 0, 3 do
		local half, width = cell.Half[side + 1], cell.Walk[side + 1]
		if half > 0 then
			local from, to = Ground.Span(cell, side)
			local r0, r1 = reach - half - width, reach - half
			rect(emit, side, asphalt, 1, Ground.Under - 0.2, -reach, reach, r1, reach)
			local at = math.max(-reach, from - width)
			local drives = Ground.Drives(cell, side)
			for index = 1, #drives, 2 do
				rect(emit, side, walk, 1, -0.24, at, drives[index], r0, r1)
				rect(emit, side, asphalt, 7, Ground.Under - 0.2, drives[index], drives[index + 1], r0, r1)
				at = drives[index + 1]
			end
			rect(emit, side, walk, 1, -0.24, at, math.min(reach, to + width), r0, r1)
		end
	end
	quay(emit, cell, false)
end

function Ground.Far(cell: Cell, emit: Emit, pits: { number }?, surfaceCut: { number }?)
	if pits and #pits > 0 then
		lining(emit, cell, pits)
	end
	local cut = surfaceCut or pits
	if cut and #cut > 0 then
		emit = pitted(emit, cut)
	end
	local deep: Emit = function(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		emit(layer, tone, normal, ax, ay - 0.2, az, bx, by - 0.2, bz, cx, cy - 0.2, cz, dx, dy - 0.2, dz)
	end
	local reach = cell.Size / 2
	if cell.Kind == "Water" then
		tuck = 0.08
		shore(emit, cell)
		if cell.Landmark > 0 then
			landmark(emit, cell, -0.23)
		end
		tuck = 0
		return
	end
	if cell.Kind == "Wild" then
		return
	end
	flat(deep, asphalt, 1, Ground.Under, -reach, -reach, reach, reach)
	flat(
		deep,
		walk,
		1,
		-0.04,
		cell.Half[4] - reach,
		cell.Half[3] - reach,
		reach - cell.Half[2],
		reach - cell.Half[1]
	)
	for side = 0, 3 do
		outline(deep, cell, side)
	end
	if cell.Landmark > 0 and cell.Kind == "Plaza" then
		landmark(deep, cell, -0.03)
	elseif cell.Kind == "Park" or cell.Kind == "Plaza" then
		mosaic(deep, cell, -0.03)
	end
	for _, yard in Ground.Yards(cell) do
		local tint = distant[yard.Use]
		local tone = tint[2]
		if yard.Use == "Garden" then
			tone = if noise(cell.X, cell.Z, cell.Seed + 59) < 0.5 then 1 else 3
		end
		rect(deep, yard.Side, tint[1], tone, -0.03, yard.A0, yard.A1, yard.R0, yard.R1)
		if yard.Use == "Court" then
			local across, p0, p1, q0, q1 = Ground.Court(yard)
			if across then
				rect(deep, yard.Side, asphalt, 10, -0.02, q0, q1, p0, p1)
			else
				rect(deep, yard.Side, asphalt, 10, -0.02, p0, p1, q0, q1)
			end
		end
	end
end

return Ground
