--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Pilot = {}
local neutral = CFrame.identity

local skeleton = {
	{ "Root", "HumanoidRootPart", "LowerTorso" },
	{ "Waist", "LowerTorso", "UpperTorso" },
	{ "Neck", "UpperTorso", "Head" },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm" },
	{ "LeftElbow", "LeftUpperArm", "LeftLowerArm" },
	{ "LeftWrist", "LeftLowerArm", "LeftHand" },
	{ "RightShoulder", "UpperTorso", "RightUpperArm" },
	{ "RightElbow", "RightUpperArm", "RightLowerArm" },
	{ "RightWrist", "RightLowerArm", "RightHand" },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg" },
	{ "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" },
	{ "LeftAnkle", "LeftLowerLeg", "LeftFoot" },
	{ "RightHip", "LowerTorso", "RightUpperLeg" },
	{ "RightKnee", "RightUpperLeg", "RightLowerLeg" },
	{ "RightAnkle", "RightLowerLeg", "RightFoot" },
}
local angles = {
	Vector3.zero,
	Vector3.new(-0.08, 0.05, 0),
	Vector3.new(0.65, -0.04, 0),
	Vector3.new(-0.22, 0, -0.15),
	Vector3.new(0.25, 0, 0),
	Vector3.zero,
	Vector3.new(2.75, 0.08, 0.12),
	Vector3.new(0.12, 0, 0),
	Vector3.zero,
	Vector3.new(-0.18, 0, -0.06),
	Vector3.new(-0.22, 0, 0),
	Vector3.new(-0.15, 0, 0),
	Vector3.new(0.1, 0, 0.05),
	Vector3.new(-0.08, 0, 0),
	Vector3.new(-0.12, 0, 0),
}
local swing = { 0, 0.25, 0.35, 1.15, 0.85, 0.35, 1.15, 0.85, 0.35, 0.82, 0.78, 0.36, 0.82, 0.78, 0.36 }
type Joint = { Parent: number, From: CFrame, To: CFrame, Angle: CFrame, Flight: CFrame }
export type Rig = {
	Model: Model,
	Parts: { BasePart },
	Frames: { CFrame },
	Joints: { Joint },
	Trails: { Trail },
	Spin: number,
	Roll: CFrame,
}

local function trail(hand: BasePart): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(-0.18, -0.15, 0), Vector3.new(0.18, -0.15, 0)
	a.Parent, b.Parent = hand, hand
	local value = Instance.new("Trail")
	value.Attachment0, value.Attachment1 = a, b
	value.Color = ColorSequence.new(Color3.fromRGB(144, 235, 248), Color3.fromRGB(225, 223, 199))
	value.Transparency = NumberSequence.new(0.32, 1)
	value.Lifetime, value.LightEmission, value.Enabled = 0.27, 0.8, false
	value.Parent = hand
	return value
end

local function assemble(rig: Rig): boolean
	local template = ReplicatedStorage:FindFirstChild("FlightRig")
	if not template or not template:IsA("Model") then
		return false
	end
	for _, spec in skeleton do
		local a, b = template:FindFirstChild(spec[2]), template:FindFirstChild(spec[3])
		local name = spec[1] .. "RigAttachment"
		if not a or not b or not a:FindFirstChild(name) or not b:FindFirstChild(name) then
			return false
		end
	end
	local body = template:Clone()
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	local indices = { HumanoidRootPart = 1 } :: { [string]: number }
	rig.Parts[1] = root
	for i, spec in skeleton do
		local child = body:FindFirstChild(spec[3]) :: BasePart
		local parentIndex = indices[spec[2]]
		local name = spec[1] .. "RigAttachment"
		local from = rig.Parts[parentIndex]:FindFirstChild(name) :: Attachment
		local to = child:FindFirstChild(name) :: Attachment
		local angle = angles[i]
		rig.Joints[i] = {
			Parent = parentIndex,
			From = from.CFrame,
			To = to.CFrame:Inverse(),
			Angle = CFrame.identity,
			Flight = CFrame.Angles(angle.X, angle.Y, angle.Z),
		}
		rig.Parts[i + 1], indices[spec[3]] = child, i + 1
	end
	for _, hand in { "LeftHand", "RightHand" } do
		table.insert(rig.Trails, trail(body:FindFirstChild(hand) :: BasePart))
	end
	body.Name = "Rig"
	body.Parent = rig.Model
	return true
end

function Pilot.Create(parent: Instance): Rig
	local model = Instance.new("Model")
	model.Name = "FlightSuit"
	model.Parent = parent
	return {
		Model = model,
		Parts = {},
		Frames = {},
		Joints = {},
		Trails = {},
		Spin = 0,
		Roll = CFrame.identity,
	}
end

function Pilot.Update(rig: Rig, frame: CFrame, tumble: number, speed: number, dt: number)
	if #rig.Parts == 0 and not assemble(rig) then
		return
	end
	local loose = tumble > 0
	local blend = 1 - math.exp(-dt * 12)
	local extended = math.clamp(speed / 55, 0, 1)
	if loose then
		rig.Spin = (rig.Spin + dt * (3.4 + 1.6 * extended)) % (math.pi * 20)
	else
		rig.Spin = 0
	end
	local t = rig.Spin
	local roll = if loose then CFrame.Angles(t, 0.26 * math.sin(t), t * 0.6) else CFrame.identity
	rig.Roll = rig.Roll:Lerp(roll, blend)
	rig.Frames[1] = frame * rig.Roll
	for i, joint in rig.Joints do
		local amplitude = swing[i]
		local goal = if loose
			then CFrame.Angles(
				math.sin(t * 1.8 + i) * amplitude,
				math.sin(t + i) * amplitude * 0.32,
				math.cos(t * 1.4 + i) * amplitude * 0.58
			)
			else neutral:Lerp(joint.Flight, extended)
		joint.Angle = joint.Angle:Lerp(goal, blend)
		rig.Frames[i + 1] = rig.Frames[joint.Parent] * joint.From * joint.Angle * joint.To
	end
	workspace:BulkMoveTo(rig.Parts, rig.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, plume in rig.Trails do
		plume.Enabled = speed > 75
	end
end

return Pilot
