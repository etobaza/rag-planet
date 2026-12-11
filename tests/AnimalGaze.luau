--!strict

local Turn = require("../src/client/Controllers/AnimalController/Turn")

local function fail(message: string)
	error(`[defect] AnimalController/Turn.luau: {message}`, 0)
end

local limit = 7

local function run(fps: number, seconds: number, target: number, omega: number): (number, number, number)
	local axis = Turn.New()
	local dt = 1 / fps
	local biggest, overshoot = 0, 0
	for _ = 1, math.floor(seconds * fps) do
		local before = axis.Value
		Turn.Step(axis, target, omega, limit, dt)
		biggest = math.max(biggest, math.abs(axis.Value - before) / dt)
		overshoot = math.max(overshoot, axis.Value - target)
	end
	return axis.Value, biggest, overshoot
end

local settled, fastest, over = run(60, 2, 0.8, 6)
if math.abs(settled - 0.8) > 0.01 then
	fail(`a calm head turn must settle on its target within 2 s, got {settled}`)
end
if fastest > limit + 1e-6 then
	fail(`head speed must stay under {limit} rad/s, got {fastest}`)
end
if over > 1e-3 then
	fail(`a critically damped turn must not overshoot, got {over}`)
end

local slow = run(30, 0.4, 0.8, 6)
local quick = run(30, 0.4, 0.8, 16)
if quick <= slow then
	fail("a saccade must reach its target faster than a smooth follow")
end

local a = run(60, 0.5, 1, 6)
local b = run(20, 0.5, 1, 6)
if math.abs(a - b) > 0.05 then
	fail(`the turn must not depend on frame rate (60 fps {a}, 20 fps {b})`)
end

local axis = Turn.New()
if Turn.Omega(axis, 1, 0.3, 16, 6) ~= 16 or Turn.Omega(axis, 0.1, 0.3, 16, 6) ~= 6 then
	fail("a far target must use the quick saccade rate and a near one the smooth rate")
end
if Turn.Step(axis, 1, 6, limit, 0) ~= 0 then
	fail("a zero time step must not move the head")
end
