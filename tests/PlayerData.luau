--!strict

local PlayerData = require("../src/server/Data/PlayerData")

assert(PlayerData.Validate(PlayerData.Template), "the template is valid")
assert(PlayerData.Validate({}), "missing fields are valid")
assert(PlayerData.Validate({ Receipts = { Purchase = 1 } }), "a well-formed receipt is valid")

assert(not PlayerData.Validate(nil), "non-table data is rejected")
assert(not PlayerData.Validate({ SchemaVersion = 2 }), "an unknown schema version is rejected")
assert(not PlayerData.Validate({ Cash = -1 }), "negative cash is rejected")
assert(not PlayerData.Validate({ Cash = 1.5 }), "fractional cash is rejected")
assert(not PlayerData.Validate({ Cash = 0 / 0 }), "NaN cash is rejected")
assert(not PlayerData.Validate({ Cash = math.huge }), "infinite cash is rejected")
assert(not PlayerData.Validate({ Receipts = { [""] = 1 } }), "an empty receipt id is rejected")
assert(not PlayerData.Validate({ Receipts = { Purchase = -1 } }), "a negative receipt time is rejected")
