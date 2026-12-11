--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Feel = require(script.Parent.Feel)
local Types = require(script.Parent.Types)

export type Hooks = {
	Feedback: Types.Feedback,
	Pitch: (degrees: number) -> (),
	Sound: (category: string, key: string, at: Vector3?, volume: number?) -> (),
	Down: () -> (),
	Up: () -> (),
	Flash: (side: number) -> (),
	Slam: (at: Vector3) -> (),
	Aloft: () -> boolean,
}

export type State = {
	Hooks: Hooks,
	Character: Model?,
	Humanoid: Humanoid?,
	Root: BasePart?,
	Animator: Animator?,
	Rig: Ragdoll.Rig?,
	Limbs: { BasePart },
	Last: { Vector3 },
	Thumped: { number },
	Grip: { [BasePart]: PhysicalProperties },
	Ragdolled: boolean,
	Slick: boolean,
	Wanted: boolean?,
	SentAt: number,
	Retry: number,
	DownAt: number,
	Speed: number,
	Still: number,
	Asked: boolean,
	AskedAt: number,
	RiseUntil: number,
	TraumaAt: number,
	FallSpeed: number,
	Falling: boolean,
	Health: number,
	HurtAt: number,
	GruntAt: number,
	FlashAt: number,
	PushAt: number,
	PushFrom: Vector3,
	Tracks: { [string]: AnimationTrack },
	PoseTrack: AnimationTrack?,
	PoseWatch: RBXScriptConnection?,
	Stride: number,
	Params: RaycastParams,
}

local Avatar = {
	AutoUp = 5,
	StillSpeed = 3,
	AskStill = 0.3,
	Wedged = 1.2,
	RiseSeconds = 1.2,
	ThudSpeed = 18,
	DownAt = 18,
	StumbleAt = 4,
	JumpPower = 24,
	AirDrag = 0.25,
	AirGust = 1.5,
}

local backoff = { 0.5, 1, 2, 4 }
local joints: { [string]: { number } } = {
	Waist = { 20, -40, 20, 6 },
	Neck = { 30, -40, 35, 1.2 },
	LeftShoulder = { 110, -85, 85, 0.6 },
	RightShoulder = { 110, -85, 85, 0.6 },
	LeftElbow = { 8, 0, 135, 0.25 },
	RightElbow = { 8, 0, 135, 0.25 },
	LeftWrist = { 20, -30, 30, 0.05 },
	RightWrist = { 20, -30, 30, 0.05 },
	LeftHip = { 40, -12, 95, 3 },
	RightHip = { 40, -12, 95, 3 },
	LeftKnee = { 4, -140, 0, 1.5 },
	RightKnee = { 4, -140, 0, 1.5 },
	LeftAnkle = { 10, -20, 20, 0.3 },
	RightAnkle = { 10, -20, 20, 0.3 },
}
local clips = { "GetUpBack", "GetUpFront", "Limp" }

function Avatar.New(hooks: Hooks): State
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	return {
		Hooks = hooks,
		Character = nil,
		Humanoid = nil,
		Root = nil,
		Animator = nil,
		Rig = nil,
		Limbs = {},
		Last = {},
		Thumped = {},
		Grip = {},
		Ragdolled = false,
		Slick = false,
		Wanted = nil,
		SentAt = 0,
		Retry = 0,
		DownAt = 0,
		Speed = 0,
		Still = 0,
		Asked = false,
		AskedAt = 0,
		RiseUntil = 0,
		TraumaAt = 0,
		FallSpeed = 0,
		Falling = false,
		Health = 100,
		HurtAt = 0,
		GruntAt = 0,
		FlashAt = 0,
		PushAt = 0,
		PushFrom = Vector3.zero,
		Tracks = {},
		PoseTrack = nil,
		PoseWatch = nil,
		Stride = 0,
		Params = params,
	}
end

local function tune(rig: Ragdoll.Rig)
	for _, joint in rig.Joints do
		local spec = joints[joint.Motor.Name]
		if spec then
			local socket = joint.Socket
			socket.UpperAngle = spec[1]
			socket.TwistLowerAngle = spec[2]
			socket.TwistUpperAngle = spec[3]
			socket.MaxFrictionTorque = spec[4]
		end
	end
end

local function pose(state: State)
	local character, animator = state.Character, state.Animator
	local wanted = character and character:GetAttribute("Pose")
	if state.PoseTrack then
		state.PoseTrack:Stop(0.25)
		state.PoseTrack = nil
	end
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local folder = rigs and rigs:FindFirstChild("Animations")
	local animation = if type(wanted) == "string" and folder then folder:FindFirstChild(wanted) else nil
	if animator and animation and animation:IsA("Animation") then
		local ok, track = pcall(animator.LoadAnimation, animator, animation)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action3
			track.Looped = true
			track:Play(0.25)
			state.PoseTrack = track
		end
	end
end

local function load(state: State, animator: Animator)
	table.clear(state.Tracks)
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local folder = rigs and rigs:FindFirstChild("Animations")
	if not folder then
		return
	end
	for _, name in clips do
		local animation = folder:FindFirstChild(name)
		if animation and animation:IsA("Animation") then
			local ok, track = pcall(animator.LoadAnimation, animator, animation)
			if ok and track then
				track.Priority = if name == "Limp"
					then Enum.AnimationPriority.Movement
					else Enum.AnimationPriority.Action4
				track.Looped = name == "Limp"
				state.Tracks[name] = track
			end
		end
	end
end

function Avatar.Bind(state: State, character: Model): boolean
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local torso = character:WaitForChild("UpperTorso", 10)
	if torso and not torso:FindFirstChild("WaistBallSocket") then
		torso:WaitForChild("RagdollSocket", 6)
	end
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return false
	end
	if character.Parent == nil then
		return false
	end
	local rig = Ragdoll.Build(character)
	if not rig then
		return false
	end
	tune(rig)
	state.Character, state.Humanoid, state.Root, state.Rig = character, humanoid, root, rig
	state.Ragdolled, state.Wanted, state.Asked, state.Slick = false, nil, false, false
	state.Health = humanoid.Health
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Avatar.JumpPower
	table.clear(state.Limbs)
	table.clear(state.Last)
	table.clear(state.Thumped)
	table.clear(state.Grip)
	for _, limb in rig.Limbs do
		if limb.Parent == character then
			table.insert(state.Limbs, limb)
			table.insert(state.Last, Vector3.zero)
			table.insert(state.Thumped, 0)
		end
	end
	state.Params.FilterDescendantsInstances = { character }
	local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", 5)
	state.Animator = if animator and animator:IsA("Animator") then animator else nil
	if state.Animator then
		load(state, state.Animator)
	end
	state.PoseWatch = character:GetAttributeChangedSignal("Pose"):Connect(function()
		pose(state)
	end)
	return true
end

function Avatar.Unbind(state: State)
	if state.PoseWatch then
		state.PoseWatch:Disconnect()
		state.PoseWatch = nil
	end
	state.PoseTrack = nil
	state.Character, state.Humanoid, state.Root, state.Rig, state.Animator = nil, nil, nil, nil, nil
	local down = state.Ragdolled
	state.Ragdolled, state.Wanted = false, nil
	table.clear(state.Tracks)
	if down then
		state.Hooks.Up()
	end
end

local function send(state: State, on: boolean)
	state.Wanted, state.Retry, state.SentAt = on, 0, os.clock()
	Packets.SandboxAction:Fire(if on then Sandbox.Actions.Ragdoll else Sandbox.Actions.GetUp, Vector3.zero)
end

local function grip(state: State, slick: boolean)
	state.Slick = slick
	for _, limb in state.Limbs do
		if not state.Grip[limb] then
			state.Grip[limb] = limb.CustomPhysicalProperties or PhysicalProperties.new(limb.Material)
		end
		local density = limb.CurrentPhysicalProperties.Density
		limb.CustomPhysicalProperties = if slick
			then PhysicalProperties.new(density, 0.3, 0, 1, 1)
			else PhysicalProperties.new(density, 1.1, 0, 50, 1)
	end
end

local function ungrip(state: State)
	for limb, original in state.Grip do
		if limb.Parent then
			limb.CustomPhysicalProperties = original
		end
	end
	table.clear(state.Grip)
end

function Avatar.Down(state: State, velocity: Vector3?, tumble: number?, tell: boolean)
	local rig, humanoid = state.Rig, state.Humanoid
	if state.Ragdolled or not rig or not humanoid or humanoid.Health <= 0 or not rig.Model.Parent then
		return
	end
	state.Ragdolled = true
	state.DownAt, state.Still, state.Speed, state.Asked = os.clock(), 0, 0, false
	for name, track in state.Tracks do
		if name ~= "Limp" and track.IsPlaying then
			track:Stop(0.1)
		end
	end
	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	Ragdoll.Set(rig, true)
	if grounded and not velocity then
		Ragdoll.Buckle(rig, true)
		task.delay(Ragdoll.BuckleSeconds, function()
			if state.Rig == rig then
				Ragdoll.Buckle(rig, false)
			end
		end)
	end
	grip(state, false)
	for index, limb in state.Limbs do
		if velocity then
			limb.AssemblyLinearVelocity = velocity
		end
		state.Last[index] = limb.AssemblyLinearVelocity
		if tumble and tumble > 0 then
			limb.AssemblyAngularVelocity = Vector3.new(
				math.random() - 0.5,
				math.random() - 0.5,
				math.random() - 0.5
			) * 12
		end
	end
	local heading = velocity or rig.Root.AssemblyLinearVelocity
	if tumble and tumble > 0 and heading.Magnitude > 0.1 then
		local axis = heading:Cross(Vector3.yAxis)
		if axis.Magnitude > 0.01 then
			rig.Root.AssemblyAngularVelocity = axis.Unit * (1.2 + 2 * tumble)
		end
	end
	if tell then
		send(state, true)
	end
	state.Hooks.Down()
end

local function standSpot(state: State, from: Vector3, height: number): Vector3
	local params = state.Params
	local probe = workspace:Raycast(from + Vector3.yAxis * 2, Vector3.new(0, -14, 0), params)
	local ground = if probe then probe.Position.Y else from.Y - 2
	local spot = Vector3.new(from.X, ground + height, from.Z)
	local size = Vector3.new(2, height * 2 - 0.4, 1)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	if #workspace:GetPartBoundsInBox(CFrame.new(spot), size, overlap) == 0 then
		return spot
	end
	for ring = 2, 4 do
		for step = 0, 7 do
			local angle = step * math.pi / 4
			local candidate = spot + Vector3.new(math.cos(angle) * ring, 0, math.sin(angle) * ring)
			if #workspace:GetPartBoundsInBox(CFrame.new(candidate), size, overlap) == 0 then
				return candidate
			end
		end
	end
	return spot
end

function Avatar.Up(state: State, tell: boolean)
	local rig, humanoid, root = state.Rig, state.Humanoid, state.Root
	if not state.Ragdolled or not rig or not humanoid or not root then
		return
	end
	state.Ragdolled, state.Asked = false, false
	local torso = Ragdoll.Torso(rig)
	local faceUp = Ragdoll.FaceUp(rig)
	local heading = torso.CFrame.UpVector
	local flat = Vector3.new(heading.X, 0, heading.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	local head = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local facing = if faceUp then -head else head
	local yaw = math.atan2(-facing.X, -facing.Z)
	local height = humanoid.HipHeight + root.Size.Y / 2
	local aloft = state.Hooks.Aloft()
	local carry = torso.AssemblyLinearVelocity * 0.35
	local spot = if aloft
		then torso.Position
		else standSpot(
			state,
			torso.Position - head * (Ragdoll.RiseOffset * rig.Model:GetScale()),
			height
		)
	ungrip(state)
	Ragdoll.Set(rig, false)
	root.CFrame = CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
	for _, limb in state.Limbs do
		limb.AssemblyLinearVelocity = Vector3.zero
		limb.AssemblyAngularVelocity = Vector3.zero
	end
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity =
		if aloft then carry else Vector3.zero, Vector3.zero
	if aloft then
		state.RiseUntil = os.clock() + 0.3
	else
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		local track = state.Tracks[if faceUp then "GetUpBack" else "GetUpFront"]
		if track and track.Length > 0 then
			track:Play(0.3, 1, track.Length / Avatar.RiseSeconds)
		end
		state.RiseUntil = os.clock() + Avatar.RiseSeconds
	end
	if tell then
		send(state, false)
	end
	state.Hooks.Up()
end

function Avatar.Ask(state: State)
	if state.Ragdolled and not state.Asked then
		state.Asked, state.AskedAt = true, os.clock()
	end
end

function Avatar.Toggle(state: State)
	if state.Ragdolled then
		Avatar.Ask(state)
	elseif os.clock() >= state.RiseUntil then
		Avatar.Down(state, nil, if state.Hooks.Aloft() then 1 else nil, true)
	end
end

function Avatar.Adopt(state: State, server: boolean)
	if state.Wanted ~= nil or server == state.Ragdolled then
		return
	end
	if server then
		Avatar.Down(state, nil, nil, false)
	else
		Avatar.Up(state, false)
	end
end

local function confirm(state: State, now: number)
	local wanted, character = state.Wanted, state.Character
	if wanted == nil or not character then
		return
	end
	if (character:GetAttribute("Ragdoll") == true) == wanted then
		state.Wanted = nil
		return
	end
	local wait = backoff[state.Retry + 1]
	if not wait then
		state.Wanted = nil
		Avatar.Adopt(state, character:GetAttribute("Ragdoll") == true)
		return
	end
	if now - state.SentAt >= wait then
		state.Retry += 1
		state.SentAt = now
		Packets.SandboxAction:Fire(
			if wanted then Sandbox.Actions.Ragdoll else Sandbox.Actions.GetUp,
			Vector3.zero
		)
	end
end

local function thuds(state: State, now: number)
	local hooks = state.Hooks
	for index, limb in state.Limbs do
		local velocity = limb.AssemblyLinearVelocity
		local before = state.Last[index]
		state.Last[index] = velocity
		local change = (velocity - before).Magnitude
		if
			change >= Avatar.ThudSpeed
			and before.Magnitude >= Avatar.ThudSpeed
			and now - state.Thumped[index] >= 0.3
		then
			state.Thumped[index] = now
			hooks.Sound("Body", if change > 45 then "ThudHeavy" else "Thud", limb.Position)
			if now - state.TraumaAt >= 0.25 then
				state.TraumaAt = now
				hooks.Feedback.Shake(Feel.LandingTrauma(change))
				hooks.Feedback.Haptic(if change > 45 then "Medium" else "Light")
			end
		end
	end
end

local function buffet(state: State, dt: number, now: number)
	for index, limb in state.Limbs do
		local velocity = limb.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		if speed > 30 then
			local gust = Avatar.AirGust * math.noise(now * 2.5, index * 7.3) * math.min(speed, 300) / speed
			local slowed = velocity * (1 - Avatar.AirDrag * dt * (1 + gust))
			limb.AssemblyLinearVelocity = slowed
			state.Last[index] += slowed - velocity
		end
	end
end

local function downStep(state: State, dt: number, now: number)
	local rig = state.Rig
	if not rig then
		return
	end
	local torso = Ragdoll.Torso(rig)
	local aloft = state.Hooks.Aloft()
	Ragdoll.Calm(state.Limbs, if aloft then math.huge else nil)
	if aloft then
		buffet(state, dt, now)
	end
	Ragdoll.Sweep(state.Limbs, dt, state.Params)
	state.Speed = Feel.Ease(state.Speed, torso.AssemblyLinearVelocity.Magnitude, 1 / 0.4, dt)
	local still = state.Speed < Avatar.StillSpeed
	state.Still = if still then state.Still + dt else 0
	local slick = state.Speed < 1.5
	if slick ~= state.Slick then
		grip(state, slick)
	end
	thuds(state, now)
	local asked = state.Asked
	if
		(asked and state.Hooks.Aloft())
		or state.Still >= Avatar.AutoUp
		or (asked and state.Still >= Avatar.AskStill)
		or (asked and now - state.AskedAt >= Avatar.Wedged and state.Speed < 12)
	then
		Avatar.Up(state, true)
	end
end

local function fallStep(state: State)
	local humanoid, root = state.Humanoid, state.Root
	if not humanoid or not root then
		return
	end
	if state.Hooks.Aloft() then
		state.Falling, state.FallSpeed = false, 0
		return
	end
	local airborne = humanoid.FloorMaterial == Enum.Material.Air
	if airborne then
		state.Falling = true
		state.FallSpeed = math.max(state.FallSpeed, -root.AssemblyLinearVelocity.Y)
		return
	end
	if not state.Falling then
		return
	end
	local speed = state.FallSpeed
	state.Falling, state.FallSpeed = false, 0
	if speed < 30 then
		return
	end
	state.Hooks.Pitch(-Feel.LandingKick(speed))
	state.Hooks.Feedback.Shake(math.min(0.5, (speed - 30) / 120))
	state.Hooks.Feedback.Haptic(if speed >= 55 then "Heavy" else "Medium")
	state.Hooks.Sound("Body", if speed >= 55 then "ThudHeavy" else "Land", root.Position)
	if speed >= 55 then
		state.Hooks.Slam(root.Position)
	end
end

function Avatar.Step(state: State, dt: number, now: number)
	confirm(state, now)
	if state.Ragdolled then
		downStep(state, dt, now)
	else
		fallStep(state)
	end
end

function Avatar.Knock(
	state: State,
	velocity: Vector3,
	downAt: number,
	stumbleAt: number,
	shake: number,
	lag: number
)
	local root, rig = state.Root, state.Rig
	local speed = velocity.Magnitude
	if not root or not rig or speed < stumbleAt then
		return
	end
	local feedback = state.Hooks.Feedback
	if state.Ragdolled then
		local torso = Ragdoll.Torso(rig)
		torso:ApplyImpulse(velocity * torso.AssemblyMass)
		return
	end
	if speed >= downAt then
		Avatar.Down(state, velocity, if lag >= 0.75 then 1 else 0, true)
		feedback.Shake(math.min(0.6, math.max(shake, speed / 80)))
		feedback.Haptic("Heavy")
		state.Hooks.Sound("Body", "ThudHeavy", root.Position)
		return
	end
	root.AssemblyLinearVelocity += velocity
	state.Hooks.Pitch(-0.6)
	feedback.Shake(math.min(0.3, shake))
	feedback.Haptic("Medium")
	state.Hooks.Sound("Hit", "Soft", root.Position)
end

function Avatar.Pushed(state: State, part: BasePart, impulse: Vector3)
	local character = state.Character
	if not character then
		return
	end
	state.PushAt, state.PushFrom = os.clock(), -impulse
	if state.Ragdolled then
		part:ApplyImpulse(impulse)
		return
	end
	local mass = Ragdoll.Mass(character)
	Avatar.Knock(state, impulse / math.max(mass, 1), Avatar.DownAt, Avatar.StumbleAt, 0.2, 0)
end

local function side(state: State): number
	local camera = workspace.CurrentCamera
	if not camera or os.clock() - state.PushAt > 0.3 or state.PushFrom.Magnitude < 0.01 then
		return 1
	end
	local from = camera.CFrame:VectorToObjectSpace(state.PushFrom)
	if math.abs(from.X) > math.abs(from.Z) then
		return if from.X > 0 then 2 else 4
	end
	return if from.Z < 0 then 1 else 3
end

function Avatar.Hurt(state: State, health: number)
	local damage = state.Health - health
	state.Health = health
	if damage < 3 then
		return
	end
	local now = os.clock()
	state.HurtAt = now
	local feedback = state.Hooks.Feedback
	feedback.Kick(Feel.HurtKick(damage))
	feedback.Shake(Feel.HurtTrauma(damage))
	local strength = damage / 40
	feedback.Haptic(if strength >= 0.6 then "Heavy" elseif strength >= 0.35 then "Medium" else "Light")
	if now - state.FlashAt >= 0.2 then
		state.FlashAt = now
		state.Hooks.Flash(side(state))
	end
	if now - state.GruntAt >= 1.4 then
		state.GruntAt = now
		state.Hooks.Sound("Body", "Grunt", if state.Root then state.Root.Position else nil)
	end
end

function Avatar.Limp(state: State, hurt: boolean)
	local track = state.Tracks.Limp
	local humanoid = state.Humanoid
	if not track or not humanoid then
		return
	end
	local moving = hurt and not state.Ragdolled and humanoid.MoveDirection.Magnitude > 0.1
	if moving and not track.IsPlaying then
		track:Play(0.3)
	elseif not moving and track.IsPlaying then
		track:Stop(0.3)
	end
end

local function ground(material: Enum.Material): string
	if material == Enum.Material.Grass or material == Enum.Material.LeafyGrass then
		return "Grass"
	elseif material == Enum.Material.Ground or material == Enum.Material.Mud then
		return "Dirt"
	elseif
		material == Enum.Material.Pebble
		or material == Enum.Material.Slate
		or material == Enum.Material.Rock
	then
		return "Gravel"
	elseif material == Enum.Material.Sand or material == Enum.Material.Sandstone then
		return "Sand"
	elseif
		material == Enum.Material.Ice
		or material == Enum.Material.Glacier
		or material == Enum.Material.Snow
	then
		return "Ice"
	elseif material == Enum.Material.Wood or material == Enum.Material.WoodPlanks then
		return "Wood"
	elseif
		material == Enum.Material.Metal
		or material == Enum.Material.DiamondPlate
		or material == Enum.Material.CorrodedMetal
	then
		return "Metal"
	elseif material == Enum.Material.Water then
		return "Water"
	end
	return "Concrete"
end

function Avatar.Steps(state: State, dt: number)
	local humanoid, root = state.Humanoid, state.Root
	if not humanoid or not root or state.Ragdolled then
		return
	end
	local material = humanoid.FloorMaterial
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if material == Enum.Material.Air or speed < 2 then
		state.Stride = 0
		return
	end
	local pace = math.clamp((speed - 8) / 18, 0, 1)
	state.Stride += speed * dt
	if state.Stride >= 2.2 + 2.2 * pace then
		state.Stride = 0
		state.Hooks.Sound("Body", "Step" .. ground(material), root.Position, 0.6 + 0.5 * pace)
	end
end

return Avatar
