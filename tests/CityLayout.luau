--!strict

local layout = require("../src/shared/World/CityLayout")
assert(layout.Contact(-500, 40, 0, 1000, 0, 0, 0, 0, 30, 100, 50), "Fast horizontal sweep missed a tower")
assert(not layout.Contact(-500, 102, 0, 1000, 0, 0, 0, 0, 30, 100, 50), "Above-roof pass hit a tower")
assert(not layout.Contact(25, 120, 0, 0, -1000, 0, 0, 0, 30, 100, 50), "Street dive hit a tower")
assert(layout.Contact(0, 120, 0, 0, -1000, 0, 0, 0, 30, 100, 50), "Roof dive missed")
assert(layout.Kind(-60, 0, 11, 48) == "Wild", "Outside city footprint")
local widths = {}
for i = -48, 48 do
	local w, h, d, noise = layout.Tower(i, 0, 11)
	assert(w > 0 and d > 0 and h > 0 and noise >= 0 and noise < 1, "Invalid tower dimensions")
	widths[math.floor(w)] = true
end
local count = 0
for _ in widths do
	count += 1
end
assert(count > 15, "Expected varied tower widths")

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
