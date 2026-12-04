--!strict

local layout = require("../src/shared/World/CityLayout")
assert(layout.Contact(-500, 40, 0, 1000, 0, 0, 0, 0, 30, 100, 50), "Fast horizontal sweep missed a tower")
assert(not layout.Contact(-500, 102, 0, 1000, 0, 0, 0, 0, 30, 100, 50), "Above-roof pass hit a tower")
assert(not layout.Contact(25, 120, 0, 0, -1000, 0, 0, 0, 30, 100, 50), "Street dive hit a tower")
assert(layout.Contact(0, 120, 0, 0, -1000, 0, 0, 0, 30, 100, 50), "Roof dive missed")
local entered, left = layout.Contact(-115.65, 40, 0, 200, 0, 0, 0, 0, 30, 100, 50)
assert(entered and math.abs(entered - 0.5) < 1e-9, "A sweep must enter at the near wall")
assert(math.abs(left - 0.6565) < 1e-9, "A sweep must leave at the far wall")
assert(
	select(2, layout.Contact(0, 40, 0, 10, 0, 0, 0, 0, 30, 100, 50)) > 1,
	"A sweep that ends inside has not left"
)
assert(layout.Kind(-60, 0, 11, 48) == "Wild", "Outside city footprint")
local widths = {}
for i = -48, 48 do
	local w, h, d, noise = layout.Tower(i, 0, 11, 48, 96)
	assert(w > 0 and d > 0 and h > 0 and noise >= 0 and noise < 1, "Invalid tower dimensions")
	widths[math.floor(w)] = true
	local nx, ny, nz = layout.Cells(w, h, d)
	assert(ny >= 2 and ny * layout.Span == h, "Tower heights must be whole structural layers")
	assert(nx >= 4 and nx <= 12 and nz >= 4 and nz <= 12, "Unexpected structural footprint")
	assert(nx * layout.Span == w and nz * layout.Span == d, "Tower footprints must be whole structural cells")
	local shoulder = layout.Shoulder(h, noise)
	assert(
		shoulder >= layout.Span and shoulder <= h and shoulder % layout.Span == 0,
		"Shoulder off the lattice"
	)
end
local count = 0
for _ in widths do
	count += 1
end
assert(count >= 4, "Expected varied tower widths")

local function trace(x: number, z: number, dx: number, dz: number, stop: boolean): string
	local cells = {}
	layout.Trace(x, z, dx, dz, 10, 2, function(cx, cz)
		table.insert(cells, `{cx}/{cz}`)
		return stop
	end)
	return table.concat(cells, " ")
end
assert(trace(-1000, 0, 2000, 0, false) == "-2/0 -1/0 0/0 1/0 2/0", "A fast pass must test all crossed plots")
assert(
	trace(40, 40, -80, -80, false) == "2/2 1/1 0/0 -1/-1 -2/-2",
	"Diagonal intersections must stay in travel order"
)
assert(trace(0, 0, 0, 0, false) == "0/0", "A vertical dive must still test its plot")
assert(trace(0, 40, 20, 0, false) == "", "A segment outside the city must skip tower tests")
assert(trace(0, 0, 400, 0, true) == "0/0", "A slow pilot must stop on first contact")
