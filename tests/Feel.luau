--!strict

local Feel = require("../src/client/Controllers/SandboxController/Feel")

local function near(a: number, b: number, tolerance: number?): boolean
	return math.abs(a - b) <= (tolerance or 1e-6)
end

assert(near(Feel.Lightness(14), 1), "a dummy-weight body throws at full boost")
assert(near(Feel.Lightness(0), 1.4), "lightness caps at 1.4")
assert(Feel.Lightness(56) < 0.5, "heavy props throw slower")

assert(near(Feel.HoldFloor(1), 4), "small props hold no closer than 4 studs")
assert(near(Feel.HoldFloor(20), 9), "the hold floor caps at 9 studs")
assert(near(Feel.HoldDistance(100, 1), 40), "hold distance caps at 40 studs")
assert(near(Feel.HoldDistance(2, 1), 4), "hold distance never goes below the floor")

assert(near(Feel.AssistRadius(0, false), 0.5), "mouse aim assist starts at 0.5 studs")
assert(near(Feel.AssistRadius(0, true), 1.1), "touch aim assist starts at 1.1 studs")
assert(near(Feel.AssistRadius(1000, true), 2.5), "aim assist caps at 2.5 studs")
assert(near(Feel.AssistRadius(100, false), 1.1), "aim assist grows 0.006 per stud")

assert(near(Feel.ShoveImpulse(5), 120), "light props get 24 x mass")
assert(near(Feel.ShoveImpulse(50), 24 * 14), "shove impulse caps at a dummy's mass")

assert(Feel.TearCost("Torso") == nil, "the torso cannot be torn")
assert(Feel.TearCost("LeftArm") == 1 and (Feel.TearCost("Head") :: number) > 1, "limbs have sever costs")
local meter = 0
for _ = 1, 60 do
	meter = Feel.Tear(meter, 450, 1 / 60)
end
assert(meter > 20 and meter < 28, "a one-second 450 studs/s whip nearly tears an arm")
assert(Feel.Tear(0, 100, 1) == 0, "slow swings build no meter")
assert(Feel.Tear(10, 0, 1) < 10, "the meter decays")

local spring = Feel.Spring()
Feel.Kick(spring, 1, Feel.KickLimit)
local peak = 0
for _ = 1, 120 do
	Feel.Step(spring, Feel.KickStiffness, Feel.KickDamping, 1 / 60)
	peak = math.max(peak, spring.Position)
end
assert(peak > 0.8 and peak < 1.2, "a 1 degree kick peaks near 1 degree")
assert(Feel.Settled(spring), "kick springs settle within two seconds")
local capped = Feel.Spring()
Feel.Kick(capped, 100, Feel.KickLimit)
assert(capped.Velocity == Feel.KickLimit, "kick speed caps at 170 degrees per second")

assert(near(Feel.Decay(1, 0.5), 1 - 0.85), "trauma decays 1.7 per second")
assert(Feel.Decay(0.1, 1) == 0, "trauma stops at zero")
assert(near(Feel.Amplitude(1), 2.6) and near(Feel.Amplitude(0.5), 0.65), "shake is trauma squared x 2.6")

assert(Feel.LandingTrauma(10) == 0 and near(Feel.LandingTrauma(1000), 0.35), "landing trauma caps at 0.35")
assert(
	near(Feel.HurtKick(100), 1.6) and near(Feel.HurtKick(5), 0.7),
	"hurt kick is dmg x 0.08 + 0.3, max 1.6"
)
assert(near(Feel.HurtTrauma(100), 0.25), "hurt trauma caps at 0.25")
assert(near(Feel.Smoothstep(0.5), 0.5) and Feel.Smoothstep(2) == 1, "smoothstep clamps")

local bucket = Feel.Bucket(8, 3, 0)
local taken = 0
for _ = 1, 20 do
	if Feel.Take(bucket, 0) then
		taken += 1
	end
end
assert(taken == 8, "the haptic bucket holds 8 tokens")
assert(Feel.Take(bucket, 1) and Feel.Take(bucket, 1) and Feel.Take(bucket, 1), "it refills 3 per second")
assert(not Feel.Take(bucket, 1), "and no faster")
