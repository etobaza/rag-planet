--!strict

local Config = require("../Config/Rescue")
local Body = require("../Sandbox/Body")

export type Patient = {
	Model: any,
	Trouble: number,
	Heart: boolean,
	Conscious: boolean,
	Oxygen: number,
	Blood: number,
}

local Triage = {}
local tune = Config.Dispatch

function Triage.Score(patient: Patient): number
	if patient.Trouble <= 0 then
		return 0
	end
	return patient.Trouble * 100
		+ (if patient.Heart then 60 else 0)
		+ (if patient.Conscious then 0 else 30)
		+ (100 - patient.Oxygen) * 0.4
		+ (100 - patient.Blood) * 0.3
end

function Triage.Order(list: { Patient }): { Patient }
	local ranked: { Patient } = {}
	local scores: { [Patient]: number } = {}
	for _, patient in list do
		local score = Triage.Score(patient)
		if score > 0 then
			scores[patient] = score
			table.insert(ranked, patient)
		end
	end
	table.sort(ranked, function(a: Patient, b: Patient): boolean
		return scores[a] > scores[b]
	end)
	return ranked
end

function Triage.Fleet(count: number, have: number, mine: number, total: number): number
	if count <= 0 then
		return 0
	end
	local want = math.ceil(count / tune.Patients)
	if count >= tune.Pileup then
		want = math.max(want, 2)
	end
	local room = math.min(tune.PerPlayer - mine, tune.Global - total)
	return math.clamp(want - have, 0, math.max(room, 0))
end

local limbParts = table.freeze({
	Head = "Head",
	Torso = "UpperTorso",
	LeftArm = "LeftLowerArm",
	RightArm = "RightLowerArm",
	LeftLeg = "LeftLowerLeg",
	RightLeg = "RightLowerLeg",
})

function Triage.Next(body: Body.State, dosed: boolean): (string?, string?, string)
	if not body.Alive then
		return if Body.Revivable(body) then "Defibrillator" else nil, nil, "Defib"
	elseif body.HeartStopped then
		return "Defibrillator", nil, "Defib"
	elseif body.Throat then
		return "Medkit", nil, "Treat"
	elseif body.Burning > 0 or body.Scald >= 8 then
		return "BurnGel", nil, "Treat"
	end
	local worst, bleed = nil, 0.3
	for _, wound in body.Wounds do
		if wound.Bleed >= bleed then
			worst, bleed = wound, wound.Bleed
		end
	end
	if worst then
		return "Bandage", worst.Part, "Bandage"
	end
	for _, name in Body.Limbs do
		local limb = body.Limbs[name]
		if limb.Broken and not limb.Splinted and not limb.Severed then
			return "Splint", limbParts[name], "Treat"
		end
	end
	if body.Poison >= 8 then
		return "Antidote", nil, "Treat"
	elseif body.Blood < 60 and body.BloodIn <= 0 then
		return "BloodBag", nil, "Treat"
	elseif not body.Conscious then
		return if dosed then nil else "Adrenaline", nil, "Kneel"
	elseif body.Pain >= 60 then
		return "Medkit", nil, "Treat"
	end
	return nil, nil, ""
end

function Triage.Group(points: { Vector3 }, radius: number): { { number } }
	local groups: { { number } } = {}
	local centres: { Vector3 } = {}
	for index, point in points do
		local placed = false
		for slot, centre in centres do
			local gap = (point - centre) * Vector3.new(1, 0, 1)
			if gap.Magnitude <= radius then
				table.insert(groups[slot], index)
				placed = true
				break
			end
		end
		if not placed then
			table.insert(centres, point)
			table.insert(groups, { index })
		end
	end
	return groups
end

return table.freeze(Triage)
