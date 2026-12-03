--!strict

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Crash = require("../src/server/Services/VehicleService/Crash")
local Lanes = require("../src/server/Services/VehicleService/Lanes")
local Engine = require("../src/client/Controllers/VehicleController/Engine")
local Vehicles = require("../src/shared/Config/Vehicles")

local function near(a: number, b: number, epsilon: number?): boolean
	return math.abs(a - b) <= (epsilon or 1e-6)
end

local function matches(actual: { number }?, expected: { number }?, field: string)
	if not expected then
		assert(not actual, `unexpected {field} in runtime fit`)
		return
	end
	assert(actual, `missing {field} in runtime fit`)
	for index, value in expected do
		assert(near(actual[index], value), `{field} differs from the Blender fit at index {index}`)
	end
end

local fit = serde.decode("json", fs.readFile("blender/Vehicles/References/Fit.json"))
for _, kind in Vehicles.Kinds do
	local row = Vehicles.Rows[kind]
	local authored = fit[kind]
	assert(row and row.Name == kind, `row {kind} missing or misnamed`)
	assert(#row.Wheels >= 2, `{kind} needs wheels`)
	local seats = if kind == "Car" or kind == "Truck" then 2 else 1
	assert(#row.Seats == seats, `{kind} needs {seats} seats`)
	if seats == 2 then
		assert(row.Seats[1][3] == row.Seats[2][3], `{kind} passenger seat must be beside the driver`)
	end
	assert(row.Travel >= row.Sag, `{kind} suspension travel must cover its sag`)
	assert(
		authored.travel == nil or near(row.Travel, authored.travel),
		`{kind} suspension differs from Blender`
	)
	if row.Fork then
		assert(row.Travel == 0 and row.Sag == 0, `{kind} rigid steering mount must stay in its bearing`)
		assert(row.Fork[2] > row.Radius and row.Fork[3] > row.Wheels[1][2], `{kind} fork must rake forward`)
	end
	assert(#row.Paints > 0, `{kind} needs paints`)
	assert(#row.Wheels == #authored.axles, `{kind} axle count differs from Blender`)
	for index, axle in row.Wheels do
		matches({ axle[1], row.Radius, axle[2] }, authored.axles[index], kind .. " axle")
	end
	assert(near(row.Width, authored.width), `{kind} wheel width differs from Blender`)
	for index, seat in row.Seats do
		matches(seat, authored.seats[index], kind .. " seat")
	end
	matches(row.FootOffset, if row.Crank then nil else authored.feet, kind .. " foot offset")
	local grips = row.HandGrips
	assert((authored.grips ~= nil) == (grips ~= nil), `{kind} grip definitions differ from Blender`)
	if grips then
		for index, grip in grips do
			matches(grip, authored.grips[index], kind .. " hand grip")
		end
	end
	assert(#row.Casters == #(authored.casters or {}), `{kind} caster count differs from Blender`)
	for index, caster in row.Casters do
		matches({ caster[1], caster[3], caster[2] }, authored.casters[index], kind .. " caster")
	end
	matches(row.CasterSwivel, authored.swivel, kind .. " caster swivel")
	matches(row.Fork, authored.fork, kind .. " fork")
	matches(row.Crank, authored.crank, kind .. " crank")
	matches(row.Turret, authored.turret, kind .. " turret")
	matches(row.Barrel, authored.barrel, kind .. " barrel")
	matches(row.Rollers, authored.rollers, kind .. " rollers")
end

local car = Vehicles.Rows.Car
assert(
	car.Top == 135 and car.Accel == 36 and car.Brake == 52 and car.Reverse == 38 and car.Gears == 5,
	"check 21"
)
assert(Vehicles.Rows.Truck.Mass == 620 and Vehicles.Rows.Tank.Health == 600, "check 22")
assert(Vehicles.Rows.Tank.Ram == 1.25 and Vehicles.Rows.Truck.CrashSpeed == 34, "check 23")

local kind, power = Crash.Ram(30, car.Ram, Vehicles.Knock.Down, Vehicles.Knock.Stumble)
assert(kind == "Down" and near(power, 23.4), "30 studs/s car ram knocks down")
kind = Crash.Ram(12, car.Ram, Vehicles.Knock.Down, Vehicles.Knock.Stumble)
assert(kind == "Stumble", "12 studs/s car ram stumbles")
kind = Crash.Ram(5, car.Ram, Vehicles.Knock.Down, Vehicles.Knock.Stumble)
assert(kind == "None", "slow touch does nothing")

assert(Crash.Damage(29, 30, 0.35) == 0, "below crash speed")
assert(near(Crash.Damage(50, 30, 0.35), 7), "crash damage per stud/s")

local damage = Vehicles.Damage
assert(Crash.Stage(100, 100, damage.Light, damage.Heavy) == 0, "check 36")
assert(Crash.Stage(59, 100, damage.Light, damage.Heavy) == 1, "40% damage smokes")
assert(Crash.Stage(24, 100, damage.Light, damage.Heavy) == 2, "75% damage heavy smoke")
assert(Crash.Stage(0, 100, damage.Light, damage.Heavy) == 3, "zero health wrecks")

assert(Crash.Panels(100, 100, damage.Panel, damage.PanelStep, 5) == 0, "check 41")
assert(Crash.Panels(69, 100, damage.Panel, damage.PanelStep, 5) == 1, "check 42")
assert(Crash.Panels(1, 100, damage.Panel, damage.PanelStep, 5) == 5, "check 43")
assert(Crash.Panels(0, 100, damage.Panel, damage.PanelStep, 2) == 2, "check 44")

assert(Crash.Ejects(45, 30, damage.Windscreen) and not Crash.Ejects(44, 30, damage.Windscreen), "check 46")
assert(near(Crash.Aim(170, -170, 90, 1), -170), "turret turns the short way")
assert(near(Crash.Aim(0, 45, 90, 0.1), 9), "turret turn rate")

local lane = Lanes.Loop(100, 60, 20, 1, 8)
assert(#lane.X > 20, "lane has points")
local expected = 2 * (200 - 40) + 2 * (120 - 40) + 2 * math.pi * 20
assert(math.abs(lane.Length - expected) < expected * 0.02, `lane length {lane.Length} vs {expected}`)
for index = 1, #lane.X do
	assert(math.abs(lane.X[index]) <= 100.001 and math.abs(lane.Z[index]) <= 60.001, "lane stays in bounds")
end
local reverse = Lanes.Loop(100, 60, 20, -1, 8)
assert(near(reverse.Length, lane.Length, 1e-3), "reversed lane keeps its length")
local x, z = Lanes.At(lane, 0)
assert(near(x, lane.X[1]) and near(z, lane.Z[1]), "fraction 0 is the first point")
local index = Lanes.Nearest(lane, lane.X[7] + 0.5, lane.Z[7], nil, nil)
assert(index == 7, "nearest point")
local ax, az, at = Lanes.Ahead(lane, 3, 0)
assert(at == 3 and near(ax, lane.X[3]) and near(az, lane.Z[3]), "zero lookahead stays put")

local gear, fraction = Engine.Gear(0, 135, 5)
assert(gear == 1 and fraction == 0, "check 67")
gear = Engine.Gear(134, 135, 5)
assert(gear == 5, "top speed is the last gear")
assert(Engine.Rpm(0, 135, 5, 800, 6400, 0) == 800, "idle rpm")
assert(Engine.Rpm(26.9, 135, 5, 800, 6400, 0) > Engine.Rpm(28, 135, 5, 800, 6400, 0), "rpm drops on upshift")
assert(Engine.Rpm(40, 40, 0, 2800, 7600, 1) <= 7600, "single speed stays under the redline")
local v8: { Engine.Layer } = {
	{ Rpm = 750, Role = "Idle" },
	{ Rpm = 2212, Role = "On" },
	{ Rpm = 3402, Role = "On" },
	{ Rpm = 5800, Role = "On" },
	{ Rpm = 3020, Role = "Off" },
}
local idleMix = Engine.Mix(800, 0, v8)
assert(idleMix[1] == 1 and idleMix[2] == 0 and idleMix[5] == 0, "idle plays alone at idle")
local pulling = Engine.Mix(3402, 1, v8)
assert(
	near(pulling[3], 1) and pulling[2] == 0 and pulling[4] == 0 and pulling[5] == 0,
	"full throttle on the matching sample"
)
local between = Engine.Mix(4601, 1, v8)
assert(near(between[3] + between[4], 1, 1e-6), "on samples crossfade")
local coasting = Engine.Mix(3402, 0, v8)
assert(near(coasting[5], 1) and coasting[3] == 0, "lifting off plays the overrun sample")
local tank = Engine.Mix(1700, 0, { { Rpm = 600, Role = "Idle" }, { Rpm = 1700, Role = "On" } })
assert(tank[2] > 0.5, "an engine with no overrun sample still sounds while rolling")
local yaw, pitch = Engine.Aim(0, 0, -10, -10, 22)
assert(near(yaw, 0) and near(pitch, 0), "straight ahead")
yaw = Engine.Aim(-10, 0, 0, -10, 22)
assert(near(yaw, 90), "left is +90 yaw")
local _, high = Engine.Aim(0, 100, -1, -10, 22)
assert(high == 22, "pitch clamps")
assert(
	near(Engine.Turn(350, 10, 90, 1), 10, 1e-6) or near(Engine.Turn(350, 10, 90, 1), 370, 1e-6),
	"short way"
)
