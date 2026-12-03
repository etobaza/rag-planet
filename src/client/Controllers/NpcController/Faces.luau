--!strict

export type Preset = {
	Speed: number,
	Blink: { number }?,
	Tremble: number,
	Wander: number,
	Pose: { [string]: number },
}

export type Info = {
	Alive: boolean,
	Awake: boolean,
	Mode: string,
	State: string,
	Pose: string,
	Line: string,
	Pain: number,
	Blood: number,
	Oxygen: number,
	Hit: boolean,
	RightHit: boolean,
	Restrained: boolean,
	Zombie: boolean,
	Frozen: boolean,
	Burning: boolean,
	Shocked: boolean,
	Poison: boolean,
}

local Faces = {}

local sides: { [string]: boolean } = {
	BrowLowerer = true,
	CheekPuff = true,
	CheekRaiser = true,
	Dimpler = true,
	EyeClosed = true,
	EyeUpperLidRaiser = true,
	InnerBrowRaiser = true,
	LipCornerDown = true,
	LipCornerPuller = true,
	LipStretcher = true,
	LowerLipDepressor = true,
	NoseWrinkler = true,
	OuterBrowRaiser = true,
	UpperLipRaiser = true,
}

local function preset(
	speed: number,
	blink: { number }?,
	tremble: number,
	wander: number,
	pose: { [string]: number }
): Preset
	local full: { [string]: number } = {}
	for channel, weight in pose do
		if sides[channel] then
			full["Left" .. channel] = weight
			full["Right" .. channel] = weight
		else
			full[channel] = weight
		end
	end
	return table.freeze({
		Speed = speed,
		Blink = blink,
		Tremble = tremble,
		Wander = wander,
		Pose = table.freeze(full),
	})
end

local normal = { 2.5, 6 }

local function wince(left: number, right: number): Preset
	return preset(22, nil, 0, 0, {
		LeftEyeClosed = left,
		RightEyeClosed = right,
		NoseWrinkler = 0.8,
		LipStretcher = 0.5,
		BrowLowerer = 0.9,
	})
end

Faces.Presets = table.freeze({
	Calm = preset(6, normal, 0, 0, {}),
	Warm = preset(6, normal, 0, 0, { LipCornerPuller = 0.36, CheekRaiser = 0.22, InnerBrowRaiser = 0.12 }),
	Relief = preset(5, normal, 0, 0, { EyeClosed = 0.25, InnerBrowRaiser = 0.25, LipCornerPuller = 0.28 }),
	Gasp = preset(
		12,
		{ 3, 6 },
		0,
		0,
		{ JawDrop = 0.46, Funneler = 0.54, EyeUpperLidRaiser = 0.62, InnerBrowRaiser = 0.72 }
	),
	Happy = preset(7, normal, 0, 0, { LipCornerPuller = 0.7, CheekRaiser = 0.5, Dimpler = 0.2 }),
	Laugh = preset(
		9,
		{ 3, 6 },
		0,
		0,
		{ JawDrop = 0.55, LipCornerPuller = 0.9, CheekRaiser = 0.8, EyeClosed = 0.5 }
	),
	Curious = preset(
		6,
		normal,
		0,
		0,
		{ LeftOuterBrowRaiser = 0.75, InnerBrowRaiser = 0.3, RightBrowLowerer = 0.2 }
	),
	Wary = preset(6, { 3, 7 }, 0, 0, { BrowLowerer = 0.5, EyeClosed = 0.25, LipPresser = 0.4 }),
	Concern = preset(6, normal, 0, 0, { InnerBrowRaiser = 0.8, LipCornerDown = 0.3 }),
	Angry = preset(10, { 4, 8 }, 0, 0, {
		BrowLowerer = 1,
		Corrugator = 1,
		NoseWrinkler = 0.5,
		LipPresser = 0.6,
		UpperLipRaiser = 0.25,
	}),
	Effort = preset(12, { 3, 6 }, 0.03, 0, {
		BrowLowerer = 0.7,
		EyeClosed = 0.45,
		LipStretcher = 0.6,
		JawDrop = 0.15,
		NoseWrinkler = 0.4,
		ChinRaiser = 0.5,
	}),
	Ache = preset(
		6,
		normal,
		0,
		0,
		{ BrowLowerer = 0.4, InnerBrowRaiser = 0.4, LipCornerDown = 0.3, EyeClosed = 0.15 }
	),
	Pain = preset(12, { 2, 4 }, 0.04, 0, {
		BrowLowerer = 0.8,
		Corrugator = 0.8,
		EyeClosed = 0.6,
		NoseWrinkler = 0.6,
		LipStretcher = 0.7,
		JawDrop = 0.3,
		UpperLipRaiser = 0.4,
	}),
	Agony = preset(14, nil, 0.1, 0, {
		BrowLowerer = 1,
		Corrugator = 1,
		EyeClosed = 0.9,
		NoseWrinkler = 0.9,
		LipStretcher = 0.9,
		JawDrop = 0.8,
		UpperLipRaiser = 0.7,
	}),
	Wince = wince(1, 0.8),
	WinceRight = wince(0.8, 1),
	Scared = preset(12, { 4, 8 }, 0.05, 0, {
		InnerBrowRaiser = 1,
		OuterBrowRaiser = 0.5,
		EyeUpperLidRaiser = 0.8,
		LipStretcher = 0.5,
		JawDrop = 0.3,
	}),
	Terror = preset(16, { 5, 9 }, 0.12, 0, {
		InnerBrowRaiser = 1,
		OuterBrowRaiser = 1,
		EyeUpperLidRaiser = 1,
		JawDrop = 0.9,
		LipStretcher = 0.8,
	}),
	Shock = preset(18, { 4, 8 }, 0, 0, {
		OuterBrowRaiser = 1,
		InnerBrowRaiser = 0.8,
		EyeUpperLidRaiser = 1,
		JawDrop = 0.6,
		Funneler = 0.3,
	}),
	Sad = preset(
		5,
		normal,
		0,
		0,
		{ InnerBrowRaiser = 0.9, LipCornerDown = 0.8, ChinRaiser = 0.5, EyeClosed = 0.2 }
	),
	Sick = preset(5, { 2, 4 }, 0, 0.3, {
		EyeClosed = 0.4,
		LipCornerDown = 0.5,
		CheekPuff = 0.4,
		InnerBrowRaiser = 0.5,
		LipsTogether = 0.5,
	}),
	Cold = preset(
		6,
		normal,
		0.1,
		0,
		{ EyeClosed = 0.3, LipPresser = 0.7, BrowLowerer = 0.4, ChinRaiser = 0.6 }
	),
	Drowsy = preset(4, { 1.5, 3 }, 0, 0.3, { EyeClosed = 0.65, JawDrop = 0.1, InnerBrowRaiser = 0.2 }),
	Dazed = preset(5, { 2, 4 }, 0, 1, { EyeClosed = 0.35, JawDrop = 0.3, OuterBrowRaiser = 0.3 }),
	Yawn = preset(5, nil, 0, 0, { JawDrop = 1, EyeClosed = 0.9, InnerBrowRaiser = 0.5, Funneler = 0.3 }),
	Unconscious = preset(5, nil, 0, 0, { EyeClosed = 1, JawDrop = 0.15 }),
	Dead = preset(5, nil, 0, 0, { EyeClosed = 1, JawDrop = 0.35, LipCornerDown = 0.2 }),
	Zombie = preset(4, { 6, 12 }, 0.03, 0.6, {
		EyeUpperLidRaiser = 0.5,
		JawDrop = 0.6,
		LowerLipDepressor = 0.7,
		BrowLowerer = 0.5,
		MouthLeft = 0.3,
	}),
	Frozen = preset(40, nil, 0, 0, { EyeUpperLidRaiser = 0.7, JawDrop = 0.4, InnerBrowRaiser = 0.6 }),
	RestCheery = preset(6, normal, 0, 0, { LipCornerPuller = 0.45, CheekRaiser = 0.3, Dimpler = 0.15 }),
	RestStern = preset(6, normal, 0, 0, { BrowLowerer = 0.45, LipPresser = 0.4, LipCornerDown = 0.15 }),
	RestSleepy = preset(5, { 1.5, 3.5 }, 0, 0.2, { EyeClosed = 0.45, InnerBrowRaiser = 0.15 }),
	RestWide = preset(
		6,
		{ 4, 8 },
		0,
		0.4,
		{ EyeUpperLidRaiser = 0.5, InnerBrowRaiser = 0.35, OuterBrowRaiser = 0.3 }
	),
})

Faces.Rests = table.freeze({
	Cheery = "RestCheery",
	Stern = "RestStern",
	Sleepy = "RestSleepy",
	["Wide-eyed"] = "RestWide",
}) :: { [string]: string }

local tones: { [string]: string } = {
	Hurt = "Pain",
	Alarm = "Scared",
	Sad = "Sad",
	Angry = "Angry",
	Cold = "Cold",
	Zombie = "Zombie",
	Party = "Happy",
}

local lines: { [string]: string } = {
	GreetWarm = "Warm",
	GreetWary = "Wary",
	Thanks = "Warm",
	Curious = "Curious",
	Relief = "Relief",
	Revived = "Relief",
	Startle = "Shock",
	Shock = "Shock",
	Wow = "Shock",
	Agony = "Agony",
	Dizzy = "Dazed",
	Sick = "Sick",
	Poisoned = "Sick",
	Infected = "Sick",
	Winded = "Gasp",
	Choke = "Gasp",
	Drown = "Gasp",
	Yawn = "Yawn",
	Sleepy = "Drowsy",
	Laugh = "Laugh",
}

function Faces.Line(mood: string, tone: string): string
	return lines[mood] or tones[tone] or ""
end

local states: { [string]: string } = {
	Dazed = "Dazed",
	SwimStruggle = "Gasp",
	Drowning = "Gasp",
	GetUp = "Effort",
	Mourn = "Sad",
}

local modes: { [string]: string } = {
	Flee = "Scared",
	Chase = "Angry",
	Alert = "Wary",
	Watch = "Curious",
	Help = "Concern",
	Stuck = "Effort",
	Crawl = "Effort",
}

local poses: { [string]: string } = {
	Laugh = "Laugh",
	Cheer = "Happy",
	Clap = "Happy",
	Dance = "Happy",
	Dance2 = "Happy",
	Dance3 = "Happy",
	Wave = "Happy",
	Yawn = "Yawn",
	Cry = "Sad",
	Mourn = "Sad",
	Beg = "Scared",
	HandsUp = "Scared",
	Cower = "Terror",
	Scream = "Terror",
	Struggle = "Effort",
	Shiver = "Cold",
	Gag = "Sick",
	Flail = "Terror",
	Writhe = "Agony",
	FireRoll = "Terror",
	Shake = "Agony",
	SwimStruggle = "Gasp",
	Drown = "Gasp",
	HoldHead = "Dazed",
	HoldGut = "Pain",
	HoldChest = "Pain",
}

local function hurting(pain: number): string?
	return if pain >= 70 then "Agony" elseif pain >= 30 then "Pain" else nil
end

function Faces.Pick(info: Info): string
	if not info.Alive then
		return "Dead"
	elseif info.Frozen then
		return "Frozen"
	elseif not info.Awake then
		return "Unconscious"
	elseif info.Zombie then
		return "Zombie"
	elseif info.Hit then
		return if info.RightHit then "WinceRight" else "Wince"
	elseif info.Burning then
		return "Terror"
	elseif info.Shocked then
		return "Agony"
	end
	if info.Mode == "Held" then
		return "Scared"
	elseif info.Mode == "Down" and info.Pose ~= "Writhe" then
		return hurting(info.Pain) or "Ache"
	end
	local expression = poses[info.Pose] or states[info.State] or modes[info.Mode] or info.Line
	if info.Restrained and (expression == "Happy" or expression == "Laugh" or expression == "Warm") then
		return "Wary"
	elseif expression ~= "" then
		return expression
	end
	local pained = hurting(info.Pain)
	if pained then
		return pained
	elseif info.Poison then
		return "Sick"
	elseif info.Blood < 60 or info.Oxygen < 45 then
		return "Drowsy"
	elseif info.Mode == "Hurt" or info.Pain > 0 then
		return "Ache"
	end
	return "Calm"
end

return table.freeze(Faces)
