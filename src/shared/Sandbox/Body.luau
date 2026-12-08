--!strict

local Anatomy = require("./Anatomy")

export type Limb = {
	Health: number,
	Bleed: number,
	Broken: boolean,
	Severed: boolean,
	Burn: number,
	Shattered: boolean,
	Splinted: boolean,
	Prosthetic: number,
	Sewn: number,
	Wounds: number,
	Wear: number,
	Lost: string,
	LostAt: number,
}

export type Wound = {
	Part: string,
	Limb: string,
	Tissue: string,
	Kind: number,
	Bleed: number,
	Pain: number,
	Closed: boolean,
	Wrapped: boolean,
	Item: string?,
}

export type State = {
	Seed: number,
	Size: number,
	Immortal: boolean,
	Severing: boolean,
	Blood: number,
	Oxygen: number,
	Heart: number,
	HeartAdd: number,
	HeartStopped: boolean,
	HeartTorn: boolean,
	HeartSpan: number,
	Lungs: number,
	Throat: boolean,
	SpineUpper: boolean,
	SpineLower: boolean,
	AirLoss: number,
	Pain: number,
	PainFloor: number,
	Daze: number,
	Dazed: number,
	Down: number,
	HeadBlows: number,
	Skull: number,
	Deaf: number,
	Gut: number,
	Alive: boolean,
	Conscious: boolean,
	Drowsy: boolean,
	DiedAt: number,
	DeadFor: number,
	Cause: string,
	Final: boolean,
	Gibbed: boolean,
	Burning: number,
	BurnRate: number,
	Burn: number,
	Wet: number,
	Frost: number,
	FrostHold: number,
	Frozen: number,
	Scald: number,
	ScaldHold: number,
	Acid: number,
	AcidHold: number,
	Poison: number,
	Gas: number,
	GasHold: number,
	Shocked: number,
	Submerged: number,
	Crush: number,
	CrushHold: number,
	Adrenaline: number,
	Comedown: number,
	Doses: number,
	DoseAt: number,
	Antidote: number,
	Steady: number,
	Mending: number,
	BloodIn: number,
	Weak: number,
	Infection: number,
	Rising: number,
	Zombie: boolean,
	Pumping: boolean,
	Clock: number,
	Limbs: { [string]: Limb },
	Wounds: { Wound },
	Bones: { [string]: number },
}

export type Detail = {
	X: number?,
	Y: number?,
	Z: number?,
	DX: number?,
	DY: number?,
	DZ: number?,
	Edge: number?,
	Pen: number?,
	Item: string?,
	Clean: boolean?,
	Shred: boolean?,
	KnockOut: number?,
}

export type Outcome = {
	Broke: boolean,
	Severed: boolean,
	Severs: { string },
	Knocked: boolean,
	Down: number,
	Killed: boolean,
	Gibbed: boolean,
	Wounded: boolean,
	Exit: boolean,
	Burst: boolean,
	Shattered: boolean,
	Deafened: boolean,
	Lodged: string?,
	Reaction: string,
	Line: string,
	Rose: boolean,
	Woke: boolean,
	Restarted: boolean,
	Breaks: { string },
}

export type Row = {
	Level: string,
	Icon: string,
	Text: string,
	Count: number,
	Part: string,
}

local Body = {
	Blunt = 1,
	Sharp = 2,
	Bullet = 3,
	Blast = 4,
	Fire = 5,
	Cold = 6,
	Shock = 7,
	Crush = 8,
	Poison = 9,
	Fall = 10,
	Shred = 11,
	Tear = 12,
	Scald = 13,
	Acid = 14,
	Gas = 15,
	Drown = 16,
	Infect = 17,
	Water = 18,
	Cut = 2,
	Pierce = 3,
	Limbs = table.freeze({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }),
	Parts = table.freeze({
		Head = "Head",
		UpperTorso = "Torso",
		LowerTorso = "Torso",
		HumanoidRootPart = "Torso",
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
	}),
	Roots = table.freeze({
		Head = "Head",
		LeftArm = "LeftUpperArm",
		RightArm = "RightUpperArm",
		LeftLeg = "LeftUpperLeg",
		RightLeg = "RightUpperLeg",
	}),
	BluntKnock = 20,
	BluntBleed = 40,
	BluntPain = 0.8,
	SkullCrush = 70,
	SkullLimit = 110,
	HeadKnockOut = 24,
	HeadBurst = 50,
	BlastBurst = 60,
	FaintBlood = 50,
	DrowsyBlood = 60,
	DeadBlood = 40,
	ReviveWindow = 60,
	Finals = table.freeze({
		Brain = true,
		HeadOff = true,
		HeadWound = true,
		Halved = true,
		Shattered = true,
		Dissolved = true,
		Burns = true,
		Gibbed = true,
		Crushed = true,
		Eaten = true,
		Void = true,
		Shredded = true,
		Stomped = true,
	}),
	CprOdds = table.freeze({
		Drowned = 0.6,
		Suffocated = 0.55,
		Poison = 0.5,
		Gas = 0.5,
		BledOut = 0.45,
		Cardiac = 0.4,
	}),
	Headlines = table.freeze({
		"Fine",
		"Dead",
		"Zombie",
		"FrozenSolid",
		"OutCold",
		"Shaking",
		"Burning",
		"Drowning",
		"NoHeartbeat",
		"Suffocating",
		"Choking",
		"Rush",
		"Drowsy",
		"Healing",
		"Coughing",
		"Scalded",
		"Poisoned",
		"Antidote",
		"ComingDown",
		"Dazed",
		"Infected",
		"Grounded",
		"Crawling",
		"Injured",
	}),
	Notes = table.freeze({
		"",
		"NoPulse",
		"CantBreathe",
		"BleedingFast",
		"Paralysed",
		"LegsParalysed",
		"ShortOfAir",
		"Bleeding",
	}),
}

local burnTiers = { 0, 34, 67, 90 }
local fireLasts = 14
local maxWounds = 48

local function limb(): Limb
	return {
		Health = 100,
		Bleed = 0,
		Broken = false,
		Severed = false,
		Burn = 0,
		Shattered = false,
		Splinted = false,
		Prosthetic = 0,
		Sewn = 0,
		Wounds = 0,
		Wear = 0,
		Lost = "",
		LostAt = 0,
	}
end

local function outcome(): Outcome
	return {
		Broke = false,
		Severed = false,
		Severs = {},
		Knocked = false,
		Down = 0,
		Killed = false,
		Gibbed = false,
		Wounded = false,
		Exit = false,
		Burst = false,
		Shattered = false,
		Deafened = false,
		Lodged = nil,
		Reaction = "",
		Line = "",
		Rose = false,
		Woke = false,
		Restarted = false,
		Breaks = {},
	}
end

Body.Outcome = outcome

function Body.New(seed: number?, size: number?): State
	local limbs = {}
	for _, name in Body.Limbs do
		limbs[name] = limb()
	end
	return {
		Seed = math.floor(seed or 12345) % 2147483647 + 1,
		Size = size or 1,
		Immortal = false,
		Severing = true,
		Blood = 100,
		Oxygen = 99,
		Heart = 72,
		HeartAdd = 0,
		HeartStopped = false,
		HeartTorn = false,
		HeartSpan = 20,
		Lungs = 0,
		Throat = false,
		SpineUpper = false,
		SpineLower = false,
		AirLoss = 0,
		Pain = 0,
		PainFloor = 0,
		Daze = 0,
		Dazed = 0,
		Down = 0,
		HeadBlows = 0,
		Skull = 0,
		Deaf = 0,
		Gut = 0,
		Alive = true,
		Conscious = true,
		Drowsy = false,
		DiedAt = 0,
		DeadFor = 0,
		Cause = "",
		Final = false,
		Gibbed = false,
		Burning = 0,
		BurnRate = 1,
		Burn = 0,
		Wet = 0,
		Frost = 0,
		FrostHold = 0,
		Frozen = 0,
		Scald = 0,
		ScaldHold = 0,
		Acid = 0,
		AcidHold = 0,
		Poison = 0,
		Gas = 0,
		GasHold = 0,
		Shocked = 0,
		Submerged = 0,
		Crush = 0,
		CrushHold = 0,
		Adrenaline = 0,
		Comedown = 0,
		Doses = 0,
		DoseAt = -100,
		Antidote = 0,
		Steady = 0,
		Mending = 0,
		BloodIn = 0,
		Weak = 0,
		Infection = 0,
		Rising = 0,
		Zombie = false,
		Pumping = false,
		Clock = 0,
		Limbs = limbs,
		Wounds = {},
		Bones = {},
	}
end

function Body.Roll(state: State): number
	state.Seed = (state.Seed * 48271) % 2147483647
	return state.Seed / 2147483647
end

local function between(state: State, range: { number }): number
	return range[1] + (range[2] - range[1]) * Body.Roll(state)
end

local function volume(state: State): number
	return math.clamp(state.Size ^ 3, 1 / 8, 8)
end

local function addPain(state: State, amount: number)
	state.Pain = math.min(100, state.Pain + amount)
	state.PainFloor = math.min(60, state.PainFloor + amount / 4)
end

local function knock(state: State, result: Outcome, seconds: number)
	if state.Zombie and seconds < 2 then
		return
	end
	local extend = 1 + math.max(0, state.Pain - 30) / 70 + math.max(0, 85 - state.Blood) / 40
	state.Down = math.max(state.Down, seconds * extend)
	result.Down = math.max(result.Down, seconds * extend)
	result.Knocked = true
end

function Body.Knock(state: State, seconds: number): number
	local result = outcome()
	knock(state, result, seconds)
	return result.Down
end

local function knockOut(state: State, result: Outcome, seconds: number)
	if state.Zombie then
		return
	end
	state.Daze = math.max(state.Daze, seconds)
	knock(state, result, seconds)
end

local function die(state: State, result: Outcome, cause: string)
	if not state.Alive then
		if Body.Finals[cause] and not state.Final then
			state.Final, state.Cause = true, cause
		end
		return
	end
	local final = Body.Finals[cause] == true
	if state.Zombie then
		if not final and cause ~= "Burns" then
			return
		end
		state.Zombie = false
	elseif state.Immortal then
		for _, wound in state.Wounds do
			wound.Bleed = 0
		end
		state.Skull = math.min(state.Skull, Body.SkullLimit - 1)
		state.Blood = math.max(state.Blood, Body.FaintBlood + 2)
		state.Oxygen = math.max(state.Oxygen, 27)
		state.HeartStopped, state.HeartTorn, state.Lungs, state.Throat = false, false, 0, false
		state.Burn = math.min(state.Burn, 89)
		state.Scald, state.Acid, state.Frozen, state.Frost =
			math.min(state.Scald, 60), math.min(state.Acid, 60), 0, 0
		knockOut(state, result, 8)
		state.Conscious = false
		return
	end
	state.Alive, state.Conscious, state.Drowsy = false, false, false
	state.DiedAt, state.DeadFor = state.Clock, 0
	state.Cause, state.Final = cause, final
	state.Heart, state.HeartStopped = 0, true
	state.Infection = 0
	result.Killed = true
end

Body.Die = function(state: State, cause: string): Outcome
	local result = outcome()
	die(state, result, cause)
	return result
end

local function wound(
	state: State,
	part: string,
	group: string,
	name: string,
	kind: number,
	bleed: number,
	pain: number,
	item: string?
)
	local list = state.Wounds
	if #list >= maxWounds then
		local drop = 1
		for index, existing in list do
			if existing.Bleed < 0.3 and existing.Item == nil then
				drop = index
				break
			end
		end
		local gone = table.remove(list, drop)
		if gone then
			local owner = state.Limbs[gone.Limb]
			if owner then
				owner.Wounds = math.max(0, owner.Wounds - 1)
			end
		end
	end
	table.insert(list, {
		Part = part,
		Limb = group,
		Tissue = name,
		Kind = kind,
		Bleed = bleed,
		Pain = pain,
		Closed = false,
		Wrapped = false,
		Item = item,
	})
	local owner = state.Limbs[group]
	if owner then
		owner.Wounds += 1
	end
	addPain(state, pain)
end

local function boneHit(state: State, segment: Anatomy.Segment, amount: number, result: Outcome)
	local part = segment.Name
	local before = state.Bones[part] or 0
	local after = before + amount
	state.Bones[part] = after
	local owner = state.Limbs[segment.Limb]
	if before < segment.Bone and after >= segment.Bone then
		result.Broke = true
		table.insert(result.Breaks, part)
		addPain(state, 40)
		if owner and segment.Limb ~= "Head" then
			owner.Broken, owner.Splinted = true, false
		end
		if segment.Limb == "Torso" then
			state.AirLoss = math.min(40, state.AirLoss + 10)
		end
	end
	if before < segment.Bone * 2.5 and after >= segment.Bone * 2.5 then
		addPain(state, 15)
		if owner and segment.Limb ~= "Head" then
			owner.Shattered, owner.Splinted = true, false
		end
	end
end

function Body.Severable(state: State, group: string): boolean
	return state.Severing and not (state.Immortal and (group == "Head" or group == "Torso"))
end

local function sever(state: State, part: string, result: Outcome)
	local segment = Anatomy.Get(part)
	if not segment then
		return
	end
	local group = segment.Limb
	local owner = state.Limbs[group]
	if owner.Severed and owner.Prosthetic <= 0 then
		return
	elseif not Body.Severable(state, group) then
		wound(state, part, group, "Cut", Body.Sharp, between(state, { 1.5, 2.5 }), 45)
		result.Wounded = true
		if group == "Head" then
			die(state, result, "HeadWound")
		end
		return
	end
	if group == "Torso" then
		if result.Severs[1] ~= "UpperTorso" then
			table.insert(result.Severs, "UpperTorso")
		end
		result.Severed = true
		for _, side in { "LeftLeg", "RightLeg" } do
			local leg = state.Limbs[side]
			leg.Severed, leg.Lost, leg.LostAt, leg.Health = true, "LowerTorso", state.Clock, 0
		end
		wound(state, "UpperTorso", "Torso", "Halved", Body.Sharp, between(state, { 6, 8 }), 70)
		die(state, result, "Halved")
		return
	end
	owner.Severed, owner.Prosthetic, owner.Lost, owner.LostAt, owner.Health = true, 0, part, state.Clock, 0
	owner.Broken, owner.Splinted = false, false
	table.insert(result.Severs, part)
	result.Severed = true
	result.Line = "LimbLost"
	local bleed = if group == "Head"
		then 2
		elseif
			string.find(part, "Hand")
			or string.find(part, "LowerArm")
			or string.find(part, "UpperArm")
		then between(state, { 4, 5 })
		elseif string.find(part, "Foot") then between(state, { 6, 9 })
		elseif string.find(part, "LowerLeg") then between(state, { 9, 12 })
		else between(state, { 11, 14 })
	wound(state, part, group, "Stump", Body.Sharp, bleed, 70)
	if group == "Head" then
		die(state, result, "HeadOff")
	end
end

local function burst(state: State, result: Outcome)
	result.Burst = Body.Severable(state, "Head")
	sever(state, "Head", result)
	die(state, result, "HeadWound")
end

local tissueEffects: { [string]: (State, Outcome, number) -> () } = {
	Brain = function(state, result)
		die(state, result, "Brain")
	end,
	Skull = function(state, result)
		knockOut(state, result, 12)
	end,
	Eye = function(state)
		state.HeartAdd = math.min(40, state.HeartAdd + 12)
	end,
	Jaw = function(state)
		state.HeartAdd = math.min(40, state.HeartAdd + 8)
	end,
	Throat = function(state)
		state.Throat = true
	end,
	Heart = function(state)
		state.HeartStopped, state.HeartTorn = true, true
		state.HeartSpan = between(state, { 15, 30 })
	end,
	LungLeft = function(state)
		state.Lungs = math.min(2, state.Lungs + 1)
	end,
	LungRight = function(state)
		state.Lungs = math.min(2, state.Lungs + 1)
	end,
	Organ = function(state)
		state.Gut = math.max(state.Gut, 5)
	end,
	SpineUpper = function(state)
		state.SpineUpper = true
		state.AirLoss = math.min(40, state.AirLoss + 25)
	end,
	SpineLower = function(state)
		state.SpineLower = true
		state.AirLoss = math.min(40, state.AirLoss + 10)
	end,
}

local function pierce(state: State, segment: Anatomy.Segment, power: number, detail: Detail?, result: Outcome)
	local d: Detail = detail or {}
	local scale = math.clamp(power / 15, 0.2, 1)
	local budget = d.Pen or power
	local touched, _, exited =
		Anatomy.Path(segment, d.X or 0, d.Y or 0, d.Z or -1, d.DX or 0, d.DY or 0, d.DZ or 1, budget)
	wound(state, segment.Name, segment.Limb, "Flesh", Body.Bullet, between(state, { 0.5, 0.7 }) * scale, 12)
	for _, touch in touched do
		local t = touch.Tissue
		wound(
			state,
			segment.Name,
			segment.Limb,
			t.Name,
			Body.Bullet,
			between(state, t.Bleed) * scale,
			t.Pain * 0.5
		)
		local effect = tissueEffects[t.Kind]
		if effect then
			effect(state, result, power)
		end
		if Anatomy.Bony[t.Kind] then
			boneHit(state, segment, 0.8 * power, result)
		end
	end
	if exited then
		result.Exit = true
		wound(state, segment.Name, segment.Limb, "Exit", Body.Bullet, 0.3, 4)
	elseif d.Item then
		result.Lodged = d.Item
		state.Wounds[#state.Wounds].Item = d.Item
	end
	result.Wounded = true
	if segment.Limb == "Head" and power >= Body.HeadBurst then
		burst(state, result)
	end
	if power >= 40 then
		knock(state, result, 2.5)
	end
end

local function blunt(state: State, segment: Anatomy.Segment, power: number, detail: Detail?, result: Outcome)
	local effect = power * state.Size ^ -2
	local d: Detail = detail or {}
	if segment.Limb == "Head" then
		if effect >= Body.BluntKnock then
			state.Skull += effect
		end
		if effect >= Body.SkullCrush or state.Skull >= Body.SkullLimit then
			addPain(state, effect * Body.BluntPain)
			die(state, result, "Brain")
			return
		end
		local struck = Anatomy.Nearest(segment, d.X or 0, d.Y or 0, d.Z or -1)
		if struck and struck.Name == "Jaw" then
			boneHit(state, segment, effect, result)
		end
		state.HeadBlows += effect
		if state.HeadBlows >= Body.HeadKnockOut and not state.Zombie then
			state.HeadBlows = 0
			knockOut(state, result, 6 + 0.1 * effect)
		end
	else
		boneHit(state, segment, effect, result)
	end
	if effect >= Body.BluntBleed then
		wound(
			state,
			segment.Name,
			segment.Limb,
			"Bruise",
			Body.Blunt,
			between(state, { 0.3, 0.5 }),
			effect * Body.BluntPain
		)
		result.Wounded = true
	else
		addPain(state, effect * Body.BluntPain)
	end
	if effect >= Body.BluntKnock then
		knock(state, result, 2.5)
		local knockOutPower = d.KnockOut
		if knockOutPower and (segment.Limb == "Head" or segment.Limb == "Torso") and state.Alive then
			knockOut(state, result, knockOutPower)
		end
	end
end

local function cut(state: State, segment: Anatomy.Segment, power: number, detail: Detail?, result: Outcome)
	local d: Detail = detail or {}
	local edge = d.Edge or 1
	local cost = segment.Sever * state.Size
	local y = d.Y or 0
	local allowed = segment.Limb ~= "Torso" and (segment.Limb ~= "Head" or y <= -0.4 or d.Clean == true)
	if segment.Name == "LowerTorso" then
		allowed = true
	elseif segment.Limb == "Torso" then
		allowed = d.Clean == true and segment.Name ~= "HumanoidRootPart"
	end
	if allowed and power * edge >= cost then
		sever(state, segment.Name, result)
		return
	end
	local t = Anatomy.Nearest(segment, d.X or 0, y, d.Z or -1)
	local scale = math.clamp(power / 15, 0.2, 1)
	if t and not Anatomy.Bony[t.Kind] and t.Stop < 3 then
		wound(
			state,
			segment.Name,
			segment.Limb,
			t.Name,
			Body.Sharp,
			between(state, t.Bleed) * scale,
			t.Pain * 0.6
		)
		local effect = tissueEffects[t.Kind]
		if effect and t.Kind ~= "Brain" and t.Kind ~= "Heart" then
			effect(state, result, power)
		end
	else
		wound(
			state,
			segment.Name,
			segment.Limb,
			"Cut",
			Body.Sharp,
			between(state, { 0.5, 0.7 }) * scale * 1.4,
			14
		)
	end
	result.Wounded = true
end

local function shred(state: State, segment: Anatomy.Segment, power: number, result: Outcome)
	local owner = state.Limbs[segment.Limb]
	owner.Wear += power
	wound(state, segment.Name, segment.Limb, "Shred", Body.Shred, 0.4, 10)
	result.Wounded = true
	if segment.Limb ~= "Torso" and owner.Wear >= segment.Sever * 2 * state.Size then
		owner.Wear = 0
		sever(state, segment.Name, result)
	end
end

local function blast(state: State, segment: Anatomy.Segment, power: number, result: Outcome)
	local effect = power / state.Size
	if effect >= 10 then
		state.Deaf = math.max(state.Deaf, 6)
		result.Deafened = true
	end
	state.Burn = math.min(100, state.Burn + 0.2 * effect)
	addPain(state, math.min(50, effect * 0.5))
	if effect >= 110 then
		die(state, result, "Gibbed")
		if not state.Immortal then
			state.Gibbed = true
			result.Gibbed = true
			for _, name in { "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg" } do
				sever(state, name, result)
			end
			return
		end
	end
	if segment.Limb == "Head" and effect >= Body.BlastBurst then
		burst(state, result)
		return
	end
	local root = Anatomy.Roots[segment.Limb]
	local rootSegment = root and Anatomy.Get(root)
	if segment.Limb ~= "Torso" and rootSegment and rootSegment.Sever * state.Size <= effect then
		sever(state, segment.Name, result)
	else
		boneHit(state, segment, 0.6 * effect, result)
		wound(
			state,
			segment.Name,
			segment.Limb,
			"Blast",
			Body.Blast,
			0.6 * math.clamp(effect / 30, 0.2, 2),
			15
		)
		result.Wounded = true
	end
	if effect >= 20 then
		knock(state, result, 2.5)
	end
end

local function fall(state: State, segment: Anatomy.Segment, speed: number, result: Outcome)
	local effect = speed * math.sqrt(state.Size)
	if effect < 49 then
		return
	end
	if state.Frozen > 0 and effect >= 36 then
		return
	end
	addPain(state, 15)
	knock(state, result, 2.5)
	result.Line = "Crash"
	if effect >= 130 then
		die(state, result, "Fall")
		return
	end
	if effect >= 92 then
		if segment.Limb == "Head" then
			die(state, result, "HeadWound")
			return
		end
		boneHit(state, segment, segment.Bone * 2.5, result)
		state.SpineLower = true
	elseif effect >= 65 then
		if segment.Limb == "Head" then
			knockOut(state, result, 6)
		else
			boneHit(state, segment, segment.Bone, result)
		end
	end
end

local function ignite(state: State, strength: number)
	if state.Wet > 0 then
		return
	end
	state.Burning = fireLasts
	state.BurnRate = math.max(state.BurnRate, math.clamp(strength, 0.25, 2))
	state.Frost, state.Frozen = 0, 0
end

local function shock(state: State, strength: number, detail: Detail?, result: Outcome)
	state.Shocked = math.max(state.Shocked, 0.5 + 0.04 * strength)
	addPain(state, 0.5 * strength)
	if state.HeartStopped and state.Alive and not state.HeartTorn then
		if Body.Roll(state) < 0.025 * strength then
			state.HeartStopped = false
			state.Heart = 72
			result.Restarted = true
		end
	elseif state.Alive and Body.Roll(state) < 0.0025 * strength then
		state.HeartStopped, state.HeartSpan = true, between(state, { 15, 30 })
	end
	if strength >= 90 then
		ignite(state, 1)
		state.HeartStopped, state.HeartSpan = true, between(state, { 15, 30 })
	end
	if detail and detail.KnockOut then
		knockOut(state, result, 6)
	end
	result.Line = "Shock"
end

local function status(state: State, kind: number, power: number, detail: Detail?, result: Outcome): boolean
	if kind == Body.Fire then
		ignite(state, power / 30)
		result.Line = "Fire"
	elseif kind == Body.Cold then
		state.Frost = math.min(100, state.Frost + power)
		state.FrostHold = 0.5
		result.Line = "Cold"
	elseif kind == Body.Shock then
		shock(state, power, detail, result)
	elseif kind == Body.Poison then
		state.Poison = math.min(100, state.Poison + power)
		result.Line = "Poisoned"
	elseif kind == Body.Scald then
		state.Scald = math.min(100, state.Scald + power)
		state.ScaldHold = 3.5
		state.Frost, state.Frozen = 0, 0
		addPain(state, power * 2)
		result.Line = "Burned"
	elseif kind == Body.Acid then
		state.Acid = math.min(100, state.Acid + power)
		state.AcidHold = 1
		addPain(state, power * 2.25)
		result.Line = "Hurt"
	elseif kind == Body.Gas then
		state.Gas = math.min(100, state.Gas + power)
		state.GasHold = 0.4
		result.Line = "Choke"
	elseif kind == Body.Drown then
		state.Submerged = 0.6
		state.Wet = 4
		state.Burning = 0
		result.Line = "Drown"
	elseif kind == Body.Water then
		state.Wet = math.max(state.Wet, 4)
		state.Burning = 0
	elseif kind == Body.Infect then
		Body.StartInfection(state)
		result.Line = "Bitten"
	else
		return false
	end
	return true
end

local function shatterFrozen(state: State, result: Outcome)
	die(state, result, "Shattered")
	if state.Immortal then
		return
	end
	result.Shattered = true
	state.Gibbed = true
	result.Gibbed = true
	for _, name in { "Head", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg" } do
		sever(state, name, result)
	end
end

local reactions: { [string]: string } = {
	Head = "HurtHead",
	Chest = "HurtChest",
	Belly = "HurtGut",
	Arm = "HurtArm",
	Hand = "HurtHand",
	Thigh = "HurtLeg",
	Shin = "HurtLeg",
	Foot = "HurtFoot",
}

local function prostheticHit(owner: Limb, kind: number, power: number): boolean
	if owner.Prosthetic <= 0 then
		return false
	end
	local share = if kind == Body.Sharp then 0.8 elseif kind == Body.Blast then 1.2 else 1
	owner.Prosthetic -= power * share
	if
		(kind == Body.Blunt and power >= 34)
		or (kind == Body.Blast and power >= 30)
		or owner.Prosthetic <= 0
	then
		owner.Prosthetic = 0
	end
	return true
end

local physical: { [number]: (State, Anatomy.Segment, number, Detail?, Outcome) -> () } = {
	[Body.Blunt] = blunt,
	[Body.Crush] = function(state, segment, power, detail, result)
		state.Crush, state.CrushHold = math.max(state.Crush, power * 0.2), 0.5
		if power >= 100 then
			die(state, result, "Crushed")
			if not state.Immortal then
				state.Gibbed, result.Gibbed = true, true
				return
			end
		end
		blunt(state, segment, power, detail, result)
	end,
	[Body.Sharp] = function(state, segment, power, detail, result)
		if detail and detail.Shred then
			shred(state, segment, power, result)
		elseif detail and detail.Item and (detail.Edge or 0) <= 0 then
			pierce(state, segment, power, detail, result)
		else
			cut(state, segment, power, detail, result)
		end
	end,
	[Body.Bullet] = pierce,
	[Body.Blast] = function(state, segment, power, _detail, result)
		blast(state, segment, power, result)
	end,
	[Body.Fall] = function(state, segment, power, _detail, result)
		fall(state, segment, power, result)
	end,
	[Body.Shred] = function(state, segment, power, _detail, result)
		shred(state, segment, power, result)
	end,
	[Body.Tear] = function(state, segment, _power, _detail, result)
		sever(state, segment.Name, result)
	end,
}

local function spread(state: State, segment: Anatomy.Segment, power: number, result: Outcome)
	for _, other in { "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg" } do
		local target = Anatomy.Get(other)
		if target and target.Limb ~= segment.Limb and power * 0.7 >= 18 and state.Alive then
			blast(state, target, power * 0.7 * (0.6 + 0.4 * Body.Roll(state)), result)
		end
	end
end

function Body.Hit(
	state: State,
	name: string,
	kind: number,
	power: number,
	now: number,
	detail: Detail?
): Outcome
	local result = outcome()
	state.Clock = math.max(state.Clock, now)
	local segment = Anatomy.Get(name) or Anatomy.Get(Anatomy.Roots[name] or "")
	if not segment or state.Gibbed or power <= 0 then
		return result
	end
	local owner = state.Limbs[segment.Limb]
	if owner.Severed and owner.Prosthetic <= 0 then
		segment = Anatomy.Get("UpperTorso") :: Anatomy.Segment
		owner = state.Limbs.Torso
	end
	if status(state, kind, power, detail, result) then
		return result
	end
	if state.Frozen > 0 and power >= 15 and kind ~= Body.Fall then
		shatterFrozen(state, result)
		return result
	end
	if state.Frozen > 0 and kind == Body.Fall and power >= 36 then
		shatterFrozen(state, result)
		return result
	end
	if prostheticHit(owner, kind, power) then
		return result
	end
	state.Blood = math.max(0, state.Blood - 0.7 / volume(state))
	owner.Health = math.max(0, owner.Health - power)
	local handler: (State, Anatomy.Segment, number, Detail?, Outcome) -> () = physical[kind] or blunt
	handler(state, segment, power, detail, result)
	if kind == Body.Blast and power >= 25 then
		spread(state, segment, power, result)
	end
	result.Reaction = segment.Reaction
	if result.Line == "" then
		result.Line = if result.Broke then "Broken" else reactions[segment.Reaction] or "Hurt"
	end
	return result
end

function Body.StartInfection(state: State)
	if state.Zombie or state.Final or state.Limbs.Head.Severed or state.Cause == "Brain" then
		return
	end
	if state.Alive then
		if state.Infection <= 0 then
			state.Infection = 6
		end
	else
		state.Rising = 2
	end
end

local function rise(state: State, result: Outcome)
	state.Zombie, state.Alive, state.Conscious, state.Drowsy = true, true, true, false
	state.HeartStopped, state.Heart = false, 40
	state.Blood, state.Oxygen = math.max(state.Blood, 55), 99
	state.Daze, state.Down, state.Infection, state.Rising = 0, 0, 0, 0
	state.Cause, state.Final = "", false
	for _, item in state.Wounds do
		item.Bleed = 0
	end
	result.Rose = true
end

local function bleedTotal(state: State): number
	local total = 0
	for _, item in state.Wounds do
		total += item.Bleed
	end
	return total
end

function Body.Bleeding(state: State): number
	return bleedTotal(state)
end

local function stepWounds(state: State, dt: number)
	local mend = state.Mending > 0
	for _, item in state.Wounds do
		if item.Bleed > 0 then
			if mend then
				item.Bleed *= 0.5 ^ dt
			elseif item.Bleed < 1 and item.Tissue ~= "Stump" then
				item.Bleed *= 0.985 ^ dt
			end
			if item.Bleed < 0.02 then
				item.Bleed = 0
			end
		end
	end
	for _, name in Body.Limbs do
		local owner = state.Limbs[name]
		owner.Bleed = 0
		if owner.Sewn > 0 then
			owner.Sewn = math.max(0, owner.Sewn - dt)
		end
	end
	for _, item in state.Wounds do
		local owner = state.Limbs[item.Limb]
		if owner then
			owner.Bleed += item.Bleed
		end
	end
end

local function stepBlood(state: State, dt: number)
	local total = bleedTotal(state)
	local cap = if state.Alive then 25 else 2
	local flow = math.min(total, cap) * (if state.HeartStopped then 0.6 else 1)
	if state.Zombie then
		flow = 0
	end
	state.Blood = math.max(0, state.Blood - flow * dt / volume(state))
	if state.BloodIn > 0 then
		local gain = math.min(state.BloodIn, 10 * dt)
		state.BloodIn -= gain
		state.Blood = math.min(100, state.Blood + gain)
	end
	if state.Mending > 0 then
		state.Blood = math.min(100, state.Blood + 7 * dt)
	end
end

local function stepFire(state: State, dt: number, result: Outcome)
	if state.Burning <= 0 then
		return
	end
	if state.Wet > 0 then
		state.Burning = 0
		return
	end
	state.Burning = math.max(0, state.Burning - dt)
	state.Burn = math.min(100, state.Burn + 8 * state.BurnRate * dt)
	addPain(state, 10 * dt)
	for _, name in Body.Limbs do
		local owner = state.Limbs[name]
		owner.Burn = math.min(1, owner.Burn + 0.08 * state.BurnRate * dt)
	end
	if state.Burn >= 100 then
		if state.Zombie then
			state.Burning = math.max(state.Burning, 10)
			state.Burn = 99.9
			state.Zombie = false
		end
		die(state, result, "Burns")
	end
end

local function stepFrost(state: State, dt: number, result: Outcome)
	if state.FrostHold > 0 then
		state.FrostHold = math.max(0, state.FrostHold - dt)
	elseif state.Frost > 0 then
		state.Frost = math.max(0, state.Frost - (if state.Burning > 0 then 25 else 2) * dt)
	end
	if state.Frost >= 100 and state.Frozen <= 0 then
		state.Frozen = 0.001
		state.Burning = 0
		result.Knocked = true
	end
	if state.Frozen > 0 then
		if state.Frost < 60 then
			state.Frozen = 0
		else
			state.Frozen += dt
			if state.Frozen >= 30 and state.Alive then
				die(state, result, "Froze")
			end
		end
	end
end

local function stepLiquids(state: State, dt: number, result: Outcome)
	if state.ScaldHold > 0 then
		state.ScaldHold = math.max(0, state.ScaldHold - dt)
	elseif state.Scald > 0 then
		state.Scald = math.max(0, state.Scald - 1.5 * dt)
	end
	if state.Scald >= 100 then
		die(state, result, "Scalded")
	elseif state.Scald >= 72 and state.ScaldHold > 0 then
		knockOut(state, result, 6)
	elseif state.Scald >= 40 and state.ScaldHold > 0 then
		knock(state, result, 2.5)
	end
	if state.AcidHold > 0 then
		state.AcidHold = math.max(0, state.AcidHold - dt)
		state.Acid = math.min(100, state.Acid + 4 * dt)
		addPain(state, 9 * dt)
		if state.Acid >= 35 then
			knock(state, result, 2.5)
		end
	elseif state.Acid > 0 then
		state.Acid = math.max(0, state.Acid - 2 * dt)
	end
	if state.Acid >= 100 then
		die(state, result, "Dissolved")
	end
	local antidote = if state.Antidote > 0 then 25 else 0
	state.Poison = math.max(0, state.Poison - (3 + antidote + (if state.Mending > 0 then 24 else 0)) * dt)
	if state.GasHold > 0 then
		state.GasHold = math.max(0, state.GasHold - dt)
		state.Gas = math.min(100, state.Gas + 12 * dt)
	else
		state.Gas = math.max(0, state.Gas - (12 + antidote + (if state.Mending > 0 then 30 else 0)) * dt)
	end
end

local drainCauses = { "Drowned", "Suffocated", "Suffocated", "Poison", "Gas", "Crushed", "Cardiac" }

local function drains(state: State): (number, string)
	local values = {
		if state.Submerged > 0 then 8 else 0,
		if state.Lungs >= 2 then 5 else 0,
		if state.Throat then 3 else 0,
		state.Poison * 0.12,
		state.Gas * 0.16,
		if state.CrushHold > 0 then state.Crush else 0,
		if state.HeartStopped then 100 / state.HeartSpan else 0,
	}
	local total, worst, cause = 0, 0, "Suffocated"
	for index, value in values do
		total += value
		if value > worst then
			worst, cause = value, drainCauses[index]
		end
	end
	return total, cause
end

local function stepAir(state: State, dt: number, result: Outcome)
	if state.Submerged > 0 then
		state.Submerged = math.max(0, state.Submerged - dt)
	end
	if state.CrushHold > 0 then
		state.CrushHold = math.max(0, state.CrushHold - dt)
	end
	if state.Zombie then
		state.Oxygen = 99
		return
	end
	local drain, cause = drains(state)
	if state.Pumping and state.HeartStopped then
		drain = math.max(0, drain - 100 / state.HeartSpan) - 3
	end
	local target = (if state.Lungs == 1 then 70 else 99)
		- math.min(40, state.AirLoss)
		- 0.3 * (100 - state.Blood)
	if drain > 0 then
		state.Oxygen = math.max(0, state.Oxygen - drain * dt)
	elseif state.Oxygen < target then
		state.Oxygen =
			math.min(target, state.Oxygen + (5 - drain + (if state.Mending > 0 then 14 else 0)) * dt)
	else
		state.Oxygen = math.max(target, state.Oxygen - 5 * dt)
	end
	if state.Oxygen <= 0 then
		die(state, result, cause)
	end
end

local function stepHeart(state: State, dt: number)
	if state.HeartStopped then
		state.Heart = 0
		return
	end
	if state.Frozen > 0 then
		state.Heart = 20
		return
	end
	local target = 72
		+ state.HeartAdd
		+ state.Pain * 0.6
		+ (100 - state.Blood) * 1.5
		+ (if state.Adrenaline > 0 then 45 else 0)
	target = math.clamp(target, 30, 220)
	state.Heart += (target - state.Heart) * math.min(1, dt * 0.5)
end

local function stepTimers(state: State, dt: number)
	local mend = state.Mending > 0
	state.Pain = math.max(state.PainFloor, state.Pain - (3 + (if mend then 16 else 0)) * dt)
	state.PainFloor = math.max(0, state.PainFloor - 0.2 * dt)
	state.Daze = math.max(0, state.Daze - dt)
	state.Dazed = math.max(0, state.Dazed - dt)
	state.Down = math.max(0, state.Down - dt)
	state.Deaf = math.max(0, state.Deaf - dt)
	state.Gut = math.max(0, state.Gut - dt)
	state.Shocked = math.max(0, state.Shocked - dt)
	state.Wet = math.max(0, state.Wet - dt)
	state.Weak = math.max(0, state.Weak - dt)
	state.Steady = math.max(0, state.Steady - dt)
	state.Antidote = math.max(0, state.Antidote - dt)
	state.HeartAdd = math.max(0, state.HeartAdd - 0.5 * dt)
	if state.Adrenaline > 0 then
		state.Adrenaline = math.max(0, state.Adrenaline - dt)
		if state.Adrenaline <= 0 then
			state.Comedown = 15
		end
	elseif state.Comedown > 0 then
		state.Comedown = math.max(0, state.Comedown - dt)
	end
end

local function stepMending(state: State, dt: number, result: Outcome)
	if state.Mending <= 0 then
		return
	end
	state.Mending = math.max(0, state.Mending - dt)
	if state.Mending <= 0 then
		Body.Patch(state)
		state.Down = 0
		result.Woke = true
	end
end

local function stepInfection(state: State, dt: number, result: Outcome)
	if state.Alive and state.Infection > 0 then
		state.Infection = math.max(0, state.Infection - dt)
		if state.Infection <= 0 then
			die(state, result, "Infection")
			state.Rising = 2
		end
	elseif not state.Alive and state.Rising > 0 then
		state.Rising = math.max(0, state.Rising - dt)
		if state.Rising <= 0 and not state.Final and not state.Limbs.Head.Severed then
			rise(state, result)
		end
	end
end

local function stepConscious(state: State, result: Outcome)
	if not state.Alive then
		return
	end
	if state.Zombie then
		state.Conscious, state.Drowsy = true, false
		return
	end
	local out = state.Daze > 0
		or state.Frozen > 0
		or state.Blood <= Body.FaintBlood
		or state.Oxygen <= 25
		or state.HeartStopped
	local awake = not out
	if awake ~= state.Conscious then
		state.Conscious = awake
		if awake then
			state.Dazed = 15
			result.Woke = true
		else
			result.Knocked = true
		end
	end
	state.Drowsy = awake and (state.Blood <= Body.DrowsyBlood or state.Oxygen <= 45)
end

function Body.Step(state: State, dt: number, now: number): Outcome
	local result = outcome()
	dt = math.clamp(dt, 0, 2)
	state.Clock = math.max(state.Clock + dt, now)
	stepWounds(state, dt)
	stepBlood(state, dt)
	stepInfection(state, dt, result)
	if not state.Alive then
		state.DeadFor += dt * (if state.Pumping then 0.25 else 1)
		return result
	end
	stepTimers(state, dt)
	stepMending(state, dt, result)
	stepFire(state, dt, result)
	stepFrost(state, dt, result)
	stepLiquids(state, dt, result)
	stepAir(state, dt, result)
	stepHeart(state, dt)
	if state.Alive and not state.Zombie and state.Blood <= Body.DeadBlood then
		die(state, result, "BledOut")
	end
	stepConscious(state, result)
	return result
end

function Body.Use(state: State, name: string): number
	local owner = state.Limbs[name]
	if not owner or not state.Alive then
		return 0
	end
	local isLeg = name == "LeftLeg" or name == "RightLeg"
	if state.SpineUpper or (isLeg and state.SpineLower) then
		return 0
	end
	if owner.Severed then
		if owner.Prosthetic > 0 then
			return if isLeg then 0.45 else 0.6
		end
		return 0
	end
	local value = math.max(0.4, 1 - 0.12 * owner.Wounds)
	value *= 1 - 0.7 * math.min(state.Frost, 100) / 100
	value *= 1 - 0.9 * math.min(state.Gas, 100) / 100
	if state.Comedown > 0 then
		value *= 0.85
	end
	if owner.Broken then
		if not owner.Splinted then
			return 0
		end
		value = math.min(value, if owner.Shattered then 0.3 else 0.45)
	end
	if owner.Sewn > 0 then
		value = math.min(value, 0.35)
	end
	return value
end

function Body.Gait(state: State): string
	if not state.Alive then
		return "None"
	end
	local left, right = Body.Use(state, "LeftLeg"), Body.Use(state, "RightLeg")
	local arms = math.max(Body.Use(state, "LeftArm"), Body.Use(state, "RightArm"))
	local legless = (left < 0.3 and right < 0.3)
		or (state.Limbs.LeftLeg.Severed and left <= 0)
		or (state.Limbs.RightLeg.Severed and right <= 0)
	if legless then
		return if arms > 0 then "Crawl" else "Worm"
	elseif math.min(left, right) < 0.5 then
		return if math.min(left, right) <= 0 then "Hop" else "Limp"
	elseif
		(state.Limbs.LeftArm.Severed and state.Limbs.LeftArm.Prosthetic <= 0)
		or (state.Limbs.RightArm.Severed and state.Limbs.RightArm.Prosthetic <= 0)
	then
		return "Hunch"
	end
	return "Walk"
end

function Body.Standing(state: State): boolean
	local gait = Body.Gait(state)
	return state.Alive and state.Conscious and state.Frozen <= 0 and gait ~= "Crawl" and gait ~= "Worm"
end

function Body.Limping(state: State): boolean
	local gait = Body.Gait(state)
	return gait == "Limp" or gait == "Hop"
end

function Body.Arms(state: State): number
	return (if Body.Use(state, "LeftArm") > 0 then 1 else 0)
		+ (if Body.Use(state, "RightArm") > 0 then 1 else 0)
end

function Body.CanRise(state: State): boolean
	return state.Alive
		and state.Conscious
		and state.Down <= 0
		and state.Frozen <= 0
		and state.Shocked <= 0
		and not state.SpineUpper
		and not state.SpineLower
		and Body.Standing(state)
end

function Body.Revivable(state: State): boolean
	return not state.Alive
		and not state.Final
		and not state.Gibbed
		and not state.Limbs.Head.Severed
		and state.DeadFor <= Body.ReviveWindow
		and state.Blood > Body.DeadBlood
		and state.Frozen <= 0
		and state.Burning <= 0
end

function Body.ShockLevel(state: State): string
	if state.Shocked > 0 then
		return "Electric"
	end
	local top = Body.Pressure(state)
	if state.HeartStopped or top < 70 then
		return "Severe"
	elseif top < 90 then
		return "Mild"
	end
	return "None"
end

function Body.Pressure(state: State): (number, number)
	if not state.Alive or state.HeartStopped then
		return 0, 0
	end
	local top = 120
		- 2 * math.max(0, (100 - state.Blood) - 15)
		+ state.Pain * 0.15
		- (if state.SpineUpper then 25 else 0)
		+ (if state.Adrenaline > 0 then 25 else 0)
	top = math.max(30, top)
	return top, top * 0.66
end

local function heal(state: State)
	state.Alive, state.Conscious, state.Drowsy = true, true, false
	state.HeartStopped, state.Heart = false, 72
	state.Cause, state.DeadFor = "", 0
end

function Body.Restart(state: State): boolean
	if state.HeartTorn or state.Lungs >= 2 or state.Throat then
		return false
	end
	if state.Alive then
		if not state.HeartStopped then
			return false
		end
		state.HeartStopped, state.Heart = false, 72
		return true
	end
	if not Body.Revivable(state) then
		return false
	end
	heal(state)
	state.Oxygen = math.max(state.Oxygen, 30)
	state.Daze = math.max(state.Daze, 5)
	state.Down = math.max(state.Down, 20)
	state.Weak = 90
	state.Conscious = false
	return true
end

function Body.CprBlock(state: State): string?
	if state.Alive and not state.HeartStopped then
		return "Beating"
	elseif state.Zombie then
		return "Zombie"
	elseif not state.Alive and not Body.Revivable(state) then
		if state.Final or state.Gibbed or state.Limbs.Head.Severed then
			return "Gone"
		elseif state.Blood <= Body.DeadBlood then
			return "Blood"
		elseif state.Burning > 0 then
			return "Fire"
		elseif state.Frozen > 0 then
			return "Frozen"
		end
		return "Late"
	elseif state.Throat then
		return "Throat"
	elseif state.Lungs >= 2 then
		return "Lungs"
	elseif state.HeartTorn then
		return "Heart"
	elseif state.Burning > 0 then
		return "Fire"
	elseif state.Frozen > 0 then
		return "Frozen"
	end
	return nil
end

function Body.CprCheck(state: State): boolean
	if Body.CprBlock(state) then
		return false
	end
	local cause = if state.Alive then "Cardiac" else state.Cause
	local odds = Body.CprOdds[cause] or 0.4
	if Body.Roll(state) >= odds then
		return false
	end
	return Body.Restart(state)
end

function Body.Patch(state: State)
	for _, item in state.Wounds do
		item.Bleed = 0
	end
	state.Blood = math.min(100, state.Blood + 40)
	state.Oxygen = math.min(99, state.Oxygen + 40)
	state.Pain = math.max(0, state.Pain - 40)
	state.PainFloor = math.max(0, state.PainFloor - 20)
	state.Down, state.Daze, state.Burning, state.Frost, state.Frozen = 0, 0, 0, 0, 0
	state.Throat, state.Poison, state.Gas, state.Scald, state.Acid = false, 0, 0, 0, 0
	state.Shocked = 0
end

function Body.Mend(state: State, amount: number): boolean
	if not state.Alive then
		return false
	end
	Body.Patch(state)
	state.Blood = math.min(100, state.Blood + math.max(0, amount - 40))
	return true
end

function Body.Revive(state: State, now: number, full: boolean): boolean
	if not full then
		return Body.Restart(state)
	end
	if state.Zombie or state.Final or state.Gibbed or state.Limbs.Head.Severed then
		return false
	end
	local fresh = Body.New(state.Seed, state.Size)
	local immortal, severing = state.Immortal, state.Severing
	for key, value in fresh :: any do
		(state :: any)[key] = value
	end
	state.Immortal, state.Severing = immortal, severing
	state.Clock = now
	return true
end

function Body.Resize(state: State, size: number)
	state.Size = math.clamp(size, 0.25, 4)
end

function Body.Lodged(state: State, part: string?): Wound?
	for index = #state.Wounds, 1, -1 do
		local item = state.Wounds[index]
		if item.Item and (part == nil or item.Part == part) then
			return item
		end
	end
	return nil
end

function Body.PullOut(state: State, part: string?): (boolean, boolean)
	local item = Body.Lodged(state, part)
	if not item then
		return false, false
	end
	local failChance = Anatomy.Items[item.Item :: string] or 0.1
	item.Item = nil
	if Body.Roll(state) < failChance then
		item.Bleed += 1.2
		addPain(state, 20)
		return true, true
	end
	item.Bleed += 0.4
	addPain(state, 8)
	return true, false
end

function Body.Doubled(state: State): boolean
	return state.Gut > 0
end

function Body.Headline(state: State, posture: string?): string
	if not state.Alive then
		return "Dead"
	elseif state.Zombie then
		return "Zombie"
	elseif state.Frozen > 0 then
		return "FrozenSolid"
	elseif not state.Conscious then
		return "OutCold"
	elseif state.Shocked > 0 then
		return "Shaking"
	elseif state.Burning > 0 then
		return "Burning"
	elseif state.Submerged > 0 then
		return "Drowning"
	elseif state.HeartStopped then
		return "NoHeartbeat"
	elseif state.Lungs >= 2 then
		return "Suffocating"
	elseif state.Throat or state.Gas >= 55 then
		return "Choking"
	elseif state.Adrenaline > 0 then
		return "Rush"
	elseif state.Drowsy then
		return "Drowsy"
	elseif state.Mending > 0 or state.BloodIn > 0 then
		return "Healing"
	elseif state.Gas > 0 then
		return "Coughing"
	elseif state.Scald > 0 then
		return "Scalded"
	elseif state.Antidote > 0 then
		return "Antidote"
	elseif state.Poison > 0 then
		return "Poisoned"
	elseif state.Comedown > 0 then
		return "ComingDown"
	elseif state.Dazed > 0 then
		return "Dazed"
	elseif state.Infection > 0 then
		return "Infected"
	end
	return posture or (if #state.Wounds > 0 then "Injured" else "Fine")
end

function Body.Note(state: State): string
	local bleed = bleedTotal(state)
	if state.Alive and state.HeartStopped then
		return "NoPulse"
	elseif state.Alive and (state.Lungs >= 2 or state.Throat or state.Submerged > 0) then
		return "CantBreathe"
	elseif bleed >= 5 then
		return "BleedingFast"
	elseif state.SpineUpper then
		return "Paralysed"
	elseif state.SpineLower then
		return "LegsParalysed"
	elseif state.Alive and state.Oxygen < 60 then
		return "ShortOfAir"
	elseif bleed >= 0.5 then
		return "Bleeding"
	end
	return ""
end

function Body.Mood(state: State): string
	if state.Zombie then
		return "Zombie"
	elseif state.Burning > 0 then
		return "Fire"
	elseif state.Frost >= 20 then
		return "Cold"
	elseif state.Submerged > 0 then
		return "Drown"
	elseif state.Gas > 0 or state.Throat then
		return "Choke"
	elseif state.Poison > 0 then
		return "Poisoned"
	elseif state.Infection > 0 then
		return "Infected"
	elseif state.Blood < 60 or state.Oxygen < 45 then
		return "Dying"
	elseif state.Pain >= 70 then
		return "Agony"
	elseif bleedTotal(state) >= 1 then
		return "Bleeding"
	elseif state.Pain >= 30 then
		return "Hurt"
	elseif state.Dazed > 0 then
		return "Dizzy"
	end
	return ""
end

local iconByTissue: { [string]: string } = {
	Flesh = "Bullet",
	Exit = "Bullet",
	Cut = "Cut",
	Shred = "Cut",
	Stump = "Gone",
	Halved = "Gone",
	Bruise = "Impact",
	Blast = "Blast",
}

local statusRows: { { string } } = {
	{ "Bad", "Burn", "Burned" },
	{ "Hurt", "Frost", "Frostbite" },
	{ "Hurt", "Poison", "Poisoned" },
	{ "Hurt", "Poison", "Gassed" },
	{ "Hurt", "Burn", "Scalded" },
	{ "Bad", "Poison", "Acid" },
	{ "Hurt", "Electric", "Shocked" },
	{ "Bad", "Organ", "TornHeart" },
	{ "Bad", "Organ", "CollapsedLung" },
	{ "Bad", "Organ", "TornThroat" },
	{ "Bad", "Break", "Spine" },
}

function Body.Report(state: State): { Row }
	local rows: { Row } = {}
	local byKey: { [string]: Row } = {}
	local function add(level: string, icon: string, text: string, part: string)
		local key = icon .. text .. part
		local row = byKey[key]
		if row then
			row.Count += 1
			return
		end
		local fresh: Row = { Level = level, Icon = icon, Text = text, Count = 1, Part = part }
		byKey[key] = fresh
		table.insert(rows, fresh)
	end
	for _, name in Body.Limbs do
		local owner = state.Limbs[name]
		if owner.Severed then
			add("Gone", if owner.Prosthetic > 0 then "Prosthetic" else "Gone", owner.Lost, name)
		elseif owner.Broken then
			add(
				"Bad",
				"Break",
				if owner.Splinted then "Splinted" elseif owner.Shattered then "Shattered" else "Broken",
				name
			)
		end
	end
	for _, item in state.Wounds do
		if item.Tissue ~= "Stump" then
			local level = if item.Bleed >= 2 then "Bad" elseif item.Bleed > 0 then "Hurt" else "Ok"
			local text = if item.Closed
				then "Sewn"
				elseif item.Wrapped then "Bandaged"
				elseif item.Item then item.Item
				else item.Tissue
			add(level, iconByTissue[item.Tissue] or "Organ", text, item.Limb)
		end
	end
	local checks: { boolean } = {
		state.Burn >= 34,
		state.Frost >= 20,
		state.Poison > 0,
		state.Gas > 0,
		state.Scald > 0,
		state.Acid > 0,
		state.Shocked > 0,
		state.HeartTorn,
		state.Lungs > 0,
		state.Throat,
		state.SpineUpper or state.SpineLower,
	}
	for index, on in checks do
		if on then
			local entry = statusRows[index]
			add(entry[1], entry[2], entry[3], "Torso")
		end
	end
	return rows
end

function Body.Trouble(state: State): number
	if not state.Alive then
		return if Body.Revivable(state) then 2 else 0
	end
	if state.HeartStopped or not state.Conscious or bleedTotal(state) >= 0.5 or state.Burning > 0 then
		return 1
	end
	for _, name in Body.Limbs do
		local owner = state.Limbs[name]
		if owner.Broken and not owner.Splinted then
			return 1
		end
	end
	return 0
end

local function partWounds(state: State, part: string?): { Wound }
	local list: { Wound } = {}
	local group = if part then Body.Parts[part] or part else nil
	for _, item in state.Wounds do
		if group == nil or item.Part == part or item.Limb == group then
			table.insert(list, item)
		end
	end
	return list
end

local function worstWound(state: State): Wound?
	local best: Wound? = nil
	for _, item in state.Wounds do
		if item.Bleed > 0 and (best == nil or item.Bleed > best.Bleed) then
			best = item
		end
	end
	return best
end

local vessels = { Vessel = true, Artery = true }

local function bandageShare(item: Wound): number
	if item.Tissue == "Stump" then
		return 0.6
	elseif
		item.Tissue == "Flesh"
		or item.Tissue == "Cut"
		or item.Tissue == "Exit"
		or item.Tissue == "Bruise"
	then
		return 1
	end
	for _, segment in Anatomy.Segments do
		for _, tissue in segment.Tissues do
			if tissue.Name == item.Tissue then
				return if vessels[tissue.Kind] then 0.6 else 0.15
			end
		end
	end
	return 1
end

local function bandage(state: State, part: string?): (boolean, string)
	local list = partWounds(state, part)
	if part == nil then
		local target = worstWound(state)
		list = if target then { target } else list
	end
	local stopped, wrapped = false, false
	for _, item in list do
		if item.Bleed > 0 then
			item.Bleed *= 1 - bandageShare(item)
			item.Wrapped = true
			stopped = true
		elseif not item.Wrapped then
			item.Wrapped = true
			wrapped = true
		end
	end
	if stopped then
		state.Pain = math.max(0, state.Pain - 5)
		return true, "Bandaged"
	elseif wrapped then
		state.Pain = math.max(0, state.Pain - 12)
		return true, "Bandaged"
	end
	return false, "Misuse"
end

local function splint(state: State, part: string?): (boolean, string)
	local group = if part then Body.Parts[part] or part else nil
	for _, name in Body.Limbs do
		local owner = state.Limbs[name]
		if (group == nil or group == name) and owner.Broken and not owner.Splinted and not owner.Severed then
			owner.Splinted = true
			state.Pain = math.max(0, state.Pain - 22)
			return true, "Splinted"
		end
	end
	local owner = if group then state.Limbs[group] else nil
	if owner and not owner.Severed and owner.Wounds > 0 then
		state.Pain = math.max(0, state.Pain - 14)
		return true, "Splinted"
	end
	return false, "Misuse"
end

local function adrenaline(state: State): (boolean, string)
	if state.Zombie or not state.Alive then
		return false, "Misuse"
	end
	local repeated = state.Clock - state.DoseAt < 30
	state.Doses = if repeated then state.Doses + 1 else 1
	state.DoseAt = state.Clock
	if state.Doses >= 3 or (state.Doses == 2 and Body.Roll(state) < 0.5) then
		state.HeartStopped, state.HeartSpan = true, 20
		return true, "Overdose"
	end
	state.Adrenaline, state.Comedown = 20, 0
	state.Pain = math.max(0, state.Pain - 30)
	if state.HeartStopped then
		if Body.Roll(state) < 0.35 and not state.HeartTorn then
			state.HeartStopped, state.Heart = false, 110
		else
			state.HeartSpan += 15
		end
	end
	if state.Blood > Body.FaintBlood and state.Oxygen > 25 and state.Frozen <= 0 then
		state.Daze = 0
	end
	return true, "Adrenaline"
end

local function antidote(state: State): (boolean, string)
	if not state.Alive or state.Zombie then
		return false, "Misuse"
	end
	state.Antidote = 4
	state.Dazed, state.Deaf = 0, 0
	state.Steady = 20
	return true, "Needle"
end

local function burnGel(state: State): (boolean, string)
	local helped = state.Burning > 0
		or state.Burn > 0
		or state.Scald > 0
		or state.Frost > 0
		or state.Frozen > 0
	state.Burning = 0
	if state.Burn < 90 then
		local floor = 0
		for _, tier in burnTiers do
			if state.Burn >= tier then
				floor = tier
			end
		end
		state.Burn = math.max(floor, state.Burn - 20)
	end
	state.Scald = math.max(0, state.Scald - 35)
	state.Frost = math.max(0, state.Frost - 25)
	if state.Frost < 60 then
		state.Frozen = 0
	end
	if not helped then
		state.Pain = math.max(0, state.Pain - 15)
	end
	return true, "Treated"
end

local function repairOrgans(state: State, group: string?): boolean
	local fixed = false
	if group == nil or group == "Torso" then
		fixed = state.HeartTorn or state.Lungs > 0
		state.HeartTorn, state.Lungs = false, 0
	end
	if (group == nil or group == "Head" or group == "Torso") and state.Throat then
		state.Throat, fixed = false, true
	end
	return fixed
end

local function stitch(state: State, part: string?): (boolean, string)
	local closed = false
	local group = if part then Body.Parts[part] or part else nil
	for _, item in partWounds(state, part) do
		if not item.Closed and item.Tissue ~= "Stump" then
			item.Bleed *= 0.03
			item.Closed = true
			closed = true
		end
	end
	if repairOrgans(state, group) then
		closed = true
	end
	if not closed then
		return false, "Misuse"
	end
	addPain(state, 6)
	return true, "Stitched"
end

local function bloodBag(state: State): (boolean, string)
	if state.Blood + state.BloodIn >= 98 or state.Zombie then
		return false, "Misuse"
	end
	state.BloodIn = math.min(100 - state.Blood, state.BloodIn + 25)
	return true, "Treated"
end

local function prosthetic(state: State, part: string?): (boolean, string)
	local group = if part then Body.Parts[part] or part else nil
	for _, name in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		local owner = state.Limbs[name]
		if (group == nil or group == name) and owner.Severed then
			if owner.Prosthetic > 0 then
				owner.Prosthetic = 0
				return true, "Cant"
			end
			owner.Prosthetic = 100
			addPain(state, 4)
			for _, item in state.Wounds do
				if item.Limb == name and item.Tissue == "Stump" then
					item.Bleed = 0
				end
			end
			return true, "Prosthetic"
		end
	end
	for _, name in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		local owner = state.Limbs[name]
		if (group == nil or group == name) and owner.Broken then
			owner.Broken, owner.Splinted, owner.Shattered = false, false, false
			owner.Health = math.max(owner.Health, 80)
			for bone in state.Bones do
				if Body.Parts[bone] == name then
					state.Bones[bone] = nil
				end
			end
			addPain(state, 4)
			return true, "Prosthetic"
		end
	end
	return false, "Misuse"
end

local function defib(state: State): (boolean, string)
	if Body.Restart(state) then
		return true, "Defibbed"
	end
	local wakeable = state.Alive
		and not state.Conscious
		and state.Blood > Body.FaintBlood
		and state.Oxygen > 25
	if wakeable and state.Frozen <= 0 and not state.HeartStopped then
		state.Daze = 0
		return true, "Defibbed"
	end
	state.Shocked = math.max(state.Shocked, 1.3)
	if state.Alive then
		addPain(state, 12)
	end
	return false, if state.Alive and state.Conscious then "Misuse" else "Shock"
end

local function medkit(state: State): (boolean, string)
	if not state.Alive or state.Zombie then
		return false, "Misuse"
	end
	Body.Patch(state)
	return true, "Treated"
end

local function dart(state: State): (boolean, string)
	if not state.Alive or state.Zombie then
		return false, "Misuse"
	end
	state.Mending = math.min(12, state.Mending + 6)
	return true, "Treated"
end

local function sleep(state: State): (boolean, string)
	if not state.Alive or state.Zombie then
		return false, "Misuse"
	end
	state.Daze = math.max(state.Daze, 18)
	return true, "Sleepy"
end

local treatments: { [string]: (State, string?) -> (boolean, string) } = {
	Bandage = bandage,
	Splint = splint,
	Adrenaline = adrenaline,
	Antidote = antidote,
	BurnGel = burnGel,
	StitchKit = stitch,
	Stitch = stitch,
	BloodBag = bloodBag,
	Prosthetic = prosthetic,
	Defibrillator = defib,
	Defib = defib,
	Medkit = medkit,
	MedicineDart = dart,
	Dart = dart,
	Sleep = sleep,
}

Body.Treatments = treatments

function Body.Treat(state: State, key: string, part: string?, now: number): (boolean, string)
	state.Clock = math.max(state.Clock, now)
	local treatment = treatments[key]
	if not treatment then
		return false, "Misuse"
	end
	if state.Zombie and key ~= "Defibrillator" and key ~= "Defib" then
		return false, "Misuse"
	end
	return treatment(state, part)
end

function Body.Sew(state: State, name: string): boolean
	local owner = state.Limbs[name]
	if not owner or not owner.Severed or owner.Prosthetic > 0 or not state.Alive then
		return false
	end
	if state.Clock - owner.LostAt > 180 then
		return false
	end
	owner.Severed, owner.Lost, owner.Sewn, owner.Health = false, "", 120, 40
	for _, item in state.Wounds do
		if item.Limb == name and item.Tissue == "Stump" then
			item.Bleed, item.Closed = item.Bleed * 0.03, true
		end
	end
	addPain(state, 15)
	return true
end

return table.freeze(Body)
