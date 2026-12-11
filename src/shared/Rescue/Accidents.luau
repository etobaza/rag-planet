--!strict

local Body = require("../Sandbox/Body")

export type Spot = "Walk" | "Bench" | "Road" | "Any"
export type Kind = {
	Name: string,
	Weight: number,
	Spot: Spot,
	Lead: string,
	LeadSeconds: number,
	Hold: string,
	Line: string,
	Cry: string,
	Cures: { [string]: boolean },
	Comedy: boolean,
	Calm: boolean,
	Needs: boolean,
}
export type Case = {
	Kind: Kind,
	Side: string,
	Age: number,
	Cured: boolean,
	Calmed: boolean,
	Fainted: boolean,
}

local Accidents = {}

local function set(list: { string }): { [string]: boolean }
	local result = {}
	for _, key in list do
		result[key] = true
	end
	return table.freeze(result)
end

local heart = { "CPR", "Defibrillator", "Adrenaline" }
local wake = { "Adrenaline", "Defibrillator", "CPR", "MedicineDart" }

local function kind(
	name: string,
	weight: number,
	spot: Spot,
	lead: { any },
	hold: string,
	line: string,
	cry: string,
	cures: { string },
	flags: { [string]: boolean }?
): Kind
	return table.freeze({
		Name = name,
		Weight = weight,
		Spot = spot,
		Lead = lead[1] :: string,
		LeadSeconds = lead[2] :: number,
		Hold = hold,
		Line = line,
		Cry = cry,
		Cures = set(cures),
		Comedy = flags ~= nil and flags.Comedy == true,
		Calm = flags ~= nil and flags.Calm == true,
		Needs = flags ~= nil and flags.Needs == true,
	})
end

local kinds: { Kind } = {
	kind("Trip", 10, "Walk", { "Stumble", 0.7 }, "", "Trip", "Broken", { "Splint", "Prosthetic" }),
	kind(
		"Choke",
		7,
		"Walk",
		{ "Gag", 1.5 },
		"Gag",
		"Choke",
		"Choke",
		{ "Medkit", "StitchKit", "MedicineDart", "CPR", "Defibrillator", "Adrenaline" }
	),
	kind("Cardiac", 6, "Any", { "HoldChest", 2.5 }, "", "Unwell", "", heart),
	kind("Faint", 8, "Any", { "Sway", 2 }, "", "Dizzy", "", wake),
	kind(
		"Sting",
		6,
		"Walk",
		{ "BeeFlail", 2 },
		"Hunch",
		"Stung",
		"Poisoned",
		{ "Antidote", "Adrenaline", "Medkit" },
		{ Needs = true }
	),
	kind("Tumble", 7, "Walk", { "Stumble", 0.7 }, "", "Crash", "Broken", { "Splint", "Bandage", "Medkit" }),
	kind(
		"Slip",
		7,
		"Walk",
		{ "Flail", 0.6 },
		"",
		"Trip",
		"Help",
		{ "Bandage", "Medkit", "StitchKit", "Adrenaline", "Defibrillator", "CPR" }
	),
	kind(
		"Cut",
		7,
		"Walk",
		{ "Flinch", 0.6 },
		"HoldArm",
		"Hurt",
		"Help",
		{ "Bandage", "StitchKit", "Medkit" }
	),
	kind(
		"Scald",
		5,
		"Walk",
		{ "Flinch", 0.6 },
		"HoldArm",
		"Burned",
		"Burned",
		{ "BurnGel", "Medkit" },
		{ Needs = true }
	),
	kind("Shock", 4, "Walk", { "Shake", 1.2 }, "", "Shock", "", heart),
	kind(
		"Struck",
		5,
		"Walk",
		{ "", 0 },
		"",
		"Crash",
		"",
		{ "Medkit", "Bandage", "Splint", "StitchKit", "Adrenaline", "Defibrillator", "CPR" }
	),
	kind("Bench", 6, "Bench", { "", 0 }, "", "Oops", "", {}, { Comedy = true }),
	kind("Panic", 6, "Any", { "Panic", 2 }, "Hunch", "Overwhelmed", "Overwhelmed", {}, { Calm = true }),
	kind("Crossing", 5, "Road", { "", 0 }, "", "", "", {}),
}

local byName: { [string]: Kind } = {}
for _, entry in kinds do
	byName[entry.Name] = entry
end

Accidents.Kinds = table.freeze(kinds)
Accidents.ByName = table.freeze(byName)
Accidents.HeartSpan = 45
Accidents.ChokeOut = 26
Accidents.PanicFaint = 40
Accidents.Allergy = table.freeze({ 12, 0.6, 40 })

local function arrest(body: Body.State)
	body.HeartStopped, body.HeartSpan = true, Accidents.HeartSpan
end

local stages: { [string]: (body: Body.State, case: Case, now: number) -> () } = {
	Trip = function(body, case, now)
		Body.Hit(body, case.Side .. "LowerLeg", Body.Fall, 72, now)
	end,
	Choke = function(body)
		body.Throat = true
	end,
	Cardiac = function(body)
		arrest(body)
	end,
	Faint = function(body)
		body.Daze = math.max(body.Daze, 24)
	end,
	Sting = function(body)
		body.Poison = math.max(body.Poison, Accidents.Allergy[1])
	end,
	Tumble = function(body, case, now)
		Body.Hit(body, case.Side .. "LowerArm", Body.Fall, 72, now)
	end,
	Slip = function(body, case, now)
		Body.Hit(body, "Head", Body.Fall, 66, now)
		Body.Hit(body, case.Side .. "LowerArm", Body.Sharp, 30, now)
	end,
	Cut = function(body, case, now)
		Body.Hit(body, case.Side .. "LowerArm", Body.Sharp, 30, now)
	end,
	Scald = function(body, case, now)
		Body.Hit(body, case.Side .. "LowerArm", Body.Scald, 34, now)
	end,
	Shock = function(body, case, now)
		Body.Hit(body, case.Side .. "Hand", Body.Shock, 30, now)
		arrest(body)
	end,
	Struck = function(body, _case, now)
		Body.Hit(body, "Head", Body.Blunt, 30, now)
		body.Daze = math.max(body.Daze, 20)
	end,
	Bench = function(body)
		body.Pain = math.max(body.Pain, 15)
	end,
	Panic = function(body)
		body.HeartAdd = math.max(body.HeartAdd, 60)
	end,
}

local steps: { [string]: (body: Body.State, case: Case) -> () } = {
	Choke = function(body)
		if body.Throat and body.Alive and body.Oxygen <= Accidents.ChokeOut then
			body.Throat = false
			arrest(body)
		end
	end,
	Sting = function(body, case)
		if not case.Cured and body.Alive then
			local allergy = Accidents.Allergy
			body.Poison = math.max(body.Poison, math.min(allergy[3], allergy[1] + case.Age * allergy[2]))
		end
	end,
	Panic = function(body, case)
		if case.Calmed or not body.Alive then
			body.HeartAdd = 0
		elseif case.Age >= Accidents.PanicFaint and not case.Fainted then
			case.Fainted = true
			body.Daze = math.max(body.Daze, 10)
		elseif not case.Fainted then
			body.HeartAdd = math.max(body.HeartAdd, 60)
		end
	end,
}

local function fits(entry: Kind, spots: { [string]: boolean }): boolean
	return spots[entry.Spot] == true or (entry.Spot == "Any" and (spots.Walk == true or spots.Bench == true))
end

function Accidents.Pick(roll: number, spots: { [string]: boolean }): Kind?
	local total = 0
	for _, entry in kinds do
		if fits(entry, spots) then
			total += entry.Weight
		end
	end
	local target = math.clamp(roll, 0, 0.999999) * total
	for _, entry in kinds do
		if fits(entry, spots) then
			target -= entry.Weight
			if target < 0 then
				return entry
			end
		end
	end
	return nil
end

function Accidents.Case(entry: Kind, side: string): Case
	return { Kind = entry, Side = side, Age = 0, Cured = false, Calmed = false, Fainted = false }
end

function Accidents.Stage(body: Body.State, case: Case, now: number)
	local stage = stages[case.Kind.Name]
	if stage then
		stage(body, case, now)
	end
end

function Accidents.Step(body: Body.State, case: Case, dt: number)
	case.Age += dt
	local step = steps[case.Kind.Name]
	if step then
		step(body, case)
	end
end

function Accidents.Cure(case: Case, key: string): boolean
	if not case.Kind.Cures[key] then
		return false
	end
	case.Cured = true
	return true
end

function Accidents.Fixed(body: Body.State, case: Case): boolean
	local entry = case.Kind
	if not body.Alive then
		return false
	elseif entry.Calm then
		return case.Calmed and body.Conscious
	elseif entry.Comedy or entry.Spot == "Road" then
		return true
	elseif entry.Needs and not case.Cured then
		return false
	end
	return body.Conscious
		and not body.Throat
		and not body.HeartStopped
		and body.Oxygen > 30
		and body.Poison < 8
		and body.Scald < 8
		and Body.Trouble(body) == 0
end

function Accidents.Settled(body: Body.State, case: Case): boolean
	local entry = case.Kind
	if not body.Alive or entry.Comedy or entry.Spot == "Road" then
		return false
	elseif entry.Calm then
		return case.Fainted and body.Conscious and body.Daze <= 0
	end
	return body.Conscious
		and not body.Throat
		and not body.HeartStopped
		and body.Poison < 8
		and body.Scald < 8
		and Body.Trouble(body) == 0
end

return table.freeze(Accidents)
