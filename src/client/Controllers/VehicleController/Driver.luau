--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Handling = require(ReplicatedStorage.Sandbox.Handling)
local Packets = require(ReplicatedStorage.Packets)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Chase = require(script.Parent.Chase)
local Engine = require(script.Parent.Engine)
local Shake = require(script.Parent.Shake)
local Views = require(script.Parent.Views)

export type State = {
	Model: Model,
	Row: Vehicles.Row,
	Seat: VehicleSeat,
	Rig: Drive.Rig,
	BaseFov: number,
	Fov: number,
	Cockpit: boolean,
	Scoped: boolean,
	Upside: number,
	Stuck: number,
	FallSpeed: number,
	AimAt: number,
	SentYaw: number,
	SentPitch: number,
	Yaw: number,
	Pitch: number,
	Fired: number,
	Mode: Enum.CameraMode,
	StartZoom: number,
	Body: { [BasePart]: number },
	Sight: Vector2?,
	Chase: Chase.State,
	Rush: number,
}

local Driver = {}

local cockpitBind = "VehicleCockpit"
local gun = Vehicles.Gun
local steering = Vehicles.Handling.Steering
local jolt = Vehicles.Handling.Jolt
local actions = { Leave = 1, Horn = 2, Aim = 3, Fire = 4 }
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude

local function zoom(distance: number)
	local player = Players.LocalPlayer
	local low, high = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
	player.CameraMinZoomDistance = distance
	player.CameraMaxZoomDistance = distance
	task.defer(function()
		player.CameraMinZoomDistance = low
		player.CameraMaxZoomDistance = high
	end)
end

local function whole(rig: Drive.Rig, row: Vehicles.Row): boolean
	local steered = not (row.Tracked or row.Upright) or (rig.Turn ~= nil and rig.Grip ~= nil)
	return #rig.Wheels == #row.Wheels and steered and (rig.Align ~= nil or not row.Upright)
end

function Driver.Begin(model: Model, seat: VehicleSeat, baseFov: number): State?
	local kind = model:GetAttribute("Kind")
	local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
	local rig = Drive.Bind(model)
	local camera = workspace.CurrentCamera
	if not row or not rig or not camera or not whole(rig, row) then
		return nil
	end
	local player = Players.LocalPlayer
	local startZoom = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	local chase = Chase.Begin(model, rig.Chassis, if row.Turret then 3 else 1.5, row.Turret == nil)
	camera.CameraSubject = chase.Eye
	zoom(row.Camera[1])
	local view = Views.Get(model)
	if view then
		view.Local = true
	end
	return {
		Model = model,
		Row = row,
		Seat = seat,
		Rig = rig,
		BaseFov = baseFov,
		Fov = camera.FieldOfView,
		Cockpit = false,
		Scoped = false,
		Upside = 0,
		Stuck = 0,
		FallSpeed = 0,
		AimAt = 0,
		SentYaw = 0,
		SentPitch = 0,
		Yaw = 0,
		Pitch = 0,
		Fired = 0,
		Mode = player.CameraMode,
		StartZoom = startZoom,
		Body = {},
		Sight = nil,
		Chase = chase,
		Rush = 0,
	}
end

local function clearCockpit(state: State)
	RunService:UnbindFromRenderStep(cockpitBind)
	for part, transparency in state.Body do
		part.LocalTransparencyModifier = transparency
	end
	table.clear(state.Body)
end

function Driver.End(state: State)
	local player = Players.LocalPlayer
	clearCockpit(state)
	Chase.End(state.Chase)
	Drive.Park(state.Rig, state.Row)
	local camera = workspace.CurrentCamera
	if camera then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
	player.CameraMode = state.Mode
	if state.Mode == Enum.CameraMode.Classic and (state.Cockpit or state.Scoped) then
		zoom(state.StartZoom)
	end
	local view = Views.Get(state.Model)
	if view then
		view.Local = false
		view.Load = 0
	end
end

local function updateView(state: State)
	clearCockpit(state)
	Chase.Follow(state.Chase, not state.Cockpit and not state.Scoped and state.Row.Turret == nil)
	local player = Players.LocalPlayer
	if not state.Cockpit and not state.Scoped then
		player.CameraMode = state.Mode
		zoom(state.Row.Camera[1])
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not character or not head or not head:IsA("BasePart") then
		return
	end
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			state.Body[part] = part.LocalTransparencyModifier
		end
	end
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	local enclosed = #state.Row.Seats == 2
	local faceOffset =
		Vector3.new(0, if enclosed then 0.17 else 0.08, -head.Size.Z * (if enclosed then 0.79 else 0.55))
	RunService:BindToRenderStep(cockpitBind, Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		if not camera or not head.Parent then
			return
		end
		local rotation = camera.CFrame.Rotation
		local eye = if state.Scoped
			then state.Seat.CFrame * Vector3.new(0, 5.1, -1.3)
			else head.Position + state.Seat.CFrame:VectorToWorldSpace(faceOffset)
		camera.CFrame = rotation + eye
		camera.Focus = CFrame.new(eye + rotation.LookVector)
		for part, transparency in state.Body do
			part.LocalTransparencyModifier = if part == head or state.Scoped then 1 else transparency
		end
	end)
end

function Driver.ToggleView(state: State)
	state.Cockpit = not state.Cockpit
	updateView(state)
end

function Driver.ToggleSight(state: State)
	if not state.Row.Turret then
		return
	end
	state.Scoped = not state.Scoped
	updateView(state)
end

local function pivot(state: State): CFrame
	local row = state.Row
	local turret = row.Turret or { 0, 0, 0 }
	return state.Rig.Chassis.CFrame * CFrame.new(turret[1], turret[2] - row.Chassis[4], turret[3])
end

local function muzzle(state: State): (Vector3, Vector3)
	local row = state.Row
	local turret, barrel = row.Turret, row.Barrel
	if not turret or not barrel then
		return pivot(state).Position, state.Rig.Chassis.CFrame.LookVector
	end
	local hinge = pivot(state)
		* CFrame.Angles(0, math.rad(state.Yaw), 0)
		* CFrame.new(barrel[1] - turret[1], barrel[2] - turret[2], barrel[3] - turret[3])
		* CFrame.Angles(math.rad(state.Pitch), 0, 0)
	local tip = hinge * CFrame.new(0, 0, -barrel[4])
	return tip.Position, tip.LookVector
end

local function aim(state: State, dt: number, now: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local character = Players.LocalPlayer.Character
	aimParams.FilterDescendantsInstances = { state.Model, character :: Instance }
	local ray = camera.CFrame
	local hit = workspace:Raycast(ray.Position, ray.LookVector * gun.Range, aimParams)
	local target = if hit then hit.Position else ray.Position + ray.LookVector * gun.Range
	local base = pivot(state)
	local offset = base:VectorToObjectSpace(target - base.Position)
	local yaw = Engine.Aim(offset.X, offset.Y, offset.Z, gun.PitchMin, gun.PitchMax)
	local turret, barrel = state.Row.Turret, state.Row.Barrel
	local hinge = if turret and barrel
		then base * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.new(
			barrel[1] - turret[1],
			barrel[2] - turret[2],
			barrel[3] - turret[3]
		)
		else base
	local along = hinge:VectorToObjectSpace(target - hinge.Position)
	local _, pitch = Engine.Aim(along.X, along.Y, along.Z, gun.PitchMin, gun.PitchMax)
	state.Yaw = Engine.Turn(state.Yaw, yaw, gun.TurnRate, dt)
	state.Pitch = Engine.Turn(state.Pitch, pitch, 60, dt)
	local view = Views.Get(state.Model)
	if view then
		view.Yaw, view.Pitch = state.Yaw, state.Pitch
	end
	local origin, direction = muzzle(state)
	local shot = workspace:Raycast(origin, direction * gun.Range, aimParams)
	local point = if shot then shot.Position else origin + direction * gun.Range
	local screen, visible = camera:WorldToViewportPoint(point)
	state.Sight = if visible then Vector2.new(screen.X, screen.Y) else nil
	local changed = math.abs(state.Yaw - state.SentYaw) > 0.5 or math.abs(state.Pitch - state.SentPitch) > 0.5
	if changed and now - state.AimAt >= 0.1 then
		state.AimAt = now
		state.SentYaw, state.SentPitch = state.Yaw, state.Pitch
		Packets.VehicleAct:Fire(actions.Aim, state.Yaw, state.Pitch)
	end
end

function Driver.Fire(state: State, stop: ((from: Vector3, to: Vector3) -> Vector3?)?): boolean
	if not state.Row.Turret or state.Model:GetAttribute("Wrecked") == true then
		return false
	end
	local now = os.clock()
	if now - state.Fired < gun.Reload then
		return false
	end
	state.Fired = now
	Packets.VehicleAct:Fire(actions.Fire, state.Yaw, state.Pitch)
	local origin, direction = muzzle(state)
	local chassis = state.Rig.Chassis
	Views.Shot(state.Model, origin, direction * gun.Speed + chassis.AssemblyLinearVelocity, stop)
	chassis:ApplyImpulse(-direction * chassis.AssemblyMass * 3)
	Shake.Add(0.35)
	return true
end

function Driver.Horn()
	Packets.VehicleAct:Fire(actions.Horn, 0, 0)
end

function Driver.Leave()
	Packets.VehicleAct:Fire(actions.Leave, 0, 0)
end

local function flip(state: State, dt: number)
	local chassis = state.Rig.Chassis
	local frame = chassis.CFrame
	if frame.UpVector.Y < 0.3 and chassis.AssemblyLinearVelocity.Magnitude < 6 then
		state.Upside += dt
		if state.Upside >= Vehicles.Timing.Flip then
			state.Upside = 0
			local flat = frame.LookVector * Vector3.new(1, 0, 1)
			state.Model:PivotTo(
				CFrame.lookAlong(
					frame.Position + Vector3.new(0, 4, 0),
					if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
				)
			)
		end
	else
		state.Upside = 0
	end
end

local stuckOverlap = OverlapParams.new()
stuckOverlap.FilterType = Enum.RaycastFilterType.Exclude
stuckOverlap.RespectCanCollide = true
local stuckRay = RaycastParams.new()
stuckRay.FilterType = Enum.RaycastFilterType.Exclude
stuckRay.RespectCanCollide = true

local function wedged(state: State): boolean
	local character = Players.LocalPlayer.Character
	local ignore: { Instance } = { state.Model }
	if character then
		table.insert(ignore, character)
	end
	local chassis = state.Rig.Chassis
	stuckOverlap.FilterDescendantsInstances = ignore
	stuckOverlap.CollisionGroup = chassis.CollisionGroup
	if #workspace:GetPartsInPart(chassis, stuckOverlap) > 0 then
		return true
	end
	stuckRay.FilterDescendantsInstances = ignore
	for _, wheel in state.Rig.Wheels do
		local hub = wheel.Joint.Attachment1
		local part = hub and hub.Parent
		if part and part:IsA("BasePart") then
			local radius = wheel.Radius
			local hit = workspace:Raycast(
				part.Position + Vector3.yAxis * radius * 2,
				Vector3.yAxis * -radius * 3,
				stuckRay
			)
			if hit and hit.Position.Y > part.Position.Y - radius * 0.5 then
				return true
			end
		end
	end
	return false
end

local function unstick(state: State, throttle: number, dt: number)
	local rig = state.Rig
	if math.abs(throttle) < 0.5 or math.abs(Drive.Forward(rig)) > 1.5 then
		state.Stuck = 0
		return
	end
	state.Stuck += dt
	if state.Stuck < Vehicles.Timing.Flip then
		return
	end
	state.Stuck = 0
	if not wedged(state) then
		return
	end
	local frame = rig.Chassis.CFrame
	local flat = frame.LookVector * Vector3.new(1, 0, 1)
	local look = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
	local back = look * (if throttle > 0 then -2.5 else 2.5)
	state.Model:PivotTo(CFrame.lookAlong(frame.Position + back + Vector3.yAxis * 2, look))
	rig.Chassis.AssemblyLinearVelocity = Vector3.zero
	rig.Chassis.AssemblyAngularVelocity = Vector3.zero
end

local function landing(state: State, audio: any)
	local chassis = state.Rig.Chassis
	local vertical = chassis.AssemblyLinearVelocity.Y
	local rise = vertical - state.FallSpeed
	if rise > jolt.From then
		Shake.Bump(-rise * jolt.Nod)
	end
	if state.FallSpeed < -28 and vertical > state.FallSpeed + 20 then
		Shake.Add(math.clamp(-state.FallSpeed / 150, 0.1, 0.4))
		if audio then
			audio:Play("Vehicle/Thud", chassis, math.clamp(-state.FallSpeed / 60, 0.4, 1), 1)
		end
	end
	state.FallSpeed = vertical
end

function Driver.Step(state: State, input: Drive.Input, dt: number, audio: any)
	local row = state.Row
	local seat = state.Seat
	local wrecked = state.Model:GetAttribute("Wrecked") == true
	local throttle, steer = input.Throttle, input.Steer
	if math.abs(throttle) < 0.01 and math.abs(steer) < 0.01 then
		throttle, steer = seat.ThrottleFloat, seat.SteerFloat
	end
	if wrecked then
		throttle, steer = 0, 0
	end
	steer = Handling.Shape(steer, steering.Dead, steering.Curve)
	Drive.Apply(state.Rig, row, {
		Throttle = throttle,
		Steer = steer,
		Brake = input.Brake or wrecked,
	}, dt)
	local view = Views.Get(state.Model)
	if view then
		view.Load = math.abs(throttle)
	end
	local camera = workspace.CurrentCamera
	if camera then
		local speed = math.abs(Drive.Forward(state.Rig))
		state.Rush = Engine.Ease(state.Rush, math.clamp(speed / (row.Top * 0.85), 0, 1), 2.2, dt)
		local rush = state.Rush * state.Rush * (3 - 2 * state.Rush)
		local target = if state.Scoped
			then 24
			elseif state.Cockpit then state.BaseFov
			else state.BaseFov + row.Camera[3] * rush
		state.Fov = Engine.Ease(state.Fov, target, 6, dt)
		camera.FieldOfView = state.Fov
	end
	if row.Turret and not wrecked then
		aim(state, dt, os.clock())
	end
	flip(state, dt)
	unstick(state, throttle, dt)
	landing(state, audio)
end

return Driver
