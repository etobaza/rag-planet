--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)

export type Hooks = {
	Sound: (category: string, key: string, at: Vector3?, volume: number?) -> (),
	Changed: () -> (),
}

type Feel = {
	Grip: number?,
	Release: number?,
	Jump: number,
	Step: { string }?,
}

export type State = {
	Hooks: Hooks,
	Character: Model?,
	Humanoid: Humanoid?,
	Root: BasePart?,
	Hazard: string?,
	Slow: number,
	Sink: number,
	Since: number,
	Depth: number,
	Hip: number,
	Jump: number,
	Slide: Vector3,
	Wind: Vector3,
	Written: Vector3?,
	Stride: number,
	Bound: boolean,
	Watch: { RBXScriptConnection },
}

local Footing = {}
local stepName = "SandboxFooting"
local riseRate = 2.5
local settleRate = 0.8
local feels: { [string]: Feel } = {
	Ice = { Grip = 1.3, Release = 0.45, Jump = 1 },
	Honey = { Jump = 0.15, Step = { "Goo", "Squelch" } },
	Quicksand = { Jump = 0.2, Step = { "Body", "StepSand" } },
	Lava = { Jump = 1, Step = { "Element", "Sizzle" } },
	Acid = { Jump = 1, Step = { "Body", "StepWater" } },
}

function Footing.New(hooks: Hooks): State
	return {
		Hooks = hooks,
		Character = nil,
		Humanoid = nil,
		Root = nil,
		Hazard = nil,
		Slow = 1,
		Sink = 0,
		Since = 0,
		Depth = 0,
		Hip = 0,
		Jump = 0,
		Slide = Vector3.zero,
		Wind = Vector3.zero,
		Written = nil,
		Stride = 0,
		Bound = false,
		Watch = {},
	}
end

local function stick(state: State, now: number): number
	return 0.45 + 0.55 * math.clamp((now - state.Since) / 8, 0, 1)
end

local function goal(state: State, now: number): number
	if not state.Hazard then
		return 0
	end
	return if state.Hazard == "Honey" then state.Sink * stick(state, now) else state.Sink
end

local function rate(state: State, moving: boolean, rising: boolean): number
	if rising then
		return riseRate
	elseif state.Hazard == "Quicksand" then
		return if moving then 0.7 else 0.15
	end
	return settleRate
end

local function jump(state: State, feel: Feel?, now: number): number
	if not feel then
		return 1
	elseif state.Hazard == "Quicksand" then
		return 1 - (1 - feel.Jump) * math.clamp(state.Depth / math.max(state.Sink, 0.01), 0, 1)
	elseif state.Hazard == "Honey" then
		return 1 - (1 - feel.Jump) * stick(state, now)
	end
	return feel.Jump
end

local function apply(state: State, humanoid: Humanoid, jumpScale: number)
	local hip = state.Hip - math.min(state.Depth, math.max(state.Hip - 0.3, 0))
	if math.abs(humanoid.HipHeight - hip) > 0.004 then
		humanoid.HipHeight = hip
	end
	local power = state.Jump * jumpScale
	if math.abs(humanoid.JumpPower - power) > 0.05 then
		humanoid.JumpPower = power
	end
end

local function steer(state: State, humanoid: Humanoid, grip: number, release: number, dt: number)
	local given = humanoid.MoveDirection
	local wanted = if state.Written == given then Vector3.zero else given
	local speed = if wanted.Magnitude >= state.Slide.Magnitude - 0.01 then grip else release
	local slide = state.Slide:Lerp(wanted, 1 - math.exp(-speed * dt))
	if wanted == Vector3.zero and slide.Magnitude < 0.03 then
		slide = Vector3.zero
	end
	state.Slide = slide
	humanoid:Move(slide, false)
	state.Written = humanoid.MoveDirection
end

local function restore(state: State)
	local humanoid = state.Humanoid
	if humanoid and humanoid.Parent then
		humanoid.HipHeight = state.Hip
		humanoid.JumpPower = state.Jump
	end
	state.Depth, state.Written, state.Slide = 0, nil, Vector3.zero
end

local function unbindStep(state: State)
	if state.Bound then
		state.Bound = false
		RunService:UnbindFromRenderStep(stepName)
	end
end

local function step(state: State, dt: number)
	local humanoid = state.Humanoid
	if not humanoid or not humanoid.Parent then
		unbindStep(state)
		return
	end
	local now = os.clock()
	local feel = if state.Hazard then feels[state.Hazard] else nil
	local target = goal(state, now)
	local rising = target < state.Depth
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	local change = rate(state, moving, rising) * dt
	state.Depth = if rising
		then math.max(state.Depth - change, target)
		else math.min(state.Depth + change, target)
	if not Ragdoll.Limp(humanoid) then
		apply(state, humanoid, jump(state, feel, now))
		if feel and feel.Grip and feel.Release then
			steer(state, humanoid, feel.Grip, feel.Release, dt)
		else
			state.Written = nil
		end
	end
	local root = state.Root
	local wind = state.Wind
	local seated = humanoid.Sit or humanoid.SeatPart ~= nil
	local character = state.Character
	local ragdolled = character ~= nil and character:GetAttribute("Ragdoll") == true
	if root and wind.Magnitude > 0 and not Ragdoll.Limp(humanoid) and not seated and not ragdolled then
		local speed = wind.Magnitude
		local along = root.AssemblyLinearVelocity:Dot(wind / speed)
		if along < speed then
			root.AssemblyLinearVelocity += wind / speed * math.min(speed * 2.5 * dt, speed - along)
		end
	end
	if not state.Hazard and state.Depth <= 0 and wind.Magnitude <= 0 then
		restore(state)
		unbindStep(state)
	end
end

local function bindStep(state: State)
	if state.Bound then
		return
	end
	state.Bound = true
	RunService:BindToRenderStep(stepName, Enum.RenderPriority.Input.Value + 1, function(dt: number)
		step(state, dt)
	end)
end

local function refresh(state: State)
	local character = state.Character
	if not character then
		return
	end
	local value = character:GetAttribute("Hazard")
	local hazard = if type(value) == "string" then value else nil
	local slow = character:GetAttribute("HazardSlow")
	local sink = character:GetAttribute("HazardSink")
	if hazard ~= state.Hazard then
		local humanoid = state.Humanoid
		state.Since = os.clock()
		state.Slide = if humanoid then humanoid.MoveDirection else Vector3.zero
		state.Written = nil
	end
	state.Hazard = hazard
	state.Slow = if hazard and type(slow) == "number" then math.clamp(slow, 0.05, 1) else 1
	state.Sink = if hazard and type(sink) == "number" then math.max(sink, 0) else 0
	local wind = character:GetAttribute("Wind")
	state.Wind = if typeof(wind) == "Vector3" then wind * Vector3.new(1, 0, 1) else Vector3.zero
	state.Hooks.Changed()
	if hazard or state.Depth > 0 or state.Wind.Magnitude > 0 then
		bindStep(state)
	end
end

function Footing.Bind(state: State, character: Model, humanoid: Humanoid, root: BasePart)
	Footing.Unbind(state)
	state.Character, state.Humanoid, state.Root = character, humanoid, root
	state.Hip, state.Jump = humanoid.HipHeight, humanoid.JumpPower
	for _, name in { "Hazard", "HazardSlow", "HazardSink", "Wind" } do
		table.insert(
			state.Watch,
			character:GetAttributeChangedSignal(name):Connect(function()
				refresh(state)
			end)
		)
	end
	refresh(state)
end

function Footing.Unbind(state: State)
	unbindStep(state)
	for _, connection in state.Watch do
		connection:Disconnect()
	end
	table.clear(state.Watch)
	if state.Hazard or state.Depth > 0 then
		restore(state)
	end
	state.Character, state.Humanoid, state.Root = nil, nil, nil
	state.Hazard, state.Slow, state.Sink, state.Stride = nil, 1, 0, 0
	state.Wind = Vector3.zero
end

function Footing.Slow(state: State): number
	return state.Slow
end

function Footing.Steps(state: State, dt: number): boolean
	local feel = if state.Hazard then feels[state.Hazard] else nil
	local sound = feel and feel.Step
	local humanoid, root = state.Humanoid, state.Root
	if not sound or not humanoid or not root then
		state.Stride = 0
		return false
	end
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if Ragdoll.Limp(humanoid) or humanoid.FloorMaterial == Enum.Material.Air or speed < 1 then
		return true
	end
	state.Stride += speed * dt
	if state.Stride >= 2.6 then
		state.Stride = 0
		state.Hooks.Sound(sound[1], sound[2], root.Position, 0.7)
	end
	return true
end

return Footing
