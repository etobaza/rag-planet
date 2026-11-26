--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Joints = require(ReplicatedStorage.Sandbox.Joints)

local Pilot = {}
local neutral = CFrame.identity

local skeleton = {
	{ "Waist", "UpperTorso" },
	{ "Neck", "Head" },
	{ "LeftShoulder", "LeftUpperArm" },
	{ "LeftElbow", "LeftLowerArm" },
	{ "LeftWrist", "LeftHand" },
	{ "RightShoulder", "RightUpperArm" },
	{ "RightElbow", "RightLowerArm" },
	{ "RightWrist", "RightHand" },
	{ "LeftHip", "LeftUpperLeg" },
	{ "LeftKnee", "LeftLowerLeg" },
	{ "LeftAnkle", "LeftFoot" },
	{ "RightHip", "RightUpperLeg" },
	{ "RightKnee", "RightLowerLeg" },
	{ "RightAnkle", "RightFoot" },
}
local angles = {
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
local swing = { 0.25, 0.35, 1.15, 0.85, 0.35, 1.15, 0.85, 0.35, 0.82, 0.78, 0.36, 0.82, 0.78, 0.36 }
type Joint = { Motor: Joints.Joint, Angle: CFrame, Flight: CFrame, Swing: number }
export type Rig = {
	Model: Model,
	Root: BasePart,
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
	value.Name = "FlightTrail"
	value.Attachment0, value.Attachment1 = a, b
	value.Color = ColorSequence.new(Color3.fromRGB(144, 235, 248), Color3.fromRGB(225, 223, 199))
	value.Transparency = NumberSequence.new(0.32, 1)
	value.Lifetime, value.LightEmission, value.Enabled = 0.27, 0.8, false
	value.Parent = hand
	return value
end

function Pilot.Bind(model: Model): Rig?
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local rig: Rig = { Model = model, Root = root, Joints = {}, Trails = {}, Spin = 0, Roll = neutral }
	for index, spec in skeleton do
		local motor = Joints.Find(model, spec[2], spec[1])
		if motor then
			local angle = angles[index]
			table.insert(rig.Joints, {
				Motor = motor,
				Angle = neutral,
				Flight = CFrame.Angles(angle.X, angle.Y, angle.Z),
				Swing = swing[index],
			})
		end
	end
	for _, name in { "LeftHand", "RightHand" } do
		local hand = model:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then
			table.insert(rig.Trails, trail(hand))
		end
	end
	return rig
end

function Pilot.Copy(character: Model, parent: Instance): Rig?
	character.Archivable = true
	local model = character:Clone()
	character.Archivable = false
	if not model then
		return nil
	end
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") or item:IsA("Trail") or item:IsA("ForceField") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
			item.Anchored = item.Name == "HumanoidRootPart"
		elseif item:IsA("Humanoid") then
			item.EvaluateStateMachine = false
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	local rig = Pilot.Bind(model)
	if not rig then
		model:Destroy()
		return nil
	end
	model.Parent = parent
	return rig
end

function Pilot.Update(rig: Rig, frame: CFrame, tumble: number, speed: number, dt: number)
	local loose = tumble > 0
	local blend = 1 - math.exp(-dt * 12)
	local extended = math.clamp(speed / 55, 0, 1)
	if loose then
		rig.Spin = (rig.Spin + dt * (3.4 + 1.6 * extended)) % (math.pi * 20)
	else
		rig.Spin = 0
	end
	local t = rig.Spin
	local roll = if loose then CFrame.Angles(t, 0.26 * math.sin(t), t * 0.6) else neutral
	rig.Roll = rig.Roll:Lerp(roll, blend)
	rig.Root.CFrame = frame * rig.Roll
	for index, joint in rig.Joints do
		local amplitude = joint.Swing
		local goal = if loose
			then CFrame.Angles(
				math.sin(t * 1.8 + index) * amplitude,
				math.sin(t + index) * amplitude * 0.32,
				math.cos(t * 1.4 + index) * amplitude * 0.58
			)
			else neutral:Lerp(joint.Flight, extended)
		joint.Angle = joint.Angle:Lerp(goal, blend)
		Joints.Set(joint.Motor, joint.Angle)
	end
	for _, plume in rig.Trails do
		plume.Enabled = speed > 75
	end
end

function Pilot.Rest(rig: Rig)
	rig.Spin, rig.Roll = 0, neutral
	for _, joint in rig.Joints do
		joint.Angle = neutral
		Joints.Set(joint.Motor, neutral)
	end
	for _, plume in rig.Trails do
		plume.Enabled = false
	end
end

return Pilot
