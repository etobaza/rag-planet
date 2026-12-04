--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Color3 = roblox.Color3

local Code = require("../src/shared/Multiplayer/Code")
local Directory = require("../src/shared/Multiplayer/Directory")
local Multiplayer = require("../src/shared/Config/Multiplayer")
local Progress = require("../src/shared/Config/Progress")

local bits = Multiplayer.Bits
local alphabet = Multiplayer.CodeAlphabet

assert(#alphabet == 28, "the code alphabet has 28 symbols")
for _, lookalike in { "A", "E", "I", "O", "U", "L", "0", "1" } do
	assert(not string.find(alphabet, lookalike, 1, true), `the alphabet leaves out {lookalike}`)
end

local total, mask = 0, 0
for _, option in Multiplayer.Options do
	assert(bit32.band(mask, option.Bit) == 0, `{option.Name} has its own bit`)
	assert(bits[option.Name] == option.Bit, `{option.Name} is in the bit table`)
	assert(not option.Forces or Progress.SettingByName[option.Forces], `{option.Name} forces a real setting`)
	mask += option.Bit
	total += 1
end
assert(total == 5 and mask == Multiplayer.Choices, "the choices cover every option")
assert(Multiplayer.Mask == mask + bits.Room and bit32.band(mask, bits.Room) == 0, "the room bit is its own")
assert(
	Multiplayer.RoomDefaults == bits.Room + bits.FriendsOnly,
	"a new room is friends only with every rule off"
)
for name, result in Multiplayer.Results do
	assert(Multiplayer.ResultText[result], `{name} has a message`)
end

assert(Code.Normalize("bcd-fgh") == "BCDFGH", "codes ignore case and dashes")
assert(Code.Normalize(" bcd fgh ") == "BCDFGH", "codes ignore spaces")
assert(Code.Normalize("BCDFG") == nil, "short codes are rejected")
assert(Code.Normalize("BCDFGHJ") == nil, "long codes are rejected")
assert(Code.Normalize("BCDFGA") == nil, "symbols outside the alphabet are rejected")
assert(Code.Normalize("BCDFG0") == nil, "look-alike digits are rejected")
assert(Code.Spaced("BCDFGH") == "BCD FGH", "codes are shown in two halves")

local id = "3F2504E0-4F89-11D3-9A0C-0305E82C3301"
local minted = Code.FromId(id) :: string
assert(Code.Normalize(minted) == minted, "a server id mints a valid code")
assert(Code.FromId(string.lower(id)) == minted, "the code ignores the id's case")
assert(Code.FromId("{" .. string.gsub(id, "-", "") .. "}") == minted, "the code ignores the id's punctuation")
assert(Code.FromId("ABC") == nil, "an id with too few digits mints nothing")
assert(Code.FromId("") == nil, "an empty id mints nothing")
assert(Code.SameId(id, string.lower(id)), "ids match whatever their case")
assert(not Code.SameId(id, "4F2504E0-4F89-11D3-9A0C-0305E82C3301"), "different ids do not match")
assert(not Code.SameId("", ""), "empty ids never match")

local seen: { [string]: boolean } = {}
local distinct = 0
for index = 1, 500 do
	local code = Code.FromId(string.format("%08X-%04X-4000-8000-000000000000", index * 7919, index)) :: string
	assert(Code.Normalize(code) == code, "every minted code is valid")
	if not seen[code] then
		seen[code] = true
		distinct += 1
	end
end
assert(distinct == 500, "different ids mint different codes")

local function record(code: string, count: number, started: number, flags: number?): Directory.Record
	return {
		Id = id,
		Server = "",
		Code = code,
		Host = 1,
		HostName = "Host " .. code,
		Region = "",
		Flags = flags or 0,
		Count = count,
		Started = started,
	}
end

local function broken(change: (value: any) -> ()): any
	local value: any = record("BCDFGH", 3, 100)
	change(value)
	return value
end

assert(Directory.Record(record("BCDFGH", 3, 100)) ~= nil, "a sound record is accepted")
assert(Directory.Record(nil) == nil, "a missing record is rejected")
assert(Directory.Record("BCDFGH") == nil, "a record must be a table")
assert(Directory.Record({ Code = "BCDFGH" }) == nil, "a record needs every field")
assert(Directory.Record(broken(function(value)
	value.Count = "3"
end)) == nil, "a record's count must be a number")
assert(Directory.Record(broken(function(value)
	value.Flags = 64
end)) == nil, "a record's flags stay inside the mask")
assert(Directory.Record(broken(function(value)
	value.Code = "BCD"
end)) == nil, "a record's code has the full length")
assert(Directory.Record(broken(function(value)
	value.Code = "bcdfgh"
end)) == nil, "a record's code is stored normalized")
assert(Directory.Record(broken(function(value)
	value.Region = "usa"
end)) == nil, "a record's region is two capitals or empty")
assert(Directory.Record(broken(function(value)
	value.Server = nil
end)) == nil, "a record says whether it is a reserved server")
local long = record("BCDFGH", 3, 100)
long.HostName = string.rep("é", 60)
assert(
	(Directory.Record(long) :: Directory.Record).HostName == string.rep("é", Multiplayer.NameLength),
	"long names are cut on a character boundary"
)

assert(Directory.Has(bits.Armed + bits.Room, "Armed"), "a set rule reads as on")
assert(not Directory.Has(bits.Armed + bits.Room, "Fighters"), "an unset rule reads as off")

assert(Directory.Listed(0, 1), "a public game with a player is listed")
assert(not Directory.Listed(0, 0), "an empty game is not listed")
assert(not Directory.Listed(bits.Room + bits.FriendsOnly, 3), "a friends-only room is not listed")
assert(Directory.Listed(bits.Room, 3), "an open room is listed")

assert(Directory.SortKey(record("BCDFGH", 4, 0)) == 4, "open games sort by player count")
assert(Directory.SortKey(record("BCDFGH", 6, 0)) == 0, "full games sort last")
assert(Directory.SortKey(record("BCDFGH", 4, 0, bits.FriendsOnly)) == 0, "hidden rooms sort last")

local records = {
	record("BBBBBB", 6, 10),
	record("CCCCCC", 2, 20),
	record("DDDDDD", 5, 30),
	record("FFFFFF", 0, 40),
	record("GGGGGG", 5, 50, bits.Room + bits.FriendsOnly),
}
assert(
	(Directory.Pick(records) :: Directory.Record).Code == "DDDDDD",
	"quick join takes the fullest open game"
)
assert(
	(Directory.Pick(records, "DDDDDD") :: Directory.Record).Code == "CCCCCC",
	"quick join skips the game the player is in"
)
assert(
	Directory.Pick({ records[1], records[4], records[5] }) == nil,
	"full, empty and hidden games are never picked"
)
records[2].Region = "DE"
assert(
	(Directory.Pick(records, nil, "DE") :: Directory.Record).Code == "CCCCCC",
	"quick join prefers a game in the player's region"
)
records[2].Region = ""

local rows: { Directory.Row } = {}
for index = 1, 4 do
	table.insert(rows, Directory.Row(records[index], 3700))
end
rows[3].Region = "US"
assert(rows[2].Age == 3680, "a row's age is the time since the game started")
assert(
	Directory.Row(record("BCDFGH", 1, 500), 100).Age == 0,
	"a clock that runs behind never gives a negative age"
)

local status, decoded = Directory.Decode(Directory.Encode(Multiplayer.Results.Ok, rows))
assert(status == Multiplayer.Results.Ok and #decoded == #rows, "the list survives the wire")
for index, row in rows do
	local copy = decoded[index]
	assert(
		copy.Code == row.Code
			and copy.HostName == row.HostName
			and copy.Region == row.Region
			and copy.Count == row.Count
			and copy.Flags == row.Flags
			and copy.Age == row.Age,
		"every row field survives the wire"
	)
end
status, decoded = Directory.Decode(Directory.Encode(Multiplayer.Results.Studio, {}))
assert(status == Multiplayer.Results.Studio and #decoded == 0, "an empty list keeps its status")
status, decoded = Directory.Decode(buffer.create(0))
assert(status == Multiplayer.Results.Failed and #decoded == 0, "an empty buffer reads as a failure")
local cut = Directory.Encode(Multiplayer.Results.Ok, rows)
local short = buffer.create(buffer.len(cut) - 3)
buffer.copy(short, 0, cut, 0, buffer.len(short))
status, decoded = Directory.Decode(short)
assert(#decoded == #rows - 1, "a cut-off buffer keeps the whole rows before the cut")

local codes = Directory.DecodeCodes(Directory.EncodeCodes({ "BBBBBB", "BBBBBB", "CCCCCC" }))
assert(#codes == 2 and codes[1] == "BBBBBB" and codes[2] == "CCCCCC", "codes survive the wire once each")
local junk = buffer.create(Multiplayer.CodeLength * 2 + 3)
buffer.writestring(junk, 0, "AAAAAA")
buffer.writestring(junk, Multiplayer.CodeLength, "dddddd")
assert(#Directory.DecodeCodes(junk) == 1, "only valid codes are read, and a ragged tail is dropped")
local many: { string } = {}
for index = 1, 60 do
	many[index] = Code.FromId(string.format("%08X-0000-4000-8000-000000000000", index * 104729)) :: string
end
assert(
	#Directory.DecodeCodes(Directory.EncodeCodes(many)) == Multiplayer.FriendCap,
	"the code list is capped"
)
local raw = buffer.create(60 * Multiplayer.CodeLength)
for index = 1, 60 do
	buffer.writestring(raw, (index - 1) * Multiplayer.CodeLength, many[index])
end
assert(#Directory.DecodeCodes(raw) == Multiplayer.FriendCap, "an oversized request is capped too")

assert(#Directory.Search(rows, "") == #rows, "an empty search keeps every game")
assert(#Directory.Search(rows, "  host cc ") == 1, "search matches part of the host's name")
assert(Directory.Search(rows, "ddd")[1].Code == "DDDDDD", "search matches the start of a code")
assert(Directory.Search(rows, "dd-dd dd")[1].Code == "DDDDDD", "a searched code ignores dashes and spaces")
assert(#Directory.Search(rows, "zzz") == 0, "search can find nothing")
assert(#Directory.Search(rows, "%") == 0, "search treats pattern characters as text")

local function letters(list: { Directory.Row }): string
	local out = {}
	for _, row in list do
		table.insert(out, string.sub(row.Code, 1, 1))
	end
	return table.concat(out)
end
assert(letters(Directory.Sort(rows, "Fullest")) == "DCFB", "fullest puts open games first, by player count")
assert(letters(Directory.Sort(rows, "Newest")) == "FDCB", "newest puts the youngest game first")
assert(letters(Directory.Sort(rows, "Oldest")) == "BCDF", "oldest puts the longest-running game first")
rows[2].Region = "US"
assert(letters(Directory.Sort(rows, "Nearest", "US")) == "DCFB", "nearest puts the player's region first")
rows[3].Region = ""
assert(letters(Directory.Sort(rows, "Nearest", "US")) == "CDFB", "nearest then falls back to the fullest")
assert(letters(Directory.Sort(rows, "Nearest")) == "DCFB", "nearest without a region is the fullest")
assert(letters(rows) == "BCDF", "sorting leaves the list it was given alone")
assert(not pcall(Directory.Sort, rows, "Random"), "an unknown sort is an error")
for _, mode in Multiplayer.Sorts do
	assert(#Directory.Sort(rows, mode) == #rows, `{mode} is a known sort`)
end

assert(Directory.AgeText(0) == "new", "a game under a minute old is new")
assert(Directory.AgeText(125) == "2 min", "minutes are whole")
assert(Directory.AgeText(6 * 3600 + 59) == "6 h", "hours are whole")
assert(Directory.AgeText(3 * 86400) == "3 d", "days are whole")
local function row(region: string, flags: number, age: number): Directory.Row
	return { Code = "BBBBBB", HostName = "", Region = region, Count = 5, Flags = flags, Age = age }
end
assert(Directory.Summary(row("", 0, 7200)) == "5/6 · 2 h", "an open game shows players and age")
assert(Directory.Summary(row("US", 0, 7200)) == "US · 5/6 · 2 h", "a known region leads the line")
assert(Directory.Summary(row("", bits.Room, 30)) == "5/6 · new · Room", "a made room is marked")
