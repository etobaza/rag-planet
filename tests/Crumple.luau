--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3

local Config = require("../src/shared/Config/Crumple")
local Crumple = require("../src/shared/Sandbox/Crumple")

local Vector3 = roblox.Vector3
local kinds = Crumple.Kinds

local function fail(message: string)
	error(`[defect] Sandbox/Crumple.luau: {message}`, 0)
end

local function dent(point: Vector3, push: Vector3, radius: number, kind: number): Crumple.Dent
	return { Point = point, Push = push, Radius = radius, Kind = kind }
end

local sample = {
	dent(Vector3.new(0.4, 2.1, -9.3), Vector3.new(0, -0.2, 1.6), 3.4, kinds.Crash),
	dent(Vector3.new(-4.3, 2.4, 1.2), Vector3.new(0.7, 0, 0.1), 1.9, kinds.Blunt),
	dent(Vector3.new(0, 5.2, 1), Vector3.new(0, -1.1, 0), 4.2, kinds.Blast),
	dent(Vector3.new(3.9, 1.7, 7.4), Vector3.new(-0.3, 0, 0), 1.2, kinds.Sharp),
}

local text = Crumple.Encode(sample)
if #text ~= #sample * Crumple.Width then
	fail(`{#sample} dents encode to {#text} characters, expected {#sample * Crumple.Width}`)
end
local back = Crumple.Decode(text)
if #back ~= #sample then
	fail(`decoding returned {#back} of {#sample} dents`)
end
for index, original in sample do
	local copy = back[index]
	local drift = math.max(
		(copy.Point - original.Point).Magnitude,
		(copy.Push - original.Push).Magnitude,
		math.abs(copy.Radius - original.Radius)
	)
	if drift > 0.04 or copy.Kind ~= original.Kind then
		fail(`dent {index} drifts {drift} studs through encoding`)
	end
end
if Crumple.Encode(Crumple.Decode(text)) ~= text then
	fail("re-encoding a decoded list changes it, so clients could disagree")
end
if
	#Crumple.Decode(nil) ~= 0
	or #Crumple.Decode("!!!!!!!!!!!!!!!") ~= 0
	or #Crumple.Decode(text .. "12") ~= #sample
then
	fail("malformed text must decode to the valid dents only")
end

local cell =
	Crumple.Cell({ Vector3.new(-2, 2, -1), Vector3.new(2, 2, -1), Vector3.new(-2, 2, 2.5) }) :: Crumple.Cell
local probes = {}
for x = -5, 5, 0.5 do
	for y = 0.5, 6.5, 0.5 do
		for z = -10, 10, 0.5 do
			table.insert(probes, Vector3.new(x, y, z))
		end
	end
end

local deep = {
	dent(Vector3.new(-4.4, 2.5, 0), Vector3.new(2.4, 0, 0), 4, kinds.Blunt),
	dent(Vector3.new(-4.4, 2.6, 0.3), Vector3.new(2.2, 0.3, 0), 4.5, kinds.Crash),
	dent(Vector3.new(0, 6.3, 1), Vector3.new(0, -2.4, 0), 5, kinds.Blast),
	dent(Vector3.new(0, 2, -9.6), Vector3.new(0, 0, 2.4), 5, kinds.Crash),
}
local limit = Config.MaxDepth * 1.2 + 1e-6
for _, at in probes do
	local first = Crumple.Offset(deep, at, cell)
	if first ~= Crumple.Offset(deep, at, cell) then
		fail(`the offset at {at} is not deterministic`)
	end
	if first.Magnitude > limit then
		fail(`the offset at {at} is {first.Magnitude} studs, above the {limit} cap`)
	end
	local moved = at + first
	local wasOutside = at.X <= cell.Low.X
		or at.X >= cell.High.X
		or at.Y <= cell.Low.Y
		or at.Y >= cell.High.Y
		or at.Z <= cell.Low.Z
		or at.Z >= cell.High.Z
	local nowInside = moved.X > cell.Low.X + 1e-4
		and moved.X < cell.High.X - 1e-4
		and moved.Y > cell.Low.Y + 1e-4
		and moved.Y < cell.High.Y - 1e-4
		and moved.Z > cell.Low.Z + 1e-4
		and moved.Z < cell.High.Z - 1e-4
	if wasOutside and nowInside then
		fail(`a shell point at {at} is pushed into the cabin cell`)
	end
end

local push = Vector3.new(0, 0, 1.2)
local nose =
	Crumple.Offset({ dent(Vector3.new(4, 2, -9), push, 2, kinds.Blunt) }, Vector3.new(4, 2, -9), cell)
local cabin = Crumple.Offset({ dent(Vector3.new(4, 2, 0), push, 2, kinds.Blunt) }, Vector3.new(4, 2, 0), cell)
if cabin.Magnitude >= nose.Magnitude * 0.8 then
	fail(
		`the cabin gives {cabin.Magnitude} against {nose.Magnitude} at the nose; crumple zones must give more`
	)
end
if Crumple.Offset(deep, Vector3.new(30, 0, 30), cell) ~= Vector3.zero then
	fail("a point far from every dent moves")
end

local list: { Crumple.Dent } = {}
Crumple.Add(list, dent(Vector3.new(0, 2, -9), Vector3.new(0, 0, 1.5), 3, kinds.Crash))
Crumple.Add(list, dent(Vector3.new(0.5, 2, -9), Vector3.new(0, 0, 1.8), 3, kinds.Blunt))
if #list ~= 1 then
	fail(`two hits half a stud apart make {#list} dents instead of merging`)
end
local merged = list[1]
if merged.Push.Magnitude <= 1.8 or merged.Push.Magnitude > Config.MaxDepth + 1e-6 then
	fail(`a merged dent is {merged.Push.Magnitude} deep; it must deepen and stay under the cap`)
end
if merged.Kind ~= kinds.Blunt or merged.Radius <= 3 then
	fail("a merged dent keeps the deeper kind and grows")
end
for _ = 1, 10 do
	Crumple.Add(list, dent(Vector3.new(0.2, 2, -9), Vector3.new(0, 0, 2.4), 4, kinds.Crash))
end
if list[1].Push.Magnitude > Config.MaxDepth + 1e-6 or list[1].Radius > Config.MaxRadius + 1e-6 then
	fail("repeated hits push a dent past the depth or radius cap")
end
if Crumple.Add(list, dent(Vector3.new(0, 0, 0), Vector3.new(0, 0, 0.01), 2, kinds.Blunt)) then
	fail("a dent shallower than MinDepth is recorded")
end
for index = 1, 30 do
	Crumple.Add(list, dent(Vector3.new(index * 7 - 100, 3, 0), Vector3.new(0, -0.5, 0), 1.5, kinds.Blunt))
end
if #list ~= Config.Limit then
	fail(`a vehicle keeps {#list} dents, expected the cap of {Config.Limit}`)
end
if #Crumple.Decode(Crumple.Encode(list)) ~= Config.Limit then
	fail("a full dent list does not survive encoding")
end

local depthLow = Crumple.Crash(30 * Config.Threshold * 0.9, 30, 1)
local depthMid, radiusMid = Crumple.Crash(30, 30, 1)
local depthHigh, radiusHigh = Crumple.Crash(120, 30, 1)
local depthTank = Crumple.Crash(120, 30, Config.Give.Tank)
if depthLow ~= 0 or depthMid <= 0 or depthHigh <= depthMid or radiusHigh < radiusMid then
	fail("crash dents must start at the threshold and grow with the speed change")
end
if depthHigh > Config.MaxDepth or depthTank >= depthHigh * 0.25 then
	fail("crash depth must respect the cap and the tank's armour")
end
if Crumple.Crash(120, 30, 0) ~= 0 then
	fail("a vehicle with no give must not dent")
end
local sharp, sharpRadius = Crumple.Tool(200, kinds.Sharp, 1)
local blunt, bluntRadius = Crumple.Tool(200, kinds.Blunt, 1)
if sharp > blunt or sharpRadius > bluntRadius or sharp <= 0 then
	fail("a blade must cut a narrower, shallower dent than a hammer")
end
if Crumple.Blast(1.2, 120, 1) ~= 0 or Crumple.Blast(0.2, 120, 1) <= Crumple.Blast(0.7, 120, 1) then
	fail("blast dents must fade with distance")
end

if Crumple.Locate(Vector3.new(0, 0, 40), Vector3.zero, Vector3.new(8, 3, 18)) ~= Vector3.zero then
	fail("a straight hit must land on the centre line")
end
local corner = Crumple.Locate(Vector3.new(0, 0, 40), Vector3.new(0, 1.5, 0), Vector3.new(8, 3, 18))
if math.abs(corner.X) < 0.5 or math.abs(corner.X) > 4 then
	fail(`a spinning front hit lands {corner.X} studs off centre, expected a corner inside the body`)
end

local function jolted(steps: { Vector3 }): Vector3?
	local jolt: Crumple.Jolt = { Since = 0 }
	local found
	for index = 2, #steps do
		local change, _, final =
			Crumple.Jolt(jolt, steps[index - 1], steps[index], Vector3.zero, Vector3.zero, 30, index / 30)
		if final then
			found = found or change
		end
	end
	return found
end
local fast = Vector3.new(0, 0, -45)
local still = Vector3.zero
local snapped = jolted({ fast, fast, still, still, still, still, still, still })
local smeared =
	jolted({ fast, fast, Vector3.new(0, 0, -30), Vector3.new(0, 0, -14), still, still, still, still, still })
if not snapped or not smeared or (snapped - smeared).Magnitude > 1e-6 or snapped.Magnitude ~= 45 then
	fail("a crash spread over several samples must add up to the same change as one sudden stop")
end
local bounce = Vector3.new(0, 0, 9)
local bounced = jolted({ fast, fast, bounce, bounce, bounce, bounce, bounce, bounce })
if not bounced or math.abs(bounced.Magnitude - 45) > 1e-6 then
	fail("the rebound off a wall must not deepen the dent, or client and server disagree")
end
local pushed = Vector3.new(0, 0, -30)
local shoved = jolted({ still, still, pushed, pushed, pushed, pushed, pushed, pushed })
if not shoved or math.abs(shoved.Magnitude - 30) > 1e-6 then
	fail("a parked car shoved from rest must dent by the speed it gains")
end
if jolted({ fast, Vector3.new(0, 0, -40), Vector3.new(0, 0, -35), Vector3.new(0, 0, -30) }) then
	fail("hard braking below the threshold must not count as a crash")
end
local measured: Crumple.Jolt = { Since = 0, Size = Vector3.new(8, 4, 20), Center = Vector3.zero }
local function impactOf(change: Vector3): Crumple.Dent?
	return Crumple.Impact(measured, nil :: any, nil :: any, change, Vector3.zero, 30, 1)
end
local impact = impactOf(Vector3.new(0, 0, 45)) :: Crumple.Dent
if not impact or impact.Point.Z > -9 or impact.Push.Z <= 0 or impact.Kind ~= kinds.Crash then
	fail("a head-on stop must dent the front, pushing backwards")
end
if impactOf(Vector3.new(0, 40, 0)) then
	fail("a landing must not dent like a crash")
end

local near = Crumple.Near(sample, Vector3.new(-1, 0, -10), Vector3.new(1, 3, -8))
if #near ~= 1 or near[1] ~= sample[1] then
	fail(`a front bumper sees {#near} dents, expected only the front crash`)
end
if
	Crumple.Depth(sample, Vector3.new(0.4, 2.1, -9.3)) <= 1.5
	or Crumple.Depth(sample, Vector3.new(0, 0, 30)) ~= 0
then
	fail("the hang pressure must peak at a dent and vanish away from it")
end
