--!strict

local Ground = require("./Ground")

local Footing = {}
local turn = Ground.Turn

local function carve(rects: { number }, hx0: number, hz0: number, hx1: number, hz1: number): { number }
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

local function corners(
	side: number,
	a0: number,
	r0: number,
	a1: number,
	r1: number
): (number, number, number, number)
	local px, pz = turn(side, a0, r0)
	local qx, qz = turn(side, a1, r1)
	return math.min(px, qx), math.min(pz, qz), math.max(px, qx), math.max(pz, qz)
end

local function strip(
	out: { number },
	side: number,
	a0: number,
	r0: number,
	a1: number,
	r1: number,
	top: number,
	deep: number
)
	if a1 - a0 > 0.01 and r1 - r0 > 0.01 then
		local x0, z0, x1, z1 = corners(side, a0, r0, a1, r1)
		table.move({ x0, z0, x1, z1, top, deep }, 1, 6, #out + 1, out)
	end
end

local function waterside(cell: Ground.Cell): { number }
	local out: { number } = {}
	local reach, rail, brim = cell.Size / 2, Ground.Rail, Ground.Brim
	for side = 0, 3 do
		local after = (side + 1) % 4
		local half, width = cell.Half[side + 1], cell.Walk[side + 1]
		local next, wide = cell.Half[after + 1], cell.Walk[after + 1]
		if half > 0 then
			local from, to = Ground.Span(cell, side)
			local inner = reach - half - width
			strip(out, side, -reach, reach - half, reach, reach, Ground.Road, 4)
			local drives = Ground.Drives(cell, side)
			local at = from
			for index = 1, #drives, 2 do
				strip(out, side, at, inner, drives[index], reach - half, 0, 4)
				strip(out, side, drives[index], inner, drives[index + 1], reach - half, Ground.Road, 4)
				at = drives[index + 1]
			end
			strip(out, side, at, inner, to, reach - half, 0, 4)
			local bridged = cell.Open[side + 1] and side % 2 == 0 and cell.Deck[side + 2] > 0
			local gaps = if bridged then {} else Ground.Gaps(cell, side)
			at = from
			for index = 1, #gaps, 3 do
				strip(out, side, at, inner, gaps[index], inner + rail, brim, 5)
				at = gaps[index + 1]
			end
			strip(out, side, at, inner, to, inner + rail, brim, 5)
			local dock, middle, breadth, long = Ground.Pier(cell)
			if dock == side then
				strip(out, side, middle - breadth / 2, inner - long, middle + breadth / 2, inner + rail, 0, 4)
				if long > 58 then
					strip(
						out,
						side,
						middle - breadth / 2 + 2,
						inner - long + 5.5,
						middle + breadth / 2 - 2,
						inner - 13.5,
						7.6,
						8
					)
				end
			end
			if next > 0 then
				strip(out, side, reach - next - wide, inner, reach - next, reach - half, 0, 4)
			end
		elseif next <= 0 then
			local a, r = reach - cell.Reach[2 * side + 1], reach - cell.Reach[2 * after + 2]
			local across, deep = cell.Stride[2 * side + 1], cell.Stride[2 * after + 2]
			if a < reach and r < reach and across > 0 and deep > 0 then
				strip(out, side, a, r, reach, reach, Ground.Road, 4)
				strip(out, side, a - across, r - deep, a, reach, 0, 4)
				strip(out, side, a, r - deep, reach, r, 0, 4)
				strip(out, side, a - across, r - deep, a - across + rail, reach, brim, 5)
				strip(out, side, a - across, r - deep, reach, r - deep + rail, brim, 5)
			end
		end
	end
	return out
end

function Footing.Blocks(cell: Ground.Cell): { number }
	return Ground.Blocks(cell)
end

function Footing.Slabs(cell: Ground.Cell): { number }
	if cell.Kind == "Wild" then
		return {}
	elseif cell.Kind == "Water" then
		return waterside(cell)
	end
	local reach = cell.Size / 2
	local rects = { cell.Half[4] - reach, cell.Half[3] - reach, reach - cell.Half[2], reach - cell.Half[1] }
	for _, yard in Ground.Yards(cell) do
		if yard.Use == "Parking" or yard.Use == "Service" then
			rects = carve(rects, corners(yard.Side, yard.A0, yard.R0, yard.A1, yard.R1))
		end
	end
	for side = 0, 3 do
		local edge, width = reach - cell.Half[side + 1], cell.Walk[side + 1]
		local drives = if width > 0 then Ground.Drives(cell, side) else {}
		for at = 1, #drives, 2 do
			rects = carve(rects, corners(side, drives[at], edge - width, drives[at + 1], edge))
		end
	end
	local out = { -reach, -reach, reach, reach, Ground.Road, 4 }
	for at = 1, #rects, 4 do
		table.move(rects, at, at + 3, #out + 1, out)
		table.move({ 0, 3 }, 1, 2, #out + 1, out)
	end
	return out
end

return Footing
