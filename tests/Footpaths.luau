--!strict

local Layout = require("../src/shared/World/CityLayout")
local Footing = require("../src/client/Controllers/FlightController/Kit/Footing")
local Ground = require("../src/client/Controllers/FlightController/Kit/Ground")
local Street = require("../src/client/Controllers/FlightController/Kit/Street")
local Footpaths = require("../src/client/Controllers/FlightController/Footpaths")

local seed, radius, size = 11, 48, 96
local reach = size / 2

local function describe(x: number, z: number): Ground.Cell
	return Layout.Describe(x, z, seed, radius, size)
end

local furnished = Footpaths.Book(describe, true, 4096)
local bare = Footpaths.Book(describe, false, 4096)
local roll: any = {
	NextNumber = function()
		return 0.5
	end,
}
local stats = { Nodes = 0, Cells = 0, Crossings = 0, Missed = 0, Seats = 0, Ports = 0, Dead = 0 }
local lanes = { Length = 0, Apart = 0 }

local function fail(cell: Ground.Cell, message: string)
	error(`[defect] FlightController/Footpaths.luau: {message} in cell {cell.X}/{cell.Z} ({cell.Kind})`, 0)
end

local function inside(rect: { number }, x: number, z: number, pad: number): boolean
	return x > rect[1] - pad and x < rect[3] + pad and z > rect[2] - pad and z < rect[4] + pad
end

local function check(book: Footpaths.Book, x: number, z: number)
	local cell = describe(x, z)
	local paths = Footpaths.Cell(book, x, z)
	local tower = cell.Tower
	local towerRect = if tower then { tower[1], tower[3], tower[2], tower[4] } else nil
	local boxes: { { number } } = {}
	local cars: { { number } } = {}
	if book.Furnished then
		Street.Visit(cell, function(name, px, _py, pz, facing, sway)
			local a, b, c, d = Street.Bounds(name, px, pz, facing, sway)
			if a < c and b < d then
				table.insert(boxes, { a, b, c, d })
				if string.find(name, "^Car") then
					table.insert(cars, { a, b, c, d })
				end
			end
		end)
	end
	local rects = Footing.Slabs(cell)
	local function raised(px: number, pz: number): boolean
		for at = 1, #rects, 6 do
			if
				rects[at + 4] >= 0
				and inside({ rects[at], rects[at + 1], rects[at + 2], rects[at + 3] }, px, pz, -0.01)
			then
				return true
			end
		end
		return false
	end
	local function clearOf(px: number, pz: number, pad: number, what: string)
		if towerRect and inside(towerRect, px, pz, 0.3) then
			fail(cell, `{what} at {px}/{pz} stands in the tower`)
		end
		for _, box in boxes do
			if inside(box, px, pz, pad) then
				fail(cell, `{what} at {px}/{pz} stands in furniture`)
			end
		end
	end
	local function kept(node: Footpaths.Node, link: Footpaths.Link)
		local other, target = Footpaths.Resolve(book, paths, link, true)
		if not other or not target or link.Kind == Footpaths.Sit then
			return
		end
		local fx: number?, fz: number? = nil, nil
		local crossing = link.Kind == Footpaths.Cross
		Footpaths.Trace(paths, node, link, other, target, Footpaths.Breadth, function(to, lx, _y, lz)
			local px, pz = lx + (to.X - x) * size, lz + (to.Z - z) * size
			if fx and fz then
				for t = 0, 1, 0.1 do
					local sx, sz = fx + (px - fx) * t, fz + (pz - fz) * t
					if math.abs(sx) > reach or math.abs(sz) > reach then
						continue
					elseif not crossing then
						clearOf(sx, sz, -0.15, "a walker keeping right")
					end
					for _, car in if crossing then cars else {} do
						if inside(car, sx, sz, 0.3) then
							fail(cell, "a parked car blocks a crossing")
						end
					end
				end
			end
			fx, fz = px, pz
		end)
		if link.Kind == Footpaths.Walk and link.To then
			local dx, dz = target.X - node.X, target.Z - node.Z
			local ax, az = Footpaths.Aside(node, dx, dz, 0.5)
			local bx, bz = Footpaths.Aside(node, -dx, -dz, 0.5)
			local length = math.sqrt(dx * dx + dz * dz)
			lanes.Length += length
			lanes.Apart += if (ax - bx) ^ 2 + (az - bz) ^ 2 > 0.95 ^ 2 then length else 0
		end
	end
	stats.Cells += 1
	for _, node in paths.Nodes do
		stats.Nodes += 1
		if math.abs(node.X) > reach + 0.01 or math.abs(node.Z) > reach + 0.01 then
			fail(cell, "a node leaves its cell")
		end
		if node.Kind == Footpaths.Seat then
			stats.Seats += 1
			if #node.Links == 0 and book.Furnished then
				continue
			end
			local _, out = Footpaths.Choose(book, paths, node, nil, roll, false, true)
			if not out then
				fail(cell, "nobody can leave a bench")
			end
		end
		clearOf(node.X, node.Z, 0, "a node")
		if node.Kind ~= Footpaths.Seat and node.Y == 0 and not raised(node.X, node.Z) then
			fail(cell, "a node floats over the road")
		end
		if #node.Links <= 1 then
			stats.Dead += 1
		end
		for _, link in node.Links do
			kept(node, link)
			local points = table.clone(link.Bend or {})
			if link.To then
				local target = link.To :: Footpaths.Node
				table.move({ target.X, target.Y, target.Z }, 1, 3, #points + 1, points)
			end
			if link.Kind ~= Footpaths.Cross then
				local fx, fz = node.X, node.Z
				for at = 1, #points, 3 do
					local px, pz = points[at], points[at + 2]
					for t = 0.1, 0.95, 0.1 do
						local sx, sz = fx + (px - fx) * t, fz + (pz - fz) * t
						if math.abs(sx) <= reach and math.abs(sz) <= reach then
							clearOf(sx, sz, -0.15, "a path")
						end
					end
					fx, fz = px, pz
				end
			end
			if link.Port then
				stats.Ports += 1
				local other, target = Footpaths.Resolve(book, paths, link, true)
				local neighbour =
					describe(x + (link.Port :: Footpaths.Port).DX, z + (link.Port :: Footpaths.Port).DZ)
				if link.Kind == Footpaths.Cross then
					stats.Crossings += 1
					local walkable = (
						neighbour.Kind == "Tower"
						or neighbour.Kind == "Park"
						or neighbour.Kind == "Plaza"
					) and not neighbour.Clear
					if walkable and not (other and target) then
						stats.Missed += 1
					end
				end
			end
		end
	end
end

local function back()
	local paths = Footpaths.Cell(furnished, 0, 12)
	for _, node in paths.Nodes do
		for _, link in node.Links do
			local came = link.To
			if came and #node.Links > 1 then
				local _, target = Footpaths.Choose(
					furnished,
					paths,
					node,
					came,
					roll,
					true,
					true,
					function(_, spot)
						return spot == came
					end
				)
				assert(
					target == came,
					"[defect] FlightController/Footpaths.luau: a walker with no other way on will not turn back"
				)
			end
		end
	end
end
back()

local started = os.clock()
for x = -36, 36, 3 do
	for z = -40, 40, 3 do
		check(furnished, x, z)
	end
end
local furnishedTime = (os.clock() - started) / stats.Cells
local cells = stats.Cells
started = os.clock()
for x = -36, 36, 3 do
	for z = -40, 40, 3 do
		check(bare, x + 1, z + 1)
	end
end
local bareTime = (os.clock() - started) / (stats.Cells - cells)
assert(
	stats.Missed <= stats.Crossings * 0.02,
	`[defect] FlightController/Footpaths.luau: {stats.Missed} of {stats.Crossings} crossings lead nowhere`
)
assert(
	lanes.Apart >= lanes.Length * 0.97,
	`[defect] FlightController/Footpaths.luau: walkers meet head on along {math.round(
		100 - lanes.Apart / lanes.Length * 100
	)}% of the sidewalks`
)
print(
	`footpaths: {stats.Cells} cells, {stats.Nodes} nodes, {stats.Seats} seats, {stats.Crossings} crossings ({stats.Missed} unmatched), {stats.Dead} dead ends, {math.round(
		furnishedTime * 1e5
	) / 100} ms furnished, {math.round(bareTime * 1e5) / 100} ms bare per cell`
)
