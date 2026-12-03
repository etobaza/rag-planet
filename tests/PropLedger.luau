--!strict

local Ledger = require("../src/shared/World/PropLedger")

for _, sample in { { -48, 48, 1 }, { 0, 0, 511 }, { 47, -13, 260 }, { -63, 63, 7 } } do
	local id = Ledger.Id(sample[1], sample[2], sample[3])
	local x, z, index = Ledger.Split(id)
	assert(x == sample[1] and z == sample[2] and index == sample[3], "A prop id must round trip")
	assert(id < 0x80000000, "A prop id must leave the silent bit free")
	assert(Ledger.Valid(sample[1], sample[2], sample[3]), "A sampled prop must be valid")
end
assert(not Ledger.Valid(64, 0, 1) and not Ledger.Valid(0, 0, 0) and not Ledger.Valid(0, 0, 512), "Range")
assert(not Ledger.Valid(0.5, 0, 1) and not Ledger.Valid(0, 0, 1.5), "Whole numbers only")

local ledger = Ledger.new()
local first, second, third = Ledger.Id(1, 2, 3), Ledger.Id(-4, 5, 6), Ledger.Id(7, -8, 9)
assert(Ledger.Set(ledger, first, 10, false), "A new prop is fresh")
assert(not Ledger.Set(ledger, first, 20, false), "A repeated prop is not fresh")
assert(Ledger.Set(ledger, second, 5, true) and Ledger.Set(ledger, third, 30, false), "More props")
assert(ledger.Count == 3 and Ledger.Has(ledger, second), "Count follows the set")
assert(Ledger.Oldest(ledger) == first, "The oldest prop is the first one set")
local due = Ledger.Due(ledger, 12, {})
assert(#due == 1 and due[1] == second, "Only expired props are due")
assert(Ledger.Clear(ledger, first) and not Ledger.Clear(ledger, first), "Clearing happens once")
assert(Ledger.Oldest(ledger) == second and ledger.Count == 2, "Oldest skips cleared props")
assert(Ledger.Clear(ledger, second) and Ledger.Clear(ledger, third), "Clear the rest")
assert(Ledger.Oldest(ledger) == nil and ledger.Count == 0, "An empty ledger has no oldest prop")

local sent: { Ledger.Record } = {
	{ Id = first, Silent = false, X = 100, Y = -31, Z = 0.9 },
	{ Id = second, Silent = true, X = 0, Y = 0, Z = 0 },
	{ Id = third, Silent = false, X = 999, Y = -999, Z = 4 },
}
local got: { Ledger.Record } = {}
Ledger.ReadDown(Ledger.WriteDown(sent), function(id, silent, x, y, z)
	table.insert(got, { Id = id, Silent = silent, X = x, Y = y, Z = z })
end)
assert(#got == 3, "Every record must survive the wire")
assert(got[1].Id == first and not got[1].Silent and got[1].X == 100 and got[1].Y == -32, "Velocity steps")
assert(got[2].Id == second and got[2].Silent, "The silent flag must survive the wire")
assert(got[3].X == 254 and got[3].Y == -254, "Velocity must stay inside the wire range")

Ledger.Set(ledger, first, 1, true)
Ledger.Set(ledger, third, 1, false)
local seen: { [number]: boolean } = {}
Ledger.ReadIds(Ledger.WriteIds({ first, third }, ledger), function(id, silent)
	seen[id] = silent
end)
assert(seen[first] == true and seen[third] == false, "A sync carries ids and silent flags")
Ledger.Reset(ledger)
assert(ledger.Count == 0 and not Ledger.Has(ledger, first), "A reset empties the ledger")
print("Prop ledger ids, expiry order and wire round trips passed")
