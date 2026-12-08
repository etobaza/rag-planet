--!strict

local Pursuit = require("../src/shared/Law/Pursuit")
local Roads = require("../src/shared/World/Roads")

local seed, radius, cell = 11, 48, 96
local map = Roads.New(seed, radius, cell)

local function fail(message: string)
	error(`[defect] Law/Pursuit.luau: {message}`, 0)
end

local function street(ax: number, az: number, bx: number, bz: number): boolean
	local i0, k0 = math.floor(ax / cell), math.floor(az / cell)
	local i1, k1 = math.floor(bx / cell), math.floor(bz / cell)
	if i0 == i1 and k0 == k1 then
		return true
	elseif k0 == k1 and math.abs(i0 - i1) == 1 then
		return Roads.Class(map, 0, math.max(i0, i1), k0) > 0
	elseif i0 == i1 and math.abs(k0 - k1) == 1 then
		return Roads.Class(map, 1, i0, math.max(k0, k1)) > 0
	end
	return false
end

local state = 7
local function roll(low: number, high: number): number
	state = (state * 1103515245 + 12345) % 2147483648
	return low + (high - low) * state / 2147483648
end
local routes, longest = 0, 0
for _ = 1, 300 do
	local fx, fz = roll(-30, 30) * cell, roll(-30, 30) * cell
	local tx, tz = fx + roll(-4, 4) * cell, fz + roll(-4, 4) * cell
	local points = Pursuit.Route(map, fx, fz, tx, tz, 400)
	if not points then
		continue
	end
	routes += 1
	if #points % 2 ~= 0 or #points < 2 then
		fail("a route is not a list of x, z pairs")
	end
	for index = 5, #points - 3, 2 do
		local ax, az, bx, bz = points[index - 2], points[index - 1], points[index], points[index + 1]
		if math.abs(ax - bx) > 0.01 and math.abs(az - bz) > 0.01 then
			fail("an inner route leg leaves the street grid")
		end
		if not street(ax, az, bx, bz) then
			fail(`an inner route leg crosses a block at {ax}, {az}`)
		end
	end
	local path = Pursuit.Path(Pursuit.Round(table.clone(points), 8))
	longest = math.max(longest, path.Length)
	local x0, z0 = Pursuit.Sample(path, 0)
	local x1, z1 = Pursuit.Sample(path, path.Length)
	local count = #path.Points
	if math.abs(x0 - points[1]) > 0.01 or math.abs(z0 - points[2]) > 0.01 then
		fail("a rounded path does not start at the route start")
	end
	if math.abs(x1 - path.Points[count - 1]) > 0.01 or math.abs(z1 - path.Points[count]) > 0.01 then
		fail("a path does not end at its last point")
	end
	local px, pz = x0, z0
	for step = 1, 40 do
		local x, z, hx, hz = Pursuit.Sample(path, path.Length * step / 40)
		if math.abs(hx * hx + hz * hz - 1) > 0.01 then
			fail("a path heading is not a unit vector")
		end
		if math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) > path.Length / 40 + 0.01 then
			fail("a path sample jumps")
		end
		px, pz = x, z
	end
	local text = Pursuit.Encode(path.Points, 3.4)
	local decoded = Pursuit.Decode(text)
	if #decoded ~= #path.Points then
		fail("a path does not survive encoding")
	end
	for index, value in decoded do
		if math.abs(value - path.Points[index] * 3.4) > 0.51 then
			fail("an encoded point moved")
		end
	end
end
if routes < 200 then
	fail(`only {routes} of 300 routes were found`)
end

local bend = Pursuit.Path({ 0, 0, 100, 0, 100, 100 })
for _, case in { { 30, 4, 30 }, { 100, 50, 150 }, { 96, -20, 96 }, { 140, 220, 200 }, { -40, 5, 0 } } do
	local found = Pursuit.Locate(bend, case[1], case[2])
	if math.abs(found - case[3]) > 0.01 then
		fail(`locate puts ({case[1]}, {case[2]}) at {found}, not {case[3]}`)
	end
end
if Pursuit.Locate(bend, 30, 4, 120) < 120 then
	fail("locate moves back past the floor it was given")
end
if math.abs(Pursuit.Locate(bend, 104, 60, 120) - 160) > 0.01 then
	fail("locate with a floor loses the point ahead")
end

local short = Pursuit.Shorten({ 0, 0, 100, 0 }, 30)
if math.abs(short[3] - 70) > 0.01 then
	fail("shorten does not stop short of the end")
end

local tail = Pursuit.Tail(Pursuit.Path({ 0, 0, 100, 0, 100, 100 }), 40)
local tailX, tailZ = Pursuit.Sample(tail, 0)
if math.abs(tailX - 40) > 0.01 or math.abs(tailZ) > 0.01 or math.abs(tail.Length - 160) > 0.01 then
	fail("tail does not start the path part way along")
end
local endX, endZ = Pursuit.Sample(tail, tail.Length)
if math.abs(endX - 100) > 0.01 or math.abs(endZ - 100) > 0.01 or #tail.Points ~= 6 then
	fail("tail loses the rest of the path")
end
