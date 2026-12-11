--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3

local Senses = require("../src/shared/Config/AnimalSenses")
local Temper = require("../src/server/Services/AnimalService/Temper")

local function fail(message: string)
	error(`[defect] AnimalService/Temper.luau: {message}`, 0)
end

local survey = Senses.Survey
local gap, bump = survey.Gap, survey.Bump

local function perceive(mind: Temper.Mind, species: string, kind: string, intensity: number, now: number)
	local profile = Senses.Tempers[species]
	return Temper.Perceive(mind, profile, profile.Rules[kind], kind, intensity, now, gap, bump)
end

for species, profile in Senses.Tempers do
	for kind, rule in profile.Rules do
		local key = if string.sub(kind, 1, 5) == "Owner" then string.sub(kind, 6) else kind
		if not Senses.Kinds[key] then
			fail(`{species} reacts to unknown stimulus {kind}`)
		end
		for _, name in { rule.Act, rule.Big } do
			if name and not Senses.Reactions[name] then
				fail(`{species} {kind} names unknown reaction {name}`)
			end
		end
	end
	if not next(profile.States) then
		fail(`{species} has no calm states to interrupt`)
	end
end
for name, row in Senses.Reactions do
	if row.Then and not Senses.Reactions[row.Then] then
		fail(`reaction {name} chains to unknown {row.Then}`)
	end
	if row.Move == "Approach" and not row.Arrive then
		fail(`approach reaction {name} has no arrival pose`)
	end
end

local function known(kind: string, where: string)
	if not Senses.Kinds[kind] then
		fail(`{where} names unknown stimulus {kind}`)
	end
end
for name, row in Senses.Voices do
	known(row.Kind, `voice {name}`)
end
for name, row in Senses.Wires do
	known(row.Kind, `wire {name}`)
end
for name, kind in Senses.Stirred do
	known(kind, `stirred {name}`)
end
for name, kind in Senses.Fired do
	known(kind, `fired {name}`)
end
for name, list in Senses.Events do
	for _, happening in list do
		known(happening.Kind, `event {name}`)
	end
end

local near = Temper.Attenuate(1, 100, 10)
local mid = Temper.Attenuate(1, 100, 50)
if not (near > mid and mid > 0 and Temper.Attenuate(1, 100, 100) == 0) then
	fail("loudness must fall off with distance and vanish at reach")
end

local mind = Temper.New(0)
local strengths = {}
for shot = 1, 3 do
	local _, strength = perceive(mind, "Cat", "Gunshot", 0.8, shot * 3)
	strengths[shot] = strength
end
if not (strengths[1] > strengths[2] and strengths[2] > strengths[3]) then
	fail(`the third gunshot must startle less than the first ({table.concat(strengths, ", ")})`)
end
local rested = Temper.New(0)
perceive(rested, "Cat", "Gunshot", 0.8, 0)
local _, later = perceive(rested, "Cat", "Gunshot", 0.8, 300)
if later < strengths[1] * 0.9 then
	fail("habituation must wear off after a long quiet spell")
end

local startled = Temper.New(0)
local act = perceive(startled, "Cat", "Blast", 1, 0)
if act ~= "Bolt" then
	fail(`a close blast must make the cat bolt, got {act}`)
end
local moods = Senses.Moods
local first = Temper.Mood(startled, moods, 0)
if first ~= "Afraid" and first ~= "Startled" then
	fail(`a bolted cat must be afraid or startled, got {first}`)
end
local seen: { [string]: boolean } = {}
for t = 0, 40, 0.5 do
	Temper.Decay(startled, Senses.Tempers.Cat, t)
	seen[Temper.Mood(startled, moods, t)] = true
end
if not seen.Wary then
	fail("a startled animal must pass through wary on the way down")
end
if startled.Mood ~= "Calm" then
	fail(`calm must return with time, still {startled.Mood}`)
end

local bull = Temper.New(0)
local angry: { string } = {}
for poke = 0, 5 do
	perceive(bull, "Bull", "Red", 0.7, poke * 1.5)
	table.insert(angry, Temper.Mood(bull, moods, poke * 1.5))
end
if angry[1] == "Aggressive" or angry[#angry] ~= "Aggressive" then
	fail(`repeated provocation must escalate annoyed to aggressive ({table.concat(angry, ", ")})`)
end
local cooled: { [string]: boolean } = {}
for t = 8, 90, 1 do
	Temper.Decay(bull, Senses.Tempers.Bull, t)
	cooled[Temper.Mood(bull, moods, t)] = true
end
if not cooled.Annoyed or bull.Mood ~= "Calm" then
	fail("an aggressive bull must cool to annoyed and then calm")
end

local spaced = Temper.New(0)
local a = perceive(spaced, "Dog", "Run", 0.9, 0)
local b = perceive(spaced, "Dog", "Run", 0.9, 0.3)
if not a or b then
	fail("a repeat within the reaction gap must not restart the reaction")
end
local c = perceive(spaced, "Dog", "Blast", 1, 0.5)
if not c then
	fail("a much stronger stimulus must interrupt inside the gap")
end

local carryCalm = Temper.New(0)
local _, calmStrength = perceive(carryCalm, "Pup", "Horn", 0.5, 0)
local carryWary = Temper.New(0)
carryWary.Fear = 0.6
local _, waryStrength = perceive(carryWary, "Pup", "Horn", 0.5, 0)
if waryStrength <= calmStrength then
	fail("a wary animal must react more strongly to the same stimulus")
end

local focus = Temper.New(0)
local hold = survey.Focus.Hold
if not Temper.Focus(focus, Vector3.new(10, 0, 0), 0.6, 0, hold) then
	fail("a first interesting thing must take the focus")
end
if Temper.Focus(focus, Vector3.new(-20, 0, 0), 0.4, 0.2, hold) then
	fail("a weaker thing must not steal the focus")
end
if not Temper.Focus(focus, Vector3.new(-20, 0, 0), 1, 0.4, hold) then
	fail("a much more interesting thing must steal the focus")
end
Temper.Focus(focus, Vector3.new(-19, 0, 0), 0.5, 0.6, hold)
if (focus.Focus :: Vector3).X ~= -19 then
	fail("the focus must follow its moving subject")
end
if not Temper.Unfocus(focus, 30, hold) or focus.Focus ~= nil then
	fail("the focus must lapse once nothing refreshes it")
end
