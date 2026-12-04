--!strict

local GoreRules = require("../src/client/Controllers/FxController/GoreRules")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

assert(GoreRules.Ease(0) == 0 and GoreRules.Ease(1) == 1, "ease spans 0 to 1")
assert(near(GoreRules.Ease(0.5), 0.75), "ease is quadratic out")
assert(GoreRules.Ease(2) == 1 and GoreRules.Ease(-1) == 0, "ease clamps")

assert(near(GoreRules.PoolRadius(0), 0.3), "a still body drops a 0.3 pool")
assert(near(GoreRules.PoolRadius(5), 0.6), "pool radius grows 0.06 per bleed")
assert(GoreRules.PoolRadius(50) == 0.75, "a dropped pool is at most 0.75 studs")
assert(near(GoreRules.Merge(1.2, 1.6), 2), "merged pools add their areas")
assert(GoreRules.Merge(5, 5) == 3.5, "merged pools cap at 3.5 studs")
assert(GoreRules.Touches(0.8, 1) and not GoreRules.Touches(0.81, 1), "pools merge within 0.8 radius")

assert(GoreRules.Wiped(0.5) == 0, "a small pool is wiped away")
assert(near(GoreRules.Wiped(5), math.sqrt(25 * 0.6)), "a mop pass takes 40 percent of a big pool")
local small = GoreRules.Wiped(1.2)
assert(small > 0 and small < 1.2, "a mid pool shrinks")
assert(near(small * small * math.pi, 1.2 * 1.2 * math.pi - 2.5), "a mop pass takes at least 2.5 square studs")

assert(GoreRules.Bruise(19) == 0, "no bruise below 20 blunt")
assert(near(GoreRules.Bruise(20), 0.8 * 0.42), "first bruise step is 42 percent of an 80 percent blend")
assert(near(GoreRules.Bruise(349), 0.8 * (0.42 + 5 * 0.58 / 6)), "sixth bruise step")
assert(near(GoreRules.Bruise(1000), 0.8), "last bruise step is the full blend")

local index, fraction = GoreRules.Segment(17, GoreRules.BurnStops)
assert(index == 0 and near(fraction, 0.5), "burn halfway to pale")
index, fraction = GoreRules.Segment(50.5, GoreRules.BurnStops)
assert(index == 1 and near(fraction, 0.5), "burn halfway to brown")
index, fraction = GoreRules.Segment(95, GoreRules.BurnStops)
assert(index == 3 and fraction == 1, "charred past 90")

assert(near(GoreRules.HoleSize(5), 0.16), "small hole")
assert(GoreRules.HoleSize(1000) == 0.36, "holes cap at 0.36")
assert(near(GoreRules.SlashLength(0), 0.45), "short slash")
assert(GoreRules.SlashLength(1000) == 1.25, "slashes cap at 1.25")
assert(near(GoreRules.PunchScale(25), 1.35), "punch scale is sqrt power times 0.2 plus 0.35")
assert(near(GoreRules.SprayScale(0), 0.8) and near(GoreRules.SprayScale(1000), 2.6), "spray scale clamps")
assert(near(GoreRules.Infection(0), 0.25), "infection starts at 25 percent")
assert(GoreRules.Infection(6) == 1 and GoreRules.Infection(60) == 1, "infection is full after 6 seconds")

assert(GoreRules.Quantise(1) == 4, "scale 1 is bucket 4")
assert(GoreRules.Quantise(0.01) == 1 and GoreRules.Quantise(99) == 16, "scale buckets clamp")

local trauma, fov = GoreRules.Jolt(0, 18)
assert(trauma == 1 and near(fov, 3.5), "full jolt at the centre")
trauma, fov = GoreRules.Jolt(108, 18)
assert(trauma == 0 and fov == 0, "no jolt at six radii")
trauma = GoreRules.Jolt(54, 18)
assert(near(trauma, 0.5), "jolt fades linearly")

trauma, fov = GoreRules.Rumble(6, 0.8)
assert(near(trauma, 0.8) and near(fov, 1.2), "full rumble within 10 studs")
trauma, fov = GoreRules.Rumble(120, 1)
assert(trauma == 0 and fov == 0, "no rumble past 30 + 90 x trauma studs")
assert(near(GoreRules.Rumble(65, 1), 0.5), "rumble fades linearly after 10 studs")
assert(GoreRules.Rumble(0, 0) == 0, "no trauma, no rumble")

assert(GoreRules.Reddish(0.8, 0.1, 0.1), "red is rejected")
assert(GoreRules.Reddish(0.45, 0.25, 0.12), "brown is rejected")
assert(GoreRules.Reddish(0.5, 0.1, 0.2), "wine is rejected")
assert(not GoreRules.Reddish(82 / 255, 33 / 255, 166 / 255), "violet is allowed")
assert(not GoreRules.Reddish(230 / 255, 160 / 255, 30 / 255), "amber is allowed")
assert(not GoreRules.Reddish(230 / 255, 90 / 255, 170 / 255), "pink is allowed")
assert(not GoreRules.Reddish(0.5, 0.5, 0.5), "grey is allowed")
assert(not GoreRules.Reddish(0.05, 0.01, 0.01), "near black is allowed")

do
	local x, y, z, nx, ny, nz = GoreRules.Rounded(1, 1, 1, 1, 0, 0, 0.5)
	assert(near(x, 1) and near(y, 0) and near(z, 0), "a face centre stays on the face")
	assert(near(nx, 1) and near(ny, 0) and near(nz, 0), "a face centre points along its axis")
	x, y, z, nx, ny, nz = GoreRules.Rounded(1, 1, 1, 1, 1, 0, 0.5)
	local reach = 0.5 + 0.5 * math.sqrt(0.5)
	assert(near(x, reach) and near(y, reach) and near(z, 0), "an edge hit moves onto the rounded edge")
	assert(near(nx, math.sqrt(0.5)) and near(ny, math.sqrt(0.5)), "an edge hit faces out diagonally")
	x, y, z, nx, ny, nz = GoreRules.Rounded(0.4, 0.6, 0.4, 0.1, 0.05, 0.02, 0.85)
	assert(near(nx * nx + ny * ny + nz * nz, 1), "an inside point still gets a unit normal")
	assert(near(x, 0.4) and near(nx, 1), "an inside point leaves through the nearest face")
end
