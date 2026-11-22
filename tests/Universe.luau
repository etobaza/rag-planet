--!strict

local universe = require("../src/shared/World/Universe")
local a, b, c = universe.Generate(27183), universe.Generate(27183), universe.Generate(1920)
for i, body in a do
	assert(
		body.Distance + body.Radius < 4e15 and body.Distance > body.Radius,
		"Destination outside the universe"
	)
	assert(body.Longitude == b[i].Longitude and body.Hue == b[i].Hue, "Destination seed changed")
end
assert(a[1].Distance == c[1].Distance and a[2].Longitude == c[2].Longitude, "Solar layout must stay fixed")
assert(a[4].Longitude ~= c[4].Longitude, "Galaxies must depend on the seed")
