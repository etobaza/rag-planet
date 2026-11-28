--!strict

local Layout = require("../src/shared/Sandbox/Layout")

local zones = Layout.Zones
local collisions = Layout.Collisions(zones)
assert(#collisions == 0, "Overlapping playground zones: " .. table.concat(collisions, ", "))
local outside = Layout.Outside(zones, Layout.Width, Layout.Depth)
assert(#outside == 0, "Zones outside the site: " .. table.concat(outside, ", "))

local names: { [string]: boolean } = {}
for _, zone in zones do
	assert(not names[zone.Name], "Duplicate zone name " .. zone.Name)
	names[zone.Name] = true
	assert(zone.W > 0 and zone.D > 0, "Empty zone " .. zone.Name)
	assert(zone.Module ~= nil or zone.Model ~= nil, "Zone without a builder " .. zone.Name)
end

local open = Layout.Open(zones, Layout.Width, Layout.Depth, 16, 6)
assert(#open >= 87, `Only {#open} open lawn points for 43 spawns and 44 wander points`)
local spawns = Layout.Pick(open, 43, 0)
local wander = Layout.Pick(open, 44, 0.5)
assert(#spawns == 43 and #wander == 44, "Spawn or wander picks are short")
for _, point in spawns do
	assert(Layout.Free(zones, point.X, point.Z, 6), "Spawn point inside a zone")
end

local lanes = Layout.Lanes(zones, Layout.Width, Layout.Depth, 9)
assert(#lanes == 9, `Only {#lanes} rider lanes`)
for _, lane in lanes do
	assert(lane.To.X - lane.From.X >= 72, "Rider lane too short")
end

local function count(kind: string, minimum: number)
	local total = Layout.Count(kind)
	assert(total >= minimum, `{kind}: {total} < {minimum}`)
end
count("Toy", 22)
count("Hazard", 8)
count("Breakable", 16)

local benches = 0
for _, zone in zones do
	if zone.Model == "Bench" or zone.Model == "LogBench" then
		benches += 1
	end
end
assert(benches >= 13, `Only {benches} benches`)

local a = { Name = "A", Kind = "Toy", X = 0, Z = 0, W = 10, D = 4, Turn = 1, Options = {} }
local b = { Name = "B", Kind = "Toy", X = 6, Z = 0, W = 2, D = 2, Turn = 0, Options = {} }
local x0, x1, z0, z1 = Layout.Footprint(a)
assert(x0 == -2 and x1 == 2 and z0 == -5 and z1 == 5, "Quarter turn must swap the footprint")
assert(#Layout.Collisions({ a, b }) == 0, "Turned zones must not report a false overlap")
b.X = 4.5
assert(#Layout.Collisions({ a, b }) == 1, "Close zones must report an overlap")

local holes = Layout.Sunken()
assert(Layout.Sunken() == holes, "Sunken rects must be cached")
assert(#holes >= 5, "Sunken pools and pits must cut the lawn")
local tiles = Layout.Tiles(Layout.Width, Layout.Depth, holes)
local area = 0
for _, tile in tiles do
	assert(tile.X1 > tile.X0 and tile.Z1 > tile.Z0, "Empty lawn tile")
	area += (tile.X1 - tile.X0) * (tile.Z1 - tile.Z0)
	for _, hole in holes do
		local inside = tile.X0 < hole.X1 and hole.X0 < tile.X1 and tile.Z0 < hole.Z1 and hole.Z0 < tile.Z1
		assert(not inside, "Lawn tile covers a hole")
	end
end
local cut = 0
for _, hole in holes do
	cut += (hole.X1 - hole.X0) * (hole.Z1 - hole.Z0)
end
assert(
	math.abs(area + cut - Layout.Width * Layout.Depth) < 1,
	"Lawn tiles must cover everything but the holes"
)
assert(#tiles <= 40, `Too many lawn tiles: {#tiles}`)
