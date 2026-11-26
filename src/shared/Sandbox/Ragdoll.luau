--!strict

local Joints = require(script.Parent.Joints)

export type Joint = {
	Motor: Joints.Kind,
	Socket: BallSocketConstraint,
	Part0: BasePart,
	Part1: BasePart,
	C0: CFrame,
	C1: CFrame,
}

export type Rig = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Joints: { Joint },
	Limbs: { BasePart },
	Parts: { [string]: BasePart },
	Collides: { [BasePart]: boolean },
	Ragdolled: boolean,
}

local Ragdoll = {}

local limits: { [string]: { number } } = {
	Neck = { 40, -55, 55 },
	Waist = { 20, -35, 35 },
	LeftShoulder = { 95, -110, 110 },
	RightShoulder = { 95, -110, 110 },
	LeftElbow = { 6, -5, 140 },
	RightElbow = { 6, -5, 140 },
	LeftWrist = { 30, -45, 45 },
	RightWrist = { 30, -45, 45 },
	LeftHip = { 40, -30, 110 },
	RightHip = { 40, -30, 110 },
	LeftKnee = { 6, -140, 5 },
	RightKnee = { 6, -140, 5 },
	LeftAnkle = { 25, -35, 35 },
	RightAnkle = { 25, -35, 35 },
}

local function attachment(part: BasePart, name: string, offset: CFrame): Attachment
	local existing = part:FindFirstChild(name)
	if existing and existing:IsA("Attachment") then
		return existing
	end
	local made = Instance.new("Attachment")
	made.Name = name
	made.CFrame = offset
	made.Parent = part
	return made
end

local function socket(joint: Joints.Joint): BallSocketConstraint
	local name, part0, part1 = joint.Instance.Name, joint.Part0, joint.Part1
	local existing = part1:FindFirstChild("RagdollSocket") or part1:FindFirstChild(name .. "BallSocket")
	if existing and existing:IsA("BallSocketConstraint") then
		return existing
	end
	local limit = limits[name] or { 30, -30, 30 }
	local made = Instance.new("BallSocketConstraint")
	made.Name = "RagdollSocket"
	made.Attachment0 = attachment(part0, "Ragdoll" .. name .. "0", joint.C0)
	made.Attachment1 = attachment(part1, "Ragdoll" .. name .. "1", joint.C1)
	made.LimitsEnabled = true
	made.UpperAngle = limit[1]
	made.TwistLimitsEnabled = true
	made.TwistLowerAngle = limit[2]
	made.TwistUpperAngle = limit[3]
	made.MaxFrictionTorque = 4
	made.Restitution = 0
	made.Enabled = false
	made.Parent = part1
	local calm = Instance.new("NoCollisionConstraint")
	calm.Name = "RagdollCalm"
	calm.Part0, calm.Part1 = part0, part1
	calm.Parent = part1
	return made
end

function Ragdoll.Build(model: Model): Rig?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	local joints: { Joint } = {}
	local limbs: { BasePart } = {}
	local parts: { [string]: BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			parts[item.Name] = item
			if item ~= root then
				table.insert(limbs, item)
			end
		end
	end
	for _, item in model:GetDescendants() do
		if item.Name ~= "Root" then
			local joint = Joints.Of(item)
			if joint then
				table.insert(joints, {
					Motor = joint.Instance,
					Socket = socket(joint),
					Part0 = joint.Part0,
					Part1 = joint.Part1,
					C0 = joint.C0,
					C1 = joint.C1,
				})
			end
		end
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	local collides: { [BasePart]: boolean } = {}
	for _, part in parts do
		collides[part] = part.CanCollide
	end
	return {
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Joints = joints,
		Limbs = limbs,
		Parts = parts,
		Collides = collides,
		Ragdolled = false,
	}
end

function Ragdoll.Set(rig: Rig, on: boolean)
	if rig.Ragdolled == on then
		return
	end
	rig.Ragdolled = on
	rig.Humanoid.PlatformStand = on
	rig.Root.CanCollide = if on then false else rig.Collides[rig.Root] == true
	for _, joint in rig.Joints do
		if joint.Motor.Parent then
			joint.Socket.Enabled = on
			Joints.Enable(joint.Motor, not on)
		end
	end
	for _, limb in rig.Limbs do
		local holder = limb.Parent
		if holder and not holder:IsA("Accessory") then
			limb.CanCollide = if on then true else rig.Collides[limb] == true
		end
	end
end

function Ragdoll.Sever(rig: Rig, partName: string): (BasePart?, BasePart?, Vector3, Vector3)
	local part = rig.Parts[partName]
	if not part then
		return nil, nil, Vector3.zero, Vector3.zero
	end
	local parent: BasePart? = nil
	local inner, outer = Vector3.zero, Vector3.zero
	for index = #rig.Joints, 1, -1 do
		local joint = rig.Joints[index]
		if joint.Part1 == part then
			parent = joint.Part0
			inner, outer = joint.C0.Position, joint.C1.Position
			joint.Socket:Destroy()
			joint.Motor:Destroy()
			table.remove(rig.Joints, index)
		end
	end
	part.CanCollide = true
	return part, parent, outer, inner
end

function Ragdoll.Shove(model: Model, hit: BasePart?, impulse: Vector3)
	local parts: { BasePart } = {}
	local total = 0
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and not item.Anchored then
			table.insert(parts, item)
			total += item.Mass
		end
	end
	if total <= 0 then
		return
	end
	local spread = if hit then 0.75 else 1
	for _, part in parts do
		part:ApplyImpulse(impulse * (part.Mass / total) * spread)
	end
	if hit and not hit.Anchored then
		hit:ApplyImpulse(impulse * (1 - spread))
	end
end

function Ragdoll.Mass(model: Model): number
	local total = 0
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") then
			total += item.Mass
		end
	end
	return total
end

function Ragdoll.Torso(rig: Rig): BasePart
	return rig.Parts.UpperTorso or rig.Root
end

function Ragdoll.FaceUp(rig: Rig): boolean
	local torso = Ragdoll.Torso(rig)
	return torso.CFrame.LookVector.Y > 0
end

return Ragdoll
