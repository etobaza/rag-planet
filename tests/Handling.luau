--!strict

local Engine = require("../src/client/Controllers/VehicleController/Engine")
local Handling = require("../src/shared/Sandbox/Handling")
local Vehicles = require("../src/shared/Config/Vehicles")

local tuning = Vehicles.Handling
local gravity = 60
local wheeled = { "Car", "Cruiser", "AgentSuv", "SwatVan", "ArmyTruck", "Truck" }

local function near(a: number, b: number, epsilon: number?): boolean
	return math.abs(a - b) <= (epsilon or 1e-6)
end

local function launch(row: Vehicles.Row, flats: number): (number, number)
	local dt = 1 / 240
	local speed, time, gear, cut, reached = 0, 0, 1, 0, -1
	local load = gravity / 4
	local cap = tuning.Brakes.Abs * row.Grip * load * Vehicles.Parts.FlatGrip
	while time < 30 do
		local next = Handling.Gear(speed, row.Top, row.Gears)
		if row.Gears >= 2 and next > gear then
			cut = tuning.Engine.Shift
		end
		gear = next
		local thrust = Handling.Thrust(speed / row.Top, 1, row.Feel.Knee, tuning.Engine.Over)
		if cut > 0 then
			thrust = math.min(thrust, tuning.Engine.ShiftCut)
			cut -= dt
		end
		local drag = flats
			* math.min(Handling.Flat(load, speed / row.Top, tuning.Flat.Roll, tuning.Flat.Rise), cap)
		speed = math.min(speed + (math.max(row.Accel * thrust, 0) - drag) * dt, row.Top)
		time += dt
		if reached < 0 and speed >= 0.9 * row.Top then
			reached = time
		end
	end
	return reached, speed / row.Top
end

for name, row in Vehicles.Rows do
	local feel = row.Feel
	assert(feel.Knee > 0 and feel.Knee < 1, name .. " knee")
	assert(feel.Coast >= 0 and feel.Damp >= 0 and feel.Damp < 1 and feel.Slip >= 1, name .. " feel")
	for speed = 0, row.Top * 1.2, 0.5 do
		local gear, fraction = Handling.Gear(speed, row.Top, row.Gears)
		local soundGear, soundFraction = Engine.Gear(speed, row.Top, row.Gears)
		assert(gear == soundGear and near(fraction, soundFraction), name .. " gears match the engine sound")
	end
	assert(Handling.Thrust(1, 1, feel.Knee, tuning.Engine.Over) > 0, name .. " can reach top speed")
end

for _, name in wheeled do
	local row = Vehicles.Rows[name]
	assert(row.Brake <= tuning.Brakes.Abs * row.Grip * gravity, name .. " ABS never caps healthy braking")
	local base = math.abs(row.Wheels[3][2] - row.Wheels[1][2])
	local grip = tuning.Steering.Share * row.Feel.Slip * row.Grip * gravity
	for speed = 5, row.Top, 5 do
		local lock = Handling.Lock(speed, math.rad(row.SteerMax), base, grip)
		assert(lock <= math.rad(row.SteerMax) + 1e-9, name .. " lock stays under the authored maximum")
		assert(
			speed * speed * math.tan(lock) / base <= grip + 1e-6,
			name .. " lock keeps lateral load inside grip"
		)
	end
	local _, one = launch(row, 1)
	local _, two = launch(row, 2)
	assert(one > 0.75 and one < 0.97, name .. " one flat tyre costs some top speed")
	assert(two > 0.45 and two < one, name .. " two flats cost more")
end

local car = launch(Vehicles.Rows.Car, 0)
assert(car > 3.5 and car < 4.8, "car reaches 90% of top in about four seconds")
local previous = car
for _, name in { "Cruiser", "AgentSuv", "SwatVan", "ArmyTruck" } do
	local time = launch(Vehicles.Rows[name], 0)
	assert(time > previous, name .. " is slower off the line than the lighter law row")
	previous = time
end
assert(launch(Vehicles.Rows.Bicycle, 0) < 3, "bikes get going quickly")

assert(near(Handling.Thrust(0, 0.5, 0.4, 1.15), 0.5), "thrust starts at the pedal")
assert(Handling.Thrust(0.8, 1, 0.4, 1.15) < Handling.Thrust(0.5, 1, 0.4, 1.15), "thrust fades with speed")
assert(near(Handling.Coast(0, 0.3), 0.3) and near(Handling.Coast(1, 0.3), 1), "coast drag rises with speed")
assert(
	near(Handling.Pedal(-0.25, 0.5), 0.5) and Handling.Pedal(-3, 0.5) == 1,
	"brake pedal is sqrt and capped"
)
assert(Handling.Shape(0.05, 0.1, 1.5) == 0, "stick deadzone")
assert(Handling.Shape(-1, 0.1, 1.5) == -1 and Handling.Shape(1, 0.1, 1.5) == 1, "stick reaches full lock")
assert(Handling.Shape(0.5, 0.1, 1.5) < 0.5, "stick centre is softened")
assert(near(Handling.Budget(0, 90, 0.35), 90), "straight braking gets the whole budget")
assert(near(Handling.Budget(200, 90, 0.35), 90 * 0.35), "cornering keeps a braking floor")

local mode, pause = Handling.Mode(-1, 20, 0.25, 1 / 60, 1.5, 0.25)
assert(mode == "Brake" and pause == 0, "reverse while rolling forward brakes")
mode, pause = Handling.Mode(-1, 1, pause, 0.1, 1.5, 0.25)
assert(mode == "Hold", "stopped cars wait before reversing")
mode, pause = Handling.Mode(-1, 0, pause, 0.2, 1.5, 0.25)
assert(mode == "Hold", "the reverse wait lasts a quarter second")
mode = Handling.Mode(-1, 0, pause, 1 / 60, 1.5, 0.25)
assert(mode == "Push", "then reverse engages")
mode, pause = Handling.Mode(0, 0, 0, 1 / 60, 1.5, 0.25)
assert(mode == "Coast" and pause == 0.25, "letting go clears the wait")
assert(Handling.Mode(1, 20, 0, 1 / 60, 1.5, 0.25) == "Push", "back on the gas after braking drives at once")

assert(
	Handling.Lead(0, 10, 2.5, 135) == 10 and Handling.Lead(41, 10, 2.5, 135) == 52.5,
	"motor lead is quantised"
)
assert(Handling.Lead(200, 10, 2.5, 135) == 135, "motor lead stops at top speed")
assert(Handling.Gain(6, 1 / 60) == 6 and near(Handling.Gain(30, 0.1), 6), "gains shrink for slow updates")

assert(Handling.Over(1, 1.05, 0.12) == 0, "yaw inside the band is left alone")
assert(near(Handling.Over(1.5, 1, 0.12), 0.38), "oversteer is the excess over target")
assert(near(Handling.Over(-0.5, 1, 0.12), -0.38), "spinning the wrong way is resisted")
assert(near(Handling.Over(-1.5, -1, 0.12), -0.38), "oversteer to the left mirrors")
assert(Handling.Over(0.2, 1, 0.12) == 0, "understeer is not punished")

assert(Handling.Counter(5, -10, 0.5, 0.03, 0.3) == 0, "no countersteer in reverse")
assert(Handling.Counter(0.1, 40, 0.5, 0.03, 0.3) == 0, "tiny slip is ignored")
assert(Handling.Counter(10, 40, 0.5, 0.03, 0.3) > 0, "rear sliding right steers right")
assert(Handling.Counter(-10, 40, 0.5, 0.03, 0.3) < 0, "rear sliding left steers left")
assert(near(Handling.Counter(100, 1, 0.5, 0.03, 0.3), 0.3), "countersteer is capped")

local front = Handling.Load(0.25, 1000, -0.5, -200)
local back = Handling.Load(0.25, 1000, 0.5, -200)
assert(near(2 * front + 2 * back, 1000) and front > back, "braking moves load forward and keeps the total")
assert(Handling.Load(0.25, 1000, 0.5, -2000) == 0, "a lifted wheel carries nothing")
assert(near(Handling.Flat(100, 0, 0.1, 0.8), 10) and near(Handling.Flat(100, 2, 0.1, 0.8), 106), "flat drag")
assert(
	near(Handling.Lean(30, 60, 0.2), 0.1) and near(Handling.Lean(-300, 60, 0.2), -0.2),
	"lean follows load"
)

print("Handling ok")
