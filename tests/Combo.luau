local Combo = require("../src/server/Services/AnimalService/Combo")

local rules = { Points = 3, Window = 2.4, Grace = 2, Burst = 15, Refill = 3 }
local victim = Combo.New(rules, 0)

local damage, down = Combo.Hit(victim, { Damage = 4, Points = 1 }, rules, 0)
assert(damage == 4 and not down, "a light bite neither downs nor overdraws")
damage, down = Combo.Hit(victim, { Damage = 4, Points = 1 }, rules, 1)
assert(not down, "two points stay up")
damage, down = Combo.Hit(victim, { Damage = 4, Points = 1 }, rules, 2)
assert(down, "three points inside the window knock down")
assert(victim.Points == 0, "a knockdown resets the combo")

Combo.Stood(victim, 3)
damage, down = Combo.Hit(victim, { Damage = 15, Points = 3 }, rules, 4)
assert(not down, "hits within the grace after standing only stagger")
damage, down = Combo.Hit(victim, { Damage = 15, Points = 3 }, rules, 5.5)
assert(down, "a heavy hit after the grace always downs")

local fresh = Combo.New(rules, 0)
local first = Combo.Hit(fresh, { Damage = 15, Points = 3 }, rules, 0)
local second = Combo.Hit(fresh, { Damage = 15, Points = 3 }, rules, 1)
assert(first == 15 and math.abs(second - 3) < 1e-6, "the burst budget refills at 3 HP per second")

local slow = Combo.New(rules, 0)
Combo.Hit(slow, { Damage = 2, Points = 1 }, rules, 0)
Combo.Hit(slow, { Damage = 2, Points = 1 }, rules, 3)
local _, late = Combo.Hit(slow, { Damage = 2, Points = 1 }, rules, 6)
assert(not late, "points reset after 2.4 s without hits")
