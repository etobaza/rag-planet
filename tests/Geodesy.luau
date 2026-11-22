--!strict

local geo = require("../src/shared/World/Geodesy")
local radius = 6371000
for _, origin in { { 0, 179.999 }, { 89.999, 47 }, { -89.9, -120 }, { 40.72, -74.01 } } do
	local lat, lon = math.rad(origin[1]), math.rad(origin[2])
	for _, offset in { { 2, -1 }, { 120000, 58 }, { 0, 0 }, { -480000, 93000 } } do
		local a, b = geo.Offset(lat, lon, offset[1], offset[2], radius)
		local east, north = geo.Relative(lat, lon, a, b, radius)
		assert(
			math.abs(east - offset[1]) < 1e-6 and math.abs(north - offset[2]) < 1e-6,
			"Geodesic round trip lost precision"
		)
	end
end
local _, _, antipode = geo.Relative(0, 0, 0, math.pi, radius)
assert(math.abs(antipode - math.pi * radius) < 1e-6, "Incorrect antipodal distance")
