--!strict

local Hotbar = require("../src/client/Controllers/SandboxController/Hotbar")

local loadout = Hotbar.Starter({ 1, 2, 0, 4 }, 15)
assert(#loadout == 15 and loadout[15] == 0, "the starter loadout fills every slot")
assert(Hotbar.Filled(loadout, 1), "slot 1 is always the hands")
assert(not Hotbar.Filled(loadout, 3), "empty slots are not filled")

assert(Hotbar.Cycle(loadout, 1, 1, 15) == 2, "next moves to the next tool")
assert(Hotbar.Cycle(loadout, 2, 1, 15) == 4, "next skips empty slots")
assert(Hotbar.Cycle(loadout, 4, 1, 15) == 1, "next wraps back to the hands")
assert(Hotbar.Cycle(loadout, 1, -1, 15) == 4, "previous wraps to the last tool")

assert(Hotbar.Choose(loadout, 1, 2, 15) == 2, "a number key equips its slot")
assert(Hotbar.Choose(loadout, 2, 2, 15) == 1, "pressing the same number puts the tool away")
assert(Hotbar.Choose(loadout, 1, 1, 15) == nil, "the hands stay out")
assert(Hotbar.Choose(loadout, 1, 3, 15) == nil, "an empty slot is ignored")
assert(Hotbar.Choose(loadout, 1, 16, 15) == nil, "slots past the bar are ignored")
