--!strict

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Site = require(ReplicatedStorage.Sandbox.Site)
local Feel = require(script.Parent.Feel)

export type State = {
	Active: boolean,
	Position: Vector3,
	Velocity: Vector3,
	Yaw: number,
	Pitch: number,
	GoalYaw: number,
	GoalPitch: number,
	Gear: number,
	Fov: number,
	BaseFov: number,
	ZoomHeld: number,
	Clean: boolean,
	Look: Vector2,
}

local FreeCam = {
	Gears = table.freeze({ 3, 6, 12, 24, 48, 96, 160 }),
	DefaultGear = 4,
	MoveEase = 3,
	LookEase = 7,
	PitchLimit = math.rad(85),
	FovMin = 15,
	FovMax = 100,
	ZoomStep = 1.25,
	Pad = 200,
	Ceiling = 500,
	KillDepth = 140,
	Floor = 40,
}

local inputs = ReplicatedStorage.Sandbox.FreeCamInputs
local wheelAction = "SandboxFreeCamSpeed"

function FreeCam.New(): State
	return {
		Active = false,
		Position = Vector3.zero,
		Velocity = Vector3.zero,
		Yaw = 0,
		Pitch = 0,
		GoalYaw = 0,
		GoalPitch = 0,
		Gear = FreeCam.DefaultGear,
		Fov = 70,
		BaseFov = 70,
		ZoomHeld = 0,
		Clean = false,
		Look = Vector2.zero,
	}
end

local function shift(state: State, step: number)
	state.Gear = math.clamp(state.Gear + step, 1, #FreeCam.Gears)
end

function FreeCam.Enter(state: State, baseFov: number)
	local camera = workspace.CurrentCamera
	if state.Active or not camera then
		return
	end
	state.Active = true
	state.Position = camera.CFrame.Position
	state.Velocity = Vector3.zero
	local pitch, yaw = camera.CFrame:ToOrientation()
	state.Pitch, state.Yaw, state.GoalPitch, state.GoalYaw = pitch, yaw, pitch, yaw
	state.BaseFov, state.Fov = baseFov, baseFov
	state.Look = Vector2.zero
	inputs.Enabled = true
	ContextActionService:BindActionAtPriority(
		wheelAction,
		function(_name: string, inputState: Enum.UserInputState, input: InputObject)
			if inputState == Enum.UserInputState.Change then
				shift(state, if input.Position.Z > 0 then 1 else -1)
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 2,
		Enum.UserInputType.MouseWheel
	)
end

function FreeCam.Exit(state: State)
	if not state.Active then
		return
	end
	state.Active = false
	state.Clean = false
	inputs.Enabled = false
	ContextActionService:UnbindAction(wheelAction)
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = state.BaseFov
	end
end

function FreeCam.Turn(state: State, delta: Vector2)
	state.Look += delta
end

local function zoom(state: State)
	local held = inputs.Zoom:GetState() :: number
	local edge = if held > 0.5 then 1 elseif held < -0.5 then -1 else 0
	if edge ~= 0 and edge ~= state.ZoomHeld then
		state.Fov = math.clamp(
			if edge > 0 then state.Fov / FreeCam.ZoomStep else state.Fov * FreeCam.ZoomStep,
			FreeCam.FovMin,
			FreeCam.FovMax
		)
	end
	state.ZoomHeld = edge
end

function FreeCam.Press(state: State, name: string)
	if name == "Faster" then
		shift(state, 1)
	elseif name == "Slower" then
		shift(state, -1)
	elseif name == "Reset" then
		state.Fov = state.BaseFov
	elseif name == "Clean" then
		state.Clean = not state.Clean
	end
end

local function look(state: State, dt: number)
	local stick = inputs.Look:GetState() :: Vector2
	local mouse = Vector2.zero
	if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		mouse = UserInputService:GetMouseDelta()
	elseif UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	local zoomScale = state.Fov / 70
	local delta = (mouse + state.Look) * 0.0045 * zoomScale
	state.Look = Vector2.zero
	state.GoalYaw -= delta.X + stick.X * 2.6 * dt * zoomScale
	state.GoalPitch = math.clamp(
		state.GoalPitch - delta.Y + stick.Y * 2.2 * dt * zoomScale,
		-FreeCam.PitchLimit,
		FreeCam.PitchLimit
	)
	state.Yaw = Feel.Ease(state.Yaw, state.GoalYaw, FreeCam.LookEase, dt)
	state.Pitch = Feel.Ease(state.Pitch, state.GoalPitch, FreeCam.LookEase, dt)
end

local function bound(position: Vector3): Vector3
	local center, size = Site.Center, Site.Size
	local half = size / 2 + Vector2.new(FreeCam.Pad, FreeCam.Pad)
	return Vector3.new(
		math.clamp(position.X, center.X - half.X, center.X + half.X),
		math.clamp(position.Y, Site.Floor - FreeCam.KillDepth + FreeCam.Floor, Site.Floor + FreeCam.Ceiling),
		math.clamp(position.Z, center.Z - half.Y, center.Z + half.Y)
	)
end

function FreeCam.Step(state: State, dt: number, humanoid: Humanoid?)
	local camera = workspace.CurrentCamera
	if not state.Active or not camera then
		return
	end
	look(state, dt)
	zoom(state)
	local view = CFrame.fromOrientation(state.Pitch, state.Yaw, 0)
	local move = inputs.Move:GetState() :: Vector2
	local rise = inputs.Rise:GetState() :: number
	local direction = view.LookVector * move.Y + view.RightVector * move.X + Vector3.yAxis * rise
	if direction.Magnitude < 0.05 and humanoid then
		direction = humanoid.MoveDirection
	end
	local speed = FreeCam.Gears[state.Gear]
		* (if inputs.Fast:GetState() == true then 2.5 else 1)
		* (if inputs.Slow:GetState() == true then 0.3 else 1)
	local goal = if direction.Magnitude > 0.05
		then direction.Unit * speed * math.min(1, direction.Magnitude)
		else Vector3.zero
	state.Velocity = state.Velocity:Lerp(goal, 1 - math.exp(-FreeCam.MoveEase * dt))
	state.Position = bound(state.Position + state.Velocity * dt)
	camera.CFrame = CFrame.new(state.Position) * view
	camera.Focus = CFrame.new(state.Position + view.LookVector * 10)
	if math.abs(camera.FieldOfView - state.Fov) > 1e-3 then
		camera.FieldOfView = Feel.Ease(camera.FieldOfView, state.Fov, 10, dt)
	end
end

function FreeCam.Destroy(state: State)
	FreeCam.Exit(state)
end

return FreeCam
