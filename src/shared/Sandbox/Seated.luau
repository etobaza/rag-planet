--!strict

type Bone = { Part: string, Parent: string, Joint: string, Bend: number }

local Seated = {}
local bones: { Bone } = {
	{ Part = "UpperTorso", Parent = "LowerTorso", Joint = "Waist", Bend = 0 },
	{ Part = "Head", Parent = "UpperTorso", Joint = "Neck", Bend = 0 },
	{ Part = "LeftUpperLeg", Parent = "LowerTorso", Joint = "LeftHip", Bend = 1.45 },
	{ Part = "LeftLowerLeg", Parent = "LeftUpperLeg", Joint = "LeftKnee", Bend = -1.2 },
	{ Part = "LeftFoot", Parent = "LeftLowerLeg", Joint = "LeftAnkle", Bend = 0 },
	{ Part = "RightUpperLeg", Parent = "LowerTorso", Joint = "RightHip", Bend = 1.45 },
	{ Part = "RightLowerLeg", Parent = "RightUpperLeg", Joint = "RightKnee", Bend = -1.2 },
	{ Part = "RightFoot", Parent = "RightLowerLeg", Joint = "RightAnkle", Bend = 0 },
	{ Part = "LeftUpperArm", Parent = "UpperTorso", Joint = "LeftShoulder", Bend = 1.05 },
	{ Part = "LeftLowerArm", Parent = "LeftUpperArm", Joint = "LeftElbow", Bend = 0.35 },
	{ Part = "LeftHand", Parent = "LeftLowerArm", Joint = "LeftWrist", Bend = 0 },
	{ Part = "RightUpperArm", Parent = "UpperTorso", Joint = "RightShoulder", Bend = 1.05 },
	{ Part = "RightLowerArm", Parent = "RightUpperArm", Joint = "RightElbow", Bend = 0.35 },
	{ Part = "RightHand", Parent = "RightLowerArm", Joint = "RightWrist", Bend = 0 },
}

Seated.Legs = table.freeze({
	LowerTorso = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
})

local function socket(part: Instance, name: string): CFrame?
	local found = part:FindFirstChild(name .. "RigAttachment")
	return if found and found:IsA("Attachment") then found.CFrame else nil
end

function Seated.Frames(dummy: Model, hips: CFrame): { [string]: CFrame }
	local frames: { [string]: CFrame } = { LowerTorso = hips }
	for _, bone in bones do
		local part, parent = dummy:FindFirstChild(bone.Part), dummy:FindFirstChild(bone.Parent)
		local base = frames[bone.Parent]
		local from = if parent then socket(parent, bone.Joint) else nil
		local to = if part then socket(part, bone.Joint) else nil
		if base and from and to then
			frames[bone.Part] = base * from * CFrame.Angles(bone.Bend, 0, 0) * to:Inverse()
		end
	end
	return frames
end

return Seated
