--!strict

local Seeded = require("../src/shared/Sandbox/Seeded")

assert(Seeded.Mix(12345, 3, 1) == Seeded.Mix(12345, 3, 1), "the same inputs give the same hash")
assert(Seeded.Mix(12345, 3, 1) ~= Seeded.Mix(12345, 4, 1), "a different index changes the hash")
assert(Seeded.Mix(12345, 3, 1) ~= Seeded.Mix(12345, 3, 2), "a different channel changes the hash")
assert(Seeded.Mix(1, 0, 0) ~= Seeded.Mix(2, 0, 0), "a different seed changes the hash")

local total, low, high = 0, 1, 0
for index = 1, 4000 do
	local value = Seeded.Unit(987654321, index, 7)
	assert(value >= 0 and value < 1, "units stay in [0, 1)")
	total += value
	low, high = math.min(low, value), math.max(high, value)
end
assert(math.abs(total / 4000 - 0.5) < 0.03, "units are evenly spread")
assert(low < 0.01 and high > 0.99, "units cover the whole range")

for index = 1, 500 do
	local value = Seeded.Int(42, index, 3, 2, 6)
	assert(value >= 2 and value <= 6 and value % 1 == 0, "integers stay inside their bounds")
	local x, z = Seeded.Disc(42, index, 5, 30)
	assert(x * x + z * z <= 30 * 30 + 1e-6, "disc points stay inside the radius")
end

local times = Seeded.Times(77, 18, 1, 9, 2)
assert(#times == 18, "one time per item")
for index, at in times do
	assert(at >= 1 and at <= 9, "times stay inside the window")
	if index > 1 then
		assert(at >= times[index - 1], "times are sorted")
	end
end

for step = 0, 200 do
	local x, z = Seeded.Wander(5, step * 0.37, 80, 0.4)
	assert(math.abs(x) <= 80 and math.abs(z) <= 80, "a wander path stays inside its radius")
end
local x1, z1 = Seeded.Wander(5, 10, 80, 0.4)
local x2, z2 = Seeded.Wander(5, 10.05, 80, 0.4)
assert(math.abs(x1 - x2) < 2 and math.abs(z1 - z2) < 2, "a wander path is continuous")

assert(Seeded.Phase(5, 2, 4) == 0.75, "phase is linear inside its window")
assert(Seeded.Phase(1, 2, 4) == 0 and Seeded.Phase(9, 2, 4) == 1, "phase clamps outside its window")
assert(Seeded.Envelope(-1, 1, 2, 1) == 0 and Seeded.Envelope(2, 1, 2, 1) == 1, "envelope holds at one")
assert(Seeded.Envelope(5, 1, 2, 1) == 0, "envelope ends at zero")
assert(Seeded.Crossed(1, 2, 2) and not Seeded.Crossed(1, 2, 1), "a crossing counts once")
assert(Seeded.Day(86400 * 3 + 5) == 3, "days count from the epoch")
local slot, progress = Seeded.Slot(250, 100)
assert(slot == 2 and math.abs(progress - 0.5) < 1e-9, "slots split time evenly")
