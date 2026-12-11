--!strict

local NpcConfig = require("../src/shared/Config/Npc")
local Recall = require("../src/server/Services/NpcService/Recall")

local Lines = require("../src/shared/Sandbox/Lines")

local tune = NpcConfig.Minds

assert(Lines.Count("RecallBad") == #tune.Bad, "One RecallBad line per bad deed")
assert(Lines.Count("RecallGood") == #tune.Good, "One RecallGood line per good deed")
assert(Lines.Count("RecallSaw") == #tune.Bad + #tune.Good, "One RecallSaw line per deed")
for _, key in { "Stranger", "Faint", "Regular" } do
	assert(Lines.Count(key) > 0, `{key} has lines`)
end

for _, deed in tune.Bad do
	assert(tune.Deeds[deed] and tune.Deeds[deed].Score < 0, `Bad deed {deed} lowers standing`)
end
for _, deed in tune.Good do
	assert(tune.Deeds[deed] and tune.Deeds[deed].Score >= 0, `Good deed {deed} never lowers standing`)
end

local entry = Recall.New(0)
assert(Recall.Mood(entry, 0, tune) == "Stranger", "A fresh record is a stranger")
assert(Recall.Mood(nil, 0, tune) == "Stranger", "No record is a stranger")

assert(Recall.Deed(entry, "Shot", 1, 0, tune, "Pistol"), "First shot is remembered")
assert(not Recall.Deed(entry, "Shot", 1, 1, tune, "Pistol"), "Rapid repeats merge")
assert(entry.Feared == "Pistol", "Remember the tool that hurt")
assert(entry.Episodes[1] == "Shot" and entry.Met == 1, "Keep the episode")
assert(Recall.Standing(entry) < 0, "Shooting lowers standing")
assert(Recall.Deed(entry, "Killed", 1, 5, tune, "Pistol"), "A kill after the merge window counts")
assert(Recall.Mood(entry, 5, tune) == "Afraid", "Shot then killed makes the dummy afraid")

local key, index = Recall.Answer(entry, 5, tune)
assert(key == "RecallBad" and index == table.find(tune.Bad, "Killed"), "Recall the newest bad episode")

local later = 5 + tune.HalfLife * 6
assert(Recall.Mood(entry, later, tune) ~= "Afraid", "Fear fades with time")
assert(math.abs(Recall.Standing(entry)) < 0.1, "Grudges fade with time")

local friend = Recall.New(0)
Recall.Deed(friend, "Saved", 1, 0, tune)
Recall.Deed(friend, "Healed", 1, 10, tune)
assert(Recall.Mood(friend, 10, tune) == "Friend", "Saving and healing makes a friend")
local good, goodIndex = Recall.Answer(friend, 10, tune)
assert(
	good == "RecallGood" and goodIndex == table.find(tune.Good, "Healed"),
	"Recall the newest good episode"
)

for step = 1, 6 do
	Recall.Deed(friend, "Helped", 1, 10 + step * 10, tune)
end
assert(#friend.Episodes == tune.Episodes, "Episodes stay bounded")

local rude = Recall.New(0)
Recall.Deed(rude, "Rude", 1, 0, tune)
local before = rude.Score
Recall.Deed(rude, "Apology", 1, 10, tune)
assert(rude.Score > before and rude.Score <= 0, "An apology softens a light grudge")
local hated = Recall.New(0)
Recall.Deed(hated, "Killed", 1, 0, tune)
local hatedBefore = hated.Score
Recall.Deed(hated, "Apology", 1, 10, tune)
assert(hated.Score <= hatedBefore * 0.5 ^ (10 / tune.HalfLife) + 1e-6, "An apology does not undo a killing")

local watcher = Recall.New(0)
assert(Recall.Deed(watcher, "Hurt", tune.Witness, 0, tune, "Bat", true), "A witness remembers")
assert(
	watcher.Met == 0 and watcher.Witnessed[1] == "Hurt" and watcher.Feared == "",
	"Witnesses keep sightings apart"
)
local sawKey, sawIndex = Recall.Answer(watcher, 0, tune)
assert(sawKey == "RecallSaw" and sawIndex == table.find(tune.Bad, "Hurt"), "Witnesses recall what they saw")

local listener = Recall.New(0)
assert(Recall.Share(hated, listener, tune), "Gossip spreads a strong opinion")
assert(listener.Score < 0 and listener.Score >= -tune.ShareCap, "Gossip is discounted and capped")
for _ = 1, 10 do
	Recall.Share(hated, listener, tune)
end
assert(listener.Score >= -tune.ShareCap - 1e-6, "Repeated gossip stays capped")
assert(not Recall.Share(Recall.New(0), listener, tune), "Mild opinions are not gossip")

local memory = {}
for id = 1, tune.Players do
	local record = Recall.Slot(memory, id, 0, tune)
	Recall.Deed(record, if id == 1 then "Nice" else "Shot", 1, 0, tune)
end
Recall.Slot(memory, 999, 1, tune)
local count = 0
for _ in memory do
	count += 1
end
assert(count == tune.Players, "Memory slots stay bounded")
assert(memory[1] == nil and memory[2] ~= nil and memory[999] ~= nil, "Evict the least salient record")

local present = { [2] = true, [3] = true }
local worst, amount = Recall.Grudge(memory, present, 1, tune)
assert((worst == 2 or worst == 3) and amount > 0, "Find a grudge against a present player")
local nobody = Recall.Grudge(memory, {}, 1, tune)
assert(nobody == nil, "No grudge without anyone present")

local seenId, doing = Recall.Sighting(memory, 1, tune)
assert(seenId ~= nil and doing == "Shot", "Report the latest bad sighting")
assert(Recall.Sighting(memory, 1 + tune.WitnessFor + 1, tune) == nil, "Old sightings expire")

local regular = Recall.New(0)
for step = 1, tune.Regular do
	Recall.Deed(regular, "Apology", 1, step * 10, tune)
end
assert(Recall.Mood(regular, 100, tune) == "Regular", "Frequent visitors become regulars")

local minds = {}
for id = 1, tune.Cap + 5 do
	Recall.Claim(minds, id, id, tune)
end
local held = 0
for _ in minds do
	held += 1
end
assert(
	held == tune.Cap and minds[1] == nil and minds[tune.Cap + 5] ~= nil,
	"Minds stay bounded, oldest first"
)
local again = Recall.Claim(minds, tune.Cap + 5, 500, tune)
assert(again == minds[tune.Cap + 5] and again.Used == 500, "Claiming a mind keeps it")
