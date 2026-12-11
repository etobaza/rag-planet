--!strict
--!native
--!optimize 2

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Traffic)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Images = require(ReplicatedStorage.Assets.Images)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Fleet = require(ReplicatedStorage.Traffic.Fleet)
local Roads = require(ReplicatedStorage.World.Roads)

type Limb = {
	Top: Vector3,
	Upper: number,
	Lower: number,
	Sockets: { CFrame },
	Joints: { Motor6D },
	Heel: Vector3,
}
export type Rig = {
	Kind: number,
	Legs: { Limb },
	Crank: Motor6D?,
	Pedals: { Motor6D },
	Throws: { Vector3 },
	Rises: { number },
	Pivot: Vector3,
	Turn: number,
	Shell: BasePart,
	Lift: CFrame,
	Head: Vector3,
	Painted: { BasePart },
	Crew: { BasePart },
	Wheels: { Motor6D },
	Front: { boolean },
	Radius: number,
	Base: number,
	Brakes: { BasePart },
	Blinkers: { { BasePart } },
	Exhaust: ParticleEmitter?,
	Paint: number,
	Vacant: boolean,
	Braking: boolean,
	Blink: number,
	Roll: number,
	Puffed: number,
}

local Rigs = {}
local kinds = Config.Kinds
local hidden = CFrame.new(0, -3000, 0)
local stripped: { [string]: BasePart } = {}
type Bone = { Part: string, Parent: string, Joint: string, Sit: number, Ride: number }
local sitting: { Bone } = {
	{ Part = "UpperTorso", Parent = "LowerTorso", Joint = "Waist", Sit = 0, Ride = 0 },
	{ Part = "Head", Parent = "UpperTorso", Joint = "Neck", Sit = 0, Ride = 0 },
	{ Part = "LeftUpperLeg", Parent = "LowerTorso", Joint = "LeftHip", Sit = 1.45, Ride = 1.05 },
	{ Part = "LeftLowerLeg", Parent = "LeftUpperLeg", Joint = "LeftKnee", Sit = -1.2, Ride = -1.25 },
	{ Part = "LeftFoot", Parent = "LeftLowerLeg", Joint = "LeftAnkle", Sit = 0, Ride = 0.2 },
	{ Part = "RightUpperLeg", Parent = "LowerTorso", Joint = "RightHip", Sit = 1.45, Ride = 1.05 },
	{ Part = "RightLowerLeg", Parent = "RightUpperLeg", Joint = "RightKnee", Sit = -1.2, Ride = -1.25 },
	{ Part = "RightFoot", Parent = "RightLowerLeg", Joint = "RightAnkle", Sit = 0, Ride = 0.2 },
	{ Part = "LeftUpperArm", Parent = "UpperTorso", Joint = "LeftShoulder", Sit = 1.05, Ride = 1.35 },
	{ Part = "LeftLowerArm", Parent = "LeftUpperArm", Joint = "LeftElbow", Sit = 0.35, Ride = 0.2 },
	{ Part = "LeftHand", Parent = "LeftLowerArm", Joint = "LeftWrist", Sit = 0, Ride = 0 },
	{ Part = "RightUpperArm", Parent = "UpperTorso", Joint = "RightShoulder", Sit = 1.05, Ride = 1.35 },
	{ Part = "RightLowerArm", Parent = "RightUpperArm", Joint = "RightElbow", Sit = 0.35, Ride = 0.2 },
	{ Part = "RightHand", Parent = "RightLowerArm", Joint = "RightWrist", Sit = 0, Ride = 0 },
}

local function join(made: Rig, part: BasePart, offset: CFrame, root: Instance)
	local shell = made.Shell
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = false, false, false, false
	part.Massless = true
	part.CFrame = shell.CFrame * made.Lift:Inverse() * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = shell
	weld.Part1 = part
	weld.Parent = part
	part.Parent = root
end

local function spin(made: Rig, part: BasePart, offset: CFrame, root: Instance, front: boolean)
	local shell = made.Shell
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = false, false, false, false
	part.Massless = true
	part.CFrame = shell.CFrame * made.Lift:Inverse() * offset
	local joint = Instance.new("Motor6D")
	joint.Part0 = shell
	joint.Part1 = part
	joint.C0 = made.Lift:Inverse() * CFrame.new(offset.Position)
	joint.C1 = offset.Rotation:Inverse()
	joint.Parent = part
	part.Parent = root
	table.insert(made.Wheels, joint)
	table.insert(made.Front, front)
end

local function hinge(made: Rig, part: BasePart, offset: CFrame, root: Instance): Motor6D
	local shell = made.Shell
	local pivot = CFrame.new(made.Pivot)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = false, false, false, false
	part.Massless = true
	part.CFrame = shell.CFrame * made.Lift:Inverse() * offset
	local joint = Instance.new("Motor6D")
	joint.Part0 = shell
	joint.Part1 = part
	joint.C0 = made.Lift:Inverse() * pivot
	joint.C1 = offset:Inverse() * pivot
	joint.Parent = part
	part.Parent = root
	return joint
end

local function socket(part: Instance, name: string): CFrame?
	local found = part:FindFirstChild(name .. "RigAttachment")
	return if found and found:IsA("Attachment") then found.CFrame else nil
end

local tread = { Reach = 0.985, Tilt = math.rad(35), Sink = 0.3, Ball = 0.28 }

local function reach(
	top: Vector3,
	goal: Vector3,
	upper: number,
	lower: number,
	bend: number
): (number, Vector3, number)
	local dy, dz = goal.Y - top.Y, goal.Z - top.Z
	local span =
		math.clamp(math.sqrt(dy * dy + dz * dz), math.abs(upper - lower) + 0.01, upper + lower - 0.01)
	local inner =
		math.acos(math.clamp((upper * upper + span * span - lower * lower) / (2 * upper * span), -1, 1))
	local first = math.atan2(-dz, -dy) + bend * inner
	local joint = top + Vector3.new(0, -math.cos(first) * upper, -math.sin(first) * upper)
	return first, joint, math.atan2(joint.Z - goal.Z, joint.Y - goal.Y)
end

local function pose(limb: Limb, goal: Vector3, bend: number, pitch: number?): (CFrame, CFrame, CFrame)
	local top, sockets = limb.Top, limb.Sockets
	local first, joint, second = reach(top, goal, limb.Upper, limb.Lower, bend)
	local tip = joint + Vector3.new(0, -math.cos(second) * limb.Lower, -math.sin(second) * limb.Lower)
	return CFrame.new(top) * CFrame.Angles(first, 0, 0) * sockets[1]:Inverse(),
		CFrame.new(joint) * CFrame.Angles(second, 0, 0) * sockets[2]:Inverse(),
		CFrame.new(tip) * CFrame.Angles(pitch or second, 0, 0) * sockets[3]:Inverse()
end

local function short(limb: Limb, ball: Vector3, tilt: number): (number, number, number)
	local heel = limb.Heel
	local y = ball.Y + heel.Y * math.cos(tilt) + heel.Z * math.sin(tilt)
	local z = ball.Z + heel.Z * math.cos(tilt) - heel.Y * math.sin(tilt)
	local span = (limb.Upper + limb.Lower) * tread.Reach
	return math.sqrt((y - limb.Top.Y) ^ 2 + (z - limb.Top.Z) ^ 2) - span, y, z
end

local function step(limb: Limb, ball: Vector3): (Vector3, number)
	local low, high = 0, tread.Tilt
	if short(limb, ball, 0) > 0 then
		if short(limb, ball, high) > 0 then
			low = high
		else
			for _ = 1, 6 do
				local middle = (low + high) / 2
				if short(limb, ball, middle) > 0 then
					low = middle
				else
					high = middle
				end
			end
			low = high
		end
	end
	local _, y, z = short(limb, ball, low)
	return Vector3.new(limb.Top.X, y, z), low
end

local function sink(made: Rig, limb: Limb): number
	local worst = 0
	for turn = 0, 23 do
		local swing = CFrame.Angles(turn * math.pi / 12, 0, 0)
		for slot, throw in made.Throws do
			local at = made.Pivot + swing * throw
			local over = short(limb, Vector3.new(limb.Top.X, at.Y + made.Rises[slot], at.Z), tread.Tilt)
			worst = math.max(worst, over)
		end
	end
	return math.min(worst, tread.Sink)
end

local function limbOf(
	dummy: Instance,
	base: CFrame,
	side: string,
	chain: { string },
	joints: { string }
): Limb?
	local parent = dummy:FindFirstChild(chain[1])
	local upper, lower = dummy:FindFirstChild(side .. chain[2]), dummy:FindFirstChild(side .. chain[3])
	local tip = dummy:FindFirstChild(side .. chain[4])
	if not parent or not upper or not lower or not tip then
		return nil
	end
	local root, first = socket(parent, side .. joints[1]), socket(upper, side .. joints[1])
	local second, third = socket(upper, side .. joints[2]), socket(lower, side .. joints[2])
	local fourth, fifth = socket(lower, side .. joints[3]), socket(tip, side .. joints[3])
	if not root or not first or not second or not third or not fourth or not fifth then
		return nil
	end
	return {
		Top = (base * root).Position,
		Upper = (second.Position - first.Position).Magnitude,
		Lower = (fourth.Position - third.Position).Magnitude,
		Sockets = { first, third, fifth },
		Joints = {},
		Heel = if tip:IsA("BasePart")
			then Vector3.new(0, fifth.Position.Y + tip.Size.Y / 2, fifth.Position.Z + tip.Size.Z * tread.Ball)
			else Vector3.zero,
	}
end

local function plant(limb: Limb, goal: Vector3): Vector3
	local span = limb.Upper + limb.Lower - 0.02
	local dy, dz = goal.Y - limb.Top.Y, goal.Z - limb.Top.Z
	if dy * dy + dz * dz <= span * span then
		return goal
	end
	local room = math.sqrt(math.max(0, span * span - dy * dy))
	return Vector3.new(goal.X, goal.Y, limb.Top.Z + math.sign(dz) * room)
end

local arms = { "UpperTorso", "UpperArm", "LowerArm", "Hand" }
local legs = { "LowerTorso", "UpperLeg", "LowerLeg", "Foot" }

local function crew(made: Rig, root: Instance, row: Vehicles.Row, rider: boolean)
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local dummy = rigs and rigs:FindFirstChild("Dummy")
	local hips = dummy and dummy:FindFirstChild("LowerTorso")
	if not dummy or not hips or not hips:IsA("BasePart") then
		return
	end
	local seat = row.Seats[1]
	local lean = if rider then -0.42 else -0.1
	local frames: { [string]: CFrame } = {
		LowerTorso = CFrame.new(seat[1], seat[2] + hips.Size.Y / 2 + (if rider then 0 else 0.25), seat[3])
			* CFrame.Angles(lean, 0, 0),
	}
	local function seatPart(source: Instance?, frame: CFrame, driven: boolean): Motor6D?
		if not source or not source:IsA("BasePart") then
			return nil
		end
		local bare = stripped[source.Name]
		if not bare then
			local fresh = source:Clone()
			for _, child in fresh:GetChildren() do
				if
					not (child:IsA("SurfaceAppearance") or child:IsA("Decal") or child:IsA("DataModelMesh"))
				then
					child:Destroy()
				end
			end
			fresh.CastShadow = false
			stripped[source.Name] = fresh
			bare = fresh
		end
		local copy = bare:Clone()
		table.insert(made.Crew, copy)
		task.wait()
		if not driven then
			join(made, copy, frame, root)
			return nil
		end
		copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery = false, false, false, false
		copy.Massless = true
		copy.CFrame = made.Shell.CFrame * made.Lift:Inverse() * frame
		local joint = Instance.new("Motor6D")
		joint.Part0 = made.Shell
		joint.Part1 = copy
		joint.C0 = made.Lift:Inverse()
		joint.Transform = frame
		joint.Parent = copy
		copy.Parent = root
		return joint
	end
	if rider and made.Crank then
		local probe = limbOf(dummy, frames.LowerTorso, "Left", legs, { "Hip", "Knee", "Ankle" })
		if probe then
			frames.LowerTorso = CFrame.new(0, -sink(made, probe), 0) * frames.LowerTorso
		end
	end
	seatPart(hips, frames.LowerTorso, false)
	for _, bone in sitting do
		local part, parent = dummy:FindFirstChild(bone.Part), dummy:FindFirstChild(bone.Parent)
		local base = frames[bone.Parent]
		local trunk = bone.Part == "UpperTorso" or bone.Part == "Head"
		if not part or not parent or not base or (rider and not trunk) then
			continue
		end
		local from, to = socket(parent, bone.Joint), socket(part, bone.Joint)
		if not from or not to then
			continue
		end
		local bend = if rider then bone.Ride else bone.Sit
		local frame = base * from * CFrame.Angles(bend, 0, 0) * to:Inverse()
		frames[bone.Part] = frame
		seatPart(part, frame, false)
	end
	local chest = frames.UpperTorso
	if not rider or not chest then
		return
	end
	local grips, foot = row.HandGrips, row.FootOffset
	for index, side in { "Left", "Right" } do
		local arm = limbOf(dummy, chest, side, arms, { "Shoulder", "Elbow", "Wrist" })
		local grip = grips and grips[index]
		if arm and grip then
			local upper, lower, tip = pose(arm, Vector3.new(arm.Top.X, grip[2], grip[3]), -1, nil)
			seatPart(dummy:FindFirstChild(side .. "UpperArm"), upper, false)
			seatPart(dummy:FindFirstChild(side .. "LowerArm"), lower, false)
			seatPart(dummy:FindFirstChild(side .. "Hand"), tip, false)
		end
		local leg = limbOf(dummy, frames.LowerTorso, side, legs, { "Hip", "Knee", "Ankle" })
		if not leg then
			continue
		end
		local rest, tilt = Vector3.zero, 0
		if foot then
			local ankle = leg.Sockets[3].Position.Y
			rest = plant(leg, Vector3.new(leg.Top.X, seat[2] + foot[2] + ankle, seat[3] + foot[3]))
		else
			local at = made.Pivot + (made.Throws[index] or Vector3.zero)
			rest, tilt = step(leg, Vector3.new(leg.Top.X, at.Y + (made.Rises[index] or 0), at.Z))
		end
		local upper, lower, tip = pose(leg, rest, 1, -tilt)
		local pedalled = made.Crank ~= nil
		for slot, frame in { upper, lower, tip } do
			local joint = seatPart(dummy:FindFirstChild(side .. legs[slot + 1]), frame, pedalled)
			if joint then
				table.insert(leg.Joints, joint)
			end
		end
		if #leg.Joints == 3 then
			made.Legs[index] = leg
		end
	end
end

local function lamp(made: Rig, root: Instance, at: Vector3, size: Vector3, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = "Lamp"
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.CastShadow = false
	part.Transparency = 1
	join(made, part, CFrame.new(at), root)
	return part
end

local function lights(made: Rig, root: Instance, row: Vehicles.Row)
	local half, back = row.Chassis[1] / 2 - 0.9, row.Chassis[3] / 2 + 0.45
	local red, amber = Color3.fromRGB(255, 58, 46), Color3.fromRGB(255, 170, 40)
	for _, side in { -1, 1 } do
		table.insert(
			made.Brakes,
			lamp(made, root, Vector3.new(side * half, 2.75, back), Vector3.new(1.5, 0.45, 0.2), red)
		)
		local pair = {
			lamp(
				made,
				root,
				Vector3.new(side * (half + 0.55), 2.75, back),
				Vector3.new(0.5, 0.45, 0.2),
				amber
			),
			lamp(
				made,
				root,
				Vector3.new(side * (half + 0.55), 2.6, -back),
				Vector3.new(0.5, 0.45, 0.2),
				amber
			),
		}
		table.insert(made.Blinkers, pair)
	end
	local pipe = Instance.new("Attachment")
	pipe.CFrame = made.Lift:Inverse() * CFrame.new(-half + 0.6, 1.1, back + 0.2)
	pipe.Parent = made.Shell
	local smoke = Instance.new("ParticleEmitter")
	ParticleTexture.Apply(smoke, Images.Effects.DustPuffs)
	smoke.Rate = 0
	smoke.Lifetime = NumberRange.new(0.7, 1.2)
	smoke.Speed = NumberRange.new(3, 6)
	smoke.SpreadAngle = Vector2.new(18, 18)
	smoke.EmissionDirection = Enum.NormalId.Back
	smoke.Acceleration = Vector3.new(0, 4, 0)
	smoke.Drag = 2
	smoke.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.6) })
	smoke.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Color = ColorSequence.new(Color3.fromRGB(190, 190, 194))
	smoke.LightInfluence = 1
	smoke.Enabled = false
	smoke.Parent = pipe
	made.Exhaust = smoke
end

function Rigs.Build(root: Instance, kind: number, template: Model): Rig
	local pivot = template:GetPivot()
	local row = Vehicles.Rows[kinds[kind].Model]
	local shell = Instance.new("Part")
	shell.Name = "Shell"
	shell.Transparency = 1
	shell.Size =
		Vector3.new(row.Chassis[1], math.max(2, row.Chassis[2] + row.Chassis[4] + 1.5), row.Chassis[3])
	shell.Anchored, shell.CanCollide, shell.CanTouch, shell.CanQuery = true, true, false, false
	shell.CustomPhysicalProperties =
		PhysicalProperties.new(row.Mass / (shell.Size.X * shell.Size.Y * shell.Size.Z), 0.35, 0.1)
	shell.CFrame = hidden
	shell.Parent = root
	local first, last = row.Wheels[1], row.Wheels[#row.Wheels]
	local crank = row.Crank
	local made: Rig = {
		Kind = kind,
		Legs = {},
		Crank = nil,
		Pedals = {},
		Throws = {},
		Rises = {},
		Pivot = if crank then Vector3.new(crank[1], crank[2], crank[3]) else Vector3.zero,
		Turn = 0,
		Shell = shell,
		Lift = CFrame.new(0, shell.Size.Y / 2 + 0.08, 0),
		Head = Vector3.new(row.Seats[1][1], row.Seats[1][2] + 3.4, row.Seats[1][3]),
		Painted = {},
		Crew = {},
		Wheels = {},
		Front = {},
		Radius = row.Radius,
		Base = math.max(2, math.abs(first[2] - last[2])),
		Brakes = {},
		Blinkers = {},
		Exhaust = nil,
		Paint = 0,
		Vacant = false,
		Braking = false,
		Blink = 0,
		Roll = 0,
		Puffed = 0,
	}
	local built = 0
	for _, item in template:GetChildren() do
		if not item:IsA("BasePart") then
			continue
		end
		local copy = item:Clone()
		local offset = pivot:ToObjectSpace(item.CFrame)
		if item.Name == "WheelMesh" then
			spin(made, copy, offset, root, offset.Position.Z < 0)
		elseif crank and item.Name == "Crank" then
			made.Crank = hinge(made, copy, offset, root)
		elseif crank and (item.Name == "PedalL" or item.Name == "PedalR") then
			local slot = if item.Name == "PedalL" then 1 else 2
			made.Pedals[slot] = hinge(made, copy, offset, root)
			made.Throws[slot] = offset.Position - made.Pivot
			local up, size = offset:VectorToObjectSpace(Vector3.yAxis), copy.Size
			made.Rises[slot] = (math.abs(up.X) * size.X + math.abs(up.Y) * size.Y + math.abs(up.Z) * size.Z)
				/ 2
		else
			join(made, copy, offset, root)
		end
		if item:GetAttribute("Paint") == true then
			table.insert(made.Painted, copy)
		end
		built += 1
		if built % 5 == 0 then
			task.wait()
		end
	end
	crew(made, root, row, kinds[kind].Rider)
	if not kinds[kind].Rider then
		lights(made, root, row)
	end
	return made
end

function Rigs.Paint(made: Rig, paint: number)
	if made.Paint == paint then
		return
	end
	made.Paint = paint
	local rgb = kinds[made.Kind].Paints[paint]
	local color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	for _, part in made.Painted do
		part.Color = color
	end
end

function Rigs.Char(made: Rig, color: Color3)
	made.Paint = 0
	for _, part in made.Painted do
		part.Color = color
	end
end

function Rigs.Vacate(made: Rig, vacant: boolean)
	if made.Vacant == vacant then
		return
	end
	made.Vacant = vacant
	for _, part in made.Crew do
		part.Transparency = if vacant then 1 else 0
	end
end

function Rigs.Roll(made: Rig, agent: Fleet.Agent, dt: number, scale: number)
	local speed = agent.V * scale
	made.Roll = (made.Roll + speed * dt / made.Radius) % (math.pi * 2)
	local steer = -math.clamp(math.atan(made.Base * agent.Spin / math.max(speed, 4)), -0.55, 0.55)
	local turn = CFrame.Angles(-made.Roll, 0, 0)
	local lead = CFrame.Angles(0, steer, 0) * turn
	for index, joint in made.Wheels do
		joint.Transform = if made.Front[index] then lead else turn
	end
	local crank = made.Crank
	if not crank then
		return
	end
	made.Turn = (made.Turn - speed * dt / made.Radius * Vehicles.CrankRatio) % (math.pi * 2)
	local swing = CFrame.Angles(made.Turn, 0, 0)
	crank.Transform = swing
	for slot, throw in made.Throws do
		local pedal, leg = made.Pedals[slot], made.Legs[slot]
		if pedal then
			pedal.Transform = swing * CFrame.new(throw) * swing:Inverse() * CFrame.new(-throw)
		end
		if leg then
			local at = made.Pivot + swing * throw
			local goal, tilt = step(leg, Vector3.new(leg.Top.X, at.Y + made.Rises[slot], at.Z))
			local upper, lower, tip = pose(leg, goal, 1, -tilt)
			leg.Joints[1].Transform, leg.Joints[2].Transform, leg.Joints[3].Transform = upper, lower, tip
		end
	end
end

local function signal(agent: Fleet.Agent): number
	local leg = agent.Leg
	if leg.Junction then
		return leg.Turn
	end
	local plan = agent.Plan
	if plan and plan.Turn ~= Roads.Straight and leg.Length - agent.S < 36 then
		return plan.Turn
	end
	return 0
end

function Rigs.Lights(made: Rig, agent: Fleet.Agent, clock: number)
	local braking = agent.Mood < Fleet.Wreck and (agent.A < -1 or (agent.V < 0.4 and agent.Bar < math.huge))
	if braking ~= made.Braking then
		made.Braking = braking
		for _, part in made.Brakes do
			part.Transparency = if braking then 0 else 1
		end
	end
	local side = if agent.Mood == Fleet.Halt or agent.Mood == Fleet.Wreck then 2 else signal(agent)
	local lit = if side ~= 0 and math.floor(clock * 2.6) % 2 == 0 then side else 0
	if lit ~= made.Blink then
		made.Blink = lit
		for index, pair in made.Blinkers do
			local on = lit == 2 or (lit == Roads.Left and index == 1) or (lit == Roads.Right and index == 2)
			for _, part in pair do
				part.Transparency = if on then 0 else 1
			end
		end
	end
	local smoke = made.Exhaust
	if smoke and agent.A > 1.2 and agent.V < 4 and clock - made.Puffed > 0.3 then
		made.Puffed = clock
		smoke:Emit(2)
	end
end

function Rigs.Calm(made: Rig)
	if made.Braking or made.Blink ~= 0 then
		made.Braking, made.Blink = false, 0
		for _, part in made.Brakes do
			part.Transparency = 1
		end
		for _, pair in made.Blinkers do
			for _, part in pair do
				part.Transparency = 1
			end
		end
	end
end

return Rigs
