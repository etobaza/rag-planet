--!strict

local Headlines = require("../src/server/Services/EventService/Headlines")

local line = Headlines.Event("Nuke", "Nuke", 12, "Sam", 0, "city")
assert(string.find(line, "12", 1, true), "a headline names the count")
assert(line == string.upper(line), "headlines are upper case")
assert(string.find(line, "FLATTENS CITY", 1, true), "a headline names the place")

local named = Headlines.Event("Unknown", "Meteor Rain", 3, "Ana%1", 0.99, "park")
assert(
	string.find(named, "ANA%1", 1, true) or string.find(named, "METEOR RAIN", 1, true),
	"values are filled literally"
)

local quiet = Headlines.Event("Tornado", "Tornado", 0, "Sam", 0, "park")
assert(not string.find(quiet, "{", 1, true), "every placeholder is filled")

assert(string.find(Headlines.Rescue(8, 8, "Kim", 0), "ALL 8", 1, true), "a full rescue is celebrated")
assert(string.find(Headlines.Rescue(0, 8, "Kim", 0), "NOBODY", 1, true), "a failed rescue is mocked")
assert(
	string.find(Headlines.Rescue(3, 8, "Kim", 0), "3 OF 8", 1, true),
	"a partial rescue names both numbers"
)

assert(Headlines.Digest(0, 0, nil, 0, 0.5) == nil, "no digest before any event")
local digest = Headlines.Digest(4, 37, "Kim", 9, 0.99) :: string
assert(#digest <= 140 and not string.find(digest, "{", 1, true), "a digest is short and filled")

for roll = 0, 1, 0.1 do
	assert(
		#Headlines.Event("Nuke", "Nuke", 999, string.rep("x", 60), roll, "city") <= 140,
		"headlines stay within the limit"
	)
end
