--!strict

local PhysicsService = game:GetService("PhysicsService")
local Joints = require(script.Parent.Joints)

export type Joint = {
	Motor: Joints.Kind,
	Socket: BallSocketConstraint,
	Part0: BasePart,
	Part1: BasePart,
	C0: CFrame,
	C1: CFrame,
	Class: string,
	Weak: number,
	Detached: boolean?,
}

export type Rig = {
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Joints: { Joint },
	Limbs: { BasePart },
	Parts: { [string]: BasePart },
	Collides: { [BasePart]: boolean },
	Groups: { [BasePart]: string },
	Loose: { [BasePart]: string },
	LooseParts: Folder?,
	Group: string?,
	Riding: string?,
	Ragdolled: boolean,
	Tone: number,
	Legs: number,
}

local Ragdoll = {
	DownGroup = "SandboxDown",
	WalkGroup = "SandboxWalk",
	LooseGroup = "SandboxLoose",
	CrawlGroup = "SandboxCrawl",
	HitGroup = "SandboxHit",
	TorqueScale = 0.2,
	RiseOffset = 1.1,
	BuckleKnee = 38,
	BuckleHip = 16,
	BuckleSeconds = 0.3,
	MaxSpeed = 320,
	MaxSpin = 60,
	SweepStep = 1,
	SweepReach = 1000,
	SweepMass = 40,
	StandDrop = 12,
	StandRoom = 1.4,
	StandWidth = 1.6,
	StandSlope = 0.6,
	QuietStates = {
		Enum.HumanoidStateType.FallingDown,
		Enum.HumanoidStateType.Ragdoll,
		Enum.HumanoidStateType.Dead,
		Enum.HumanoidStateType.Climbing,
	},
}

local limits: { [string]: { number } } = {
	Waist = { 20, -40, 20 },
	Neck = { 30, -40, 35 },
	Shoulder = { 110, -85, 85 },
	Elbow = { 8, 0, 135 },
	Wrist = { 20, -30, 30 },
	Hip = { 40, -12, 95 },
	Knee = { 4, -140, 0 },
	Ankle = { 10, -20, 20 },
}

local frictions: { [string]: number } = {
	Waist = 6,
	Neck = 1.2,
	Shoulder = 0.6,
	Elbow = 0.25,
	Wrist = 0.05,
	Hip = 3,
	Knee = 1.5,
	Ankle = 0.3,
}

local muscles: { [string]: { number } } = {
	Waist = { 0.5, 900 },
	Neck = { 0.35, 90 },
	Shoulder = { 0.3, 140 },
	Elbow = { 0.3, 60 },
	Wrist = { 0.2, 12 },
	Hip = { 0.6, 1200 },
	Knee = { 0.6, 800 },
	Ankle = { 0.4, 120 },
}

local lower: { [string]: boolean } = { Hip = true, Knee = true, Ankle = true }

local calmPairs: { { string } } = {
	{ "UpperTorso", "LeftUpperLeg" },
	{ "UpperTorso", "RightUpperLeg" },
	{ "UpperTorso", "LeftLowerArm" },
	{ "UpperTorso", "RightLowerArm" },
	{ "LowerTorso", "LeftUpperArm" },
	{ "LowerTorso", "RightUpperArm" },
	{ "LowerTorso", "LeftLowerArm" },
	{ "LowerTorso", "RightLowerArm" },
	{ "LowerTorso", "LeftHand" },
	{ "LowerTorso", "RightHand" },
	{ "LowerTorso", "LeftLowerLeg" },
	{ "LowerTorso", "RightLowerLeg" },
	{ "Head", "LeftUpperArm" },
	{ "Head", "RightUpperArm" },
	{ "LeftUpperArm", "LeftHand" },
	{ "RightUpperArm", "RightHand" },
	{ "LeftUpperLeg", "LeftFoot" },
	{ "RightUpperLeg", "RightFoot" },
	{ "LeftUpperLeg", "RightUpperLeg" },
	{ "LeftUpperLeg", "LeftHand" },
	{ "RightUpperLeg", "RightHand" },
}

local function classOf(name: string): string
	local trimmed = string.gsub(string.gsub(name, "^Left", ""), "^Right", "")
	return trimmed
end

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

local function calm(part0: BasePart, part1: BasePart, name: string)
	if part1:FindFirstChild(name) then
		return
	end
	local made = Instance.new("NoCollisionConstraint")
	made.Name = name
	made.Part0, made.Part1 = part0, part1
	made.Parent = part1
end

local function socket(joint: Joints.Joint, class: string): BallSocketConstraint
	local name, part0, part1 = joint.Instance.Name, joint.Part0, joint.Part1
	local found = part1:FindFirstChild(name .. "BallSocket") or part1:FindFirstChild("RagdollSocket")
	local made: BallSocketConstraint
	if found and found:IsA("BallSocketConstraint") then
		made = found
	else
		made = Instance.new("BallSocketConstraint")
		made.Name = "RagdollSocket"
		made.Attachment0 = attachment(part0, "Ragdoll" .. name .. "0", joint.C0)
		made.Attachment1 = attachment(part1, "Ragdoll" .. name .. "1", joint.C1)
		made.Enabled = false
		made.Parent = part1
	end
	local limit = limits[class] or { 30, -30, 30 }
	made.LimitsEnabled = true
	made.UpperAngle = limit[1]
	made.TwistLimitsEnabled = true
	made.TwistLowerAngle = limit[2]
	made.TwistUpperAngle = limit[3]
	made.Restitution = 0
	calm(part0, part1, "RagdollCalm")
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
				local class = classOf(item.Name)
				table.insert(joints, {
					Motor = joint.Instance,
					Socket = socket(joint, class),
					Part0 = joint.Part0,
					Part1 = joint.Part1,
					C0 = joint.C0,
					C1 = joint.C1,
					Class = class,
					Weak = 1,
				})
			end
		end
	end
	for _, pair in calmPairs do
		local first, second = parts[pair[1]], parts[pair[2]]
		if first and second then
			calm(first, second, "Calm" .. pair[1])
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
		Groups = {},
		Loose = {},
		Group = nil,
		Riding = nil,
		Ragdolled = false,
		Tone = 0,
		Legs = 1,
	}
end

local function drive(joint: Joint, tone: number, legs: number, scale: number)
	local motor = joint.Motor
	if not motor:IsA("AnimationConstraint") then
		return
	end
	local muscle = muscles[joint.Class]
	local level = tone * joint.Weak * (if lower[joint.Class] then legs else 1)
	motor.MaxForce = 0
	motor.LinearStrength = 0
	if not muscle or level <= 0 then
		motor.AngularStrength = 0
		motor.MaxTorque = 0
		return
	end
	motor.AngularStrength = muscle[1]
	motor.MaxTorque = muscle[2] * Ragdoll.TorqueScale * level * scale
end

local function loosen(joint: Joint, on: boolean, tone: number, legs: number, scale: number)
	if joint.Detached then
		return
	end
	local motor = joint.Motor
	joint.Socket.Enabled = on
	if on then
		joint.Socket.MaxFrictionTorque = (frictions[joint.Class] or 1) * Ragdoll.TorqueScale * scale
	end
	if motor:IsA("AnimationConstraint") then
		motor.Enabled = true
		motor.IsKinematic = not on
		if on then
			drive(joint, tone, legs, scale)
		end
	else
		motor.Enabled = not on
	end
end

function Ragdoll.Set(rig: Rig, on: boolean)
	if rig.Ragdolled == on then
		return
	end
	rig.Ragdolled = on
	local scale = rig.Model:GetScale() ^ 4
	if on then
		rig.Root.Anchored = false
		rig.Humanoid.PlatformStand = false
		rig.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		rig.Humanoid.EvaluateStateMachine = false
	end
	rig.Root.RootPriority = if on then -1 else 0
	rig.Root.CanCollide = if on then false else rig.Collides[rig.Root] == true
	for _, joint in rig.Joints do
		if joint.Motor.Parent and not rig.Loose[joint.Part1] then
			loosen(joint, on, rig.Tone, rig.Legs, scale)
		end
	end
	local group = rig.Group
	local grouped = group ~= nil and PhysicsService:IsCollisionGroupRegistered(group)
	for _, limb in rig.Limbs do
		local holder = limb.Parent
		if holder and not holder:IsA("Accessory") and not rig.Loose[limb] then
			limb.CanCollide = if on then true else rig.Collides[limb] == true
			if grouped and group then
				if on then
					rig.Groups[limb] = if rig.Riding then Ragdoll.WalkGroup else limb.CollisionGroup
					limb.CollisionGroup = rig.Riding or group
				elseif rig.Groups[limb] then
					limb.CollisionGroup = rig.Riding or rig.Groups[limb]
				end
			end
		end
	end
	if not on then
		table.clear(rig.Groups)
		rig.Humanoid.EvaluateStateMachine = true
		rig.Humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

function Ragdoll.Ride(rig: Rig, group: string?)
	if rig.Riding == group then
		return
	end
	rig.Riding = group
	for _, part in rig.Model:GetChildren() do
		if part:IsA("BasePart") and not rig.Loose[part] then
			part.CollisionGroup = if group
				then group
				elseif part ~= rig.Root and rig.Ragdolled and rig.Group then rig.Group
				else Ragdoll.WalkGroup
		end
	end
end

function Ragdoll.Tone(rig: Rig, tone: number, legs: number?)
	local share = legs or 1
	if rig.Tone == tone and rig.Legs == share then
		return
	end
	rig.Tone, rig.Legs = tone, share
	if not rig.Ragdolled then
		return
	end
	local scale = rig.Model:GetScale() ^ 4
	for _, joint in rig.Joints do
		if joint.Motor.Parent and not rig.Loose[joint.Part1] then
			drive(joint, tone, share, scale)
		end
	end
end

function Ragdoll.Crawl(rig: Rig, on: boolean)
	for _, limb in rig.Limbs do
		if limb.Parent == rig.Model then
			limb.CollisionGroup = if on then Ragdoll.CrawlGroup else Ragdoll.WalkGroup
		end
	end
end

function Ragdoll.Buckle(rig: Rig, on: boolean)
	for _, joint in rig.Joints do
		local limit = limits[joint.Class]
		if joint.Socket.Parent and limit then
			if joint.Class == "Knee" then
				joint.Socket.TwistUpperAngle = if on then -Ragdoll.BuckleKnee else limit[3]
			elseif joint.Class == "Hip" then
				joint.Socket.TwistLowerAngle = if on then Ragdoll.BuckleHip else limit[2]
			end
		end
	end
end

function Ragdoll.Weaken(rig: Rig, partName: string, level: number)
	local scale = rig.Model:GetScale() ^ 4
	for _, joint in rig.Joints do
		if joint.Part1.Name == partName or joint.Part0.Name == partName then
			joint.Weak = math.clamp(level, 0, 1)
			if rig.Ragdolled and joint.Motor.Parent then
				drive(joint, rig.Tone, rig.Legs, scale)
			end
		end
	end
end

local limpStates: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Ragdoll] = true,
}

function Ragdoll.Limp(humanoid: Humanoid): boolean
	return humanoid.PlatformStand or limpStates[humanoid:GetState()] == true
end

local function loosenBranch(rig: Rig, folder: Folder, part: BasePart, scale: number)
	local group = rig.Groups[part] or part.CollisionGroup
	rig.Loose[part] = rig.Loose[part] or (if group == Ragdoll.CrawlGroup then Ragdoll.WalkGroup else group)
	part.CollisionGroup = Ragdoll.LooseGroup
	part.Parent = folder
	part.CanCollide = true
	for _, joint in rig.Joints do
		if joint.Part0 == part and not joint.Detached then
			loosen(joint, true, 0, 0, scale)
			loosenBranch(rig, folder, joint.Part1, scale)
		end
	end
end

function Ragdoll.Sever(rig: Rig, partName: string): (BasePart?, BasePart?, Vector3, Vector3)
	local part = rig.Parts[partName]
	if not part then
		return nil, nil, Vector3.zero, Vector3.zero
	end
	for _, joint in rig.Joints do
		if joint.Part1 == part and not joint.Detached then
			joint.Detached = true
			joint.Socket.Enabled = false
			Joints.Enable(joint.Motor, false)
			local existing = rig.LooseParts
			if existing then
				loosenBranch(rig, existing, part, rig.Model:GetScale() ^ 4)
			else
				local folder = Instance.new("Folder")
				folder.Name = "DetachedLimbs"
				folder.Parent = rig.Model
				rig.LooseParts = folder
				loosenBranch(rig, folder, part, rig.Model:GetScale() ^ 4)
			end
			return part, joint.Part0, joint.C1.Position, joint.C0.Position
		end
	end
	return nil, nil, Vector3.zero, Vector3.zero
end

function Ragdoll.CanRestore(rig: Rig): boolean
	for _, part in rig.Parts do
		if
			not part:IsDescendantOf(rig.Model)
			or part:GetAttribute("Dissolved")
			or part:GetAttribute("Consumed")
		then
			return false
		end
	end
	return true
end

function Ragdoll.Collide(model: Model, parts: { BasePart })
	for _, part in parts do
		if
			not part.CanCollide
			and part.Parent == model
			and part.Name ~= "HumanoidRootPart"
			and not part:GetAttribute("Dissolved")
			and not part:GetAttribute("Consumed")
		then
			part.CanCollide = true
		end
	end
end

local function placeBranch(rig: Rig, part: BasePart, offset: CFrame, scale: number)
	part.Anchored = false
	part.CFrame = offset * part.CFrame
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	local group = rig.Loose[part]
	rig.Loose[part] = nil
	if group then
		part.Parent = rig.Model
		if rig.Ragdolled and rig.Group then
			rig.Groups[part] = group
			part.CollisionGroup = rig.Riding or rig.Group
		else
			part.CollisionGroup = group
		end
	end
	part.CanCollide = rig.Ragdolled or rig.Collides[part] == true
	for _, joint in rig.Joints do
		if joint.Part0 == part and not joint.Detached then
			placeBranch(rig, joint.Part1, offset, scale)
			loosen(joint, rig.Ragdolled, rig.Tone, rig.Legs, scale)
		end
	end
end

function Ragdoll.Repair(rig: Rig)
	local pending: { [BasePart]: Joint } = {}
	for _, joint in rig.Joints do
		joint.Weak = 1
		if joint.Detached then
			pending[joint.Part1] = joint
		end
	end
	local scale = rig.Model:GetScale() ^ 4
	while next(pending) do
		for part, joint in pending do
			if not pending[joint.Part0] then
				local frame0, frame1 = joint.Socket.Attachment0, joint.Socket.Attachment1
				if frame0 and frame1 then
					local target = joint.Part0.CFrame * frame0.CFrame * frame1.CFrame:Inverse()
					placeBranch(rig, part, target * part.CFrame:Inverse(), scale)
				end
				pending[part] = nil
				joint.Detached = nil
				part:SetAttribute("Severed", nil)
				loosen(joint, rig.Ragdolled, rig.Tone, rig.Legs, scale)
			end
		end
	end
end

function Ragdoll.Shove(model: Model, hit: BasePart?, impulse: Vector3)
	if hit and hit.CollisionGroup == Ragdoll.LooseGroup then
		if not hit.Anchored then
			hit:ApplyImpulse(impulse)
		end
		return
	end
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

function Ragdoll.Sweep(limbs: { BasePart }, dt: number, params: RaycastParams)
	for _, limb in limbs do
		if limb.Anchored or not limb.Parent or not limb.CanCollide then
			continue
		end
		local velocity = limb.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		if speed ~= speed or speed * dt < Ragdoll.SweepStep then
			continue
		end
		params.CollisionGroup = limb.CollisionGroup
		local travel = velocity * math.min(dt, Ragdoll.SweepReach / speed)
		local result = workspace:Blockcast(limb.CFrame, limb.Size, travel, params)
		local hit = result and result.Instance
		if result and hit and (hit.Anchored or hit.AssemblyMass > Ragdoll.SweepMass) then
			local normal = result.Normal
			local closing = -(velocity - hit.AssemblyLinearVelocity):Dot(normal)
			local room = result.Distance * math.max(0, -(velocity / speed):Dot(normal))
			local excess = closing - room / dt
			if excess > 0 then
				limb.AssemblyLinearVelocity = velocity + normal * excess
			end
		end
	end
end

local standRing = { 0, 2, 4 }

function Ragdoll.StandSpot(rig: Rig, first: Vector3, params: RaycastParams, hip: number?): Vector3?
	local scale = rig.Model:GetScale()
	local rise = (hip or rig.Humanoid.HipHeight) + rig.Root.Size.Y / 2
	local room = rise + rig.Root.Size.Y / 2 + Ragdoll.StandRoom * scale
	local width = Ragdoll.StandWidth * scale
	local pelvis = Ragdoll.Torso(rig).Position
	local top = math.max(first.Y, pelvis.Y) + 0.5 * scale
	for _, radius in standRing do
		for turn = 0, if radius == 0 then 1 else 7 do
			local centre = if radius == 0 and turn == 0 then first else pelvis
			local angle = turn * math.pi / 4
			local at = Vector3.new(
				centre.X + math.cos(angle) * radius * scale,
				top,
				centre.Z + math.sin(angle) * radius * scale
			)
			local floor = workspace:Raycast(at, Vector3.new(0, -Ragdoll.StandDrop * scale, 0), params)
			if floor and floor.Normal.Y >= Ragdoll.StandSlope then
				local base = CFrame.new(at.X, floor.Position.Y + 0.3 * scale, at.Z)
				local size = Vector3.new(width, 0.2 * scale, width)
				if not workspace:Blockcast(base, size, Vector3.new(0, room, 0), params) then
					return Vector3.new(at.X, floor.Position.Y + rise, at.Z)
				end
			end
		end
	end
	return nil
end

function Ragdoll.Calm(limbs: { BasePart }, top: number?): boolean
	local clamped = false
	local limit = top or Ragdoll.MaxSpeed
	for _, limb in limbs do
		if not limb.Anchored then
			local velocity = limb.AssemblyLinearVelocity
			local speed = velocity.Magnitude
			if speed ~= speed then
				limb.AssemblyLinearVelocity = Vector3.zero
				limb.AssemblyAngularVelocity = Vector3.zero
				clamped = true
			elseif speed > limit then
				limb.AssemblyLinearVelocity = velocity * (limit / speed)
				clamped = true
			end
			local spin = limb.AssemblyAngularVelocity
			local rate = spin.Magnitude
			if rate == rate and rate > Ragdoll.MaxSpin then
				limb.AssemblyAngularVelocity = spin * (Ragdoll.MaxSpin / rate)
				clamped = true
			end
		end
	end
	return clamped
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
