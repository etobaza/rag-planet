--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stance = require(ReplicatedStorage.Sandbox.Stance)
local Posture = require(script.Parent.Posture)

type Arm = { Frame: CFrame?, Weight: number, Names: { string } }

export type State = {
	Model: Model?,
	Character: Model?,
	Parts: { [string]: BasePart },
	Held: Model?,
	Copy: Model?,
	CopyParts: { BasePart },
	CopyOffsets: { CFrame },
	CopyGrip: CFrame,
	CopyMuzzle: Attachment?,
	Right: Arm,
	Left: Arm,
	RightLeg: Arm,
	LeftLeg: Arm,
	OnTool: number,
	Lag: CFrame,
	Drift: Vector3,
	Dip: number,
	DipSpeed: number,
	Sprint: number,
	Shown: boolean,
	List: { BasePart },
	Frames: { CFrame },
}

local Viewmodel = {
	Scale = 0.3,
	Thin = Vector3.new(0.62, 1, 0.62),
	Leg = Vector3.new(0.8, 1, 0.8),
	Hip = Vector3.new(0.35, -1.25, 0),
	HipTilt = math.rad(18),
	Lower = Vector3.new(0, -1.5, 0.45),
	LagRate = 18,
	SwayLimit = math.rad(5),
	FollowRate = 18,
	SnapRate = 60,
}

local rightArm = { "RightUpperArm", "RightLowerArm", "RightHand" }
local leftArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }
local rightLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local leftLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" }
local kept: { [string]: boolean } = {
	RightGripAttachment = true,
	LeftGripAttachment = true,
}

local function arm(names: { string }): Arm
	return { Frame = nil, Weight = 0, Names = names }
end

function Viewmodel.New(): State
	return {
		Model = nil,
		Character = nil,
		Parts = {},
		Held = nil,
		Copy = nil,
		CopyParts = {},
		CopyOffsets = {},
		CopyGrip = CFrame.identity,
		CopyMuzzle = nil,
		Right = arm(rightArm),
		Left = arm(leftArm),
		RightLeg = arm(rightLeg),
		LeftLeg = arm(leftLeg),
		OnTool = 0,
		Lag = CFrame.identity,
		Drift = Vector3.zero,
		Dip = 0,
		DipSpeed = 0,
		Sprint = 0,
		Shown = false,
		List = {},
		Frames = {},
	}
end

local function strip(part: BasePart)
	for _, child in part:GetChildren() do
		local keep = child:IsA("SurfaceAppearance")
			or child:IsA("SpecialMesh")
			or (child:IsA("Attachment") and kept[child.Name])
		if not keep then
			child:Destroy()
		end
	end
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Massless = true
	part.LocalTransparencyModifier = 1
end

function Viewmodel.Clear(state: State)
	if state.Model then
		state.Model:Destroy()
	end
	state.Model, state.Character, state.Held, state.Copy, state.CopyMuzzle = nil, nil, nil, nil, nil
	state.Shown = false
	table.clear(state.Parts)
	table.clear(state.CopyParts)
	table.clear(state.CopyOffsets)
end

local function build(state: State, character: Model)
	Viewmodel.Clear(state)
	local model = Instance.new("Model")
	model.Name = "SandboxViewmodel"
	local humanoid = Instance.new("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.Parent = model
	for _, list in { rightArm, leftArm, rightLeg, leftLeg } do
		local thin = if list == rightArm or list == leftArm then Viewmodel.Thin else Viewmodel.Leg
		for _, name in list do
			local source = character:FindFirstChild(name)
			if source and source:IsA("BasePart") then
				local copy = source:Clone()
				strip(copy)
				copy.Size = source.Size * Viewmodel.Scale * thin
				copy.Parent = model
				state.Parts[name] = copy
			end
		end
	end
	for _, class in { "Shirt", "Pants", "BodyColors" } do
		local source = character:FindFirstChildOfClass(class)
		if source then
			source:Clone().Parent = model
		end
	end
	state.Model, state.Character = model, character
end

local function copyTool(state: State, held: Model?)
	if state.Copy then
		state.Copy:Destroy()
	end
	state.Copy, state.Held, state.CopyMuzzle = nil, held, nil
	table.clear(state.CopyParts)
	table.clear(state.CopyOffsets)
	local model = state.Model
	if not held or not model then
		return
	end
	local copy = held:Clone()
	for _, item in copy:GetDescendants() do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") or item:IsA("Trail") then
			item:Destroy()
		end
	end
	copy:ScaleTo(copy:GetScale() * Viewmodel.Scale * Stance.ViewTool)
	local handle = copy.PrimaryPart
	if not handle then
		copy:Destroy()
		return
	end
	local grip = handle:FindFirstChild("Grip")
	local muzzle = handle:FindFirstChild("Muzzle")
	state.CopyGrip = if grip and grip:IsA("Attachment") then grip.CFrame else CFrame.identity
	state.CopyMuzzle = if muzzle and muzzle:IsA("Attachment") then muzzle else nil
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CastShadow = false
			item.LocalTransparencyModifier = 1
			table.insert(state.CopyParts, item)
			table.insert(state.CopyOffsets, handle.CFrame:ToObjectSpace(item.CFrame))
		end
	end
	copy.Parent = model
	state.Copy = copy
end

local function ease(value: number, goal: number, rate: number, dt: number): number
	return value + (goal - value) * (1 - math.exp(-rate * dt))
end

local function scaled(frame: CFrame, scale: number): CFrame
	return frame - frame.Position + frame.Position * scale
end

local function reveal(state: State, limb: Arm, shown: boolean, from: number)
	for index, name in limb.Names do
		local level = if shown and index >= from then 0 else 1
		local part = state.Parts[name]
		if part and part.LocalTransparencyModifier ~= level then
			part.LocalTransparencyModifier = level
		end
	end
end

local function follow(limb: Arm, goal: CFrame?, shown: boolean, alpha: number, rate: number, dt: number)
	if goal then
		limb.Frame = if limb.Frame then limb.Frame:Lerp(goal, alpha) else goal
	end
	limb.Weight = ease(limb.Weight, if shown then 1 else 0, rate, dt)
	if limb.Weight < 0.01 and not shown then
		limb.Weight, limb.Frame = 0, nil
	end
end

local function place(
	state: State,
	rig: Posture.Rig,
	limb: Arm,
	chain: Posture.Chain,
	base: CFrame,
	origin: Vector3,
	target: CFrame,
	assist: boolean?
): CFrame
	local pull, limit, roll = Stance.ViewWrist(rig.Class, rig.Pose.Edge)
	if assist then
		pull, limit, roll = Stance.Assist(rig.Class)
	end
	local ta, tb, tc = Stance.Transforms(chain.Limb, target, pull, limit, nil, roll)
	local links = chain.Limb
	local upper = links.A.C0 * ta * links.A.C1:Inverse()
	local lower = upper * links.B.C0 * tb * links.B.C1:Inverse()
	local hand = lower * links.C.C0 * tc * links.C.C1:Inverse()
	for index, frame in { upper, lower, hand } do
		local part = state.Parts[limb.Names[index]]
		if part then
			table.insert(state.List, part)
			table.insert(state.Frames, base * scaled(frame - origin, Viewmodel.Scale))
		end
	end
	return hand
end

local function lowered(frame: CFrame, weight: number): CFrame
	return frame + Viewmodel.Lower * (1 - weight)
end

local function motion(state: State, rig: Posture.Rig, view: CFrame, sprinting: boolean, dt: number): CFrame
	state.Lag = state.Lag:Lerp(view.Rotation, 1 - math.exp(-Viewmodel.LagRate * dt))
	local axis, angle = (view.Rotation:Inverse() * state.Lag):ToAxisAngle()
	local sway = CFrame.fromAxisAngle(axis, math.clamp(angle, -Viewmodel.SwayLimit, Viewmodel.SwayLimit))
	local velocity = view:VectorToObjectSpace(rig.Root.AssemblyLinearVelocity)
	local drift = Vector3.new(
		math.clamp(-velocity.X * 0.0035, -0.07, 0.07),
		math.clamp(-velocity.Y * 0.003, -0.1, 0.1),
		math.clamp(velocity.Z * 0.002, -0.05, 0.05)
	)
	state.Drift = state.Drift:Lerp(drift, 1 - math.exp(-8 * dt))
	local humanoid = rig.Humanoid
	local moving = humanoid.MoveDirection.Magnitude > 0.1 and humanoid.FloorMaterial ~= Enum.Material.Air
	local running = sprinting and moving and rig.Action == nil and rig.Raised < 0.3
	state.Sprint = ease(state.Sprint, if running then 1 else 0, 8, dt)
	local sprint = state.Sprint
	local shift = Posture.Sway(rig) * 1.6 + state.Drift + Vector3.new(-0.06, -0.12, 0) * sprint
	return view
		* sway
		* CFrame.new((shift - Stance.Eye) * rig.Scale * Viewmodel.Scale)
		* CFrame.Angles(-0.2 * sprint, 0.3 * sprint, 0)
end

local function carry(state: State, rig: Posture.Rig, hand: CFrame?, base: CFrame)
	local copy = state.Copy
	if not copy then
		return
	end
	local shown = hand ~= nil and copy.PrimaryPart ~= nil
	if hand and shown then
		local at = base
			* scaled(hand * rig.Right.Limb.End - rig.Center, Viewmodel.Scale)
			* state.CopyGrip:Inverse()
		for index, part in state.CopyParts do
			table.insert(state.List, part)
			table.insert(state.Frames, at * state.CopyOffsets[index])
		end
	end
	local level = if shown then 0 else 1
	for _, part in state.CopyParts do
		if part.LocalTransparencyModifier ~= level then
			part.LocalTransparencyModifier = level
		end
	end
end

local function prepare(state: State, rig: Posture.Rig, camera: Camera)
	if state.Character ~= rig.Character or not state.Model then
		build(state, rig.Character)
	end
	local model = state.Model :: Model
	local held = rig.Character:FindFirstChild("HeldTool")
	local source = if held and held:IsA("Model") then held else nil
	if source ~= state.Held then
		copyTool(state, source)
	end
	if model.Parent ~= camera then
		state.Lag = camera.CFrame.Rotation
		state.Drift = Vector3.zero
		for _, limb in { state.Right, state.Left, state.RightLeg, state.LeftLeg } do
			limb.Frame, limb.Weight = nil, 0
		end
		model.Parent = camera
	end
end

local function hide(state: State)
	state.Shown = false
	if state.Model and state.Model.Parent then
		state.Model.Parent = nil
	end
end

local function hands(state: State, rig: Posture.Rig, pose: Stance.Pose, base: CFrame, dt: number)
	local scale = rig.Scale
	local alpha = 1
		- math.exp(-(if Posture.Striking(rig) then Viewmodel.SnapRate else Viewmodel.FollowRate) * dt)
	local rate = if rig.Action then 30 else 12
	local right, left = state.Right, state.Left
	local held = if pose.Right then Stance.Drawn(pose.Right, rig.Drawn) else nil
	local apart = if pose.Left and not pose.LeftOnTool then pose.Left else nil
	follow(right, held, held ~= nil, alpha, rate, dt)
	follow(left, apart, apart ~= nil or (pose.LeftOnTool and held ~= nil), alpha, rate, dt)
	state.OnTool = ease(state.OnTool, if pose.LeftOnTool then 1 else 0, 12, dt)
	local origin = CFrame.new(rig.Center)
	local dropRight = Stance.ViewShoulder * scale
	local dropLeft = dropRight * Vector3.new(-1, 1, 1)
	local grip: CFrame? = nil
	local hand: CFrame? = nil
	local frame = right.Frame
	if frame and right.Weight > 0.01 then
		local kick = math.rad(rig.Kick)
		local target = origin
			* scaled(lowered(frame, right.Weight), scale)
			* CFrame.new(0, kick * 0.1, kick * 0.5)
			* CFrame.Angles(kick * 0.8, 0, 0)
		local placed = place(state, rig, right, rig.Right, base, rig.Center - dropRight, target - dropRight)
		local reached = placed + dropRight
		hand, grip = reached, reached * rig.Right.Limb.End
	end
	reveal(state, right, hand ~= nil, 2)
	local other: CFrame? = nil
	if left.Weight > 0.01 then
		local loose = if left.Frame then origin * scaled(lowered(left.Frame, left.Weight), scale) else nil
		local onTool = if grip and state.OnTool > 0.002
			then Stance.Slide(
				rig.Left.Limb.A.C0.Position,
				grip - dropLeft,
				Stance.ViewSupport(rig.Class, rig.Support or scaled(Stance.Support(rig.Class), scale)),
				rig.Left.Reach
			) + dropLeft
			else nil
		other = if loose and onTool then loose:Lerp(onTool, state.OnTool) else onTool or loose
		if other then
			place(
				state,
				rig,
				left,
				rig.Left,
				base,
				rig.Center - dropLeft,
				other - dropLeft,
				state.OnTool > 0.5
			)
		end
	end
	reveal(state, left, other ~= nil, 2)
	carry(state, rig, hand, base)
end

local function leg(
	state: State,
	rig: Posture.Rig,
	limb: Arm,
	chain: Posture.Chain?,
	foot: Vector3?,
	side: number,
	base: CFrame,
	dt: number
)
	if not chain then
		return
	end
	local hip = chain.Limb.A.C0.Position
	local goal = if foot then CFrame.new(hip + foot * rig.Scale) else nil
	follow(limb, goal, goal ~= nil, 1 - math.exp(-40 * dt), 14, dt)
	local frame = limb.Frame
	local shown = frame ~= nil and limb.Weight > 0.05
	if frame and shown then
		local seat = base
			* CFrame.new(
				(Viewmodel.Hip * Vector3.new(side, 1, 1) + Stance.Eye + Viewmodel.Lower * (1 - limb.Weight))
					* rig.Scale
					* Viewmodel.Scale
			)
			* CFrame.Angles(Viewmodel.HipTilt, 0, 0)
		place(state, rig, limb, chain, seat, hip, frame)
	end
	reveal(state, limb, shown, 1)
end

function Viewmodel.Step(state: State, rig: Posture.Rig?, visible: boolean, sprinting: boolean, dt: number)
	local camera = workspace.CurrentCamera
	if not visible or not rig or not camera or rig.Look < 0.5 then
		hide(state)
		return
	end
	prepare(state, rig, camera)
	state.Shown = true
	local hold = Stance.View(rig.Class, if rig.Aiming then rig.Raised else 0)
	local pose = Posture.Pose(rig, hold, true)
	local base = motion(state, rig, camera.CFrame, sprinting, dt)
	table.clear(state.List)
	table.clear(state.Frames)
	hands(state, rig, pose, base, dt)
	leg(state, rig, state.RightLeg, rig.RightLeg, pose.Foot, 1, base, dt)
	leg(state, rig, state.LeftLeg, rig.LeftLeg, pose.LeftFoot, -1, base, dt)
	workspace:BulkMoveTo(state.List, state.Frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Viewmodel.Muzzle(state: State): Vector3?
	local camera = workspace.CurrentCamera
	local muzzle = state.CopyMuzzle
	if not state.Shown or not camera or not muzzle or not muzzle.Parent or state.Right.Weight < 0.5 then
		return nil
	end
	local eye = camera.CFrame.Position
	return eye + (muzzle.WorldPosition - eye) / Viewmodel.Scale
end

return Viewmodel
