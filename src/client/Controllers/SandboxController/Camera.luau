--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Feel = require(script.Parent.Feel)

export type State = {
	Pitch: Feel.Spring,
	Yaw: Feel.Spring,
	Roll: Feel.Spring,
	Fov: Feel.Spring,
	Trauma: number,
	Clock: number,
	StopUntil: number,
	BaseFov: number,
	Sprint: number,
	Shoulder: number,
	Sighted: boolean,
	Sight: number,
	Magnify: number,
	MagnifyGoal: number,
	Offset: Vector3,
	Peek: number,
	PeekGoal: number,
	PeekAt: number,
	Base: CFrame?,
	Applied: CFrame?,
	AppliedFov: number?,
	Character: Model?,
	Humanoid: Humanoid?,
	Root: BasePart?,
	Sprinting: boolean,
	Centered: boolean,
	Locked: boolean,
	Facing: boolean,
	FirstPerson: boolean,
	ForceThird: boolean,
	Scope: boolean,
	ViewApplied: boolean,
	Glide: number,
	GlideFrom: number,
	Remember: number,
	PushOut: number,
	Faded: { BasePart },
	FadeLevel: { [BasePart]: number },
	OccludeAt: number,
	OccludeFrom: Vector3,
	Params: RaycastParams,
	Exclude: { Instance },
	Strength: number,
	SprintZoom: boolean,
	ShoulderOn: boolean,
	Riding: boolean,
	Carry: number,
	Rush: number,
	RushGoal: number,
}

local Camera = {
	NearPart = 25,
	FadeTo = 0.7,
	FadeRate = 10,
	ShoulderSide = 2.2,
	ShoulderUp = 0.4,
	ShoulderRate = 8,
	SightDistance = 7,
	SightSide = 2.4,
	SightUp = 0.7,
	SightRate = 14,
	PanLimit = 0.5,
	FaceRate = 16,
	FaceLimit = math.rad(900),
	SprintFov = 6,
	SprintRate = 5,
	CarryRate = 3.5,
	GlideSeconds = 0.16,
	PeekLimit = 65,
	DefaultZoom = 12.5,
	MaxZoom = 400,
	MinZoom = 0.5,
}

local down = Vector3.new(0, -60, 0)

function Camera.New(): State
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	return {
		Pitch = Feel.Spring(),
		Yaw = Feel.Spring(),
		Roll = Feel.Spring(),
		Fov = Feel.Spring(),
		Trauma = 0,
		Clock = 0,
		StopUntil = 0,
		BaseFov = 70,
		Sprint = 0,
		Shoulder = 0,
		Sighted = false,
		Sight = 0,
		Magnify = 1,
		MagnifyGoal = 1,
		Offset = Vector3.zero,
		Peek = 0,
		PeekGoal = 0,
		PeekAt = 0,
		Base = nil,
		Applied = nil,
		AppliedFov = nil,
		Character = nil,
		Humanoid = nil,
		Root = nil,
		Sprinting = false,
		Centered = false,
		Locked = false,
		Facing = false,
		FirstPerson = false,
		ForceThird = false,
		Scope = false,
		ViewApplied = false,
		Glide = 1,
		GlideFrom = Camera.DefaultZoom,
		Remember = Camera.DefaultZoom,
		PushOut = 0,
		Faded = {},
		FadeLevel = {},
		OccludeAt = 0,
		OccludeFrom = Vector3.zero,
		Params = params,
		Exclude = {},
		Strength = 1,
		SprintZoom = true,
		ShoulderOn = true,
		Riding = false,
		Carry = 0,
		Rush = 0,
		RushGoal = 0,
	}
end

function Camera.Rush(state: State, degrees: number, snap: boolean)
	state.RushGoal = degrees
	if snap then
		state.Rush = degrees
	end
end

local function reduced(): boolean
	return GuiService.ReducedMotionEnabled
end

function Camera.Kick(state: State, amount: number)
	if reduced() then
		return
	end
	local degrees = amount * state.Strength
	local roll = (math.random() * 2 - 1) * 0.8 * degrees
	Feel.Kick(state.Pitch, degrees * 0.6, Feel.KickLimit)
	Feel.Kick(state.Yaw, (math.random() * 2 - 1) * 0.5 * degrees, Feel.KickLimit)
	Feel.Kick(state.Roll, roll, Feel.RollLimit)
end

function Camera.Pitch(state: State, degrees: number)
	if reduced() then
		return
	end
	Feel.Kick(state.Pitch, degrees * state.Strength, Feel.KickLimit)
end

function Camera.Shake(state: State, trauma: number)
	if reduced() then
		return
	end
	state.Trauma = math.clamp(state.Trauma + trauma * state.Strength, 0, 1)
end

function Camera.Punch(state: State, degrees: number)
	if reduced() then
		return
	end
	Feel.Punch(state.Fov, degrees * state.Strength)
end

function Camera.Zoom(): number
	local camera = workspace.CurrentCamera
	if not camera then
		return Camera.DefaultZoom
	end
	return (camera.CFrame.Position - camera.Focus.Position).Magnitude
end

function Camera.IsFirstPerson(): boolean
	return Camera.Zoom() < 1.2
end

local function view(state: State)
	local want = (state.FirstPerson or state.Scope) and not state.ForceThird
	if want == state.ViewApplied then
		return
	end
	state.ViewApplied = want
	local player = Players.LocalPlayer
	if want then
		state.Remember = math.max(Camera.Zoom(), 2)
		state.GlideFrom = math.min(state.Remember, player.CameraMaxZoomDistance)
		state.Glide = 0
	else
		state.Glide = 1
		player.CameraMaxZoomDistance = Camera.MaxZoom
		player.CameraMinZoomDistance = math.clamp(state.Remember, Camera.MinZoom, Camera.MaxZoom)
		state.PushOut = 2
	end
end

local function glide(state: State, dt: number)
	local player = Players.LocalPlayer
	if state.Glide < 1 then
		state.Glide = math.min(1, state.Glide + dt / Camera.GlideSeconds)
		local blend = Feel.Smoothstep(state.Glide)
		player.CameraMaxZoomDistance =
			math.max(Camera.MinZoom, state.GlideFrom + (Camera.MinZoom - state.GlideFrom) * blend)
		if state.Glide >= 1 and state.ViewApplied then
			player.CameraMaxZoomDistance = Camera.MaxZoom
		end
	end
	if state.PushOut > 0 then
		state.PushOut -= 1
		if state.PushOut == 0 then
			player.CameraMinZoomDistance = Camera.MinZoom
		end
	end
end

local function face(state: State, camera: Camera, dt: number)
	local humanoid, root = state.Humanoid, state.Root
	if
		not humanoid
		or not root
		or humanoid.SeatPart ~= nil
		or (state.Character and state.Character:GetAttribute("RocketRiding") == true)
	then
		return
	end
	if humanoid:GetState() == Enum.HumanoidStateType.Flying then
		return
	end
	local facing = state.Facing and not Ragdoll.Limp(humanoid) and humanoid.Health > 0
	if humanoid.AutoRotate == facing then
		humanoid.AutoRotate = not facing
	end
	if not facing then
		return
	end
	local look = camera.CFrame.LookVector
	local goal = math.atan2(-look.X, -look.Z)
	local _, yaw = root.CFrame:ToOrientation()
	local delta = (goal - yaw + math.pi) % (2 * math.pi) - math.pi
	local turn = math.clamp(
		delta * (1 - math.exp(-Camera.FaceRate * dt)),
		-Camera.FaceLimit * dt,
		Camera.FaceLimit * dt
	)
	if math.abs(turn) > 1e-4 then
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw + turn, 0)
	end
end

local function peek(state: State, camera: Camera, dt: number, now: number)
	local humanoid, root = state.Humanoid, state.Root
	if
		not humanoid
		or not root
		or state.ViewApplied
		or humanoid.SeatPart ~= nil
		or Ragdoll.Limp(humanoid)
		or humanoid:GetState() == Enum.HumanoidStateType.Climbing
		or humanoid:GetState() == Enum.HumanoidStateType.Flying
	then
		state.PeekGoal = 0
	elseif now - state.PeekAt >= 0.15 then
		state.PeekAt = now
		local move = humanoid.MoveDirection
		state.PeekGoal = 0
		if move.Magnitude > 0.1 then
			local probe = root.Position + move.Unit * 3 + Vector3.yAxis * 2
			local hit = workspace:Raycast(probe, down, state.Params)
			local drop = if hit
				then probe.Y - hit.Position.Y - 2 - humanoid.HipHeight - root.Size.Y / 2
				else 60
			if drop > 10 then
				local pitch = camera.CFrame:ToOrientation()
				local room = math.max(0, Camera.PeekLimit + math.deg(pitch))
				state.PeekGoal = -room * math.clamp((drop - 10) / 50, 0, 1) * 0.5
			end
		end
	end
	state.Peek = Feel.Ease(state.Peek, state.PeekGoal, 3, dt)
end

local function vehicular(part: BasePart): boolean
	local sandbox = workspace:FindFirstChild("Sandbox")
	local vehicles = sandbox and sandbox:FindFirstChild("Vehicles")
	return vehicles ~= nil and part:IsDescendantOf(vehicles)
end

local function unfade(state: State, part: BasePart)
	state.FadeLevel[part] = nil
	part.LocalTransparencyModifier = 0
end

local function occlude(state: State, camera: Camera, now: number, dt: number)
	local root = state.Root
	local eye = camera.CFrame.Position
	if root and ((eye - state.OccludeFrom).Magnitude > 0.5 or now - state.OccludeAt > 0.25) then
		state.OccludeAt, state.OccludeFrom = now, eye
		table.clear(state.Faded)
		local target = root.Position + Vector3.yAxis * 1.5
		local exclude = state.Exclude
		table.clear(exclude)
		if state.Character then
			table.insert(exclude, state.Character)
		end
		for _ = 1, 3 do
			state.Params.FilterDescendantsInstances = exclude
			local hit = workspace:Raycast(eye, target - eye, state.Params)
			if not hit or (hit.Position - target).Magnitude > Camera.NearPart then
				break
			end
			local part = hit.Instance
			if part:IsA("BasePart") and part.Transparency < 0.5 and not vehicular(part) then
				table.insert(state.Faded, part)
			end
			table.insert(exclude, part)
		end
	end
	for part, level in state.FadeLevel do
		if not table.find(state.Faded, part) then
			local next = Feel.Ease(level, 0, Camera.FadeRate, dt)
			if next < 0.01 or not part.Parent then
				unfade(state, part)
			else
				state.FadeLevel[part] = next
				part.LocalTransparencyModifier = next
			end
		end
	end
	for _, part in state.Faded do
		local next = Feel.Ease(state.FadeLevel[part] or 0, Camera.FadeTo, Camera.FadeRate, dt)
		state.FadeLevel[part] = next
		part.LocalTransparencyModifier = next
	end
end

function Camera.Undo(state: State)
	local camera = workspace.CurrentCamera
	local base, applied = state.Base, state.Applied
	if camera and base and applied then
		local frame = camera.CFrame
		if frame == applied then
			camera.CFrame = base
		elseif not state.Riding and frame.LookVector:Dot(applied.LookVector) > Camera.PanLimit then
			camera.CFrame = frame * applied:Inverse() * base
		end
	end
	state.Base, state.Applied = nil, nil
end

local function shoulder(state: State, base: CFrame, dt: number): Vector3
	local zoom = Camera.Zoom()
	local third = not state.Riding and not state.ViewApplied and zoom > 1.2
	state.Shoulder = Feel.Ease(
		state.Shoulder,
		if third and state.Centered and state.ShoulderOn then 1 else 0,
		Camera.ShoulderRate,
		dt
	)
	state.Sight = Feel.Ease(state.Sight, if third and state.Sighted then 1 else 0, Camera.SightRate, dt)
	if state.Shoulder < 0.001 then
		state.Shoulder = 0
	end
	if state.Sight < 0.001 then
		state.Sight = 0
	end
	if state.Shoulder == 0 and state.Sight == 0 then
		return Vector3.zero
	end
	local side = math.clamp(Camera.ShoulderSide * zoom / Camera.DefaultZoom, 1, 3) * state.Shoulder
	local up = Camera.ShoulderUp * state.Shoulder
	side += (Camera.SightSide * math.clamp(zoom / Camera.SightDistance, 0.5, 1) - side) * state.Sight
	up += (Camera.SightUp - up) * state.Sight
	local push = math.max(0, zoom - Camera.SightDistance) * state.Sight
	local exclude = state.Exclude
	table.clear(exclude)
	if state.Character then
		table.insert(exclude, state.Character)
	end
	state.Params.FilterDescendantsInstances = exclude
	local from = base.Position + base.LookVector * push
	local hit = workspace:Spherecast(from, 0.4, base.RightVector * side, state.Params)
	if hit then
		side = math.max(0, hit.Distance - 0.1)
	end
	return Vector3.new(side, up, -push)
end

local function magnify(state: State, fov: number, dt: number): number
	state.Magnify = Feel.Ease(state.Magnify, state.MagnifyGoal, Camera.SightRate, dt)
	if math.abs(state.Magnify - state.MagnifyGoal) < 0.002 then
		state.Magnify = state.MagnifyGoal
	end
	return if state.Magnify == 1
		then fov
		else math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) / state.Magnify))
end

function Camera.Step(state: State, dt: number, now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	view(state)
	glide(state, dt)
	face(state, camera, dt)
	local stopped = now < state.StopUntil
	if not stopped then
		state.Clock += dt
		Feel.Step(state.Pitch, Feel.KickStiffness, Feel.KickDamping, dt)
		Feel.Step(state.Yaw, Feel.KickStiffness, Feel.KickDamping, dt)
		Feel.Step(state.Roll, Feel.KickStiffness, Feel.KickDamping, dt)
		Feel.Step(state.Fov, Feel.PunchStiffness, Feel.PunchDamping, dt)
		state.Trauma = Feel.Decay(state.Trauma, dt)
	end
	local humanoid = state.Humanoid
	local running = state.Sprinting
		and not state.Sighted
		and humanoid ~= nil
		and humanoid.SeatPart == nil
		and humanoid:GetState() ~= Enum.HumanoidStateType.Flying
		and humanoid.MoveDirection.Magnitude > 0.1
	state.Sprint = Feel.Ease(
		state.Sprint,
		if running and state.SprintZoom and not reduced() then Camera.SprintFov else 0,
		Camera.SprintRate,
		dt
	)
	peek(state, camera, dt, now)
	occlude(state, camera, now, dt)
	local base = camera.CFrame
	local offset = shoulder(state, base, dt)
	state.Offset = offset
	local amplitude = Feel.Amplitude(state.Trauma)
	local t = state.Clock * Feel.ShakeHz
	local pitch = state.Pitch.Position + math.noise(t, 0.31) * amplitude + state.Peek
	local yaw = state.Yaw.Position + math.noise(t, 7.7) * amplitude
	local roll =
		math.clamp(state.Roll.Position + math.noise(t, 19.3) * amplitude * 0.4, -Feel.RollCap, Feel.RollCap)
	local moved = offset ~= Vector3.zero or math.abs(pitch) + math.abs(yaw) + math.abs(roll) > 1e-3
	if moved then
		local applied = base
			* CFrame.new(offset)
			* CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll))
		camera.CFrame = applied
		state.Base, state.Applied = base, applied
	end
	state.Rush = Feel.Ease(state.Rush, state.RushGoal, 3, dt)
	if math.abs(state.Rush - state.RushGoal) < 0.05 then
		state.Rush = state.RushGoal
	end
	state.Carry = Feel.Ease(state.Carry, 0, Camera.CarryRate, dt)
	if math.abs(state.Carry) < 0.05 then
		state.Carry = 0
	end
	if state.Riding then
		state.AppliedFov = nil
	else
		local fov = state.BaseFov
			+ state.Sprint
			+ state.Carry
			+ state.Rush
			+ math.clamp(state.Fov.Position, -Feel.PunchCap, Feel.PunchCap)
		fov = magnify(state, fov, dt)
		if math.abs(camera.FieldOfView - fov) > 1e-3 then
			camera.FieldOfView = fov
		end
		state.AppliedFov = fov
	end
	if state.Locked and not state.ViewApplied then
		if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
		if UserInputService.MouseIconEnabled then
			UserInputService.MouseIconEnabled = false
		end
	end
end

function Camera.Active(state: State): boolean
	return state.Trauma > 0
		or not Feel.Settled(state.Pitch)
		or not Feel.Settled(state.Yaw)
		or not Feel.Settled(state.Roll)
		or not Feel.Settled(state.Fov)
		or state.Sprint > 0.01
		or state.Sprinting
		or state.Shoulder > 0
		or state.Sighted
		or state.Sight > 0
		or state.Magnify ~= 1
		or (state.Centered and state.ShoulderOn)
		or math.abs(state.Peek) > 0.01
		or state.Glide < 1
		or state.Carry ~= 0
		or state.Rush ~= 0
		or state.RushGoal ~= 0
		or state.PushOut > 0
		or state.Locked
		or state.Facing
		or next(state.FadeLevel) ~= nil
		or (state.Humanoid ~= nil and state.Humanoid.MoveDirection.Magnitude > 0.1)
end

function Camera.Ride(state: State, riding: boolean)
	if riding == state.Riding then
		return
	end
	state.Riding = riding
	local camera = workspace.CurrentCamera
	if riding then
		state.Sprint, state.Carry = 0, 0
	elseif camera then
		state.Carry = math.clamp(camera.FieldOfView - state.BaseFov, -60, 40)
	end
end

function Camera.Rest(state: State)
	local camera = workspace.CurrentCamera
	state.Carry, state.Sight, state.Magnify = 0, 0, 1
	Camera.Undo(state)
	for part in state.FadeLevel do
		unfade(state, part)
	end
	if camera and state.AppliedFov then
		camera.FieldOfView = state.BaseFov
	end
	state.AppliedFov = nil
	local humanoid = state.Humanoid
	if
		humanoid
		and not humanoid.AutoRotate
		and not (state.Character and state.Character:GetAttribute("RocketRiding") == true)
	then
		humanoid.AutoRotate = true
	end
end

function Camera.Unlock()
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	UserInputService.MouseIconEnabled = true
end

return Camera
