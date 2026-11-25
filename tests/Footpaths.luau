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
local stats = { Nodes = 0, Cells = 0, Crossings = 0, Missed = 0, Seats = 0, Ports = 0, Dead = 0 }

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
	if book.Furnished then
		Street.Visit(cell, function(name, px, _py, pz, facing, sway)
			local a, b, c, d = Street.Bounds(name, px, pz, facing, sway)
			if a < c and b < d then
				table.insert(boxes, { a, b, c, d })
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
		end
		clearOf(node.X, node.Z, 0, "a node")
		if node.Kind ~= Footpaths.Seat and node.Y == 0 and not raised(node.X, node.Z) then
			fail(cell, "a node floats over the road")
		end
		if #node.Links <= 1 then
			stats.Dead += 1
		end
		for _, link in node.Links do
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
print(
	`footpaths: {stats.Cells} cells, {stats.Nodes} nodes, {stats.Seats} seats, {stats.Crossings} crossings ({stats.Missed} unmatched), {stats.Dead} dead ends, {math.round(
		furnishedTime * 1e5
	) / 100} ms furnished, {math.round(bareTime * 1e5) / 100} ms bare per cell`
)
