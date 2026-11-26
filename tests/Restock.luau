--!strict

local Restock = require("../src/server/Services/NpcService/Restock")

assert(Restock.Watched(13, -13, true), "Protect a nearby body behind a player")
assert(Restock.Watched(44, 44 * math.cos(math.rad(24)), true), "Protect a body inside the view cone")
assert(not Restock.Watched(44, 44 * math.cos(math.rad(26)), true), "Allow a body outside the view cone")
assert(not Restock.Watched(46, 46, true), "Ignore distant viewers")
assert(Restock.Watched(44, -44, false), "Keep the solo cleanup radius")
assert(Restock.Eligible(true, 9, 9, 0, false), "Replace a quiet unseen corpse")
assert(not Restock.Eligible(true, 5, 9, 0, false), "Wait after death")
assert(not Restock.Eligible(true, 9, 5, 0, false), "Wait after handling")
assert(not Restock.Eligible(true, 9, 9, 6, false), "Keep moving bodies")
assert(not Restock.Eligible(true, 181, 181, 0, true), "Keep watched bodies during automatic restock")
assert(Restock.Eligible(false, 181, 0, 20, true), "Preserve the solo cleanup timeout")
