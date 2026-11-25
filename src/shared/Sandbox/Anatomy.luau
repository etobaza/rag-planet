--!strict

export type Tissue = {
	Name: string,
	Kind: string,
	X: number,
	Y: number,
	Z: number,
	Radius: number,
	Bleed: { number },
	Pain: number,
	Stop: number,
}

export type Segment = {
	Name: string,
	Limb: string,
	Reaction: string,
	Bone: number,
	Sever: number,
	Studs: number,
	Tissues: { Tissue },
}

export type Touch = {
	Tissue: Tissue,
	Depth: number,
}

local Anatomy = {}

local function tissue(
	name: string,
	kind: string,
	x: number,
	y: number,
	z: number,
	radius: number,
	low: number,
	high: number,
	pain: number,
	stop: number
): Tissue
	return table.freeze({
		Name = name,
		Kind = kind,
		X = x,
		Y = y,
		Z = z,
		Radius = radius,
		Bleed = table.freeze({ low, high }),
		Pain = pain,
		Stop = stop,
	})
end

local head = {
	tissue("Brain", "Brain", 0, 0.3, 0.05, 0.42, 0.5, 0.5, 100, 2),
	tissue("Skull", "Skull", 0, 0.62, 0.1, 0.4, 0.3, 0.5, 40, 6),
	tissue("Face", "Face", 0, 0.05, -0.75, 0.35, 0.3, 0.6, 30, 0),
	tissue("LeftEye", "Eye", -0.3, 0.2, -0.78, 0.18, 0.3, 0.5, 50, 0.5),
	tissue("RightEye", "Eye", 0.3, 0.2, -0.78, 0.18, 0.3, 0.5, 50, 0.5),
	tissue("Jaw", "Jaw", 0, -0.45, -0.55, 0.32, 0.5, 0.9, 40, 3),
	tissue("Throat", "Throat", 0, -0.82, -0.3, 0.3, 1.2, 1.8, 40, 0.5),
	tissue("NeckSpine", "SpineUpper", 0, -0.82, 0.45, 0.28, 0.2, 0.4, 30, 14),
	tissue("LeftCarotid", "Vessel", -0.4, -0.8, -0.1, 0.16, 8, 12, 40, 0.5),
	tissue("RightCarotid", "Vessel", 0.4, -0.8, -0.1, 0.16, 8, 12, 40, 0.5),
}

local chest = {
	tissue("Heart", "Heart", -0.22, 0.15, -0.15, 0.27, 1.5, 2.5, 60, 2),
	tissue("LeftLung", "LungLeft", -0.5, 0.25, 0, 0.34, 1, 1.5, 30, 1),
	tissue("RightLung", "LungRight", 0.48, 0.25, 0, 0.36, 1, 1.5, 30, 1),
	tissue("Aorta", "Vessel", -0.05, 0.45, 0.15, 0.14, 14, 20, 50, 0.5),
	tissue("VenaCava", "Vessel", 0.12, 0.05, 0.15, 0.13, 7, 11, 40, 0.5),
	tissue("LeftSubclavian", "Vessel", -0.55, 0.72, -0.1, 0.13, 5, 8, 35, 0.5),
	tissue("RightSubclavian", "Vessel", 0.55, 0.72, -0.1, 0.13, 5, 8, 35, 0.5),
	tissue("UpperSpine", "SpineUpper", 0, 0.2, 0.75, 0.22, 0.2, 0.4, 30, 14),
	tissue("FrontRibs", "Ribs", 0, 0.2, -0.82, 0.32, 0.2, 0.5, 20, 4),
	tissue("BackRibs", "Ribs", 0, 0.35, 0.72, 0.3, 0.2, 0.5, 20, 4),
	tissue("Collarbones", "Ribs", 0, 0.85, -0.3, 0.3, 0.2, 0.4, 25, 4),
	tissue("LeftShoulder", "Joint", -0.85, 0.75, 0, 0.22, 0.2, 0.5, 25, 5),
	tissue("RightShoulder", "Joint", 0.85, 0.75, 0, 0.22, 0.2, 0.5, 25, 5),
	tissue("Liver", "Organ", 0.45, -0.6, -0.2, 0.3, 2, 4, 35, 1.5),
	tissue("Stomach", "Organ", -0.35, -0.55, -0.3, 0.28, 2, 3, 30, 1),
}

local belly = {
	tissue("Gut", "Organ", 0, 0.1, -0.4, 0.4, 2, 3, 30, 1),
	tissue("LeftKidney", "Organ", -0.45, 0.3, 0.45, 0.22, 2, 4, 35, 1.5),
	tissue("RightKidney", "Organ", 0.45, 0.3, 0.45, 0.22, 2, 4, 35, 1.5),
	tissue("LowerSpine", "SpineLower", 0, 0.2, 0.75, 0.22, 0.2, 0.4, 30, 14),
	tissue("Pelvis", "Pelvis", 0, -0.4, 0.2, 0.45, 0.2, 0.5, 30, 8),
	tissue("LowAorta", "Vessel", -0.05, 0.4, 0.2, 0.14, 14, 20, 50, 0.5),
	tissue("LowVenaCava", "Vessel", 0.12, 0.3, 0.2, 0.13, 7, 11, 40, 0.5),
	tissue("LeftFlank", "Flesh", -0.8, 0, 0, 0.25, 0.5, 0.7, 12, 0),
	tissue("RightFlank", "Flesh", 0.8, 0, 0, 0.25, 0.5, 0.7, 12, 0),
}

local function limb(bone: string, artery: string?, joint: string?): { Tissue }
	local list = { tissue(bone, "Bone", 0, 0, 0, 0.38, 0.2, 0.5, 20, 3) }
	if artery then
		table.insert(list, tissue(artery, "Artery", -0.45, 0.05, 0.1, 0.2, 1.5, 2.5, 10, 0.5))
	end
	if joint then
		table.insert(list, tissue(joint, "Joint", 0, -0.82, 0, 0.26, 0.2, 0.5, 30, 5))
	end
	return list
end

local function femoral(): { Tissue }
	return {
		tissue("Femur", "Bone", 0, 0, 0, 0.4, 0.2, 0.5, 25, 4),
		tissue("Femoral", "Vessel", -0.45, 0.25, -0.1, 0.2, 7, 11, 40, 0.5),
		tissue("Knee", "Joint", 0, -0.85, -0.1, 0.27, 0.2, 0.5, 30, 5),
	}
end

local function define(
	name: string,
	group: string,
	reaction: string,
	bone: number,
	sever: number,
	studs: number,
	tissues: { Tissue }
): Segment
	return table.freeze({
		Name = name,
		Limb = group,
		Reaction = reaction,
		Bone = bone,
		Sever = sever,
		Studs = studs,
		Tissues = table.freeze(tissues),
	})
end

local function sided(side: string, group: string)
	return {
		[side .. "UpperArm"] = define(
			side .. "UpperArm",
			group .. "Arm",
			"Arm",
			30,
			26,
			0.55,
			limb("Humerus", "ArmArtery", "Elbow")
		),
		[side .. "LowerArm"] = define(
			side .. "LowerArm",
			group .. "Arm",
			"Arm",
			30,
			24,
			0.5,
			limb("Forearm", "ArmArtery", nil)
		),
		[side .. "Hand"] = define(
			side .. "Hand",
			group .. "Arm",
			"Hand",
			16,
			18,
			0.35,
			limb("HandBones", nil, nil)
		),
		[side .. "UpperLeg"] = define(side .. "UpperLeg", group .. "Leg", "Thigh", 34, 33, 0.6, femoral()),
		[side .. "LowerLeg"] = define(
			side .. "LowerLeg",
			group .. "Leg",
			"Shin",
			34,
			30,
			0.55,
			limb("Shin", nil, nil)
		),
		[side .. "Foot"] = define(
			side .. "Foot",
			group .. "Leg",
			"Foot",
			16,
			22,
			0.35,
			limb("FootBones", nil, nil)
		),
	}
end

local segments: { [string]: Segment } = {
	Head = define("Head", "Head", "Head", 14, 30, 0.6, head),
	UpperTorso = define("UpperTorso", "Torso", "Chest", 34, 78, 0.8, chest),
	LowerTorso = define("LowerTorso", "Torso", "Belly", 45, 67, 0.5, belly),
}
for name, value in sided("Left", "Left") do
	segments[name] = value
end
for name, value in sided("Right", "Right") do
	segments[name] = value
end
segments.HumanoidRootPart = segments.UpperTorso

Anatomy.Segments = table.freeze(segments)
Anatomy.Roots = table.freeze({
	Head = "Head",
	LeftArm = "LeftUpperArm",
	RightArm = "RightUpperArm",
	LeftLeg = "LeftUpperLeg",
	RightLeg = "RightUpperLeg",
	Torso = "UpperTorso",
})
Anatomy.Hollow = table.freeze({ Flesh = true, Vessel = true, Artery = true })
Anatomy.Bony =
	table.freeze({ Bone = true, Joint = true, Ribs = true, Pelvis = true, Skull = true, Jaw = true })
Anatomy.Items =
	table.freeze({ Dart = 0.05, Star = 0.12, Knife = 0.15, Nail = 0.35, Arrow = 0.4, Spear = 0.3 })

function Anatomy.Get(part: string): Segment?
	return segments[part]
end

local function mirrored(segment: Segment): boolean
	return string.sub(segment.Name, 1, 4) == "Left"
end

local function inside(t: Tissue, x: number, y: number, z: number, flip: number): boolean
	local dx, dy, dz = x - t.X * flip, y - t.Y, z - t.Z
	return dx * dx + dy * dy + dz * dz <= t.Radius * t.Radius
end

function Anatomy.Path(
	segment: Segment,
	x: number,
	y: number,
	z: number,
	dx: number,
	dy: number,
	dz: number,
	budget: number
): ({ Touch }, number, boolean)
	local touched: { Touch } = {}
	local seen: { [Tissue]: boolean } = {}
	local flip = if mirrored(segment) and segment.Limb ~= "Torso" and segment.Limb ~= "Head" then -1 else 1
	local length = math.sqrt(dx * dx + dy * dy + dz * dz)
	if length < 1e-4 then
		dx, dy, dz, length = 0, 0, 1, 1
	end
	dx, dy, dz = dx / length, dy / length, dz / length
	local step = 0.25
	local px, py, pz = math.clamp(x, -1, 1), math.clamp(y, -1, 1), math.clamp(z, -1, 1)
	local depth = 0
	local left = budget
	for _ = 1, 16 do
		for _, t in segment.Tissues do
			if not seen[t] and inside(t, px, py, pz, flip) then
				seen[t] = true
				table.insert(touched, { Tissue = t, Depth = depth })
				left -= t.Stop
			end
		end
		left -= 6 * step * segment.Studs
		if left <= 0 then
			return touched, depth, false
		end
		px += dx * step
		py += dy * step
		pz += dz * step
		depth += step
		if math.abs(px) > 1.05 or math.abs(py) > 1.05 or math.abs(pz) > 1.05 then
			return touched, depth, true
		end
	end
	return touched, depth, true
end

function Anatomy.Nearest(segment: Segment, x: number, y: number, z: number): Tissue?
	local flip = if mirrored(segment) and segment.Limb ~= "Torso" and segment.Limb ~= "Head" then -1 else 1
	local best: Tissue? = nil
	local gap = math.huge
	for _, t in segment.Tissues do
		local dx, dy, dz = x - t.X * flip, y - t.Y, z - t.Z
		local distance = math.sqrt(dx * dx + dy * dy + dz * dz) - t.Radius
		if distance < gap then
			best, gap = t, distance
		end
	end
	return if gap < 0.35 then best else nil
end

return table.freeze(Anatomy)
