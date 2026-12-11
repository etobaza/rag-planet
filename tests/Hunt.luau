--!strict

local Chase = require("../src/shared/Law/Chase")
local Law = require("../src/shared/Config/Law")

local tuning, hunt = Law.Chase, Law.Hunt

local function fail(message: string)
	error(`[defect] Law/Chase.luau: {message}`, 0)
end

local function quarry(x: number, z: number, speed: number): Chase.Quarry
	return { X = x, Z = z, VelocityX = 0, VelocityZ = -speed, HeadX = 0, HeadZ = -1 }
end

local fleeing = quarry(0, 0, 90)

local throttle, steer, brake = Chase.Hunt(1, 0, 90, 0, -1, 80, fleeing, 160, tuning, hunt)
if throttle < 0.9 or math.abs(steer) > 0.05 or brake then
	fail("a rammer far behind a fleeing car drives flat out and straight")
end

local ax = Chase.Slot(2, 0, 40, fleeing, 160, tuning, hunt)
local bx = Chase.Slot(3, 0, 40, fleeing, 160, tuning, hunt)
if ax >= 0 or bx <= 0 then
	fail("flankers aim at opposite sides of the fleeing car")
end

local _, _, close = Chase.Slot(1, 0, hunt.Touch + 9, fleeing, 160, tuning, hunt)
if close > 90 + hunt.Close + 0.01 or close < 90 then
	fail("a rammer in reach closes at the ram speed, not at top speed")
end

local _, _, touching = Chase.Slot(1, 0, hunt.Touch - 4, fleeing, 160, tuning, hunt)
if touching >= 90 then
	fail("a rammer in contact eases off instead of pushing")
end

local _, _, nose = Chase.Slot(1, 0, -(hunt.Touch - 4), quarry(0, 0, hunt.Slow + 4), 160, tuning, hunt)
if nose > hunt.Slow + 4 then
	fail("a rammer nose to nose with a slow car does not bulldoze it")
end

local sx, sz, swerve = Chase.Slot(2, -hunt.Side, 0, fleeing, 160, tuning, hunt)
if sx < -1 or sz > -hunt.Along or swerve > 90 + hunt.Close then
	fail("a flanker alongside cuts in ahead of the nose")
end

local _, cz, check = Chase.Slot(4, 0, -hunt.Ahead, fleeing, 160, tuning, hunt)
if cz > -hunt.Ahead or check > 90 * hunt.Check + 0.01 then
	fail("a blocker in front stays ahead and slows down")
end

local stopped = quarry(0, 0, 0)
local seats: { [string]: boolean } = {}
for role = 1, 4 do
	local x, z, pace = Chase.Slot(role, 0, 20, stopped, 160, tuning, hunt)
	local key = `{math.round(x)},{math.round(z)}`
	if seats[key] then
		fail("each role boxes a stopped car in from its own side")
	end
	seats[key] = true
	if pace > math.sqrt(2 * tuning.Brake * (hunt.Box + hunt.Rear)) then
		fail("a car boxing in arrives at a braking pace")
	end
end

local _, frontZ = Chase.Slot(1, 0, -(hunt.Box - 5), stopped, 160, tuning, hunt)
if frontZ >= 0 then
	fail("a rammer in front of a stopped car boxes it from the front, not through it")
end

local _, _, held = Chase.Hunt(1, 0, hunt.Rear, 0, -1, 0, stopped, 160, tuning, hunt)
if not held then
	fail("a car on its boxing slot brakes")
end

local passed = quarry(0, 0, 0.5 + hunt.Slow)
local brakeThrottle, brakeTurn = Chase.Hunt(1, 0, -40, 0, -1, hunt.Turn.Brake + 12, passed, 160, tuning, hunt)
if brakeThrottle >= 0 or brakeTurn == 0 then
	fail("a car the quarry passed head-on brakes into its turn instead of running on")
end

local turnThrottle, turn = Chase.Hunt(1, 0, -40, 0, -1, hunt.Turn.Brake - 4, passed, 160, tuning, hunt)
if math.abs(turn) < 1 or turnThrottle <= 0 then
	fail("a car slowed for its turn swings round at full lock")
end

local wide = quarry(60, 0, 90)
local sharpThrottle = Chase.Hunt(1, 0, 0, 0, -1, 120, wide, 160, tuning, hunt)
local ahead = quarry(0, -60, 90)
local straightThrottle = Chase.Hunt(1, 0, 0, 0, -1, 120, ahead, 160, tuning, hunt)
if sharpThrottle >= 0 or straightThrottle <= 0 then
	fail(
		`a chaser slows to turn hard but keeps flat out for a quarry ahead ({sharpThrottle}, {straightThrottle})`
	)
end

local limping = quarry(0, 0, hunt.Flat.Slow - 6)
local _, boxZ = Chase.Slot(1, 0, 20, limping, 160, tuning, hunt, true)
local _, freeZ = Chase.Slot(1, 0, 20, limping, 160, tuning, hunt, false)
if boxZ <= 0 or freeZ >= 0 then
	fail("a quarry on flat tyres is boxed in at a speed a sound car would still be chased at")
end
local boxed: { [string]: boolean } = {}
local count = 0
for role = 1, 4 do
	local x, z = Chase.Slot(role, 0, 20, limping, 160, tuning, hunt, true)
	local key = `{math.round(x)},{math.round(z)}`
	count += if boxed[key] then 0 else 1
	boxed[key] = true
end
if count ~= 4 then
	fail("each role boxes a crippled quarry from its own side")
end

local _, _, push = Chase.Slot(1, 0, hunt.Touch - 4, fleeing, 160, tuning, hunt, true)
if push <= 90 then
	fail("a rammer in contact with a crippled quarry pushes it instead of easing off")
end
