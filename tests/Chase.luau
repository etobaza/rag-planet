--!strict

local Chase = require("../src/shared/Law/Chase")
local Config = require("../src/shared/Config/Law")
local Pursuit = require("../src/shared/Law/Pursuit")

local tuning = Config.Chase

local function fail(message: string)
	error(`[defect] Law/Chase.luau: {message}`, 0)
end

local straight = Pursuit.Path({ 0, 0, 0, -600 })
local lane = tuning.Lane

local throttle, steer, brake = Chase.Steer(straight, 0, lane, 0, 0, -1, 0, 90, tuning)
if throttle < 0.9 or math.abs(steer) > 0.01 or brake then
	fail(`a stopped car on its lane must pull away straight ({throttle}, {steer})`)
end

local _, left = Chase.Steer(straight, 50, lane + 8, -50, 0, -1, 60, 90, tuning)
local _, right = Chase.Steer(straight, 50, lane - 8, -50, 0, -1, 60, 90, tuning)
if left >= 0 or right <= 0 then
	fail(`a car beside its lane must steer back onto it ({left}, {right})`)
end

local fast = Chase.Steer(straight, 300, lane, -300, 0, -1, 120, 90, tuning)
if fast >= 0 then
	fail("a car above its cruise speed must slow down")
end

local late, _, held = Chase.Steer(straight, 598, lane, -598, 0, -1, 0.5, 90, tuning)
if late > 0 or not held then
	fail("a car at the end of its path must hold the brake")
end

local hold = require("../src/shared/Config/Vehicles").Handling.Brakes.Hold
local rolling, _, slide = Chase.Steer(straight, 598, lane, -598, 0, -1, hold + 20, 90, tuning)
if rolling ~= -1 or slide then
	fail("a car still rolling at the end of its path brakes on the pedal, not the handbrake")
end
local backing, _, backSlide = Chase.Steer(straight, 598, lane, -598, 0, -1, -(hold + 20), 90, tuning)
if backing ~= 1 or backSlide then
	fail("a car rolling backwards at the end of its path brakes with forward throttle")
end

local near = Chase.Pace(straight, 560, 0, -1, 0, 90, tuning)
if near >= 90 or near > math.sqrt(2 * tuning.Brake * 40) + 0.01 then
	fail(`the pace near the end must allow stopping in time ({near})`)
end

local corner = Pursuit.Path({ 0, 0, 0, -100, 100, -100 })
local turning = Chase.Pace(corner, 80, 0, -1, 0, 90, tuning)
local cruising = Chase.Pace(corner, 0, 0, -1, 0, 90, tuning)
if turning >= cruising or turning < 90 * tuning.Corner - 0.01 then
	fail(`a corner ahead must slow the car without stopping it ({turning}, {cruising})`)
end

local _, wheel = Chase.Steer(corner, 96, lane, -96, 0, -1, 30, 90, tuning)
if wheel <= 0.3 then
	fail(`a right turn must steer right ({wheel})`)
end

local behind = Chase.Pace(straight, 0, 0, 1, math.pi, 90, tuning)
if math.abs(behind - 90 * tuning.Corner) > 0.01 then
	fail("a car facing away from its path must turn round at corner speed")
end
