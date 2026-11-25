--!strict

local Combat = require("../src/shared/Sandbox/Combat")

local function near(a: number, b: number, epsilon: number?): boolean
	return math.abs(a - b) <= (epsilon or 1e-3)
end

for _, case in { { 0, 0, false }, { 1, 1, true }, { 0.5, 0.25, true }, { 0.731, 0.9, false } } do
	local power, extra, alt = Combat.Unpack(Combat.Pack(case[1], case[2], case[3]))
	assert(near(power, case[1]), "power survives packing")
	assert(near(extra, case[2], 2e-3), "extra survives packing")
	assert(alt == case[3], "alt flag survives packing")
end
assert(Combat.Pack(1, 1, true) < 1, "packed charge stays below one so the server clamp keeps it")

local fists = { Weight = 1, Auto = true, Pellets = 1, Cooldown = 1 / 3.2, Charge = 3.5, Knock = 2 }
local bat = { Weight = 4, Auto = false, Pellets = 1, Cooldown = 1 / 1.5, Charge = 2.2, Knock = 1.8 }
local sledge = { Weight = 10, Auto = false, Pellets = 1, Cooldown = 1 / 0.6, Charge = 1.35, Knock = 1.7 }
local minigun = { Weight = 9, Auto = true, Pellets = 1, Cooldown = 1 / 22, Charge = 1, Knock = 1 }

assert(near(Combat.HitStop(fists, true), 0.031), "fists hit-stop is about 0.03 s")
assert(near(Combat.HitStop(bat, true), 0.064), "bat hit-stop is about 0.065 s")
assert(near(Combat.HitStop(sledge, true), 0.13), "sledgehammer hit-stop is 0.13 s")
assert(Combat.HitStop(minigun, false) == 0, "auto guns get no hit-stop")
assert(near(Combat.FovPunch(sledge, true, false), 3), "sledgehammer punches the FOV by 3 degrees")
assert(Combat.FovPunch(bat, true, false) == 0, "light tools do not punch the FOV")
assert(Combat.Trauma(minigun, false) < Combat.Trauma(sledge, false), "auto guns shake less")
assert(Combat.Haptic(sledge, false) == "Heavy" and Combat.Haptic(fists, true) == "KO", "haptic tiers")

local damage, knock = Combat.Scale(fists, Combat.Curve(1, 1))
assert(near(damage, 3.5) and near(knock, 2), "full charge reaches the tool's multipliers")
assert(near(Combat.Curve(0.5, 1), 0.25), "charge follows a squared curve")
assert(Combat.Curve(3, 0) == 0, "tools without hold never charge")

assert(near(Combat.Falloff(0, 18), 1) and Combat.Falloff(18, 18) == 0, "falloff spans the radius")
assert(near(Combat.BlastDamage(70, 0, 18, false), 122.5), "blast centre deals 1.75x power")
assert(near(Combat.BlastDamage(70, 0, 18, true), 36.75), "blocked line of sight keeps 30%")
assert(Combat.BlastSpeed(171, 0, 30, 78) == 78, "dynamite fling caps at 78 studs/s")
assert(Combat.BlastSpeed(64, 9, 18, 62) < 15, "fling falls off steeply away from the centre")

assert(Combat.Bodies(fists) == 1 and Combat.Bodies(bat) == 2, "weight 4 or more hits two bodies")
assert(Combat.Pierced(24) == 1 and Combat.Pierced(200) == 4, "penetration sets bodies passed")

local x, y = Combat.Pattern(1, 9, 0)
assert(x == 0 and y == 0, "first pellet flies straight")
for index = 2, 9 do
	local px, py = Combat.Pattern(index, 9, 1.3)
	assert(math.sqrt(px * px + py * py) <= 1, "pellets stay inside the cone")
end

assert(near(Combat.Beep(3), 0.6) and near(Combat.Beep(0.1), 0.09), "grenade beeps speed up")
assert(near(Combat.Flight(240, 70, 0.35, 120), 120 / 70), "grenade flight clamps to its longest")
assert(near(Combat.Flight(5, 120, 0.05, 130), 0.05), "knife flight clamps to its shortest")
