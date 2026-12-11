--!strict

local Catalog = require("./Catalog")
local Ground = require("./Ground")
local Mesh = require("./Mesh")
local Street = require("./Street")

export type Field = {
	X: number,
	Z: number,
	Count: number,
	Names: { string },
	Spots: { number },
	Boxes: { number },
	Tall: { number },
}

local Knock = {}
local modules: { [string]: Mesh.Module } = {}
for _, module in Catalog do
	modules[module.Name] = module
end
local bases: { [string]: { number } } = {}
local blocks: { [string]: { number } } = {}
local thin, cover, extra, split = 0.12, 0.6, 2, 2.4
local turn = Ground.Turn

local function footprint(result: Mesh.Result): { number }
	local huge = math.huge
	local found = { huge, huge, -huge, -huge, result.High[2] }
	for _, surface in result.Surfaces do
		local quads = surface.Quads
		for at = 1, #quads, 12 do
			if math.min(quads[at + 1], quads[at + 4], quads[at + 7], quads[at + 10]) >= split then
				continue
			end
			for corner = at, at + 9, 3 do
				found[1], found[2] = math.min(found[1], quads[corner]), math.min(found[2], quads[corner + 2])
				found[3], found[4] = math.max(found[3], quads[corner]), math.max(found[4], quads[corner + 2])
			end
		end
	end
	if found[1] > found[3] then
		found[1], found[2], found[3], found[4] = result.Low[1], result.Low[3], result.High[1], result.High[3]
	end
	return found
end

local function volume(all: { number }, at: number): number
	return (all[at + 3] - all[at]) * (all[at + 4] - all[at + 1]) * (all[at + 5] - all[at + 2])
end

local function add(found: { number }, all: { number }, at: number)
	local size = #found
	for axis = 0, 2 do
		local low, high = all[at + axis], all[at + axis + 3]
		local pad = math.max(0, thin - (high - low)) / 2
		found[size + axis + 1], found[size + axis + 4] = low - pad, high + pad
	end
end

local function colliders(result: Mesh.Result): { number }
	local all = result.Solids
	local stem, reach = 0, 0
	for at = 1, #all, 6 do
		if all[at + 1] < 0.3 and all[at + 4] > reach then
			stem, reach = at, all[at + 4]
		end
	end
	local picked: { number } = {}
	if stem > 0 then
		table.insert(picked, stem)
	end
	for _ = 1, extra do
		local best, most = 0, 0
		for at = 1, #all, 6 do
			if not table.find(picked, at) and volume(all, at) > most then
				best, most = at, volume(all, at)
			end
		end
		if best > 0 then
			table.insert(picked, best)
		end
	end
	local found: { number } = {}
	local top = 0
	for _, at in picked do
		add(found, all, at)
		top = math.max(top, all[at + 4])
	end
	if stem == 0 or top < result.High[2] * cover then
		found = {}
		add(found, { result.Low[1], 0, result.Low[3], result.High[1], result.High[2], result.High[3] }, 1)
	end
	return found
end

function Knock.Learn(name: string, result: Mesh.Result)
	if not bases[name] then
		bases[name], blocks[name] = footprint(result), colliders(result)
	end
end

function Knock.Warm(name: string)
	if not bases[name] and modules[name] then
		Knock.Learn(name, Mesh.Build(modules[name]))
	end
end

function Knock.Names(): { string }
	local names: { string } = {}
	for _, module in Catalog do
		if module.Socket == "Street" then
			table.insert(names, module.Name)
		end
	end
	return names
end

local function base(name: string): { number }
	Knock.Warm(name)
	return bases[name]
end

local function corner(
	module: Mesh.Module,
	facing: number,
	sway: number,
	px: number,
	pz: number
): (number, number)
	local mx, mz = module.Size[1] / 2, module.Size[3] / 2
	local cos, sin = math.cos(sway), math.sin(sway)
	local dx, dz = px - mx, pz - mz
	return turn(facing, mx + dx * cos + dz * sin, mz - dx * sin + dz * cos)
end

function Knock.From(cellX: number, cellZ: number, names: { string }, spots: { number }): Field
	local boxes: { number }, tall: { number } = table.create(#names * 4), table.create(#names)
	for index, name in names do
		local at = index * 5 - 4
		local x, y, z, facing, sway = spots[at], spots[at + 1], spots[at + 2], spots[at + 3], spots[at + 4]
		local module, low = modules[name], base(name)
		local ax, az = corner(module, facing, sway, low[1], low[2])
		local bx, bz = corner(module, facing, sway, low[3], low[2])
		local cx, cz = corner(module, facing, sway, low[3], low[4])
		local dx, dz = corner(module, facing, sway, low[1], low[4])
		local to = index * 4 - 3
		boxes[to], boxes[to + 1] = x + math.min(ax, bx, cx, dx), z + math.min(az, bz, cz, dz)
		boxes[to + 2], boxes[to + 3] = x + math.max(ax, bx, cx, dx), z + math.max(az, bz, cz, dz)
		tall[index] = y + low[5]
	end
	return { X = cellX, Z = cellZ, Count = #names, Names = names, Spots = spots, Boxes = boxes, Tall = tall }
end

function Knock.Field(cell: Ground.Cell): Field
	local names: { string }, spots: { number } = {}, {}
	if cell.Kind ~= "Wild" then
		Street.Visit(cell, function(name, x, y, z, facing, sway)
			table.insert(names, name)
			table.move({ x, y, z, facing, sway }, 1, 5, #spots + 1, spots)
		end)
	end
	return Knock.From(cell.X, cell.Z, names, spots)
end

function Knock.Centre(field: Field, index: number): (number, number)
	local at = index * 4 - 3
	local boxes = field.Boxes
	return (boxes[at] + boxes[at + 2]) / 2, (boxes[at + 1] + boxes[at + 3]) / 2
end

function Knock.Circle(field: Field, x: number, z: number, radius: number, visit: (index: number) -> ())
	local boxes = field.Boxes
	local limit = radius * radius
	for index = 1, field.Count do
		local at = index * 4 - 3
		local dx = math.max(boxes[at] - x, 0, x - boxes[at + 2])
		local dz = math.max(boxes[at + 1] - z, 0, z - boxes[at + 3])
		if dx * dx + dz * dz <= limit then
			visit(index)
		end
	end
end

local function slab(origin: number, delta: number, low: number, high: number): (number, number)
	if math.abs(delta) < 1e-9 then
		if origin < low or origin > high then
			return 2, -1
		end
		return -math.huge, math.huge
	end
	local a, b = (low - origin) / delta, (high - origin) / delta
	return math.min(a, b), math.max(a, b)
end

function Knock.Sweep(
	field: Field,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	half: number,
	visit: (index: number) -> ()
)
	local boxes = field.Boxes
	local dx, dz = bx - ax, bz - az
	local x0, x1 = math.min(ax, bx) - half, math.max(ax, bx) + half
	local z0, z1 = math.min(az, bz) - half, math.max(az, bz) + half
	for index = 1, field.Count do
		local at = index * 4 - 3
		local low, front, high, back = boxes[at], boxes[at + 1], boxes[at + 2], boxes[at + 3]
		if low > x1 or high < x0 or front > z1 or back < z0 then
			continue
		end
		local a, b = slab(ax, dx, low - half, high + half)
		local c, d = slab(az, dz, front - half, back + half)
		if math.max(a, c, 0) <= math.min(b, d, 1) then
			visit(index)
		end
	end
end

function Knock.Ray(
	field: Field,
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number,
	accept: ((field: Field, index: number) -> boolean)?
): (number?, number)
	local boxes, tall, spots = field.Boxes, field.Tall, field.Spots
	local best: number?, nearest = nil, 1
	for index = 1, field.Count do
		local at = index * 4 - 3
		local a, b = slab(ox, dx, boxes[at], boxes[at + 2])
		local c, d = slab(oz, dz, boxes[at + 1], boxes[at + 3])
		local e, f = slab(oy, dy, spots[index * 5 - 3], tall[index])
		local enter = math.max(a, c, e, 0)
		if enter <= math.min(b, d, f, nearest) and (not accept or accept(field, index)) then
			best, nearest = index, enter
		end
	end
	return best, nearest
end

function Knock.Far(name: string): boolean
	local module = modules[name]
	return module ~= nil and (module.Proxy ~= nil or module.Shell ~= nil)
end

function Knock.Blocks(name: string): { number }
	Knock.Warm(name)
	return blocks[name]
end

return Knock
