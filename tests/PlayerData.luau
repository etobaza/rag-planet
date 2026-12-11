--!strict

local PlayerData = require("../src/server/Data/PlayerData")

assert(PlayerData.Validate(PlayerData.Template), "the template is valid")
assert(PlayerData.Validate({}), "missing fields are valid")
assert(PlayerData.Validate({ Receipts = { Purchase = 1 } }), "a well-formed receipt is valid")

assert(not PlayerData.Validate(nil), "non-table data is rejected")
assert(not PlayerData.Validate({ SchemaVersion = 3 }), "an unknown schema version is rejected")
assert(not PlayerData.Validate({ Cash = -1 }), "negative cash is rejected")
assert(not PlayerData.Validate({ Cash = 1.5 }), "fractional cash is rejected")
assert(not PlayerData.Validate({ Cash = 0 / 0 }), "NaN cash is rejected")
assert(not PlayerData.Validate({ Cash = math.huge }), "infinite cash is rejected")
assert(not PlayerData.Validate({ Receipts = { [""] = 1 } }), "an empty receipt id is rejected")
assert(not PlayerData.Validate({ Receipts = { Purchase = -1 } }), "a negative receipt time is rejected")

local old = { SchemaVersion = 1, Cash = 5, LastSeenAt = 10, Receipts = { Purchase = 1 } }
assert(PlayerData.Validate(old), "version 1 data is accepted for migration")
PlayerData.Migrate(old)
local migrated = old :: any
assert(migrated.SchemaVersion == 2, "migration bumps the schema")
assert(migrated.Tools.Owned.Bat and migrated.Tools.Owned.Medkit, "older accounts keep two extra starters")
assert(migrated.Onboarding.New == false, "older accounts are not flagged new")
assert(PlayerData.Validate(migrated), "migrated data is valid")

local fresh = { SchemaVersion = 2 } :: any
PlayerData.Migrate(fresh)
assert(fresh.Tools == nil, "current data is not migrated")

local expiredOffer =
	{ SchemaVersion = 2, Offers = { ComebackUntil = 1, Once = { StarterPack = true } } } :: any
assert(PlayerData.Validate(expiredOffer), "old offer data is valid")
PlayerData.Migrate(expiredOffer)
assert(expiredOffer.Offers.ComebackUnlocked == true, "expired comeback offers become permanent")
assert(expiredOffer.Offers.Once.StarterPack == true, "offer migration keeps redeemed products")
assert(PlayerData.Validate(expiredOffer), "migrated offer data is valid")

local lockedOffer = { SchemaVersion = 2, Offers = { ComebackUntil = 0 } } :: any
PlayerData.Migrate(lockedOffer)
assert(not lockedOffer.Offers.ComebackUnlocked, "offers never opened stay locked")

assert(
	PlayerData.Validate({ Kos = 40, Tools = { Loadout = { "Hand", "", "Pistol" } } }),
	"a loadout is valid"
)
assert(not PlayerData.Validate({ Kos = -1 }), "negative KOs are rejected")
assert(not PlayerData.Validate({ Tools = { Owned = { Bat = 1 } } }), "owned tools are flags")
assert(
	not PlayerData.Validate({ Tools = { Loadout = { [1] = "Hand", [3] = "Bat" } } }),
	"loadouts have no gaps"
)
assert(not PlayerData.Validate({ Settings = { Fov = 0 / 0 } }), "NaN settings are rejected")
assert(not PlayerData.Validate({ Settings = { Fov = "wide" } }), "settings are numbers or switches")
assert(not PlayerData.Validate({ Daily = { Ids = { 1, 2, 3 } } }), "daily ids are strings")
assert(not PlayerData.Validate({ Stunts = { Bests = { Launch = { -5 } } } }), "negative bests are rejected")
assert(
	not PlayerData.Validate({ Gifting = { Out = { Gift = { To = "x", Item = "Kos500" } } } }),
	"gift targets are ids"
)
assert(
	PlayerData.Validate({ Stunts = { Counts = { Ko = 3 }, Bests = { Launch = { 300, 120 } } } }),
	"stunts are valid"
)
