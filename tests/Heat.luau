--!strict

local Config = require("../src/shared/Config/Law")
local Heat = require("../src/shared/Law/Heat")

local function fail(message: string)
	error(`[defect] Law/Heat.luau: {message}`, 0)
end

local previous = 0
for index, threshold in Config.Stars do
	if threshold <= previous then
		fail(`star {index} threshold does not rise`)
	end
	previous = threshold
	if Heat.Stars(threshold) ~= index or Heat.Stars(threshold - 0.01) ~= index - 1 then
		fail(`star {index} does not start at its threshold`)
	end
end
if
	#Config.Stars ~= Config.MaxStars
	or #Config.Lose ~= Config.MaxStars
	or #Config.Search ~= Config.MaxStars
then
	fail("star tables do not have one row per star")
end
if #Config.Waves ~= Config.MaxStars then
	fail("waves do not have one row per star")
end

for name, row in Config.Fleet do
	if #row.Crew == 0 then
		fail(`fleet {name} has no crew`)
	end
	for _, kind in row.Crew do
		if not Config.Units[kind] then
			fail(`fleet {name} seats unknown unit {kind}`)
		end
	end
end
for index, wave in Config.Waves do
	for _, name in wave.Fleet do
		if not Config.Fleet[name] then
			fail(`wave {index} sends unknown fleet {name}`)
		end
	end
	if wave.Units > Config.UnitLimit or wave.Cars > Config.CarLimit then
		fail(`wave {index} exceeds the global caps`)
	end
end
for name, unit in Config.Units do
	if unit.Hp <= 0 or unit.Hp > 80 then
		fail(`unit {name} has {unit.Hp} hp; law units stay far below a dummy`)
	end
	if not Config.Hostile[unit.Faction] then
		fail(`unit {name} has unknown faction {unit.Faction}`)
	end
end

local record = Heat.New()
if Heat.Add(record, Config.Crimes.Assault, true, 0) or record.Stars ~= 0 then
	fail("one assault should not raise a star")
end
Heat.Step(record, false, Config.CoolAfter + 1, 1)
if record.Heat >= Config.Crimes.Assault then
	fail("heat below one star does not cool")
end

if #Config.Climb ~= Config.MaxStars - 1 then
	fail("climb times do not have one row per star below the top")
end
for key in Config.Crimes do
	local cap = Config.Caps[key]
	if type(cap) ~= "number" or cap < 1 or cap > Config.MaxStars then
		fail(`crime {key} lacks a star ceiling`)
	end
end

record = Heat.New()
if not Heat.Add(record, Config.Stars[2], true, 10) or record.Stars ~= 1 or record.Search ~= Heat.Chase then
	fail("a large crime should start a chase one star at a time")
end
if Heat.Step(record, true, 10 + Config.Climb[1] - 0.1, 1) ~= nil or record.Stars ~= 1 then
	fail("the second star came before its climb time")
end
if Heat.Step(record, true, 10 + Config.Climb[1], 1) ~= "Raised" or record.Stars ~= 2 then
	fail("banked heat should raise the second star once its climb time has passed")
end
if Heat.Step(record, true, 11 + Config.Climb[1], 1) ~= nil or record.Stars ~= 2 then
	fail("a seen suspect keeps its stars")
end
record.SeenAt = 11
local lose, search = Config.Lose[2], Config.Search[2]
if Heat.Step(record, false, 11 + lose - 0.1, 0.2) ~= nil then
	fail("search began before the lose time")
end
if Heat.Step(record, false, 11 + lose, 0.2) ~= "Search" or Heat.Left(record, 11 + lose) ~= search then
	fail("search did not begin after the lose time")
end
if Heat.Step(record, true, 12 + lose, 0.2) ~= "Found" or record.Search ~= Heat.Chase then
	fail("being seen should end the search")
end
Heat.Step(record, false, 12 + lose * 2, 0.2)
if record.Search ~= Heat.Search then
	fail("second search did not begin")
end
if Heat.Add(record, 1, false, 13 + lose * 2) or record.Search ~= Heat.Search then
	fail("an unseen crime should not end the search")
end
if
	Heat.Step(record, false, 12 + lose * 2 + search, 0.2) ~= "Evaded"
	or record.Stars ~= 0
	or record.Heat ~= 0
then
	fail("the search did not end in an escape")
end

record = Heat.New()
Heat.Add(record, 1e6, true, 0)
local climbed = 0
for star = 1, Config.MaxStars - 1 do
	climbed += Config.Climb[star]
	Heat.Step(record, true, climbed, 1)
end
if record.Stars ~= Config.MaxStars or record.Heat ~= Config.HeatCap then
	fail("heat is not capped at five stars")
end
if climbed < 45 then
	fail(`five stars can be reached in {climbed} seconds; the climb should take most of a minute`)
end

record = Heat.New()
for step = 1, 400 do
	Heat.Add(record, Config.Crimes.Assault, true, step, Config.Caps.Assault)
end
if record.Stars ~= Config.Caps.Assault or record.Heat >= Config.Stars[Config.Caps.Assault + 1] then
	fail("a minor crime repeated should stop at its star ceiling")
end
Heat.Add(record, Config.Crimes.LawKill, true, 500, Config.Caps.LawKill)
if record.Heat <= Heat.Ceiling(Config.Caps.Assault) then
	fail("a graver crime should add heat past a minor crime's ceiling")
end
record = Heat.New()
if not Heat.Floor(record, 3, 5) or record.Stars ~= 3 or Heat.Floor(record, 2, 6) then
	fail("floor should only raise stars")
end

record = Heat.New()
Heat.Add(record, Config.Stars[2] + 30, true, 0)
local stars = record.Stars
local eased = Heat.Relief(record, 1000)
if record.Stars ~= stars or record.Heat ~= Config.Stars[stars] or eased <= 0 then
	fail("a good deed eases heat down to its star's threshold, never off a star")
end
record = Heat.New()
Heat.Add(record, 20, false, 0)
Heat.Relief(record, 3)
if
	math.abs(record.Heat - (20 * Config.Unseen - 3)) > 1e-6
	or Heat.Relief(record, 100) <= 0
	or record.Heat ~= 0
then
	fail("a good deed with no stars eases heat to zero and no further")
end
