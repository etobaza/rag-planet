--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Packets = require(ReplicatedStorage.Packets)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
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
}

local Driver = {}

local cockpitBind = "VehicleCockpit"
local gun = Vehicles.Gun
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

function Driver.Begin(model: Model, seat: VehicleSeat): State?
	local kind = model:GetAttribute("Kind")
	local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
	local rig = Drive.Bind(model)
	local camera = workspace.CurrentCamera
	if not row or not rig or not camera then
		return nil
	end
	local player = Players.LocalPlayer
	local startZoom = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	camera.CameraSubject = seat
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
		BaseFov = camera.FieldOfView,
		Fov = camera.FieldOfView,
		Cockpit = false,
		Scoped = false,
		Upside = 0,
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
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = state.BaseFov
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
	local yaw, pitch = Engine.Aim(offset.X, offset.Y, offset.Z, gun.PitchMin, gun.PitchMax)
	state.Yaw = Engine.Turn(state.Yaw, yaw, gun.TurnRate, dt)
	state.Pitch = Engine.Turn(state.Pitch, pitch, 60, dt)
	local view = Views.Get(state.Model)
	if view then
		view.Yaw, view.Pitch = state.Yaw, state.Pitch
	end
	local changed = math.abs(state.Yaw - state.SentYaw) > 0.5 or math.abs(state.Pitch - state.SentPitch) > 0.5
	if changed and now - state.AimAt >= 0.1 then
		state.AimAt = now
		state.SentYaw, state.SentPitch = state.Yaw, state.Pitch
		Packets.VehicleAct:Fire(actions.Aim, state.Yaw, state.Pitch)
	end
end

function Driver.Fire(state: State): boolean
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
	Views.Shot(state.Model, origin, direction * gun.Speed + chassis.AssemblyLinearVelocity)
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

local function landing(state: State, audio: any)
	local chassis = state.Rig.Chassis
	local vertical = chassis.AssemblyLinearVelocity.Y
	if state.FallSpeed < -28 and vertical > state.FallSpeed + 20 then
		Shake.Add(math.clamp(-state.FallSpeed / 150, 0.1, 0.4))
		if audio then
			audio:Play("Vehicle/Thud", chassis, math.clamp(-state.FallSpeed / 60, 0.4, 1), 1)
		end
	end
	state.FallSpeed = vertical
end

function Driver.Step(state: State, handbrake: boolean, dt: number, audio: any)
	local row = state.Row
	local seat = state.Seat
	local wrecked = state.Model:GetAttribute("Wrecked") == true
	local throttle = if wrecked then 0 else seat.ThrottleFloat
	Drive.Apply(state.Rig, row, {
		Throttle = throttle,
		Steer = if wrecked then 0 else seat.SteerFloat,
		Brake = handbrake or wrecked,
	}, dt)
	local view = Views.Get(state.Model)
	if view then
		view.Load = math.abs(throttle)
	end
	local camera = workspace.CurrentCamera
	if camera then
		local speed = math.abs(Drive.Forward(state.Rig))
		local target = if state.Scoped
			then 24
			elseif state.Cockpit then state.BaseFov
			else state.BaseFov + row.Camera[3] * math.clamp(speed / row.Top, 0, 1)
		state.Fov = Engine.Ease(state.Fov, target, 5, dt)
		camera.FieldOfView = state.Fov
	end
	if row.Turret and not wrecked then
		aim(state, dt, os.clock())
	end
	flip(state, dt)
	landing(state, audio)
end

return Driver
