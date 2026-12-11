--!strict

local NpcConfig = require("../src/shared/Config/Npc")
local Senses = require("../src/server/Services/NpcService/Senses")

local tune = NpcConfig.Minds

for kind, loud in tune.Loudness do
	assert(loud > 0 and loud <= 1, `Loudness of {kind} is in range`)
end
assert(Senses.Loudness("Blast", nil, tune) == 1, "Default loudness by kind")
assert(Senses.Loudness("Blast", 3, tune) == 1, "Loudness is clamped")
assert(Senses.Heard(100, 1, tune) and not Senses.Heard(100, 0.3, tune), "Quiet sounds carry less")

assert(Senses.Sees(10, 9, tune) and not Senses.Sees(10, -5, tune), "Sight cone")

local near = Senses.Delay(5, 0.5, false, 7, tune)
local far = Senses.Delay(80, 0.5, false, 7, tune)
local busy = Senses.Delay(5, 0.5, true, 7, tune)
local jumpy = Senses.Delay(5, 0, false, 7, tune)
assert(near < far, "Nearer dummies react first")
assert(near < busy, "Busy dummies react later")
assert(jumpy < near, "Nervous dummies react sooner")
assert(far < 0.6, "Even far reactions stay quick")
assert(
	Senses.Jitter(7) == Senses.Jitter(7) and Senses.Jitter(7) ~= Senses.Jitter(8),
	"Jitter is stable per id"
)

assert(Senses.Snap("Car", 10, 0.4, 0.5, true, tune) == "Dive", "Dive away from a close car")
assert(Senses.Snap("Car", 40, 0.4, 0.5, true, tune) == "Turn", "Turn to a distant car")
assert(Senses.Snap("Shot", 5, 0.9, 0.5, false, tune) == "Duck", "Duck a close shot")
assert(Senses.Snap("Shot", 40, 0.9, 0.1, false, tune) == "Freeze", "Timid dummies freeze")
assert(Senses.Snap("Shot", 40, 0.9, 0.8, false, tune) == "Startle", "Brave dummies startle")
assert(Senses.Snap("Weapon", 10, 0.25, 0.5, true, tune) == "HandsUp", "Hands up when a weapon points at you")
assert(Senses.Snap("Weapon", 10, 0.25, 0.5, false, tune) == "Turn", "Turn when a weapon is drawn nearby")
assert(Senses.Snap("Scream", 5, 0.45, 0.5, false, tune) == "Turn", "Screams turn heads")

assert(Senses.Bearing("Gun", tune) == "Gunpoint", "Guns are gunpoint")
assert(Senses.Bearing("Medic", tune) == "Medic", "Medic tools are trusted")
assert(Senses.Bearing("Melee", tune) == "Wary", "Melee tools make dummies wary")
assert(
	Senses.Bearing("Hand", tune) == "Plain" and Senses.Bearing(nil, tune) == "Plain",
	"Empty hands are plain"
)
for _, bearing in tune.BearingFamilies do
	assert(tune.Bearings[bearing], `Bearing {bearing} has numbers`)
end

local queue: { { At: number, Name: string } } = {}
local function at(item: { At: number, Name: string }): number
	return item.At
end
Senses.Push(queue, { At = 3, Name = "c" }, 3, at)
Senses.Push(queue, { At = 1, Name = "a" }, 3, at)
Senses.Push(queue, { At = 2, Name = "b" }, 3, at)
assert(
	queue[1].Name == "a" and queue[2].Name == "b" and queue[3].Name == "c",
	"Urgent queue is ordered by time"
)
assert(not Senses.Push(queue, { At = 9, Name = "late" }, 3, at), "Drop the latest when full")
assert(Senses.Push(queue, { At = 0, Name = "first" }, 3, at), "Earlier reactions push in")
assert(#queue == 3 and queue[1].Name == "first" and queue[3].Name == "b", "Queue stays bounded")
