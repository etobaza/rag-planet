--!strict

local Layout = require("../src/shared/World/CityLayout")
local Ground = require("../src/client/Controllers/FlightController/Kit/Ground")
local Street = require("../src/client/Controllers/FlightController/Kit/Street")
local Catalog = require("../src/client/Controllers/FlightController/Kit/Catalog")
local Mesh = require("../src/client/Controllers/FlightController/Kit/Mesh")
local Footing = require("../src/client/Controllers/FlightController/Kit/Footing")
local Hull = require("../src/client/Controllers/FlightController/Kit/Hull")

local seed, radius, size = 11, 48, 96
local step = 0.3
local count = math.floor(size / step)
local hits = buffer.create(count * count)
local budget = 9000

local function sample(value: number): number
	return math.ceil((value + size / 2) / step - 0.37)
end

local function cover(x0: number, z0: number, x1: number, z1: number)
	for k = math.max(0, sample(z0)), math.min(count - 1, sample(z1) - 1) do
		for i = math.max(0, sample(x0)), math.min(count - 1, sample(x1) - 1) do
			buffer.writeu8(hits, k * count + i, buffer.readu8(hits, k * count + i) + 1)
		end
	end
end

local function check(x: number, z: number, near: boolean): { number }
	local cell = Layout.Describe(x, z, seed, radius, size)
	local layers = { 0, 0, 0, 0, 0, 0, 0 }
	local where = `cell {x}/{z} ({cell.Kind})`
	buffer.fill(hits, 0, 0)
	local function fail(message: string)
		error(`[defect] Kit/Ground.luau: {message} {where}`, 0)
	end
	local function emit(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		if not (Ground.Tones[layer] and Ground.Tones[layer][tone]) then
			fail("unknown tone at")
		end
		layers[layer] += 1
		local limit = size / 2 + 0.001
		if
			math.max(math.abs(ax), math.abs(az), math.abs(bx), math.abs(bz), math.abs(cx), math.abs(cz))
			> limit
		then
			fail("a quad leaves")
		end
		if math.max(math.abs(dx), math.abs(dz)) > limit then
			fail("a quad leaves")
		end
		local raised = math.min(ay, by, cy, dy) > Ground.Brim + 0.01
		local sunken = math.max(ay, by, cy, dy) < Ground.Under - 0.5
		if normal == 6 or (normal == 5 and (raised or sunken)) then
			if (cx - ax) * (bz - az) == 0 and (bx - ax) * (cz - az) == 0 then
				fail("a structure quad has no area at")
			end
			return
		end
		if normal ~= 5 then
			local ux, uy, uz = cx - ax, cy - ay, cz - az
			local vx, vy, vz = dx - bx, dy - by, dz - bz
			local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
			local direction = Hull.Directions[normal]
			local length = math.sqrt(nx * nx + ny * ny + nz * nz)
			if
				not direction
				or length < 1e-9
				or nx * direction[1] + ny * direction[2] + nz * direction[3] < 0.9 * length
			then
				fail("a kerb faces inward at")
			end
			return
		end
		if ay ~= by or by ~= cy or cy ~= dy or (cz - az) * (dx - bx) - (cx - ax) * (dz - bz) <= 0 then
			fail("a tilted or flipped ground quad at")
		end
		if near or ay <= Ground.Under + 0.001 then
			cover(math.min(ax, cx), math.min(az, cz), math.max(ax, cx), math.max(az, cz))
		end
	end
	if near then
		Ground.Near(cell, emit)
	else
		Ground.Far(cell, emit)
	end
	Ground.Works(
		cell,
		function(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, piece, owner)
			if piece < 0 or owner < 0 or owner > 2 or (owner > 0 and cell.Kind ~= "Water") then
				fail("a works quad has a bad piece at")
			end
			emit(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		end,
		near
	)
	local solid = cell.Kind == "Tower" or cell.Kind == "Park" or cell.Kind == "Plaza"
	for at = 0, count * count - 1 do
		local seen = buffer.readu8(hits, at)
		if seen == 1 or (seen == 0 and not solid) or (seen > 1 and not near) then
			continue
		end
		local i, k = at % count, at // count
		local spot = `({(i + 0.37) * step - size / 2}, {(k + 0.37) * step - size / 2}) of`
		fail(if seen == 0 then `the ground has a hole at {spot}` else `{seen} ground quads overlap at {spot}`)
	end
	return layers
end

local modules: { [string]: Mesh.Module } = {}
for _, module in Catalog do
	modules[module.Name] = module
	local envelope = Mesh.Envelope(module)
	for _, box in module.Proxy or {} do
		for axis = 1, 3 do
			assert(
				box[axis] >= 0 and box[axis + 3] > box[axis] and box[axis + 3] <= envelope[axis] + 1e-6,
				`[defect] Kit/Modules/{module.Name}.luau: a far box leaves the module`
			)
		end
	end
	for _, face in module.Shell or {} do
		assert(
			#face == 15,
			`[defect] Kit/Modules/{module.Name}.luau: a far face needs a colour and four corners`
		)
		for at = 4, 15 do
			assert(
				face[at] >= 0 and face[at] <= envelope[(at - 4) % 3 + 1] + 1e-6,
				`[defect] Kit/Modules/{module.Name}.luau: a far face leaves the module`
			)
		end
	end
end

local busiest = 0
local function furnish(x: number, z: number)
	local cell = Layout.Describe(x, z, seed, radius, size)
	local slabs = Footing.Slabs(cell)
	assert(
		#slabs % 6 == 0 and (#slabs > 0 or cell.Kind == "Water"),
		`[defect] Kit/Footing.luau: wrong walking slabs for cell {x}/{z} ({cell.Kind})`
	)
	local blocks = Footing.Blocks(cell)
	assert(#blocks % 10 == 0, `[defect] Kit/Ground.luau: malformed walking blocks in cell {x}/{z}`)
	for at = 1, #blocks, 10 do
		local length = math.sqrt((blocks[at + 3] - blocks[at]) ^ 2 + (blocks[at + 5] - blocks[at + 2]) ^ 2)
		local middle = math.max(
			math.abs(blocks[at] + blocks[at + 3]),
			math.abs(blocks[at + 2] + blocks[at + 5])
		) / 2
		assert(
			length > 0.05 and blocks[at + 6] > 0.05 and blocks[at + 7] > 0.05 and middle <= size / 2 + 0.001,
			`[defect] Kit/Ground.luau: a walking block is empty or leaves cell {x}/{z}`
		)
	end
	for at = 1, #slabs, 6 do
		local reach = size / 2 + 0.001
		assert(
			slabs[at] >= -reach
				and slabs[at + 1] >= -reach
				and slabs[at + 2] <= reach
				and slabs[at + 3] <= reach
				and slabs[at + 2] > slabs[at]
				and slabs[at + 3] > slabs[at + 1]
				and slabs[at + 4] <= 100
				and slabs[at + 5] > 0,
			`[defect] Kit/Footing.luau: a walking slab leaves cell {x}/{z} or is empty`
		)
	end
	local tower = cell.Tower
	local placed, boxes = 0, 0
	local spans: { { any } } = {}
	local walls: { { number } } = {}
	for dz = -1, 1 do
		for dx = -1, 1 do
			local nx, nz = x + dx, z + dz
			if
				math.max(math.abs(nx), math.abs(nz)) < radius
				and Layout.Kind(nx, nz, seed, radius) == "Tower"
			then
				local beside = Layout.Describe(nx, nz, seed, radius, size).Tower :: { number }
				local ox, oz = dx * size, dz * size
				table.insert(walls, { beside[1] + ox, beside[3] + oz, beside[2] + ox, beside[4] + oz })
			end
		end
	end
	Street.Visit(cell, function(name, px, py, pz, turn, sway)
		local module = modules[name]
		assert(
			module and module.Socket == "Street",
			`[defect] Kit/Street.luau: {name} is not a street module`
		)
		local span = { name, Street.Bounds(name, px, pz, turn, sway) }
		local room = if module.Organic then 1.6 else 0
		for _, wall in walls do
			for band = 2, 6, 4 do
				assert(
					name == "Scaffold"
						or span[band] > span[band + 2]
						or span[band] >= wall[3] + room
						or wall[1] - room >= span[band + 2]
						or span[band + 1] >= wall[4] + room
						or wall[2] - room >= span[band + 3],
					`[defect] Kit/Street.luau: {name} reaches into a tower at cell {x}/{z}`
				)
			end
		end
		for _, other in spans do
			for band = 2, 6, 4 do
				assert(
					span[band] >= other[band + 2]
						or other[band] >= span[band + 2]
						or span[band + 1] >= other[band + 3]
						or other[band + 1] >= span[band + 3],
					`[defect] Kit/Street.luau: {name} overlaps {other[1]} in cell {x}/{z}`
				)
			end
		end
		table.insert(spans, span)
		local cx, cz = Ground.Turn(turn, module.Size[1] / 2, module.Size[3] / 2)
		local mx, mz = px + cx, pz + cz
		assert(
			math.abs(mx) <= size / 2 + 4 and math.abs(mz) <= size / 2 + 4 and (py == 0 or py == Ground.Road),
			`[defect] Kit/Street.luau: {name} placed off cell {x}/{z}`
		)
		assert(
			not tower
				or mx < tower[1] + 0.4
				or mx > tower[2] - 0.4
				or mz < tower[3] + 0.4
				or mz > tower[4] - 0.4,
			`[defect] Kit/Street.luau: {name} stands inside the tower of cell {x}/{z}`
		)
		placed += 1
	end)
	for _, yard in Ground.Yards(cell) do
		assert(
			(yard.Use ~= "Parking" and yard.Use ~= "Service") or Ground.Entry(cell, yard),
			`[defect] Kit/Ground.luau: a {yard.Use} yard has no way in at cell {x}/{z}`
		)
	end
	for side = 0, 3 do
		local edge = size / 2 - cell.Half[side + 1]
		for _, span in spans do
			local along, out = Ground.Turn(4 - side, (span[2] + span[4]) / 2, (span[3] + span[5]) / 2)
			assert(
				span[2] > span[4]
					or out <= edge - cell.Walk[side + 1]
					or out >= edge
					or not Ground.Driven(cell, side, along, 0),
				`[defect] Kit/Street.luau: {span[1]} stands in a driveway of cell {x}/{z}`
			)
		end
	end
	Street.Far(cell, function()
		boxes += 1
	end, function()
		boxes += 1 / 6
	end)
	assert(placed <= Street.Limit, `[defect] Kit/Street.luau: {placed} props in cell {x}/{z}`)
	busiest = math.max(busiest, boxes)
end

local kinds: { [string]: number } = {}
local tested = 0
for z = -47, 47 do
	for x = -47, 47 do
		local kind = Layout.Kind(x, z, seed, radius)
		kinds[kind] = (kinds[kind] or 0) + 1
		if kinds[kind] % (if kind == "Tower" then 29 else 11) == 1 then
			check(x, z, true)
			check(x, z, false)
			furnish(x, z)
			tested += 1
		end
	end
end
assert(tested >= 60, "The ground test sampled too few cells")
local marked: { [number]: boolean } = {}
for z = -48, 48 do
	for x = -48, 48 do
		local id = Layout.Landmark(x, z)
		if id > 0 then
			marked[id] = true
			check(x, z, true)
			check(x, z, false)
			furnish(x, z)
		end
	end
end
assert(#marked == Layout.Landmarks, "The island lost a landmark")
for _, kind in { "Tower", "Park", "Plaza", "Water" } do
	assert(kinds[kind], `The city has no {kind} cell`)
end

local worst, distant, landmarks = 0, 0, 0
for _, corner in
	{
		{ -6, -6 },
		{ 0, 0 },
		{ 6, -18 },
		{ -12, 6 },
		{ 12, -30 },
		{ 12, -24 },
		{ 6, 6 },
		{ 36, -18 },
		{ 36, -12 },
		{ 36, -6 },
		{ 0, -12 },
		{ -6, -48 },
		{ 0, 42 },
		{ -6, 12 },
	}
do
	local totals = { 0, 0, 0, 0, 0, 0, 0 }
	local far = 0
	for dz = 0, 5 do
		for dx = 0, 5 do
			local cell = Layout.Describe(corner[1] + dx, corner[2] + dz, seed, radius, size)
			Ground.Near(cell, function(layer)
				totals[layer] += 1
			end)
			Ground.Works(cell, function(layer)
				totals[layer] += 1
			end, true)
			Ground.Far(cell, function()
				far += 1
			end)
			Ground.Works(cell, function()
				far += 1
			end, false)
		end
	end
	local named = false
	for dz = 0, 5 do
		for dx = 0, 5 do
			named = named or Layout.Landmark(corner[1] + dx, corner[2] + dz) > 0
		end
	end
	worst = math.max(worst, table.unpack(totals))
	if named then
		landmarks = math.max(landmarks, far)
	else
		distant = math.max(distant, far)
	end
end
assert(busiest <= 400, `[defect] Kit/Street.luau: {busiest} far boxes in one cell`)
assert(worst <= budget, `[defect] Kit/Ground.luau: {worst} quads in one layer of a chunk exceeds {budget}`)
assert(distant <= 700, `[defect] Kit/Ground.luau: {distant} far quads in a chunk exceeds 700`)
assert(
	landmarks <= 1400,
	`[defect] Kit/Landmarks.luau: {landmarks} far quads in a landmark chunk exceeds 1400`
)
print(`ground: busiest chunk layer {worst} quads, far {distant}, landmark far {landmarks}`)
