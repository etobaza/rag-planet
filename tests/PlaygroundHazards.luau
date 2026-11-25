--!strict

local Stages = require("../src/server/Services/PlaygroundService/Hazards/Stages")

assert(#Stages.Quicksand == 7, "Quicksand needs seven stages")
assert(Stages.Sand(0, 5) == 0, "No depth is no stage")
assert(Stages.Sand(1.3, 5) == 1, "Knee deep at a quarter of the height")
assert(Stages.Sand(6, 5) == 7, "Swallowed past the top")
local last = 0
for step = 0, 60 do
	local stage = Stages.Sand(step * 0.1, 5)
	assert(stage >= last, "Quicksand stages never go back while sinking")
	last = stage
end

assert(Stages.SinkRate(0.5, true) == 0.7, "Thrashing sinks at 0.7/s")
assert(Stages.SinkRate(0.5, false) == 0.15, "Resting sinks at 0.15/s")
assert(Stages.SinkRate(2, true) == 0.3, "Past 1.8 the sand closes at 0.3/s")

assert(Stages.Burn(0) == 1 and Stages.Burn(30) == 2 and Stages.Burn(60) == 3, "Lava stages by char")

assert(Stages.Swim(10, true) == 1, "Treading water inside the 34 s stamina")
assert(Stages.Swim(40, true) == 2, "In trouble after the stamina runs out")
assert(Stages.Swim(57, true) == 3, "Drowning after 22 s of trouble")
assert(Stages.Swim(1, false) == 3, "Out cold in water is drowning")

assert(math.abs(Stages.Stick(0) - 0.45) < 1e-6, "Honey starts at 0.45 stick")
assert(Stages.Stick(8) == 1 and Stages.Stick(20) == 1, "Honey is fully stuck after 8 s")
assert(Stages.Tired(20) == 3, "Too tired after 18 s")

assert(Stages.Eaten(5, 0, 9) == 45, "Acid eats 9 per second")
assert(Stages.Eaten(30, 0, 9) == 100, "Acid caps at 100")
assert(Stages.Eaten(2, 4, 9) == 0, "Later tiers wait for their start")
