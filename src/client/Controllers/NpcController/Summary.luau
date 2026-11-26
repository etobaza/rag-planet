--!strict

export type Attributes = {
	Limbs: string?,
	Blood: number?,
	Alive: boolean?,
	Awake: boolean?,
	Burning: boolean?,
	Frozen: boolean?,
	Shocked: boolean?,
	Zombie: boolean?,
	Poison: number?,
	Scald: number?,
	Pain: number?,
	Oxygen: number?,
	Gibbed: boolean?,
	Char: number?,
	Anatomy: string?,
	Lost: { [string]: boolean }?,
}

export type LimbState = string
export type Level = string
export type Bone = string
export type State = string
export type Tone = string
export type Shock = string

export type Injury = {
	Kind: string,
	Level: Level,
	Count: number,
	Text: string,
}

export type Event = {
	Time: number,
	Text: string,
	By: string?,
}

export type Summary = {
	Name: string,
	State: State,
	Tone: Tone,
	Note: string,
	Alive: boolean,
	Awake: boolean,
	Blood: number,
	Oxygen: number,
	Pain: number,
	Shock: Shock,
	Pulse: number,
	Systolic: number,
	Diastolic: number,
	Statuses: { string },
	Limbs: { [string]: LimbState },
	Parts: { [string]: Level },
	Bones: { [string]: Bone },
	Lost: { [string]: boolean },
	Anatomy: string,
	Injuries: { Injury },
	Events: { Event },
}

local Summary = {}

Summary.LimbNames = table.freeze({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" })
Summary.Labels = table.freeze({
	Head = "Head",
	Torso = "Torso",
	LeftArm = "Left arm",
	RightArm = "Right arm",
	LeftLeg = "Left leg",
	RightLeg = "Right leg",
})
local partLimbs: { [string]: string } = {
	Head = "Head",
	UpperTorso = "Torso",
	LowerTorso = "Torso",
	LeftUpperArm = "LeftArm",
	LeftLowerArm = "LeftArm",
	LeftHand = "LeftArm",
	RightUpperArm = "RightArm",
	RightLowerArm = "RightArm",
	RightHand = "RightArm",
	LeftUpperLeg = "LeftLeg",
	LeftLowerLeg = "LeftLeg",
	LeftFoot = "LeftLeg",
	RightUpperLeg = "RightLeg",
	RightLowerLeg = "RightLeg",
	RightFoot = "RightLeg",
}
Summary.PartLimbs = table.freeze(partLimbs)

local codes: { [string]: LimbState } = {
	["."] = "Ok",
	h = "Hurt",
	w = "Wounded",
	b = "Broken",
	x = "Severed",
}
local levels: { [LimbState]: Level } = {
	Ok = "Ok",
	Hurt = "Hurt",
	Wounded = "Bad",
	Broken = "Bad",
	Severed = "Gone",
}
local limbPain: { [LimbState]: number } = { Ok = 0, Hurt = 8, Wounded = 14, Broken = 25, Severed = 30 }
local rank: { [Level]: number } = { Gone = 4, Bad = 3, Hurt = 2, Ok = 1 }
local limbOrder: { LimbState } = { "Severed", "Broken", "Wounded", "Hurt" }
local limbKinds: { [LimbState]: { string } } = {
	Hurt = { "Impact", "bruised", "bruised limbs" },
	Wounded = { "Wound", "bleeding", "bleeding wounds" },
	Broken = { "Break", "broken", "broken bones" },
	Severed = { "Cut", "lost", "lost limbs" },
}

function Summary.Limb(code: string?, index: number): LimbState
	local char = if code then string.sub(code, index, index) else "."
	return codes[char] or "Ok"
end

local function limbInjuries(limbs: { [string]: LimbState }, into: { Injury })
	for _, state in limbOrder do
		local names = {}
		for _, name in Summary.LimbNames do
			if limbs[name] == state then
				table.insert(names, name)
			end
		end
		local kind = limbKinds[state]
		if #names == 1 then
			table.insert(into, {
				Kind = kind[1],
				Level = levels[state],
				Count = 1,
				Text = `{Summary.Labels[names[1]]} {kind[2]}`,
			})
		elseif #names > 1 then
			table.insert(
				into,
				{ Kind = kind[1], Level = levels[state], Count = #names, Text = `{#names} {kind[3]}` }
			)
		end
	end
end

local function statusInjuries(attributes: Attributes, blood: number, into: { Injury })
	if attributes.Burning then
		table.insert(into, { Kind = "Burn", Level = "Bad", Count = 1, Text = "On fire" })
	elseif (attributes.Char or 0) >= 3 then
		table.insert(into, { Kind = "Burn", Level = "Bad", Count = 1, Text = "Charred" })
	elseif (attributes.Char or 0) >= 1 then
		table.insert(into, { Kind = "Burn", Level = "Hurt", Count = 1, Text = "Burned" })
	end
	if attributes.Frozen then
		table.insert(into, { Kind = "Frost", Level = "Bad", Count = 1, Text = "Frozen solid" })
	end
	if attributes.Shocked then
		table.insert(into, { Kind = "Electric", Level = "Hurt", Count = 1, Text = "Electrocuted" })
	end
	if (attributes.Poison or 0) > 0 then
		table.insert(into, { Kind = "Poison", Level = "Hurt", Count = 1, Text = "Poisoned" })
	end
	if (attributes.Scald or 0) > 0 then
		table.insert(into, { Kind = "Burn", Level = "Hurt", Count = 1, Text = "Scalded" })
	end
	if attributes.Zombie then
		table.insert(into, { Kind = "Infection", Level = "Bad", Count = 1, Text = "Infected" })
	end
	if blood <= 60 then
		table.insert(into, { Kind = "Blood", Level = "Bad", Count = 1, Text = "Lost a lot of goo" })
	elseif blood <= 85 then
		table.insert(into, { Kind = "Blood", Level = "Hurt", Count = 1, Text = "Lost some goo" })
	end
end

local function statuses(attributes: Attributes, alive: boolean, awake: boolean): { string }
	local list = {}
	if not alive then
		table.insert(list, "Dead")
	elseif not awake then
		table.insert(list, "Unconscious")
	end
	for _, key in { "Burning", "Frozen", "Shocked", "Zombie" } do
		if (attributes :: any)[key] == true then
			table.insert(list, key)
		end
	end
	if (attributes.Poison or 0) > 0 then
		table.insert(list, "Poisoned")
	end
	if (attributes.Scald or 0) > 0 then
		table.insert(list, "Scalded")
	end
	return list
end

local function vitals(attributes: Attributes, alive: boolean, awake: boolean, blood: number, pain: number)
	if not alive then
		return 0, 0, 0, 0
	end
	local oxygen = attributes.Oxygen
		or math.clamp(98 - (attributes.Poison or 0) * 0.3 - (100 - blood) * 0.1, 0, 100)
	if attributes.Frozen then
		return 20, 70, 46, oxygen
	end
	local stress = (if attributes.Shocked then 25 else 0) + (if attributes.Burning then 20 else 0)
	local pulse = 72 + (100 - blood) * 0.9 + pain * 0.35 + stress
	if not awake then
		pulse *= 0.85
	end
	local systolic = math.clamp(120 - (100 - blood) * 1.1, 40, 140)
	return math.round(math.clamp(pulse, 40, 190)), math.round(systolic), math.round(systolic * 0.66), oxygen
end

local function classify(
	alive: boolean,
	attributes: Attributes,
	awake: boolean,
	blood: number,
	worst: Level
): State
	if not alive then
		return "Dead"
	elseif attributes.Zombie then
		return "Zombie"
	elseif attributes.Frozen then
		return "Frozen"
	elseif not awake then
		return "Out"
	elseif blood <= 60 or worst == "Gone" then
		return "Dying"
	elseif worst ~= "Ok" or blood <= 85 or attributes.Burning or attributes.Shocked then
		return "Injured"
	end
	return "Fine"
end

local tones: { [State]: Tone } = {
	Fine = "Good",
	Injured = "Warn",
	Frozen = "Warn",
	Out = "Warn",
	Dying = "Bad",
	Dead = "Bad",
	Zombie = "Bad",
}
local notes: { [State]: string } = {
	Fine = "No injuries",
	Dead = "No pulse",
	Zombie = "Infected, beyond treatment",
	Frozen = "Frozen solid, barely a pulse",
	Out = "Unconscious",
}

function Summary.Build(name: string, attributes: Attributes, events: { Event }): Summary
	local alive = attributes.Alive ~= false
	local awake = alive and attributes.Awake ~= false
	local blood = math.clamp(attributes.Blood or 100, 0, 100)
	local limbs: { [string]: LimbState } = {}
	local bones: { [string]: Bone } = {}
	local parts: { [string]: Level } = {}
	local pain = 0
	for index, limb in Summary.LimbNames do
		local state = Summary.Limb(attributes.Limbs, index)
		limbs[limb] = state
		pain += limbPain[state]
		bones[limb] = if attributes.Gibbed
			then "Shattered"
			elseif state == "Severed" then "Gone"
			elseif state == "Broken" then "Broken"
			else "Ok"
	end
	for part, limb in partLimbs do
		parts[part] = levels[limbs[limb]]
	end
	for limb, state in limbs do
		parts[limb] = levels[state]
	end
	pain = attributes.Pain or math.min(100, pain + (if attributes.Burning then 20 else 0))
	local injuries: { Injury } = {}
	limbInjuries(limbs, injuries)
	statusInjuries(attributes, blood, injuries)
	table.sort(injuries, function(a, b)
		return rank[a.Level] > rank[b.Level]
	end)
	local worst: Level = if injuries[1] then injuries[1].Level else "Ok"
	local state = classify(alive, attributes, awake, blood, worst)
	local pulse, systolic, diastolic, oxygen = vitals(attributes, alive, awake, blood, pain)
	return {
		Name = name,
		State = state,
		Tone = tones[state],
		Note = notes[state] or (if injuries[1] then injuries[1].Text else "Shaken up"),
		Alive = alive,
		Awake = awake,
		Blood = blood,
		Oxygen = oxygen,
		Pain = math.clamp(pain, 0, 100),
		Shock = if attributes.Shocked
			then "Electric"
			elseif blood <= 60 then "Severe"
			elseif blood <= 85 or pain >= 30 then "Mild"
			else "None",
		Pulse = pulse,
		Systolic = systolic,
		Diastolic = diastolic,
		Statuses = statuses(attributes, alive, awake),
		Limbs = limbs,
		Parts = parts,
		Bones = bones,
		Lost = attributes.Lost or {},
		Anatomy = attributes.Anatomy or "",
		Injuries = injuries,
		Events = events,
	}
end

return table.freeze(Summary)
