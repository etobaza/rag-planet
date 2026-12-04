--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Joints = require(ReplicatedStorage.Sandbox.Joints)
local Stance = require(ReplicatedStorage.Sandbox.Stance)
local Tools = require(ReplicatedStorage.Sandbox.Tools)

export type Chain = {
	A: Joints.Joint,
	B: Joints.Joint,
	C: Joints.Joint,
	Limb: Stance.Limb,
	Reach: number,
	Frame: CFrame?,
	Weight: number,
	Solved: { CFrame }?,
}

type Action = {
	Kind: Stance.Kind,
	Style: string,
	Side: number,
	Elapsed: number,
	Windup: number,
	Active: number,
	Recovery: number,
	Speed: number,
	Held: boolean,
	Reverse: boolean,
}

export type Rig = {
	Character: Model,
	Humanoid: Humanoid,
	Owner: Player?,
	Root: BasePart,
	Torso: BasePart,
	Local: boolean,
	Air: number,
	RootMotor: Joints.Joint,
	Waist: Joints.Joint,
	Neck: Joints.Joint,
	Right: Chain,
	Left: Chain,
	RightLeg: Chain?,
	LeftLeg: Chain?,
	Limbs: { Chain },
	Center: Vector3,
	Body: { Stance.Box },
	Scale: number,
	Written: { [Joints.Joint]: CFrame },
	Bases: { [Joints.Joint]: CFrame },
	Look: number,
	LeftTool: number,
	Aim: Vector3,
	Yaw: number,
	Pitch: number,
	Raised: number,
	RaisedUntil: number,
	Aiming: boolean,
	Tool: Tools.Tool?,
	Class: Stance.Class,
	Support: CFrame?,
	Action: Action?,
	Count: number,
	FrozenUntil: number,
	PausedUntil: number,
	Kick: number,
	Turn: number,
	Lean: number,
	Drawn: number,
	Stride: number,
	Gait: number,
	Reach: Vector3?,
	Toward: Vector3?,
	Pose: Stance.Pose,
	Connections: { RBXScriptConnection },
}

export type State = { Rigs: { [Model]: Rig }, Mine: Rig? }

local Posture = {
	Range = 140,
	WaistYaw = math.rad(42),
	NeckYaw = math.rad(65),
	WaistPitch = math.rad(28),
	NeckUp = math.rad(50),
	NeckDown = math.rad(45),
	FlyNeckYaw = math.rad(20),
	ArmYaw = math.rad(70),
	ArmPitch = math.rad(57),
	FadeRate = 9,
	ActRate = 34,
	FollowRate = 16,
	SnapRate = 60,
	SolveRate = 40,
	Joints = table.freeze({
		{ "LowerTorso", "Root" },
		{ "UpperTorso", "Waist" },
		{ "Head", "Neck" },
		{ "RightUpperArm", "RightShoulder" },
		{ "RightLowerArm", "RightElbow" },
		{ "RightHand", "RightWrist" },
		{ "LeftUpperArm", "LeftShoulder" },
		{ "LeftLowerArm", "LeftElbow" },
		{ "LeftHand", "LeftWrist" },
	}),
}

local blocked: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Seated] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.Dead] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
	[Enum.HumanoidStateType.PlatformStanding] = true,
	[Enum.HumanoidStateType.Ragdoll] = true,
}
local classicReach = 1.73
local strideRate = 0.42
local walkSpeed = 16
local empty: Stance.Pose = table.freeze({ LeftOnTool = false })

function Posture.New(): State
	return { Rigs = {}, Mine = nil }
end

local function chain(
	character: Model,
	parts: { string },
	names: { string },
	hinge: Vector3,
	pole: Vector3,
	attachment: string?
): Chain?
	local a = Joints.Find(character, parts[1], names[1])
	local b = Joints.Find(character, parts[2], names[2])
	local c = Joints.Find(character, parts[3], names[3])
	if not a or not b or not c then
		return nil
	end
	local second = character:FindFirstChild(parts[2])
	local lowerSize = if second and second:IsA("BasePart") then second.Size else Vector3.one
	local finish = character:FindFirstChild(parts[3])
	local mount = if attachment and finish then finish:FindFirstChild(attachment) else nil
	local boneA = b.C0.Position - a.C1.Position
	local boneB = c.C0.Position - b.C1.Position
	local finishFrame = if mount and mount:IsA("Attachment") then mount.CFrame else CFrame.new(c.C1.Position)
	return {
		A = a,
		B = b,
		C = c,
		Limb = {
			A = { C0 = a.C0, C1 = a.C1 },
			B = { C0 = b.C0, C1 = b.C1 },
			C = { C0 = c.C0, C1 = c.C1 },
			Upper = boneA.Magnitude,
			Lower = boneB.Magnitude,
			BoneA = boneA,
			BoneB = boneB,
			Hinge = hinge,
			Pole = pole,
			End = finishFrame,
			Radius = math.min(lowerSize.X, lowerSize.Z) * 0.45,
			Wrist = attachment ~= nil,
		},
		Reach = (boneA.Magnitude + boneB.Magnitude) * 0.85
			+ (finishFrame.Position - c.C1.Position).Magnitude * 0.7,
		Frame = nil,
		Weight = 0,
		Solved = nil,
	}
end

local function supportOf(character: Model): CFrame?
	local held = character:FindFirstChild("HeldTool")
	local handle = if held and held:IsA("Model") then held.PrimaryPart else nil
	if not handle then
		return nil
	end
	local grip = handle:FindFirstChild("Grip")
	local support = handle:FindFirstChild("Support")
	if grip and support and grip:IsA("Attachment") and support:IsA("Attachment") then
		return CFrame.new((grip.CFrame:Inverse() * support.CFrame).Position)
	end
	return nil
end

local function equip(rig: Rig, tool: Tools.Tool?)
	if rig.Tool == tool then
		return
	end
	rig.Tool = tool
	rig.Class = Stance.Class(tool)
	rig.Support = supportOf(rig.Character)
	rig.Action = nil
	rig.Drawn = 1
end

local function act(rig: Rig, kind: Stance.Kind, side: number?, speed: number?, held: boolean?, skip: boolean?)
	if kind == "Shot" then
		local tool = rig.Tool
		local recoil = if tool then math.min(14, 3 + 1.1 * math.max(tool.Recoil, tool.Weight)) else 5
		rig.Kick = math.min(rig.Kick + recoil, 18)
		rig.RaisedUntil = os.clock() + 0.9
		return
	end
	local current = rig.Action
	if current and current.Kind == kind and current.Held and not held then
		current.Held = false
		return
	end
	local windup, active, recovery = Stance.Timing(rig.Tool, kind)
	if not side then
		rig.Count += 1
	end
	rig.Action = {
		Kind = kind,
		Style = if kind == "Throw" and rig.Class ~= "Spear" then "Throw" else Stance.Style(rig.Tool),
		Side = side or (if rig.Count % 2 == 1 then 1 else -1),
		Elapsed = if skip then windup else 0,
		Windup = windup,
		Active = active,
		Recovery = recovery,
		Speed = speed or 1,
		Held = held == true,
		Reverse = false,
	}
end

local function watch(rig: Rig)
	local character = rig.Character
	local function tool()
		local id = character:GetAttribute("Tool")
		equip(rig, if type(id) == "number" then Tools.Get(id) else nil)
	end
	local function aim()
		local value = character:GetAttribute("Aim")
		if typeof(value) == "Vector2" then
			local pitch, yaw = math.rad(value.X), math.rad(value.Y)
			rig.Aim = Vector3.new(
				-math.sin(yaw) * math.cos(pitch),
				math.sin(pitch),
				-math.cos(yaw) * math.cos(pitch)
			)
		end
	end
	table.insert(rig.Connections, character:GetAttributeChangedSignal("Tool"):Connect(tool))
	table.insert(rig.Connections, character:GetAttributeChangedSignal("Aim"):Connect(aim))
	table.insert(
		rig.Connections,
		character:GetAttributeChangedSignal("Act"):Connect(function()
			local current = rig.Tool
			if current then
				act(rig, Stance.Kind(current), nil, 1, false, true)
			end
		end)
	)
	tool()
	aim()
end

local function body(character: Model, waist: Joints.Joint, neck: Joints.Joint): { Stance.Box }
	local function size(name: string): Vector3
		local part = character:FindFirstChild(name)
		return if part and part:IsA("BasePart") then part.Size else Vector3.one
	end
	return {
		{ Center = Vector3.zero, Half = size("UpperTorso") / 2 },
		{ Center = waist.C1.Position - waist.C0.Position, Half = size("LowerTorso") / 2 },
		{ Center = neck.C0.Position - neck.C1.Position, Half = size("Head") / 2 },
	}
end

local function leg(character: Model, side: string): Chain?
	return chain(
		character,
		{ side .. "UpperLeg", side .. "LowerLeg", side .. "Foot" },
		{ side .. "Hip", side .. "Knee", side .. "Ankle" },
		-Vector3.xAxis,
		Vector3.new(0, 0, -1),
		nil
	)
end

function Posture.Bind(state: State, character: Model, mine: boolean): Rig?
	Posture.Unbind(state, character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local rootMotor = Joints.Find(character, "LowerTorso", "Root")
	local waist = Joints.Find(character, "UpperTorso", "Waist")
	local neck = Joints.Find(character, "Head", "Neck")
	local right = chain(
		character,
		{ "RightUpperArm", "RightLowerArm", "RightHand" },
		{ "RightShoulder", "RightElbow", "RightWrist" },
		Vector3.xAxis,
		Stance.Pole,
		"RightGripAttachment"
	)
	local left = chain(
		character,
		{ "LeftUpperArm", "LeftLowerArm", "LeftHand" },
		{ "LeftShoulder", "LeftElbow", "LeftWrist" },
		Vector3.xAxis,
		Stance.Pole * Vector3.new(-1, 1, 1),
		"LeftGripAttachment"
	)
	if
		not humanoid
		or not root
		or not root:IsA("BasePart")
		or not rootMotor
		or not waist
		or not neck
		or not right
		or not left
	then
		return nil
	end
	local rightLeg, leftLeg = leg(character, "Right"), leg(character, "Left")
	local limbs = { right, left }
	if rightLeg then
		table.insert(limbs, rightLeg)
	end
	if leftLeg then
		table.insert(limbs, leftLeg)
	end
	local rig: Rig = {
		Character = character,
		Humanoid = humanoid,
		Owner = Players:GetPlayerFromCharacter(character),
		Root = root,
		Torso = waist.Part1,
		Local = mine,
		Air = 0,
		RootMotor = rootMotor,
		Waist = waist,
		Neck = neck,
		Right = right,
		Left = left,
		RightLeg = rightLeg,
		LeftLeg = leftLeg,
		Limbs = limbs,
		Center = (right.A.C0.Position + left.A.C0.Position) / 2,
		Body = body(character, waist, neck),
		Scale = (right.Limb.Upper + right.Limb.Lower) / classicReach,
		Written = {},
		Bases = {},
		Look = 0,
		LeftTool = 0,
		Aim = -Vector3.zAxis,
		Yaw = 0,
		Pitch = 0,
		Raised = 0,
		RaisedUntil = 0,
		Aiming = false,
		Tool = nil,
		Class = "Grab",
		Support = nil,
		Action = nil,
		Count = 0,
		FrozenUntil = 0,
		PausedUntil = 0,
		Kick = 0,
		Turn = 0,
		Lean = 0,
		Drawn = 0,
		Stride = 0,
		Gait = 0,
		Reach = nil,
		Toward = nil,
		Pose = empty,
		Connections = {},
	}
	table.insert(
		rig.Connections,
		character.ChildAdded:Connect(function(child)
			if child.Name == "HeldTool" then
				rig.Support = supportOf(character)
				rig.Drawn = 1
			end
		end)
	)
	if not mine then
		watch(rig)
	end
	state.Rigs[character] = rig
	if mine then
		state.Mine = rig
	end
	return rig
end

local function release(rig: Rig)
	for joint, written in rig.Written do
		if Joints.Get(joint):FuzzyEq(written, 1e-4) then
			Joints.Set(joint, rig.Bases[joint])
		end
	end
	table.clear(rig.Written)
	table.clear(rig.Bases)
end

local function rest(rig: Rig)
	if next(rig.Written) then
		release(rig)
	end
	rig.Look, rig.LeftTool = 0, 0
	for _, limb in rig.Limbs do
		limb.Weight, limb.Frame, limb.Solved = 0, nil, nil
	end
end

function Posture.Unbind(state: State, character: Model)
	local rig = state.Rigs[character]
	if not rig then
		return
	end
	for _, connection in rig.Connections do
		connection:Disconnect()
	end
	release(rig)
	state.Rigs[character] = nil
	if state.Mine == rig then
		state.Mine = nil
	end
end

function Posture.Equip(rig: Rig, tool: Tools.Tool?)
	equip(rig, tool)
end

Posture.Act = act

function Posture.Hold(rig: Rig, held: boolean)
	local action = rig.Action
	if action then
		action.Held = held
	end
end

function Posture.Rebound(rig: Rig)
	local action = rig.Action
	if action then
		action.Reverse, action.Held = true, false
	end
end

function Posture.Freeze(rig: Rig, seconds: number)
	rig.FrozenUntil = math.max(rig.FrozenUntil, os.clock() + seconds)
end

function Posture.Pause(rig: Rig, seconds: number)
	rig.PausedUntil = os.clock() + seconds
	rig.Action = nil
end

function Posture.Aim(rig: Rig, direction: Vector3, aiming: boolean)
	if direction.Magnitude > 1e-3 then
		rig.Aim = rig.Root.CFrame:VectorToObjectSpace(direction.Unit)
	end
	rig.Aiming = aiming
end

function Posture.Reach(rig: Rig, point: Vector3?)
	rig.Reach = point
end

function Posture.Chest(rig: Rig): Vector3
	return rig.Torso.CFrame * rig.Center
end

function Posture.Angles(rig: Rig): (number, number)
	return rig.Pitch, rig.Yaw
end

local function base(rig: Rig, joint: Joints.Joint): CFrame
	local current = Joints.Get(joint)
	local written = rig.Written[joint]
	return if written and current:FuzzyEq(written, 1e-4) then rig.Bases[joint] else current
end

local function write(rig: Rig, joint: Joints.Joint, from: CFrame, value: CFrame)
	Joints.Set(joint, value)
	rig.Bases[joint] = from
	rig.Written[joint] = value
end

local function ease(value: number, goal: number, rate: number, dt: number): number
	return value + (goal - value) * (1 - math.exp(-rate * dt))
end

local function scaled(frame: CFrame, scale: number): CFrame
	return frame - frame.Position + frame.Position * scale
end

local function solve(
	rig: Rig,
	limb: Chain,
	target: CFrame,
	avoid: boolean,
	blend: number,
	assist: boolean?
): CFrame
	local a, b, c = limb.A, limb.B, limb.C
	local baseA, baseB, baseC = base(rig, a), base(rig, b), base(rig, c)
	local pull, limit, roll = Stance.Wrist(rig.Class, rig.Pose.Edge)
	if assist then
		pull, limit, roll = Stance.Assist(rig.Class)
	end
	local ta, tb, tc =
		Stance.Transforms(limb.Limb, target, pull, limit, if avoid then rig.Body else nil, roll)
	local solved = limb.Solved
	if solved then
		ta, tb, tc = solved[1]:Lerp(ta, blend), solved[2]:Lerp(tb, blend), solved[3]:Lerp(tc, blend)
		solved[1], solved[2], solved[3] = ta, tb, tc
	else
		limb.Solved = { ta, tb, tc }
	end
	local weight = limb.Weight
	write(rig, a, baseA, baseA:Lerp(ta, weight))
	write(rig, b, baseB, baseB:Lerp(tb, weight))
	write(rig, c, baseC, baseC:Lerp(tc, weight))
	return Stance.Reached(limb.Limb, ta, tb, tc)
end

local function unsolve(rig: Rig, limb: Chain)
	for _, joint in { limb.A, limb.B, limb.C } do
		local written = rig.Written[joint]
		if written then
			if Joints.Get(joint):FuzzyEq(written, 1e-4) then
				Joints.Set(joint, rig.Bases[joint])
			end
			rig.Written[joint], rig.Bases[joint] = nil, nil
		end
	end
	limb.Weight, limb.Frame, limb.Solved = 0, nil, nil
end

local function allowed(rig: Rig, now: number): boolean
	local humanoid, character = rig.Humanoid, rig.Character
	return humanoid.Health > 0
		and now >= rig.PausedUntil
		and character:GetAttribute("Ragdoll") ~= true
		and character:GetAttribute("RocketRiding") ~= true
		and character:GetAttribute("Pose") == nil
		and not blocked[humanoid:GetState()]
end

local function aloft(rig: Rig): boolean
	local owner = rig.Owner
	return rig.Humanoid:GetState() == Enum.HumanoidStateType.Flying
		or (owner ~= nil and owner:GetAttribute("Flying") == true)
end

local function advance(rig: Rig, dt: number, now: number)
	local action = rig.Action
	if not action or now < rig.FrozenUntil then
		return
	end
	local step = dt * action.Speed
	if action.Reverse then
		action.Elapsed -= dt * 2.5
		if action.Elapsed <= 0 then
			rig.Action = nil
		end
		return
	end
	if action.Held then
		action.Elapsed = math.min(action.Elapsed + step, action.Windup)
		return
	end
	action.Elapsed += step
	if action.Elapsed >= action.Windup + action.Active + action.Recovery then
		rig.Action = nil
	end
end

function Posture.Pose(rig: Rig, hold: Stance.Pose, view: boolean): Stance.Pose
	local action = rig.Action
	if action then
		local phase: Stance.Phase, t =
			Stance.Phase(action.Windup, action.Active, action.Recovery, action.Elapsed)
		if action.Held then
			phase, t = "Windup", math.min(1, action.Elapsed / math.max(action.Windup, 1e-3))
		end
		return Stance.Act(action.Kind, action.Style, action.Side, phase, t, hold, view)
	end
	local toward = rig.Toward
	if toward and rig.Class == "Grab" then
		return { Right = Stance.Toward(toward, toward.Magnitude), LeftOnTool = false }
	end
	return hold
end

function Posture.Striking(rig: Rig): boolean
	local action = rig.Action
	if not action or action.Held then
		return false
	end
	local phase = Stance.Phase(action.Windup, action.Active, action.Recovery, action.Elapsed)
	return phase == "Active"
end

local function follow(limb: Chain, goal: CFrame?, shown: boolean, alpha: number, rate: number, dt: number)
	if goal then
		limb.Frame = if limb.Frame then limb.Frame:Lerp(goal, alpha) else goal
	end
	limb.Weight = ease(limb.Weight, if shown then 1 else 0, rate, dt)
end

local function gait(rig: Rig, dt: number)
	local velocity = rig.Root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local grounded = rig.Humanoid.FloorMaterial ~= Enum.Material.Air
	rig.Stride += speed * strideRate * dt
	rig.Gait = ease(rig.Gait, if grounded then math.min(speed / walkSpeed, 1.6) else 0, 8, dt)
end

function Posture.Sway(rig: Rig): Vector3
	local stride = rig.Stride
	return Vector3.new(math.sin(stride) * 0.035, -math.abs(math.cos(stride)) * 0.03, 0) * rig.Gait
end

local function torso(rig: Rig, look: number): (CFrame, number, number)
	local behind = math.clamp((math.rad(165) - math.abs(rig.Yaw)) / math.rad(45), 0, 1)
	local free = rig.Class == "Grab"
	local share = if free then 0.36 else 0.5
	local ground = 1 - rig.Air
	local waistYaw = (math.clamp(rig.Yaw * share, -Posture.WaistYaw, Posture.WaistYaw) * behind + rig.Turn)
		* ground
	local waistPitch = (math.clamp(rig.Pitch * 0.45, -Posture.WaistPitch, Posture.WaistPitch) - rig.Lean)
		* ground
	local neckLimit = Posture.NeckYaw + (Posture.FlyNeckYaw - Posture.NeckYaw) * rig.Air
	local neckYaw = math.clamp(rig.Yaw * behind - waistYaw, -neckLimit, neckLimit)
	local neckPitch = math.clamp(rig.Pitch - waistPitch, -Posture.NeckDown, Posture.NeckUp) * ground
	local waist, neck, rootMotor = rig.Waist, rig.Neck, rig.RootMotor
	local waistBase, neckBase = base(rig, waist), base(rig, neck)
	local waistFinal = waistBase
		* CFrame.Angles(0, waistYaw * look, 0)
		* CFrame.Angles(waistPitch * look, 0, 0)
	write(rig, waist, waistBase, waistFinal)
	write(
		rig,
		neck,
		neckBase,
		neckBase * CFrame.Angles(0, neckYaw * look, 0) * CFrame.Angles(neckPitch * look, 0, 0)
	)
	local lower = rootMotor.C0 * base(rig, rootMotor) * rootMotor.C1:Inverse()
	local upper = lower * waist.C0 * waistFinal * waist.C1:Inverse()
	local armYaw = if free then waistYaw else math.clamp(rig.Yaw, -Posture.ArmYaw, Posture.ArmYaw) * behind
	local armPitch = if free then waistPitch + rig.Lean else Stance.Lift(rig.Pitch)
	return upper, armYaw, armPitch
end

local function arms(rig: Rig, wanted: Stance.Pose, aimFrame: CFrame, aimTurn: CFrame, dt: number)
	local scale = rig.Scale
	local striking = Posture.Striking(rig)
	local alpha = 1 - math.exp(-(if striking then Posture.SnapRate else Posture.FollowRate) * dt)
	local rate = if rig.Action then Posture.ActRate else Posture.FadeRate
	local blend = 1 - math.exp(-(if striking then Posture.SnapRate * 1.5 else Posture.SolveRate) * dt)
	local right, left = rig.Right, rig.Left
	local held = if wanted.Right then scaled(Stance.Drawn(wanted.Right, rig.Drawn), scale) else nil
	local loose = if wanted.Left and not wanted.LeftOnTool then scaled(wanted.Left, scale) else nil
	follow(right, held, held ~= nil, alpha, rate, dt)
	follow(left, loose, loose ~= nil or wanted.LeftOnTool, alpha, rate, dt)
	rig.LeftTool = ease(rig.LeftTool, if wanted.LeftOnTool then 1 else 0, 12, dt)
	local grip: CFrame? = nil
	local frame = right.Frame
	if frame and right.Weight > 0.002 then
		local kick = math.rad(rig.Kick)
		local target = CFrame.new(aimFrame * (frame.Position + Posture.Sway(rig) * scale))
			* aimTurn
			* frame.Rotation
			* CFrame.new(0, kick * 0.12, kick * 0.6)
			* CFrame.Angles(kick * 0.7, 0, 0)
		grip = solve(rig, right, target, true, blend)
	elseif right.Weight <= 0.002 and rig.Written[right.A] then
		unsolve(rig, right)
	end
	if left.Weight > 0.002 then
		local apart = if left.Frame then aimFrame * left.Frame else nil
		local onTool = if grip and rig.LeftTool > 0.002
			then Stance.Slide(
				left.Limb.A.C0.Position,
				grip,
				rig.Support or scaled(Stance.Support(rig.Class), scale),
				left.Reach
			)
			else nil
		local target = if apart and onTool then apart:Lerp(onTool, rig.LeftTool) else onTool or apart
		if target then
			solve(rig, left, target, true, blend, rig.LeftTool > 0.5)
		end
	elseif rig.Written[left.A] then
		unsolve(rig, left)
	end
end

local function stepLeg(rig: Rig, limb: Chain?, foot: Vector3?, dt: number)
	if not limb then
		return
	end
	local goal = if foot then CFrame.new(limb.Limb.A.C0.Position + foot * rig.Scale) else nil
	follow(limb, goal, goal ~= nil, 1 - math.exp(-40 * dt), 14, dt)
	if limb.Frame and limb.Weight > 0.002 then
		solve(rig, limb, limb.Frame, false, 1)
	elseif rig.Written[limb.A] then
		unsolve(rig, limb)
	end
end

local function idle(rig: Rig): boolean
	if rig.Look >= 0.002 then
		return false
	end
	for _, limb in rig.Limbs do
		if limb.Weight >= 0.002 then
			return false
		end
	end
	return true
end

function Posture.Update(rig: Rig, dt: number, now: number)
	local ok = allowed(rig, now)
	advance(rig, dt, now)
	gait(rig, dt)
	rig.Kick = ease(rig.Kick, 0, 11, dt)
	rig.Drawn = ease(rig.Drawn, 0, 10, dt)
	local raised = rig.Aiming or now < rig.RaisedUntil
	rig.Raised = ease(rig.Raised, if raised then 1 else 0, 8, dt)
	local aim = rig.Aim
	local yaw = math.atan2(-aim.X, -aim.Z)
	local pitch = math.asin(math.clamp(aim.Y, -0.98, 0.98))
	local rate = if rig.Local then 22 else 12
	local delta = (yaw - rig.Yaw + math.pi) % (2 * math.pi) - math.pi
	rig.Yaw = (rig.Yaw + delta * (1 - math.exp(-rate * dt)) + math.pi) % (2 * math.pi) - math.pi
	rig.Pitch = ease(rig.Pitch, pitch, rate, dt)
	rig.Look = ease(rig.Look, if ok then 1 else 0, Posture.FadeRate, dt)
	rig.Air = ease(rig.Air, if aloft(rig) then 1 else 0, 8, dt)
	if idle(rig) then
		rest(rig)
		return
	end
	rig.Turn = ease(rig.Turn, rig.Pose.Turn or 0, if rig.Action then 26 else 10, dt)
	rig.Lean = ease(rig.Lean, rig.Pose.Lean or 0, 22, dt)
	local upper, armYaw, armPitch = torso(rig, rig.Look)
	local toolPitch = if Stance.Aimed(rig.Class)
		then math.clamp(rig.Pitch, -Posture.ArmPitch, Posture.ArmPitch)
		else armPitch
	local center = rig.Center
	local up = upper:VectorToObjectSpace(Vector3.yAxis)
	local function frameAt(tilt: number): CFrame
		local flat = CFrame.Angles(0, armYaw, 0) * CFrame.Angles(tilt, 0, 0)
		return CFrame.lookAt(center, center + upper:VectorToObjectSpace(flat.LookVector), up)
	end
	local aimFrame = frameAt(armPitch)
	local aimTurn = if toolPitch == armPitch then aimFrame.Rotation else frameAt(toolPitch).Rotation
	local reach = rig.Reach
	rig.Toward = if reach
		then (rig.Torso.CFrame * aimFrame):PointToObjectSpace(reach) / rig.Scale - Vector3.new(0.75, 0, 0)
		else nil
	local wanted = if ok then Posture.Pose(rig, Stance.Hold(rig.Class, rig.Raised), false) else empty
	rig.Pose = wanted
	arms(rig, wanted, aimFrame, aimTurn, dt)
	stepLeg(rig, rig.RightLeg, wanted.Foot, dt)
	stepLeg(rig, rig.LeftLeg, wanted.LeftFoot, dt)
end

function Posture.Step(state: State, dt: number)
	debug.profilebegin("Sandbox Posture")
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for character, rig in state.Rigs do
		if character.Parent == nil then
			continue
		end
		if not rig.Local and (rig.Root.Position - eye).Magnitude > Posture.Range then
			rest(rig)
			continue
		end
		Posture.Update(rig, dt, now)
	end
	debug.profileend()
end

return Posture
