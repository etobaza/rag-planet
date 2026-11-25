--!strict

local Crash = require("../src/server/Services/VehicleService/Crash")
local Lanes = require("../src/server/Services/VehicleService/Lanes")
local Engine = require("../src/client/Controllers/VehicleController/Engine")
local Vehicles = require("../src/shared/Config/Vehicles")

local function near(a: number, b: number, epsilon: number?): boolean
	return math.abs(a - b) <= (epsilon or 1e-6)
end

for _, kind in Vehicles.Kinds do
	local row = Vehicles.Rows[kind]
	assert(row and row.Name == kind, `row {kind} missing or misnamed`)
	assert(#row.Wheels >= 2 and #row.Seats >= 1, `{kind} needs wheels and a seat`)
	assert(row.Travel >= row.Sag, `{kind} suspension travel must cover its sag`)
	assert(#row.Paints > 0, `{kind} needs paints`)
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
assert(Engine.Pitch(0, 135, 5, 0.6, 1.45, 0) == 0.6, "idle pitch")
assert(
	Engine.Pitch(26.9, 135, 5, 0.6, 1.45, 0) > Engine.Pitch(28, 135, 5, 0.6, 1.45, 0),
	"pitch drops on upshift"
)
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
