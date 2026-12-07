--!strict

local Catalog = require("./Catalog")
local Ground = require("./Ground")
local Landmarks = require("./Landmarks")
local Mesh = require("./Mesh")
local Recipes = require("./Recipes")

local Street = { Limit = 260 }
local cars = { "CarWhite", "CarBlack", "CarGrey", "CarRed", "CarBlue", "CarCab", "CarGrey", "CarBlack" }

export type Visit = (name: string, x: number, y: number, z: number, turn: number, sway: number) -> ()
export type Box = (
	red: number,
	green: number,
	blue: number,
	low: number,
	high: number,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	cx: number,
	cz: number,
	dx: number,
	dz: number
) -> ()
export type Face = (
	red: number,
	green: number,
	blue: number,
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
type Pen = { Cell: Ground.Cell, Count: number, Loose: number, Names: { string }, Spots: { number } }

local noise = Recipes.Noise
local turn = Ground.Turn
local walkway = 70
local tables = { "CafeSet", "CafeShade", "CafeTable", "CafeSet", "CafeShade" }
local split, slack, gap = 2.4, 0.12, 1.7
local modules: { [string]: Mesh.Module } = {}
for _, module in Catalog do
	modules[module.Name] = module
end
local reaches: { [string]: { number } } = {}
local none: { { number } } = {}

local function extent(module: Mesh.Module): { number }
	local known = reaches[module.Name]
	if known then
		return known
	end
	local huge = math.huge
	local found = { huge, huge, -huge, -huge, huge, huge, -huge, -huge }
	for _, surface in Mesh.Build(module).Surfaces do
		local quads = surface.Quads
		for at = 1, #quads, 12 do
			local low = math.min(quads[at + 1], quads[at + 4], quads[at + 7], quads[at + 10])
			local high = math.max(quads[at + 1], quads[at + 4], quads[at + 7], quads[at + 10])
			if high < 0.1 then
				continue
			end
			for band = 0, 4, 4 do
				if if band == 0 then low < split else high > split then
					for corner = at, at + 9, 3 do
						local x, z = quads[corner], quads[corner + 2]
						found[band + 1], found[band + 2] =
							math.min(found[band + 1], x), math.min(found[band + 2], z)
						found[band + 3], found[band + 4] =
							math.max(found[band + 3], x), math.max(found[band + 4], z)
					end
				end
			end
		end
	end
	reaches[module.Name] = found
	return found
end

local function pivot(
	facing: number,
	sway: number,
	mx: number,
	mz: number,
	px: number,
	pz: number
): (number, number)
	local cos, sin = math.cos(sway), math.sin(sway)
	local dx, dz = px - mx, pz - mz
	return turn(facing, mx + dx * cos + dz * sin, mz - dx * sin + dz * cos)
end

local function span(
	module: Mesh.Module,
	band: number,
	x: number,
	z: number,
	facing: number,
	sway: number
): (number, number, number, number)
	local box = extent(module)
	local x0, z0, x1, z1 = box[band + 1], box[band + 2], box[band + 3], box[band + 4]
	if x0 > x1 then
		return math.huge, math.huge, -math.huge, -math.huge
	end
	local mx, mz = module.Size[1] / 2, module.Size[3] / 2
	local lean = if module.Organic then 0 else sway
	local ax, az = pivot(facing, lean, mx, mz, x0, z0)
	local bx, bz = pivot(facing, lean, mx, mz, x1, z0)
	local cx, cz = pivot(facing, lean, mx, mz, x1, z1)
	local dx, dz = pivot(facing, lean, mx, mz, x0, z1)
	return x + math.min(ax, bx, cx, dx) + slack,
		z + math.min(az, bz, cz, dz) + slack,
		x + math.max(ax, bx, cx, dx) - slack,
		z + math.max(az, bz, cz, dz) - slack
end

local blocks: { [string]: { number } } = {}

function Street.Solids(name: string): { number }
	local known = blocks[name]
	if known then
		return known
	end
	local found: { number } = {}
	local module = modules[name]
	local all = if module then Mesh.Build(module).Solids else {}
	for at = 1, #all, 6 do
		local wide = math.max(all[at + 3] - all[at], all[at + 5] - all[at + 2])
		if all[at + 1] < 4 and all[at + 4] > 0.12 and wide >= 0.1 then
			table.move(all, at, at + 5, #found + 1, found)
		end
	end
	blocks[name] = found
	return found
end

function Street.Bounds(
	name: string,
	x: number,
	z: number,
	facing: number,
	sway: number
): (number, number, number, number, number, number, number, number)
	local module = modules[name]
	local a, b, c, d = span(module, 0, x, z, facing, sway)
	local e, f, g, h = span(module, 4, x, z, facing, sway)
	return a, b, c, d, e, f, g, h
end

local function put(
	pen: Pen,
	name: string,
	side: number,
	along: number,
	out: number,
	y: number,
	spin: number,
	pivotX: number?,
	pivotZ: number?
)
	if pen.Count >= Street.Limit then
		return
	end
	pen.Count += 1
	local module, cell = modules[name], pen.Cell
	local sway = 0
	if module.Organic then
		local step = math.floor(noise(cell.X * 512 + pen.Count, cell.Z * 8 + 5, cell.Seed + 131) * 16)
		spin, sway = step // 4, step % 4 * math.pi / 8
	end
	if pen.Loose > 0 then
		local a = noise(cell.X * 256 + pen.Count, cell.Z, cell.Seed + 101)
		local b = noise(cell.Z * 256 + pen.Count, cell.X, cell.Seed + 103)
		along += (a - 0.5) * pen.Loose * 1.6
		out += (b - 0.5) * pen.Loose * 1.2
		if module.Free then
			sway = (a + b - 1) * pen.Loose
		end
	end
	local size = module.Size
	local facing = (side + spin) % 4
	local x, z = turn(side, along, out)
	local px, pz = turn(facing, pivotX or size[1] / 2, pivotZ or size[3] / 2)
	table.insert(pen.Names, name)
	table.move({ x - px, y, z - pz, facing, sway }, 1, 5, #pen.Spots + 1, pen.Spots)
end

local function rank(name: string): number
	local module = modules[name]
	return if module.Organic then 1 elseif module.Free then 2 else 3
end

local function walled(cell: Ground.Cell, x0: number, z0: number, x1: number, z1: number): boolean
	local tower = cell.Tower
	for side, out in { z1, x1, -z0, -x0 } do
		local street = cell.Half[side] + cell.Walk[side]
		if cell.Solid[side] and out > cell.Size / 2 - math.max(0, gap - street) then
			return true
		end
	end
	return tower ~= nil
		and x0 < tower[2] + gap
		and tower[1] - gap < x1
		and z0 < tower[4] + gap
		and tower[3] - gap < z1
end

local function settle(pen: Pen, visit: Visit)
	local names, spots = pen.Names, pen.Spots
	local order: { number } = table.create(#names)
	for index = 1, #names do
		order[index] = index
	end
	table.sort(order, function(a, b)
		local first, second = rank(names[a]), rank(names[b])
		if first ~= second then
			return first > second
		end
		return a < b
	end)
	local kept: { boolean } = table.create(#names, false)
	local boxes: { number } = {}
	local edge = pen.Cell.Size / 2
	for _, index in order do
		local at = index * 5 - 4
		local a, b, c, d, e, f, g, h =
			Street.Bounds(names[index], spots[at], spots[at + 2], spots[at + 3], spots[at + 4])
		local clear = math.max(-a, -b, c, d, -e, -f, g, h) <= edge
		if clear and modules[names[index]].Organic then
			clear = not walled(pen.Cell, e, f, g, h)
		end
		for box = 1, #boxes, 8 do
			if
				(a < boxes[box + 2] and boxes[box] < c and b < boxes[box + 3] and boxes[box + 1] < d)
				or (e < boxes[box + 6] and boxes[box + 4] < g and f < boxes[box + 7] and boxes[box + 5] < h)
			then
				clear = false
				break
			end
		end
		if clear then
			kept[index] = true
			table.move({ a, b, c, d, e, f, g, h }, 1, 8, #boxes + 1, boxes)
		end
	end
	for index, name in names do
		if kept[index] then
			local at = index * 5 - 4
			visit(name, spots[at], spots[at + 1], spots[at + 2], spots[at + 3], spots[at + 4])
		end
	end
end

local function fixture(pen: Pen, side: number, slot: number, at: number, edge: number)
	local cell = pen.Cell
	local class = cell.Class[side + 1]
	local roll = noise(cell.X * 4 + side, cell.Z * 32 + slot, cell.Seed + 73)
	local role = slot % 6
	pen.Loose = 0
	local district = cell.District
	if role == 1 then
		if class == 4 then
			put(pen, "LampTwin", side, at, edge - 0.75, 0, 0)
		elseif slot % 12 == 7 and (district == 4 or district >= 7) then
			put(pen, "UtilityPole", side, at, edge - 0.75, 0, 1)
		else
			put(pen, "Lamp", side, at, edge - 0.75, 0, 0, 0.3, 0.3)
		end
		return
	end
	local shift = at + (noise(cell.Z * 4 + side, cell.X * 32 + slot, cell.Seed + 109) - 0.5) * 3
	if role == 3 then
		if roll < 0.22 or (roll < 0.4 and not Ground.Parking(class, side)) then
			put(pen, "SignPole", side, shift, edge - 0.55, 0, 1)
		elseif roll < 0.4 then
			put(pen, "ParkingMeter", side, shift, edge - 0.6, 0, 2)
		elseif roll < 0.65 then
			put(pen, "Hydrant", side, shift, edge - 0.75, 0, 0)
		elseif class >= 3 and roll < 0.73 then
			put(pen, "Kiosk", side, at, edge - 1.5, 0, 0)
		elseif class >= 3 and roll < 0.8 then
			put(pen, "PhoneKiosk", side, shift, edge - 0.8, 0, 1)
		end
		return
	end
	pen.Loose = 0.3
	if roll < 0.26 then
		put(pen, "Bin", side, shift, edge - 0.95, 0, 0)
	elseif roll < 0.42 and class >= 3 then
		put(pen, "Bench", side, shift, edge - 1, 0, 2)
		if roll < 0.32 then
			put(pen, "Planter", side, shift + 2.2, edge - 1.05, 0, 0)
		end
	elseif roll < 0.5 then
		put(pen, "Mailbox", side, shift, edge - 0.95, 0, 2)
	elseif roll < 0.6 then
		if class >= 3 and district <= 3 then
			pen.Loose = 0
			put(pen, "BikeDock", side, at, edge - 1.4, 0, 0)
		else
			put(pen, "BikeRack", side, shift, edge - 0.95, 0, 0)
		end
	elseif roll < 0.68 and class >= 3 then
		put(pen, "Planter", side, shift, edge - 1.1, 0, 0)
	elseif roll < 0.74 and class >= 3 then
		put(pen, "NewsBox", side, shift, edge - 0.9, 0, 2)
	elseif roll < 0.83 and class == 2 then
		put(pen, "TrashBags", side, shift, edge - 1.15, 0, 0)
	elseif roll < 0.88 and class == 2 then
		put(pen, "WheelieBins", side, shift, edge - 1.05, 0, 2)
	elseif roll < 0.92 then
		pen.Loose = 0
		put(pen, "Bollard", side, shift, edge - 0.5, 0, 0)
	end
	pen.Loose = 0
end

local function kerb(pen: Pen, side: number)
	local cell = pen.Cell
	local class = cell.Class[side + 1]
	local edge = cell.Size / 2 - cell.Half[side + 1]
	local from, to = Ground.Span(cell, side)
	for index, at in Ground.Pits(cell, side) do
		local kind = noise(cell.X * 4 + side, cell.Z * 32 + index, cell.Seed + 71)
		if kind > 0.1 then
			local name = if class == 4 and kind < 0.8
				then "TreePlane"
				elseif kind < 0.62 then "TreeOak"
				else "TreeYoung"
			put(pen, name, side, at, edge - 0.95, 0, 0)
		end
	end
	local count = (to - from - 9) // 10.5
	local first = (from + to - count * 10.5) / 2
	local shelter = if class == 4
			and side == 1
			and noise(cell.X, cell.Z, cell.Seed + 75) < 0.55
		then count // 2 * 2 + 1
		else -1
	for slot = 1, count * 2 - 1, 2 do
		local at = first + slot * 5.25
		if Ground.Driven(cell, side, at, 2.8) then
			continue
		end
		if slot == shelter then
			put(pen, "BusShelter", side, at, edge - 1.35, 0, 0)
		else
			fixture(pen, side, slot, at, edge)
		end
	end
end

local function carriage(pen: Pen, side: number)
	local cell = pen.Cell
	local class = cell.Class[side + 1]
	local reach, half = cell.Size / 2, cell.Half[side + 1]
	local from, to = Ground.Span(cell, side)
	local middle = (from + to) / 2
	for index = 0, if class == 2 then 0 else 1 do
		local roll = noise(cell.X * 4 + side, cell.Z * 4 + index, cell.Seed + 79)
		local slide = noise(cell.Z * 4 + side, cell.X * 4 + index, cell.Seed + 83)
		if roll < 0.35 then
			local at = if index == 0
				then from + 8 + (middle - from - 12) * slide
				else middle + 4 + (to - middle - 12) * slide
			put(pen, "Manhole", side, at, reach - 3 - index * 6.2, Ground.Road, 0)
		end
	end
	if class < 4 and noise(cell.X * 4 + side, cell.Z, cell.Seed + 99) > 0.95 then
		put(pen, "SteamStack", side, middle + 9, reach - half + 1.1, Ground.Road, 0)
	end
end

local function frontage(pen: Pen)
	local cell = pen.Cell
	local tower, front = cell.Tower, cell.Front
	if not tower or cell.Walk[front + 1] <= 0 or noise(cell.X, cell.Z, cell.Seed + 77) > 0.13 then
		return
	end
	local pa = turn(4 - front, tower[1], tower[3])
	local qa = turn(4 - front, tower[2], tower[4])
	local out = cell.Size / 2 - cell.Half[front + 1] - cell.Walk[front + 1] + 1.3
	for at = math.min(pa, qa) + 3, math.max(pa, qa) - 2.9, 6 do
		put(pen, "Scaffold", front, at, out, 0, 0)
	end
end

local function works(pen: Pen)
	local cell = pen.Cell
	local tower, front = cell.Tower, cell.Front
	local roll = noise(cell.X, cell.Z, cell.Seed + 77)
	if not tower or cell.Walk[front + 1] <= 0 or roll <= 0.13 then
		return
	end
	local pa, pr = turn(4 - front, tower[1], tower[3])
	local qa, qr = turn(4 - front, tower[2], tower[4])
	local face = math.max(pr, qr)
	if roll < 0.18 then
		for at = math.min(pa, qa) + 3, math.max(pa, qa) - 2.9, 6 do
			if not Ground.Driven(cell, front, at, 3.4) then
				put(pen, "Hoarding", front, at, face + 2.2, 0, 0)
			end
		end
	elseif roll < 0.6 then
		put(pen, "Standpipe", front, math.min(pa, qa) + 1.6, face + 0.32, 0, 0)
	end
end

local function zone(pen: Pen, side: number)
	local cell = pen.Cell
	local class = cell.Class[side + 1]
	local lane = Ground.Parking(class, side)
	local from, to = Ground.Span(cell, side)
	local edge = cell.Size / 2 - cell.Half[side + 1]
	local roll = noise(cell.X * 4 + side, cell.Z, cell.Seed + 157)
	if lane and roll < 0.07 and to - from > 40 then
		local at = from + 16 + (to - from - 32) * noise(cell.Z, cell.X * 4 + side, cell.Seed + 159)
		local out = cell.Size / 2 - lane
		if not Ground.Driven(cell, side, at, 9) then
			put(pen, "JerseyBarrier", side, at, out, Ground.Road, 0)
			put(pen, "TrafficBarrel", side, at - 3.2, out, Ground.Road, 0)
			put(pen, "TrafficBarrel", side, at + 3.2, out, Ground.Road, 0)
			for _, step in { -6.4, -4.8, 4.8, 6.4 } do
				put(pen, "TrafficCone", side, at + step, out + 1.1, Ground.Road, 0)
			end
		end
	end
	local district = cell.District
	if class == 4 and district <= 3 and roll > 0.78 and not Ground.Driven(cell, side, to - 10, 5) then
		put(pen, "SubwayStair", side, to - 10, edge - 4.6, 0, 1)
	end
	if
		class >= 3
		and district <= 2
		and roll > 0.4
		and roll < 0.6
		and not Ground.Driven(cell, side, from + 7, 4)
	then
		put(pen, "FoodCart", side, from + 7, edge - 3.6, 0, 0)
	end
end

local function crossroads(pen: Pen, side: number)
	local cell = pen.Cell
	local after = (side + 1) % 4
	if cell.Walk[side + 1] <= 0 or cell.Walk[after + 1] <= 0 then
		return
	end
	local reach = cell.Size / 2
	local along, out = reach - cell.Half[after + 1] - 0.6, reach - cell.Half[side + 1] - 0.6
	if math.max(cell.Class[side + 1], cell.Class[after + 1]) >= 3 then
		put(pen, "Signal", side, along, out, 0, 0, 0.4, 0.4)
	else
		put(pen, "StopSign", side, along, out, 0, 0)
	end
	put(pen, "StreetSign", side, along - 1.7, out, 0, 0)
end

local function service(pen: Pen, side: number)
	local cell = pen.Cell
	local tower = cell.Tower
	if not tower then
		return
	end
	local pa, pr = turn(4 - side, tower[1], tower[3])
	local qa, qr = turn(4 - side, tower[2], tower[4])
	local low, high = math.min(pa, qa), math.max(pa, qa)
	local edge = cell.Size / 2 - 3
	if edge - math.max(pr, qr) > 0.6 or high - low < 8 then
		return
	end
	pen.Loose = 0.14
	for index = 0, 1 do
		local roll = noise(cell.X * 4 + side, cell.Z * 4 + index, cell.Seed + 87)
		local at = low + 3 + (high - low - 6) * (index * 0.5 + roll * 0.3)
		if roll < 0.6 then
			put(pen, if roll < 0.42 then "Dumpster" else "Pallets", side, at, edge + 0.8, Ground.Road, 0)
		elseif roll < 0.84 then
			put(pen, if roll < 0.74 then "TrashBags" else "WheelieBins", side, at, edge + 1, Ground.Road, 0)
		end
	end
	pen.Loose = 0
end

local function against(yard: Ground.Yard, along: number, off: number): (number, number, number)
	if yard.Edge == 0 then
		return along, yard.R1 - off, 2
	elseif yard.Edge == 1 then
		return yard.A1 - off, along, 3
	end
	return yard.A0 + off, along, 1
end

local function scatter(
	pen: Pen,
	yard: Ground.Yard,
	names: { string },
	pitch: number,
	chance: number,
	margin: number,
	clear: ((along: number, out: number) -> boolean)?
)
	local cell = pen.Cell
	local wide, deep = yard.A1 - yard.A0 - margin * 2, yard.R1 - yard.R0 - margin * 2
	if wide <= 0 or deep <= 0 then
		return
	end
	local columns, rows = math.max(1, wide // pitch), math.max(1, deep // pitch)
	local salt = cell.Seed + 89 + math.floor(yard.A0 + yard.R0 * 3)
	for k = 0, rows - 1 do
		for i = 0, columns - 1 do
			local roll = noise(cell.X * 32 + i, cell.Z * 32 + k, salt)
			local driftA = (noise(cell.Z * 32 + k, cell.X * 32 + i, salt) - 0.5) * wide / columns * 0.8
			local driftR = (noise(cell.X * 32 + k, cell.Z * 32 + i, salt + 1) - 0.5) * deep / rows * 0.8
			local along = yard.A0 + margin + (i + 0.5) * wide / columns + driftA
			local out = yard.R0 + margin + (k + 0.5) * deep / rows + driftR
			if roll < chance and (not clear or clear(along, out)) then
				local pick = roll / chance
				put(
					pen,
					names[math.floor(pick * #names) + 1],
					yard.Side,
					along,
					out,
					0,
					math.floor(pick * 16) % 4
				)
			end
		end
	end
end

local furnish: { [string]: (pen: Pen, yard: Ground.Yard) -> () } = {}

function furnish.Garden(pen, yard)
	local across = yard.R1 - yard.R0 <= yard.A1 - yard.A0
	local low, high = if across then yard.R0 else yard.A0, if across then yard.R1 else yard.A1
	local paved = high - low > 6
	local middle = (low + high) / 2
	scatter(pen, yard, { "TreeOak", "TreeOak", "TreeYoung", "TreeOak" }, 7, 0.42, 2.6, function(along, out)
		return not paved or math.abs((if across then out else along) - middle) > 3.4
	end)
	if not paved then
		return
	end
	local cell = pen.Cell
	local from, to = if across then yard.A0 else yard.R0, if across then yard.A1 else yard.R1
	local at = from + 4 + noise(cell.X, cell.Z + yard.Edge, cell.Seed + 111) * 8
	pen.Loose = 0.22
	while at < to - 3 do
		local roll = noise(cell.X * 8 + math.floor(at), cell.Z * 8 + yard.Edge, cell.Seed + 113)
		local near = roll < 0.5
		local offset = middle + (if near then -1.55 else 1.55)
		if across then
			put(pen, "Bench", yard.Side, at, offset, 0, if near then 0 else 2)
		else
			put(pen, "Bench", yard.Side, offset, at, 0, if near then 1 else 3)
		end
		at += 9 + roll * 16
	end
	pen.Loose = 0
end

function furnish.Terrace(pen, yard)
	local cell = pen.Cell
	local deep = if yard.Edge == 0 then yard.R1 - yard.R0 else yard.A1 - yard.A0
	local cursor = yard.T0 + 2 + noise(cell.X, cell.Z * 4 + yard.Edge, cell.Seed + 105) * 7
	local group = 0
	while cursor < yard.T1 - 2.5 do
		group += 1
		local size = 2 + math.floor(noise(cell.X * 8 + group, cell.Z * 4 + yard.Edge, cell.Seed + 107) * 4)
		local behind = false
		for index = 1, size do
			local roll = noise(cell.X * 64 + group * 8 + index, cell.Z * 4 + yard.Edge, cell.Seed + 115)
			local back = roll > 0.62 and deep > 8.5 and not behind
			behind = back
			local along, out, spin = against(yard, cursor, if back then 5.6 else 2.3)
			pen.Loose = 0.8
			put(pen, tables[math.floor(roll * 97) % #tables + 1], yard.Side, along, out, 0, spin)
			if not back then
				cursor += 3.5 + roll * 1.6
			end
			if cursor >= yard.T1 - 2.5 then
				break
			end
		end
		local along, out = against(yard, cursor - 1.2, math.min(deep - 1, 7.4))
		pen.Loose = 0.3
		if noise(cell.X * 8 + group, cell.Z, cell.Seed + 117) < 0.7 then
			put(pen, "Planter", yard.Side, along, out, 0, 0)
		end
		cursor += 4 + noise(cell.Z * 8 + group, cell.X, cell.Seed + 119) * 11
	end
	pen.Loose = 0
	if deep > 13 then
		local at = yard.T0 + 3 + noise(cell.Z, cell.X + yard.Edge, cell.Seed + 121) * 6
		while at < yard.T1 - 2 do
			local roll = noise(cell.X * 8 + math.floor(at), cell.Z + yard.Edge, cell.Seed + 123)
			local along, out = against(yard, at, deep - 1.6 - roll * 1.5)
			put(
				pen,
				if roll < 0.55 then "TreeYoung" elseif roll < 0.8 then "TreeOak" else "Planter",
				yard.Side,
				along,
				out,
				0,
				0
			)
			at += 6 + roll * 9
		end
	end
end

function furnish.Service(pen, yard)
	local cell = pen.Cell
	local at = yard.T0 + 1.6 + noise(cell.X, cell.Z + yard.Edge, cell.Seed + 125) * 3
	pen.Loose = 0.16
	for index = 0, 2 do
		if at > yard.T1 - 1.5 then
			break
		end
		local roll = noise(cell.X * 8 + index, cell.Z * 8 + yard.Edge, cell.Seed + 95)
		local along, out, spin = against(yard, at, 0.85)
		put(pen, if roll < 0.6 then "Dumpster" else "Pallets", yard.Side, along, out, Ground.Road, spin)
		at += 2.6 + roll * 4
	end
	pen.Loose = 0
end

function furnish.Parking(pen, yard)
	local cell = pen.Cell
	local stalls = Ground.Stalls(cell, yard)
	for at = 1, #stalls, 3 do
		local roll = noise(cell.X * 64 + at, cell.Z * 64 + yard.Edge, cell.Seed + 141)
		if roll < Ground.Parked[cell.District] * 0.85 then
			local name = cars[math.floor(roll * 400) % #cars + 1]
			put(
				pen,
				name,
				yard.Side,
				stalls[at],
				stalls[at + 1],
				Ground.Road,
				stalls[at + 2] + math.floor(roll * 90) % 2 * 2
			)
		end
	end
	local entry = Ground.Entry(pen.Cell, yard)
	local middle = (yard.R0 + yard.R1) / 2
	if yard.R1 - yard.R0 > yard.A1 - yard.A0 then
		if entry == 3 then
			put(pen, "Lamp", yard.Side, yard.A1 - 0.4, middle, Ground.Road, 3, 0.3, 0.3)
		else
			put(pen, "Lamp", yard.Side, yard.A0 + 0.4, middle, Ground.Road, 1, 0.3, 0.3)
		end
	elseif entry == 2 then
		put(pen, "Lamp", yard.Side, (yard.A0 + yard.A1) / 2, yard.R1 - 0.4, Ground.Road, 2, 0.3, 0.3)
	else
		put(pen, "Lamp", yard.Side, (yard.A0 + yard.A1) / 2, yard.R0 + 0.4, Ground.Road, 0, 0.3, 0.3)
	end
end

function furnish.Court(pen, yard)
	local across, p0, p1, q0, q1 = Ground.Court(yard)
	local middle = (q0 + q1) / 2
	if across then
		put(pen, "Hoop", yard.Side, middle, p0 + 0.2, 0, 0, 0.95, 0.15)
		put(pen, "Hoop", yard.Side, middle, p1 - 0.2, 0, 2, 0.95, 0.15)
	else
		put(pen, "Hoop", yard.Side, p0 + 0.2, middle, 0, 1, 0.95, 0.15)
		put(pen, "Hoop", yard.Side, p1 - 0.2, middle, 0, 3, 0.95, 0.15)
	end
end

function furnish.Pave() end

local function meadow(pen: Pen, code: number, roll: number, x: number, z: number, toward: number?)
	if toward and roll < 0.13 then
		local dx, dz = turn(toward, 0, 0.85)
		local name = if roll < 0.07 then "Bench" elseif roll < 0.105 then "Lantern" else "Bin"
		pen.Loose = if name == "Lantern" then 0 else 0.25
		put(pen, name, 0, x + dx, z + dz, 0, toward)
		pen.Loose = 0
		return
	end
	pen.Loose = 1
	if code == 82 and roll > 0.93 then
		put(pen, if roll > 0.96 then "TreeOak" else "TreePlane", 0, x, z, 0, 0)
	elseif (code == 81 or code == 83) and roll > 0.978 then
		put(pen, if roll > 0.986 then "TreeOak" else "TreeYoung", 0, x, z, 0, 0)
	end
	pen.Loose = 0
end

local function rim(
	pen: Pen,
	ring: number,
	lane: number,
	inward: number,
	x: number,
	z: number,
	hard: boolean,
	roll: number
)
	if ring == 1 then
		if lane % 4 == 0 and roll > 0.16 then
			pen.Loose = 0.5
			put(pen, if roll < 0.7 then "TreeYoung" else "TreeOak", 0, x, z, 0, 0)
		elseif lane % 8 == 2 and hard then
			pen.Loose = 0
			put(pen, "Lantern", 0, x, z, 0, 0)
		end
	elseif ring == 3 and hard and lane % 3 == 0 then
		pen.Loose = 0.45
		if roll < 0.3 then
			put(pen, "Bench", 0, x, z, 0, inward)
		elseif roll < 0.42 then
			put(pen, "Bench", 0, x, z, 0, inward)
			put(
				pen,
				"Bin",
				0,
				x + (if inward % 2 == 0 then 1.9 else 0),
				z + (if inward % 2 == 0 then 0 else 1.9),
				0,
				0
			)
		elseif roll < 0.58 then
			put(pen, "Planter", 0, x, z, 0, 0)
		end
	end
	pen.Loose = 0
end

local function heart(
	pen: Pen,
	style: number,
	oi: number,
	ok: number,
	x: number,
	z: number,
	corner: number,
	roll: number
)
	local ai, ak = math.abs(oi), math.abs(ok)
	pen.Loose = 0.3
	if style == 1 and ((ai == 4 and ak <= 1) or (ak == 4 and ai <= 1)) then
		if roll < 0.55 then
			local spin = if ai == 4 then (if oi > 0 then 3 else 1) else (if ok > 0 then 2 else 0)
			put(pen, "Bench", 0, x, z, 0, spin)
		end
	elseif style == 2 and ai == 1 and ak > 2 and roll < 0.22 then
		put(pen, "Bench", 0, x, z, 0, if oi > 0 then 3 else 1)
	elseif style == 2 and ak == 1 and ai > 2 and roll < 0.22 then
		put(pen, "Bench", 0, x, z, 0, if ok > 0 then 2 else 0)
	elseif style == 3 and oi == 0 and ok == 0 then
		pen.Loose = 0
		put(pen, "Statue", 0, x, z, 0, 0)
	else
		local ci, ck = oi * (if corner % 2 == 0 then 1 else -1), ok * (if corner < 2 then 1 else -1)
		local seated = ci >= 3 and ck >= 3 and ci <= 8 and ck <= 8 and (ci + ck) % 2 == 0
		if style ~= 2 and seated and roll < 0.55 then
			pen.Loose = 0.9
			put(pen, tables[math.floor(roll * 97) % #tables + 1], 0, x, z, 0, math.floor(roll * 40) % 4)
		end
	end
	pen.Loose = 0
end

local function square(pen: Pen)
	local cell = pen.Cell
	local x0, z0, columns, rows, sx, sz = Ground.Grid(cell)
	local tiles = Ground.Tiles(cell)
	local mi, mk = Ground.Middle(cell)
	local style = Ground.Style(cell)
	local corner = math.floor(noise(cell.Z, cell.X, cell.Seed + 97) * 4)
	for k = 0, rows - 1 do
		for i = 0, columns - 1 do
			local code = tiles(i, k)
			local roll = noise(cell.X * 64 + i, cell.Z * 64 + k, cell.Seed + 81)
			local x, z = x0 + (i + 0.5) * sx, z0 + (k + 0.5) * sz
			local ring = math.min(i, k, columns - 1 - i, rows - 1 - k)
			local flat = k == ring or rows - 1 - k == ring
			local inward = if k == ring then 0 elseif rows - 1 - k == ring then 2 elseif i == ring then 1 else 3
			if code == 97 or code == 65 then
				continue
			elseif ring <= 3 then
				rim(pen, ring, if flat then i - mi else k - mk, inward, x, z, code ~= 81, roll)
			elseif code == 81 then
				if roll < 0.14 then
					pen.Loose = 1
					put(pen, if roll < 0.09 then "TreeOak" else "TreeYoung", 0, x, z, 0, 0)
					pen.Loose = 0
				end
			else
				heart(pen, style, i - mi, k - mk, x, z, corner, roll)
			end
		end
	end
end

local function grounds(pen: Pen)
	local cell = pen.Cell
	local x0, z0, columns, rows, sx, sz = Ground.Grid(cell)
	local tiles = Ground.Tiles(cell)
	local statue = Ground.Style(cell) == 1
	local function beside(i: number, k: number): number?
		if i + 1 < columns and tiles(i + 1, k) == walkway then
			return 1
		elseif i > 0 and tiles(i - 1, k) == walkway then
			return 3
		elseif k + 1 < rows and tiles(i, k + 1) == walkway then
			return 0
		elseif k > 0 and tiles(i, k - 1) == walkway then
			return 2
		end
		return nil
	end
	for k = 0, rows - 1 do
		for i = 0, columns - 1 do
			local code = tiles(i, k)
			local roll = noise(cell.X * 64 + i, cell.Z * 64 + k, cell.Seed + 81)
			local x, z = x0 + (i + 0.5) * sx, z0 + (k + 0.5) * sz
			if code >= 81 and code <= 83 then
				meadow(pen, code, roll, x, z, beside(i, k))
			elseif statue and math.abs(x) < sx / 2 and math.abs(z) < sz / 2 then
				statue = false
				put(pen, "Statue", 0, x, z, 0, 0)
			end
		end
	end
end

local function crossed(cell: Ground.Cell, side: number, at: number, margin: number): boolean
	local after, before = (side + 1) % 4, (side + 3) % 4
	for index = 1, 2 do
		local corner = side * 2 + index
		local joined = if index == 1 then cell.Class[after + 1] else cell.Class[before + 1]
		if joined < 2 and cell.Beyond[corner] >= 2 then
			local middle = cell.Size / 2 - cell.Reach[corner] - cell.Stride[corner] / 2
			local away = math.abs(at - (if index == 1 then middle else -middle))
			if away < cell.Stride[corner] / 2 + margin then
				return true
			end
		end
	end
	return false
end

local function parked(pen: Pen, side: number)
	local cell = pen.Cell
	local lane = Ground.Parking(cell.Class[side + 1], side)
	if not lane or (cell.Kind == "Water" and cell.Open[side + 1]) then
		return
	end
	local from, to = Ground.Span(cell, side)
	local out = cell.Size / 2 - lane
	for slot = 0, (to - from - 16) // 6.2 do
		local at = from + 8 + slot * 6.2 + 2.3
		local roll = noise(cell.X * 8 + side, cell.Z * 64 + slot, cell.Seed + 143)
		local taken = Ground.Driven(cell, side, at, 4) or crossed(cell, side, at, 4)
		if roll < Ground.Parked[cell.District] and not taken then
			put(
				pen,
				cars[math.floor(roll * 500) % #cars + 1],
				side,
				at,
				out,
				Ground.Road,
				1 + math.floor(roll * 70) % 2 * 2
			)
		end
	end
end

local function esplanade(pen: Pen, side: number)
	local cell = pen.Cell
	if cell.Kind ~= "Water" or cell.Open[side + 1] then
		return
	end
	local from, to = Ground.Span(cell, side)
	local inner = cell.Size / 2 - cell.Half[side + 1] - cell.Walk[side + 1] + Ground.Rail
	local gaps = Ground.Gaps(cell, side)
	for slot = 0, (to - from - 12) // 12 do
		local at = from + 6 + slot * 12
		local open = false
		for index = 1, #gaps, 3 do
			open = open or (at > gaps[index] - 1.5 and at < gaps[index + 1] + 1.5)
		end
		if open then
			continue
		end
		if slot % 2 == 0 then
			put(pen, "Lantern", side, at, inner + 0.55, 0, 0)
		elseif noise(cell.X * 4 + side, cell.Z * 16 + slot, cell.Seed + 147) < 0.75 then
			put(pen, "Bench", side, at, inner + 0.75, 0, 2)
		end
	end
end

local function deck(pen: Pen, side: number)
	local cell = pen.Cell
	local edge = cell.Size / 2 - cell.Half[side + 1]
	local from, to = Ground.Span(cell, side)
	local count = (to - from - 9) // 10.5
	local first = (from + to - count * 10.5) / 2
	for slot = 1, count * 2 - 1, 4 do
		put(pen, "Lamp", side, first + slot * 5.25, edge - 0.75, 0, 0, 0.3, 0.3)
	end
end

local function plaque(pen: Pen)
	local cell = pen.Cell
	local size = cell.Size
	local ox, oz = cell.Spot[1] * size + size / 2, cell.Spot[2] * size + size / 2
	local x0, z0, x1, z1 = Ground.Lot(cell)
	for _, item in Landmarks.Shape(cell.Landmark).Props do
		local x, z = item.X - ox, item.Z - oz
		if x > x0 and x < x1 and z > z0 and z < z1 then
			put(pen, item.Name, 0, x, z, 0, item.Facing)
		end
	end
end

function Street.Visit(cell: Ground.Cell, visit: Visit)
	local pen: Pen = { Cell = cell, Count = 0, Loose = 0, Names = {}, Spots = {} }
	for side = 0, 3 do
		if cell.Walk[side + 1] > 0 and cell.Kind == "Water" and cell.Open[side + 1] then
			deck(pen, side)
		elseif cell.Walk[side + 1] > 0 then
			kerb(pen, side)
			carriage(pen, side)
			esplanade(pen, side)
			zone(pen, side)
			parked(pen, side)
		elseif cell.Class[side + 1] == 1 then
			service(pen, side)
		end
		crossroads(pen, side)
	end
	frontage(pen)
	works(pen)
	if cell.Kind == "Park" and not cell.Clear then
		grounds(pen)
	elseif cell.Kind == "Plaza" and cell.Landmark == 0 then
		square(pen)
	end
	if cell.Landmark > 0 then
		plaque(pen)
	end
	for _, yard in Ground.Yards(cell) do
		furnish[yard.Use](pen, yard)
	end
	settle(pen, visit)
end

function Street.Far(cell: Ground.Cell, box: Box, face: Face, gone: ((x: number, z: number) -> boolean)?)
	Street.Visit(cell, function(name, x, y, z, facing, sway)
		local module = modules[name]
		local proxy, shell = module.Proxy, module.Shell
		if not (proxy or shell) or (gone and gone(cell.X * cell.Size + x, cell.Z * cell.Size + z)) then
			return
		end
		local mx, mz = module.Size[1] / 2, module.Size[3] / 2
		for _, part in shell or none do
			local ax, az = pivot(facing, sway, mx, mz, part[4], part[6])
			local bx, bz = pivot(facing, sway, mx, mz, part[7], part[9])
			local cx, cz = pivot(facing, sway, mx, mz, part[10], part[12])
			local dx, dz = pivot(facing, sway, mx, mz, part[13], part[15])
			face(
				part[1],
				part[2],
				part[3],
				x + ax,
				y + part[5],
				z + az,
				x + bx,
				y + part[8],
				z + bz,
				x + cx,
				y + part[11],
				z + cz,
				x + dx,
				y + part[14],
				z + dz
			)
		end
		for _, part in proxy or none do
			local inset =
				math.min(0.02, (part[4] - part[1]) / 4, (part[5] - part[2]) / 4, (part[6] - part[3]) / 4)
			local x0, x1, z0, z1 = part[1] + inset, part[4] - inset, part[3] + inset, part[6] - inset
			local ax, az = pivot(facing, sway, mx, mz, x0, z1)
			local bx, bz = pivot(facing, sway, mx, mz, x1, z1)
			local cx, cz = pivot(facing, sway, mx, mz, x1, z0)
			local dx, dz = pivot(facing, sway, mx, mz, x0, z0)
			box(
				part[7],
				part[8],
				part[9],
				y + (if part[2] > 0 then part[2] + inset else 0),
				y + part[5] - inset,
				x + ax,
				z + az,
				x + bx,
				z + bz,
				x + cx,
				z + cz,
				x + dx,
				z + dz
			)
		end
	end)
end

return Street
