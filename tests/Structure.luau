--!strict

local structure = require("../src/shared/World/Structure")

local grid = structure.Grid(24, 60, 24, 4, 10, 4)
local rows = { -9, -3, 3, 9 }

local function volume(mask: buffer): number
	local boxes = {}
	local total = 0
	for index = 0, structure.Boxes(grid, mask, boxes) - 1 do
		local at = index * 6
		total += (boxes[at + 2] - boxes[at + 1]) * (boxes[at + 4] - boxes[at + 3]) * (boxes[at + 6] - boxes[at + 5])
	end
	return total
end

local tower = structure.Full(grid)
assert(structure.Count(tower) == 160, "A full grid must hold every cell")
assert(structure.Boxes(grid, tower, {}) == 1, "An intact tower must merge into one box")
local entry = structure.Trace(grid, tower, -112, 30, 0, 200, 0, 0)
assert(entry and math.abs(entry - 0.5) < 1e-9, "A pass must report where it meets the wall")
assert(structure.Trace(grid, tower, -100, 70, 0, 200, 0, 0) == nil, "A pass above the roof must miss")
assert(structure.Trace(grid, tower, 0, 200, 0, 0, -400, 0), "A dive must hit the roof")

assert(
	structure.Carve(grid, tower, -100, 33, 3, 100, 33, 3, 2) == 4,
	"A thin pass must punch one row of cells"
)
assert(structure.Trace(grid, tower, -100, 33, 3, 200, 0, 0) == nil, "A punched tunnel must stay open")
assert(structure.Trace(grid, tower, -100, 39, 3, 200, 0, 0), "Cells beside a tunnel must still block")
assert(structure.Settle(grid, tower, 3) == 0, "A tunnel must not bring the tower down")
assert(volume(tower) == 156, "Merged boxes must cover exactly the standing cells")
assert(
	structure.Live(grid, tower, 0, 4, 2) and not structure.Live(grid, tower, 0, 5, 2),
	"Wrong cell removed"
)
assert(not structure.Live(grid, tower, 4, 0, 0), "Cells outside the grid are never standing")

local severed = structure.Full(grid)
for _, z in rows do
	structure.Carve(grid, severed, -100, 33, z, 100, 33, z, 2)
end
local fallen = buffer.create(grid.Bytes)
assert(structure.Settle(grid, severed, 3, fallen) == 64, "Floors above a severed storey must fall")
assert(structure.Count(fallen) == 64 and structure.Count(severed) == 80, "Fallen cells must be reported")

local undercut = structure.Full(grid)
for index = 1, 3 do
	structure.Carve(grid, undercut, -100, 3, rows[index], 100, 3, rows[index], 2)
end
structure.Carve(grid, undercut, -3, 3, 9, 100, 3, 9, 2)
assert(structure.Count(undercut) == 145, "The undercut must leave one ground cell")
assert(structure.Settle(grid, undercut, 3) == 144, "One cell cannot carry a whole tower")
assert(structure.Count(undercut) == 1, "The surviving ground cell must stand")

local sliver = structure.Full(grid)
for index = 1, 3 do
	for layer = 0, 9 do
		structure.Carve(grid, sliver, -100, layer * 6 + 3, rows[index], 100, layer * 6 + 3, rows[index], 2)
	end
end
assert(structure.Settle(grid, sliver, 3) == 0, "A thin wall carrying only itself must stand")

local crater = structure.Full(grid)
assert(
	structure.Carve(grid, crater, 0, 30, 0, 0, 30, 0, 500) == 160,
	"A blast around the tower must remove it"
)
assert(structure.Count(crater) == 0 and structure.Boxes(grid, crater, {}) == 0, "Nothing may remain")

local first, second = structure.Full(grid), structure.Full(grid)
for _, mask in { first, second } do
	structure.Carve(grid, mask, -7.25, 12.5, 4.75, 9.5, 31.25, -2.5, 6.75)
	structure.Settle(grid, mask, 3)
end
assert(buffer.tostring(first) == buffer.tostring(second), "The same hit must always leave the same cells")
