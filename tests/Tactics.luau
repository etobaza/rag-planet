--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3

local Config = require("../src/shared/Config/Law")
local Tactics = require("../src/shared/Law/Tactics")

local tune = Config.Tactics

local function fail(message: string)
	error(`[defect] Law/Tactics.luau: {message}`, 0)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

local function span(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local base = Vector3.new(1, 0, 0)
local threat = Vector3.new(120, 6, -40)

local quarter = Tactics.Turn(base, math.pi / 2)
if not near(quarter.X, 0) or not near(quarter.Z, 1) then
	fail("a quarter turn of +X is not +Z")
end
for _, angle in { -2.4, -0.6, 0, 0.9, 3 } do
	if not near(Tactics.Angle(base, Tactics.Turn(base, angle)), angle) then
		fail(`the angle of a turn by {angle} does not read back`)
	end
end

if Tactics.Bearing(1, 1) ~= 0 then
	fail("a lone unit is not sent straight at the threat")
end
for count = 2, 14 do
	local step = Tactics.Bearing(2, count) - Tactics.Bearing(1, count)
	if step <= 0 or step > math.rad(tune.Step) + 1e-6 then
		fail(`neighbours in a team of {count} are {math.deg(step)} degrees apart`)
	end
	if Tactics.Bearing(count, count) - Tactics.Bearing(1, count) > math.rad(tune.Arc) + 1e-6 then
		fail(`a team of {count} spreads past the arc`)
	end
	for index = 1, count do
		if not near(Tactics.Bearing(index, count), -Tactics.Bearing(count + 1 - index, count)) then
			fail(`the arc of a team of {count} is not centred`)
		end
	end
	local gap = span(
		Tactics.Post(threat, base, Tactics.Bearing(1, count), 20, 6),
		Tactics.Post(threat, base, Tactics.Bearing(2, count), 20, 6)
	)
	if count <= 8 and gap < tune.Space then
		fail(`posts of a team of {count} at 20 studs are {gap} studs apart`)
	end
end

local post = Tactics.Post(threat, base, 0.7, 30, 9)
if not near(span(post, threat), 30) or post.Y ~= 9 then
	fail("a post is not on its ring at the asked height")
end

local turns = { 0.9, -1.2, 0.1, -0.3, 2 }
local spots = {}
for index, turn in turns do
	spots[index] = Tactics.Post(threat, base, turn, 15 + index * 4, 6)
end
local order = Tactics.Order(threat, base, spots)
if #order ~= #spots then
	fail("ordering drops a member")
end
for index = 2, #order do
	if turns[order[index - 1]] > turns[order[index]] then
		fail("members are not ordered round the threat, so their paths would cross")
	end
end

for clock = 0, 9 do
	if not Tactics.Moves(1, 1, clock, tune.Bound) then
		fail("a lone unit waits for a bound")
	end
	local movers = 0
	for index = 1, 6 do
		if Tactics.Moves(index, 6, clock, tune.Bound) then
			movers += 1
		end
	end
	if movers ~= 3 then
		fail(`{movers} of 6 move at once`)
	end
end
if Tactics.Moves(1, 4, 0, tune.Bound) == Tactics.Moves(1, 4, tune.Bound, tune.Bound) then
	fail("a unit keeps the same turn over two bounds")
end
if Tactics.Moves(1, 4, 0, tune.Bound) == Tactics.Moves(2, 4, 0, tune.Bound) then
	fail("neighbours bound together")
end

local from, to = Vector3.new(0, 5, 0), Vector3.new(40, 5, 0)
local function masked(mate: Vector3): boolean
	return Tactics.Masked(from, to, { from, mate }, 1, tune.Mask)
end
if not masked(Vector3.new(20, 5, 0.5)) then
	fail("a teammate standing in the line does not hold fire")
end
if masked(Vector3.new(20, 5, tune.Mask + 2)) then
	fail("a teammate beside the line holds fire")
end
if masked(Vector3.new(-6, 5, 0)) or masked(Vector3.new(46, 5, 0)) then
	fail("a teammate behind the shooter or past the target holds fire")
end
if masked(Vector3.new(20, 25, 0)) then
	fail("a teammate on another floor holds fire")
end
if Tactics.Masked(from, to, { Vector3.new(20, 5, 0) }, 1, tune.Mask) then
	fail("a unit masks its own shot")
end

local cover = tune.Cover
local car: Tactics.Box = {
	Center = Vector3.new(0, 3, 0),
	Right = Vector3.new(1, 0, 0),
	Look = Vector3.new(0, 0, 1),
	HalfX = 4,
	HalfZ = 9,
}
local nooks: { Vector3 } = {}
Tactics.Faces(car, Vector3.new(0, 3, -60), 7, nooks)
if #nooks ~= 4 then
	fail(`a car end on to the threat gives {#nooks / 2} places, not the two behind it`)
end
for index = 1, #nooks, 2 do
	local hide, peek = nooks[index], nooks[index + 1]
	if hide.Y ~= 7 or peek.Y ~= 7 then
		fail("cover places are not at the asked height")
	end
	if hide.Z < car.HalfZ + cover.Pad - 1e-4 or math.abs(hide.X) > car.HalfX then
		fail("a hiding place is not behind the box")
	end
	if
		math.abs(peek.X) < car.HalfX + cover.Peek - 1e-4
		or span(hide, peek) > cover.Inset + cover.Peek + 1e-4
	then
		fail("a peek is not one step past the corner")
	end
end
table.clear(nooks)
Tactics.Faces(car, Vector3.new(-60, 3, -60), 7, nooks)
if #nooks ~= 8 then
	fail("a car seen from a corner does not offer both far faces")
end
for index = 1, #nooks, 2 do
	if nooks[index].X < car.HalfX and nooks[index].Z < car.HalfZ then
		fail("a hiding place is on a face the threat can see")
	end
end

local aim = base
local at = threat + base * 40
local posts = { at }
local ring = Tactics.Post(threat, base, 0, 20, 6)
local function score(spot: Vector3, hidden: boolean, others: { Vector3 }?): number
	return Tactics.Score(spot, at, threat, 20, aim, others or posts, 1, hidden)
end
if score(ring, false) <= score(Tactics.Post(threat, base, 0, 20, 6) + base * 60, false) then
	fail("a far post beats a near one")
end
if score(ring, true) <= score(ring, false) then
	fail("cover does not beat open ground at the same place")
end
if score(ring, false) <= score(Tactics.Post(threat, base, math.pi, 20, 6), false) then
	fail("a post off the unit's bearing beats one on it")
end
if score(ring, false, { at, ring + Vector3.new(0, 0, 2) }) >= score(ring, false) then
	fail("a post beside a teammate's is not marked down")
end
if score(ring, false, { ring }) ~= score(ring, false) then
	fail("a unit crowds itself")
end

local center = Vector3.new(50, 4, 50)
local sweep = tune.Sweep
for lap = 0, sweep.Laps + 3 do
	local seen: { Vector3 } = {}
	for index = 1, 4 do
		local spot = Tactics.Sweep(center, base, index, 4, lap)
		local radius = span(spot, center)
		if spot.Y ~= center.Y then
			fail("a sweep point leaves the ground height")
		end
		if not near(radius, sweep.Start + math.min(lap, sweep.Laps) * sweep.Step) then
			fail(`lap {lap} sweeps at {radius} studs`)
		end
		for _, other in seen do
			if span(spot, other) < sweep.Start then
				fail("two searchers are sent to the same place")
			end
		end
		table.insert(seen, spot)
	end
end
if span(Tactics.Sweep(center, base, 1, 4, 0), Tactics.Sweep(center, base, 1, 4, 1)) < sweep.Step then
	fail("a searcher's next lap is the same place")
end

local hazard = Vector3.new(10, 0, 10)
local fled = Tactics.Away(Vector3.new(14, 3, 10), hazard, tune.Flee, base)
if not near(span(fled, hazard), tune.Flee) or fled.X < 14 or fled.Y ~= 3 then
	fail("a unit does not run straight away from a charge")
end
if not near(span(Tactics.Away(hazard, hazard, tune.Flee, base), hazard), tune.Flee) then
	fail("a unit standing on a charge has nowhere to run")
end
if tune.Flee <= tune.Scatter then
	fail("units run less far than the scatter radius, so they would turn back into it")
end

local lead = threat + base * 30
for index = 1, 4 do
	local spot = Tactics.Stack(lead, threat, index, 6)
	if span(spot, threat) <= span(lead, threat) then
		fail("a stacked unit stands ahead of the shield")
	end
	if span(spot, lead) > tune.Stack.Back * 2 + tune.Stack.Side + 1e-4 then
		fail("a stacked unit strays from the shield")
	end
end
if span(Tactics.Stack(lead, threat, 1, 6), Tactics.Stack(lead, threat, 2, 6)) < tune.Stack.Side then
	fail("two stacked units share a place")
end

local probes: { Vector3 } = {}
for try = 1, #tune.Probe.Turns * #tune.Probe.Rings do
	local spot = Tactics.Probe(threat, base, 0.2, 30, 6, try)
	if span(spot, threat) > 30 + 1e-4 then
		fail("a probe looks past the unit's reach")
	end
	for _, other in probes do
		if span(spot, other) < 1 then
			fail("two probes test the same place")
		end
	end
	table.insert(probes, spot)
end

local roles: { [string]: boolean } = { Close = true, Line = true, Point = true, Support = true }
for kind, unit in Config.Units do
	if not roles[unit.Role] then
		fail(`{kind} has the unknown role {unit.Role}`)
	end
	if unit.Role == "Point" and not unit.Shield then
		fail(`{kind} leads without a shield`)
	end
	if unit.Melee and unit.Role ~= "Close" then
		fail(`{kind} fights hand to hand but does not close in`)
	end
end
if tune.Support[1] > tune.Support[2] or cover.Keep[1] > cover.Keep[2] or tune.Hold[1] > tune.Hold[2] then
	fail("a range in the tactics table is reversed")
end

local skill = Config.Marksman
local steady = Tactics.Chance(1, 0, 100, 0, 0, skill.Settle)
if not near(steady, skill.Skill) then
	fail("a settled shot at a still target at no range should hit at the base skill")
end
if Tactics.Chance(1, 0, 100, 0, 0, 0) >= steady * 0.5 then
	fail("a unit that has just raised its gun should miss far more often")
end
if Tactics.Chance(1, 0, 100, skill.Run, 0, skill.Settle) >= steady * 0.5 then
	fail("a running target should be hit less than half as often")
end
if Tactics.Chance(1, 100, 100, 0, 0, skill.Settle) >= steady * 0.5 then
	fail("a target at full range should be hit less than half as often")
end
for _, unit in Config.Units do
	if Tactics.Chance(unit.Accuracy, 0, unit.Range, 0, 0, skill.Settle) > 0.65 then
		fail("a unit hits a still target more than two shots in three")
	end
end
local muzzle, chest = Vector3.new(0, 4, 0), Vector3.new(40, 4, 0)
if not Tactics.Between(muzzle, chest, Vector3.new(30, 5, 1), tune.Sight.Near) then
	fail("a point on the line of fire should count as cover")
end
if
	Tactics.Between(muzzle, chest, Vector3.new(60, 4, 0), tune.Sight.Near)
	or Tactics.Between(muzzle, chest, Vector3.new(-5, 4, 0), tune.Sight.Near)
	or Tactics.Between(muzzle, chest, Vector3.new(20, 4, tune.Sight.Near + 2), tune.Sight.Near)
then
	fail("a point off the line of fire should not count as cover")
end
