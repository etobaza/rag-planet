--!strict

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Aim = require(script.Parent.Aim)
local Feel = require(script.Parent.Feel)
local Types = require(script.Parent.Types)

export type Hooks = {
	Changed: (holding: boolean) -> (),
	Sound: (category: string, key: string, at: Vector3?, volume: number?) -> (),
	Pitch: (degrees: number) -> (),
	Notice: (text: string) -> (),
	Throw: () -> (),
}

export type State = {
	Hooks: Hooks,
	Part: BasePart?,
	Model: Model?,
	Pending: BasePart?,
	Cancelled: boolean,
	Distance: number,
	Floor: number,
	Mass: number,
	Turn: number,
	TurnSpeed: number,
	Push: number,
	Spin: number,
	Relative: CFrame,
	Target: Vector3,
	Swing: Vector3,
	Meter: number,
	TearAt: number,
	ShoveAt: number,
	ArmsAt: number,
	AltAt: number,
	AltFrom: Vector2,
	Grip: Attachment,
	RopeEnd: Attachment,
	RopeStart: Attachment,
	Beam: Beam,
	Align: AlignPosition,
	Orient: AlignOrientation,
	ArmTarget: Attachment,
	Arms: { IKControl },
	RopeShade: number,
	Params: RaycastParams,
	Exclude: { Instance },
}

local Hand = {}
local heldInputs = ReplicatedStorage.Sandbox.HeldInputs
local distanceAction = heldInputs.Distance
local turnAction = heldInputs.Turn
local ropeColor = Color3.fromRGB(198, 164, 112)
local wheelAction = "SandboxHoldDistance"
local clickSeconds, clickPixels = 0.2, 6

local function attachment(name: string): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	return made
end

function Hand.New(hooks: Hooks): State
	local grip, ropeEnd, ropeStart =
		attachment("SandboxGrip"), attachment("SandboxRopeEnd"), attachment("SandboxRope")
	local beam = Instance.new("Beam")
	beam.Name = "SandboxRope"
	beam.Attachment0, beam.Attachment1 = ropeStart, ropeEnd
	beam.Color = ColorSequence.new(ropeColor)
	beam.Width0, beam.Width1 = 0.16, 0.1
	beam.Segments = 12
	beam.FaceCamera = true
	beam.LightInfluence = 1
	beam.Enabled = false
	local align = Instance.new("AlignPosition")
	align.Name = "SandboxHold"
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = grip
	align.MaxVelocity = Feel.HoldSpeed
	align.Responsiveness = Feel.HoldResponse
	align.Enabled = false
	local orient = Instance.new("AlignOrientation")
	orient.Name = "SandboxTurn"
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = grip
	orient.Responsiveness = Feel.HoldResponse / 2
	orient.Enabled = false
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	return {
		Hooks = hooks,
		Part = nil,
		Model = nil,
		Pending = nil,
		Cancelled = false,
		Distance = 10,
		Floor = Feel.HoldMin,
		Mass = 1,
		Turn = 0,
		TurnSpeed = 0,
		Push = 0,
		Spin = 0,
		Relative = CFrame.identity,
		Target = Vector3.zero,
		Swing = Vector3.zero,
		Meter = 0,
		TearAt = 0,
		ShoveAt = 0,
		ArmsAt = -1,
		AltAt = 0,
		AltFrom = Vector2.zero,
		Grip = grip,
		RopeEnd = ropeEnd,
		RopeStart = ropeStart,
		Beam = beam,
		Align = align,
		Orient = orient,
		ArmTarget = attachment("SandboxShove"),
		Arms = {},
		RopeShade = -1,
		Params = params,
		Exclude = {},
	}
end

local function arm(humanoid: Humanoid, character: Model, side: string, target: Attachment): IKControl?
	local upper = character:FindFirstChild(side .. "UpperArm")
	local hand = character:FindFirstChild(side .. "Hand")
	if not upper or not hand or not upper:IsA("BasePart") or not hand:IsA("BasePart") then
		return nil
	end
	local control = Instance.new("IKControl")
	control.Name = "SandboxShove" .. side
	control.Type = Enum.IKControlType.Position
	control.ChainRoot = upper
	control.EndEffector = hand
	control.Target = target
	control.Weight = 0
	control.Enabled = false
	control.Parent = humanoid
	return control
end

function Hand.Bind(state: State, character: Model?, humanoid: Humanoid?)
	for _, control in state.Arms do
		control:Destroy()
	end
	table.clear(state.Arms)
	local hand = character
		and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if hand and hand:IsA("BasePart") then
		state.RopeStart.Parent = hand
		state.Beam.Parent = hand
	else
		state.RopeStart.Parent = nil
		state.Beam.Parent = nil
	end
	state.ArmTarget.Parent = workspace.Terrain
	if character and humanoid then
		for _, side in { "Left", "Right" } do
			local control = arm(humanoid, character, side, state.ArmTarget)
			if control then
				table.insert(state.Arms, control)
			end
		end
	end
end

local function npcOf(part: Instance): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("Npc") ~= nil then
		return model
	end
	return nil
end

local function grabbable(part: Instance): boolean
	local sandbox = workspace:FindFirstChild("Sandbox")
	return part:IsA("BasePart") and not part.Anchored and sandbox ~= nil and part:IsDescendantOf(sandbox)
end

local function riding(state: State, aim: Aim.State, model: Instance): boolean
	local root = aim.Root
	if not root then
		return false
	end
	table.clear(state.Exclude)
	if aim.Character then
		table.insert(state.Exclude, aim.Character)
	end
	state.Params.FilterDescendantsInstances = state.Exclude
	local under = workspace:Spherecast(root.Position, 1.8, Vector3.new(0, -4.5, 0), state.Params)
	return under ~= nil and under.Instance:IsDescendantOf(model)
end

function Hand.Holding(state: State): boolean
	return state.Part ~= nil
end

function Hand.Busy(state: State): boolean
	return state.Part ~= nil or state.Pending ~= nil
end

function Hand.Active(state: State): boolean
	return state.Part ~= nil or state.Pending ~= nil or os.clock() - state.ArmsAt < Feel.ShoveArms
end

local function wheel(state: State)
	ContextActionService:BindActionAtPriority(
		wheelAction,
		function(_name: string, inputState: Enum.UserInputState, input: InputObject)
			if inputState ~= Enum.UserInputState.Change or not state.Part then
				return Enum.ContextActionResult.Pass
			end
			state.Distance =
				math.clamp(state.Distance + input.Position.Z * Feel.HoldStep, state.Floor, Feel.HoldMax)
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 1,
		Enum.UserInputType.MouseWheel
	)
end

local function hide(state: State)
	state.Beam.Enabled = false
	state.RopeEnd.Parent = nil
	state.RopeShade = -1
end

local function detach(state: State)
	state.Align.Enabled = false
	state.Orient.Enabled = false
	state.Align.Parent = nil
	state.Orient.Parent = nil
	state.Grip.Parent = nil
	hide(state)
end

local function finish(state: State, velocity: Vector3)
	local held = state.Part ~= nil
	detach(state)
	state.Part, state.Model = nil, nil
	state.Cancelled = state.Pending ~= nil
	state.Meter, state.Push, state.Spin, state.TurnSpeed = 0, 0, 0, 0
	heldInputs.Enabled = false
	ContextActionService:UnbindAction(wheelAction)
	if held then
		Packets.GrabEnd:Fire(velocity)
		state.Hooks.Changed(false)
	end
end

local function measure(part: BasePart, model: Model?): (number, number)
	if model then
		return Ragdoll.Mass(model), 5
	end
	local size = part.Size
	return part.AssemblyMass, math.max(size.X, size.Y, size.Z)
end

local function attach(state: State, aim: Aim.State, part: BasePart, model: Model?, point: Vector3)
	local mass, size = measure(part, model)
	state.Part, state.Model, state.Mass = part, model, mass
	local origin, direction = Aim.Ray(aim)
	local head = aim.Head or aim.Root
	local along = if head then math.max(0, (head.Position - origin):Dot(direction)) else 0
	state.Floor = Feel.HoldFloor(size)
	state.Distance = Feel.HoldDistance((point - origin):Dot(direction) - along, size)
	local yaw = math.atan2(-direction.X, -direction.Z)
	state.Relative = CFrame.Angles(0, -yaw, 0) * part.CFrame.Rotation
	state.Turn, state.TurnSpeed, state.Meter = 0, 0, 0
	state.Target, state.Swing = point, Vector3.zero
	state.Grip.CFrame = CFrame.new(part.CFrame:PointToObjectSpace(point))
	state.Grip.Parent = part
	state.Align.Position = point
	state.Align.MaxForce = mass * Feel.HoldAccel
	state.Orient.CFrame = part.CFrame.Rotation
	state.Orient.MaxTorque = mass * Feel.HoldAccel * size
	state.Align.Parent, state.Orient.Parent = part, part
	state.Align.Enabled, state.Orient.Enabled = true, true
	heldInputs.Enabled = true
	wheel(state)
	state.Hooks.Changed(true)
end

local function rope(state: State, part: BasePart, point: Vector3)
	state.RopeEnd.CFrame = CFrame.new(part.CFrame:PointToObjectSpace(point))
	state.RopeEnd.Parent = part
	state.Beam.Enabled = state.RopeStart.Parent ~= nil
end

function Hand.Grab(state: State, context: Types.Context, aim: Aim.State)
	if Hand.Busy(state) then
		return
	end
	local hit = Aim.Target(aim, Feel.GrabReach)
	local part = hit and hit.Instance
	if not hit or not part or not part:IsA("BasePart") or not grabbable(part) then
		state.Hooks.Notice("Nothing to grab")
		return
	end
	local model = npcOf(part)
	if riding(state, aim, model or part) then
		state.Hooks.Notice("You are standing on it")
		return
	end
	local point = hit.Position
	state.Pending, state.Cancelled = part, false
	rope(state, part, point)
	state.Hooks.Sound("Gadget", "GrabStart", point)
	context.Feedback.Haptic("Light")
	task.spawn(function()
		local ok = Packets.GrabStart:Fire(part, point)
		state.Pending = nil
		if state.Cancelled then
			state.Cancelled = false
			if ok then
				Packets.GrabEnd:Fire(Vector3.zero)
			end
			return
		end
		if not ok or not part.Parent then
			hide(state)
			state.Hooks.Notice("Can't grab that")
			return
		end
		attach(state, aim, part, model, part.CFrame:PointToWorldSpace(state.RopeEnd.CFrame.Position))
		aim.Held = model or part
	end)
end

function Hand.Drop(state: State, aim: Aim.State?)
	if aim then
		aim.Held = nil
	end
	finish(state, Vector3.zero)
end

local function launch(state: State, velocity: Vector3)
	local model, part = state.Model, state.Part
	if model then
		for _, item in model:GetChildren() do
			if item:IsA("BasePart") and not item.Anchored then
				item.AssemblyLinearVelocity = velocity
			end
		end
	elseif part then
		part.AssemblyLinearVelocity = velocity
	end
end

function Hand.Throw(state: State, context: Types.Context, aim: Aim.State)
	local part = state.Part
	if not part then
		return
	end
	local _, direction = Aim.Ray(aim)
	local current = part.AssemblyLinearVelocity
	local velocity = current:Lerp(state.Swing, 0.5) + direction * Feel.ThrowBoost * Feel.Lightness(state.Mass)
	if velocity.Magnitude > Feel.ThrowCap then
		velocity = velocity.Unit * Feel.ThrowCap
	end
	launch(state, velocity)
	aim.Held = nil
	finish(state, velocity)
	state.Hooks.Pitch(-0.25)
	state.Hooks.Throw()
	state.Hooks.Sound("Body", "Whoosh", part.Position)
	context.Feedback.Haptic("Medium")
end

local function arms(state: State, aim: Aim.State, point: Vector3)
	local root = aim.Root
	if #state.Arms == 0 or not root then
		return
	end
	state.ArmsAt = os.clock()
	local reach = (point - root.Position)
	local forward = if reach.Magnitude > 0.1 then reach.Unit else root.CFrame.LookVector
	state.ArmTarget.WorldPosition = root.Position + forward * 2.6 + Vector3.yAxis * 0.5
	for _, control in state.Arms do
		control.Enabled = true
	end
end

function Hand.Shove(state: State, context: Types.Context, aim: Aim.State, toolId: number)
	local now = os.clock()
	if Hand.Busy(state) or now - state.ShoveAt < Feel.ShoveCooldown then
		return
	end
	state.ShoveAt = now
	local origin, direction = Aim.Ray(aim)
	local hit = Aim.Target(aim, Feel.ShoveReach)
	arms(state, aim, if hit then hit.Position else origin + direction * Feel.ShoveReach)
	state.Hooks.Pitch(0.35)
	context.Feedback.Shake(0.04)
	state.Hooks.Sound("Body", "Whoosh", nil)
	if not hit or not hit.Instance:IsA("BasePart") then
		return
	end
	local part = hit.Instance :: BasePart
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local push = (
		(if flat.Magnitude > 0.01 then flat.Unit else -Vector3.zAxis) + Vector3.yAxis * Feel.ShoveLift
	).Unit
	if not part.Anchored and part.ReceiveAge == 0 then
		local model = npcOf(part)
		if model then
			Ragdoll.Shove(model, part, push * Feel.ShoveSpeed * Ragdoll.Mass(model))
		else
			part:ApplyImpulseAtPosition(push * Feel.ShoveImpulse(part.AssemblyMass), hit.Position)
		end
	end
	Packets.ToolHit:Fire(toolId, part, hit.Position, push)
	state.Hooks.Sound("Hit", "Shove", hit.Position)
	context.Feedback.Haptic("Light")
end

function Hand.AltDown(state: State, context: Types.Context, aim: Aim.State, toolId: number)
	if aim.Centered then
		if state.Part then
			Hand.Throw(state, context, aim)
		else
			Hand.Shove(state, context, aim, toolId)
		end
		return
	end
	state.AltAt = os.clock()
	state.AltFrom = UserInputService:GetMouseLocation()
end

function Hand.AltUp(state: State, context: Types.Context, aim: Aim.State, toolId: number)
	if aim.Centered or state.AltAt == 0 then
		return
	end
	local quick = os.clock() - state.AltAt <= clickSeconds
		and (UserInputService:GetMouseLocation() - state.AltFrom).Magnitude <= clickPixels
	state.AltAt = 0
	if not quick then
		return
	end
	if state.Part then
		Hand.Throw(state, context, aim)
	else
		Hand.Shove(state, context, aim, toolId)
	end
end

function Hand.Nudge(state: State, direction: number)
	state.Push = math.clamp(direction, -1, 1)
end

function Hand.Spin(state: State, direction: number)
	state.Spin = math.clamp(direction, -1, 1)
end

local function tear(state: State, context: Types.Context, part: BasePart, now: number)
	local model = state.Model
	local limb = Body.Parts[part.Name]
	local cost = limb and Feel.TearCost(limb)
	if not model or not limb or not cost or now - state.TearAt < 0.6 then
		return
	end
	local root = model:FindFirstChild(Body.Roots[limb])
	if not root or root:GetAttribute("Severed") then
		return
	end
	if state.Meter < cost * Feel.TearScale then
		return
	end
	state.Meter, state.TearAt = 0, now
	Packets.HandTear:Fire(part)
	context.Feedback.Kick(0.9)
	context.Feedback.Shake(0.12)
	context.Feedback.Marker(true)
	context.Feedback.Haptic("Heavy")
	state.Hooks.Sound("Goo", "Rip", part.Position)
	task.delay(0.3, function()
		if state.Model == model then
			state.Mass = Ragdoll.Mass(model)
			state.Align.MaxForce = state.Mass * Feel.HoldAccel
		end
	end)
end

local function shade(state: State, length: number)
	local level = math.round(math.clamp((length - 2) / 3, 0, 1) * 10) / 10
	if level ~= state.RopeShade then
		state.RopeShade = level
		state.Beam.Transparency = NumberSequence.new(1 - level * 0.85)
	end
end

local function drawRope(state: State, velocity: Vector3)
	local start, ending = state.RopeStart, state.RopeEnd
	if not state.Beam.Enabled or not start.Parent or not ending.Parent then
		return
	end
	local from, to = start.WorldPosition, ending.WorldPosition
	local span = to - from
	local length = span.Magnitude
	if length < 0.05 then
		return
	end
	local sag = math.clamp(length * 0.06, 0.15, 2.5) / math.max(length / 3, 0.1)
	local lag = velocity * 0.004
	local forward = span.Unit
	local out = (forward - Vector3.yAxis * sag - lag).Unit
	local back = (forward + Vector3.yAxis * sag - lag).Unit
	start.WorldCFrame = CFrame.lookAlong(from, out) * CFrame.Angles(0, math.pi / 2, 0)
	ending.WorldCFrame = CFrame.lookAlong(to, back) * CFrame.Angles(0, math.pi / 2, 0)
	state.Beam.CurveSize0, state.Beam.CurveSize1 = length / 3, length / 3
	shade(state, length)
end

local function steer(state: State, dt: number)
	local push = distanceAction:GetState() :: number
	local input = if math.abs(state.Push) > 0 then state.Push else push
	if input ~= 0 then
		state.Distance = math.clamp(state.Distance + input * Feel.HoldRate * dt, state.Floor, Feel.HoldMax)
	end
	local turn = if state.Spin ~= 0 then state.Spin else turnAction:GetState() :: number
	state.TurnSpeed = Feel.Ease(state.TurnSpeed, turn * Feel.TurnRate, 8, dt)
	state.Turn += state.TurnSpeed * dt
end

local function aimPoint(state: State, aim: Aim.State, part: BasePart): Vector3
	local origin, direction = Aim.Ray(aim)
	local head = aim.Head or aim.Root
	local from = if head then head.Position else origin
	local along = math.max(0, (from - origin):Dot(direction))
	local target = origin + direction * (along + state.Distance)
	table.clear(state.Exclude)
	if aim.Character then
		table.insert(state.Exclude, aim.Character)
	end
	table.insert(state.Exclude, state.Model or part)
	state.Params.FilterDescendantsInstances = state.Exclude
	local offset = target - from
	local wall = workspace:Raycast(from, offset, state.Params)
	if wall and offset.Magnitude > 0 then
		target = wall.Position - offset.Unit * 1.5
	end
	local yaw = math.atan2(-direction.X, -direction.Z)
	state.Orient.CFrame = CFrame.Angles(0, yaw + state.Turn, 0) * state.Relative
	return target
end

local function lost(aim: Aim.State, part: BasePart): boolean
	local root = aim.Root
	if not part.Parent or not part:IsDescendantOf(workspace) or part.Anchored or not root then
		return true
	end
	return (part.Position - root.Position).Magnitude > Feel.GrabReach + 30
end

local function stepArms(state: State, aim: Aim.State, now: number)
	local progress = (now - state.ArmsAt) / Feel.ShoveArms
	if #state.Arms == 0 or state.ArmsAt < 0 then
		return
	end
	if progress >= 1 then
		for _, control in state.Arms do
			control.Weight = 0
			control.Enabled = false
		end
		state.ArmsAt = -1
		return
	end
	local root = aim.Root
	if root then
		state.ArmTarget.WorldPosition = root.Position + root.CFrame.LookVector * 2.6 + Vector3.yAxis * 0.5
	end
	local weight = math.sin(math.pi * progress)
	for _, control in state.Arms do
		control.Weight = weight
	end
end

function Hand.Step(state: State, context: Types.Context, aim: Aim.State, dt: number, now: number)
	stepArms(state, aim, now)
	local part = state.Part
	if not part then
		local pending = state.Pending
		if pending then
			drawRope(state, pending.AssemblyLinearVelocity)
		end
		return
	end
	if lost(aim, part) then
		Hand.Drop(state, aim)
		return
	end
	steer(state, dt)
	local target = aimPoint(state, aim, part)
	local swing = (target - state.Target) / math.max(dt, 1 / 240)
	state.Swing, state.Target = swing, target
	state.Align.Position = target
	state.Meter = Feel.Tear(state.Meter, swing.Magnitude, dt)
	tear(state, context, part, now)
	drawRope(state, part.AssemblyLinearVelocity)
end

function Hand.Meter(state: State): number
	local part, model = state.Part, state.Model
	local limb = part and model and Body.Parts[part.Name]
	local cost = limb and Feel.TearCost(limb)
	return if cost then math.clamp(state.Meter / (cost * Feel.TearScale), 0, 1) else 0
end

function Hand.Destroy(state: State)
	finish(state, Vector3.zero)
	for _, control in state.Arms do
		control:Destroy()
	end
	table.clear(state.Arms)
	for _, item in
		{ state.Align, state.Orient, state.Beam, state.Grip, state.RopeEnd, state.RopeStart, state.ArmTarget } :: { Instance }
	do
		item:Destroy()
	end
end

return Hand
