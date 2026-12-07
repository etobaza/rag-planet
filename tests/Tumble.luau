--!strict

local Tumble = require("../src/client/Controllers/FlightController/Tumble")

local lift, dt = 2, 1 / 60

local function fail(message: string)
	error(`[defect] FlightController/Tumble.luau: {message}`, 0)
end

local function settle(vx: number, vy: number, vz: number): (Tumble.Fall, number)
	local fall = Tumble.New(10, 5, 20, vx, vy, vz, 1, 0)
	for frame = 1, 60 * 12 do
		Tumble.Step(fall, dt)
		if fall.Y < 5 or fall.Y ~= fall.Y then
			fail(`a body thrown at {vx}, {vy}, {vz} sinks to {fall.Y}`)
		elseif Tumble.Height(fall, lift) < 5 + Tumble.Low - 1e-6 then
			fail("a body is drawn inside the ground")
		end
		if fall.Rested > 0.5 then
			return fall, frame * dt
		end
	end
	fail(`a body thrown at {vx}, {vy}, {vz} never comes to rest`)
	return fall, 0
end

for _, push in { { 0, 0, 0 }, { 6, 2, 0 }, { 30, 12, 30 }, { -90, 35, 10 }, { 0, 60, 0 } } do
	local fall, seconds = settle(push[1], push[2], push[3])
	if math.abs(math.cos(fall.Angle)) > 0.01 then
		fail("a body rests at an angle instead of lying flat")
	elseif (fall.X - 10) * push[1] < -1e-6 or (fall.Z - 20) * push[3] < -1e-6 then
		fail("a body travels against the push")
	elseif seconds > 8 then
		fail(`a body takes {seconds} s to come to rest`)
	end
end

local topple = settle(0, 0, 0)
if math.abs(topple.X - 10) > 2 or math.abs(topple.Z - 20) > 2 then
	fail("a body that just topples slides away")
end

print("tumble: knocked people fly, land, and lie flat")
