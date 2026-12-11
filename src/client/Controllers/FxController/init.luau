--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Packets = require(ReplicatedStorage.Packets)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Blasts = require(script.Blasts)
local Cues = require(script.Cues)
local Emitters = require(script.Emitters)
local Flats = require(script.Flats)
local Goo = require(script.Goo)
local GoreRules = require(script.GoreRules)
local Impacts = require(script.Impacts)
local Marks = require(script.Marks)
local Pieces = require(script.Pieces)
local Pools = require(script.Pools)
local Rubble = require(script.Rubble)
local Shots = require(script.Shots)
local Splats = require(script.Splats)
local Status = require(script.Status)
local Stuck = require(script.Stuck)
local Topple = require(script.Topple)
local Types = require(script.Types)

type Context = Types.Context
type Handler = (context: Context, position: Vector3, direction: Vector3, amount: number) -> ()

local FxController = {
	Name = "FxController",
	Jolted = Signal.new() :: Signal.Signal<number, number>,
	Swatches = table.freeze({
		Violet = Sandbox.GooColor,
		Indigo = Color3.fromRGB(70, 60, 190),
		Teal = Color3.fromRGB(20, 150, 140),
		Lime = Color3.fromRGB(130, 200, 40),
		Amber = Color3.fromRGB(230, 160, 30),
		Pink = Color3.fromRGB(230, 90, 170),
		Ice = Color3.fromRGB(150, 210, 240),
		Ink = Color3.fromRGB(34, 32, 44),
	}),
}

local grey = Color3.fromRGB(120, 114, 118)
local clear = Color3.fromRGB(222, 232, 236)
local water = Color3.fromRGB(200, 228, 240)
local shadow = Color3.fromRGB(20, 14, 30)
local registry: { [string]: any } = {}
local context: Context? = nil
local trove: typeof(Trove.new())? = nil
local flashEffect: ColorCorrectionEffect? = nil
local npcFolder: Instance? = nil
local flashLevel = 0
local chosen = Sandbox.GooColor
local gore = true
local random = Random.new()
local handlers: { [number]: Handler } = {}

local function settle(state: Context)
	local settings = state.Settings
	local goo = if gore then chosen else grey
	settings.Gore = gore
	settings.Goo = goo
	settings.Hole = goo:Lerp(shadow, 0.6)
	settings.Slash = goo:Lerp(shadow, 0.45)
	settings.Fluid = water
	Emitters.SetColors(state.Bank, if gore then goo else clear, water)
	Pools.Recolor(state)
	Splats.Recolor(state)
	Marks.Recolor(state)
	Pieces.Recolor(state)
end

local function shot(state: Context, position: Vector3, direction: Vector3, amount: number)
	local tool = Tools.Get(amount)
	if not tool or direction.Magnitude < 0.05 then
		return
	end
	local aim = direction.Unit
	Shots.Muzzle(state, position, aim, tool.Key)
	local side = aim:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local lift = side:Cross(aim)
	local spread = tool.Spread
	for _ = 1, tool.Pellets do
		local jitter = side * random:NextNumber(-spread, spread) + lift * random:NextNumber(-spread, spread)
		local ray = (aim + jitter).Unit * tool.Range
		local result = workspace:Raycast(position, ray, state.Params)
		Shots.Tracer(state, position, if result then result.Position else position + ray, tool.Key)
	end
end

local function cue(state: Context, position: Vector3, _direction: Vector3, amount: number)
	local key = Cues.Arms[amount]
	if key then
		state.Audio:Play(key, position)
	end
end

local function shake(state: Context, position: Vector3, _direction: Vector3, amount: number)
	local trauma, fov = GoreRules.Rumble((position - state.Eye).Magnitude, amount / 100)
	if trauma > 0 then
		state.Jolt(trauma, fov)
	end
end

local function mark(state: Context, part: BasePart, kind: number, offset: Vector3)
	if kind == Wire.Unstick then
		Stuck.Unstick(
			state,
			part,
			if offset.Magnitude > 0.01 then part.CFrame:PointToWorldSpace(offset) else nil
		)
		return
	end
	Marks.Apply(state, part, kind, offset)
	local model = part.Parent
	if model and model:IsA("Model") and offset.X > 0 then
		if kind == Wire.Scald then
			Status.Pulse(state, model, "Steam", 3)
		elseif kind == Wire.Fumes then
			Status.Pulse(state, model, "Cough", 3)
		end
	end
end

local function visit(kind: number, position: Vector3, direction: Vector3, amount: number)
	local state = context
	local handler = handlers[kind]
	if state and handler then
		handler(state, position, direction, amount)
	end
end

local function exclude(state: Context, npcs: Instance?)
	local list: { Instance } = { state.Folder }
	if npcs then
		table.insert(list, npcs)
	end
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(list, character)
	end
	state.Params.FilterDescendantsInstances = list
end

local function watch(state: Context)
	task.spawn(function()
		local root = workspace:WaitForChild("Sandbox", 120)
		local npcs = root and root:WaitForChild("Npcs", 120)
		if not npcs or context ~= state then
			return
		end
		npcFolder = npcs
		state.Bodies.FilterDescendantsInstances = { npcs }
		exclude(state, npcs)
		Status.Watch(state, npcs)
	end)
end

local function flash(amount: number)
	flashLevel = math.min(math.max(flashLevel, amount), 0.6)
end

local function step(dt: number)
	local state = context
	if not state then
		return
	end
	local camera = workspace.CurrentCamera
	if camera then
		state.Eye = camera.CFrame.Position
	end
	state.Now = os.clock()
	state.Tokens = math.min(6, state.Tokens + dt * 12)
	debug.profilebegin("Sandbox Fx Particles")
	Emitters.Step(state.Bank, dt)
	debug.profileend()
	debug.profilebegin("Sandbox Fx Shots")
	Shots.Step(state, dt)
	debug.profileend()
	debug.profilebegin("Sandbox Fx Pools")
	Pools.Step(state)
	Flats.Step(state.Flats, state.Now)
	debug.profileend()
	debug.profilebegin("Sandbox Fx Pieces")
	Pieces.Step(state)
	Rubble.Step(state)
	Topple.Step(state)
	debug.profileend()
	debug.profilebegin("Sandbox Fx Marks")
	Marks.Step(state, dt)
	Status.Step(state, dt)
	Stuck.Step(state, dt)
	Blasts.Step(state)
	debug.profileend()
	local effect = flashEffect
	if effect and (flashLevel > 0 or effect.Brightness ~= 0) then
		flashLevel = math.max(0, flashLevel - dt * 3)
		effect.Brightness = flashLevel
	end
end

handlers[Wire.Goo] = Goo.Hit
handlers[Wire.Gush] = Goo.Gush
handlers[Wire.Gibs] = Goo.Gibs
handlers[Wire.Shards] = Goo.Shards
handlers[Wire.Splat] = Goo.Splat
handlers[Wire.Wipe] = Goo.Wipe
handlers[Wire.Blast] = Blasts.Blast
handlers[Wire.Cannon] = Blasts.Cannon
handlers[Wire.Fire] = Blasts.Fire
handlers[Wire.Shatter] = Blasts.Shatter
handlers[Wire.Frost] = Blasts.Frost
handlers[Wire.Zap] = Blasts.Zap
handlers[Wire.Bolt] = Blasts.Bolt
handlers[Wire.Splash] = Blasts.Splash
handlers[Wire.Heal] = Blasts.Heal
handlers[Wire.Revive] = Blasts.Revive
handlers[Wire.Smoke] = Blasts.Smoke
handlers[Wire.Pop] = Blasts.Pop
handlers[Wire.Steam] = Blasts.Steam
handlers[Wire.Gas] = Blasts.Gas
handlers[Wire.Acid] = Blasts.Acid
handlers[Wire.Lava] = Blasts.Lava
handlers[Wire.Ash] = Blasts.Ash
handlers[Wire.Nuke] = Blasts.Nuke
handlers[Wire.Swirl] = Blasts.Swirl
handlers[Wire.Honey] = Blasts.Honey
handlers[Wire.Confetti] = Blasts.Confetti
handlers[Wire.Spark] = Impacts.Spark
handlers[Wire.Dust] = Impacts.Dust
handlers[Wire.Thud] = Impacts.Thud
handlers[Wire.Break] = Impacts.Break
handlers[Wire.Dig] = Impacts.Dig
handlers[Wire.Wreckage] = Impacts.Wreckage
handlers[Wire.Shot] = shot
handlers[Wire.Shake] = shake
handlers[Wire.Cue] = cue
handlers[Wire.Reset] = function(state)
	Marks.Clear(state)
	Pools.Clear(state)
	Splats.Clear(state)
	Stuck.Clear(state)
	Blasts.Clear(state)
	Flats.Reset(state.Flats)
	Pieces.Reset(state)
	Emitters.Reset(state.Bank)
	state.Tokens = 6
	flashLevel = 0
end

function FxController.Play(_self: any, kind: number, position: Vector3, direction: Vector3, amount: number)
	visit(kind, position, direction, amount)
end

function FxController.Mark(_self: any, part: BasePart, kind: number, offset: Vector3)
	local state = context
	if state then
		mark(state, part, kind, offset)
	end
end

function FxController.Burst(
	_self: any,
	name: string,
	frame: CFrame,
	count: number,
	scale: number?,
	color: Color3?
): number
	local state = context
	return if state then Emitters.Burst(state, name, frame, count, scale, color) else 0
end

function FxController.Hold(
	_self: any,
	name: string,
	host: Instance,
	offset: CFrame?,
	rate: number?
): Types.Slot?
	local state = context
	return if state then Emitters.Hold(state, name, host, offset, rate) else nil
end

function FxController.Free(_self: any, slot: Types.Slot)
	local state = context
	if state then
		Emitters.Free(state, slot)
	end
end

function FxController.Pulse(_self: any, model: Model, kind: "Steam" | "Cough", seconds: number)
	local state = context
	if state then
		Status.Pulse(state, model, kind, seconds)
	end
end

function FxController.Tracer(_self: any, from: Vector3, to: Vector3, toolKey: string)
	local state = context
	if state then
		Shots.Tracer(state, from, to, toolKey)
	end
end

function FxController.Muzzle(_self: any, position: Vector3, direction: Vector3, toolKey: string)
	local state = context
	if state then
		Shots.Muzzle(state, position, direction, toolKey)
	end
end

function FxController.Projectile(
	_self: any,
	toolKey: string,
	origin: Vector3,
	velocity: Vector3,
	stop: ((from: Vector3, to: Vector3) -> Vector3?)?
)
	local state = context
	if state then
		Shots.Projectile(state, toolKey, origin, velocity, 0, Players.LocalPlayer.Character, stop)
	end
end

function FxController.Bolt(_self: any, from: Vector3, to: Vector3)
	local state = context
	if state then
		Shots.Bolt(state, from, to)
	end
end

function FxController.Trail(_self: any, part: BasePart, color: Color3?): () -> ()
	local state = context
	return if state then Shots.Trail(state, part, color) else function() end
end

function FxController.Beam(_self: any, from: Attachment, to: Attachment, style: Shots.BeamStyle): () -> ()
	local state = context
	return if state then Shots.Beam(state, from, to, style) else function() end
end

function FxController.Unstick(_self: any, part: BasePart, near: Vector3?): number
	local state = context
	return if state then Stuck.Unstick(state, part, near) else 0
end

function FxController.Wipe(_self: any, position: Vector3, radius: number)
	local state = context
	if state then
		Goo.Wipe(state, position, Vector3.zero, radius * 10)
	end
end

function FxController.SetLow(_self: any, on: boolean)
	local state = context
	if state then
		state.Settings.Low = on
		Emitters.SetLow(state.Bank, on)
	end
end

function FxController.SetGore(_self: any, on: boolean)
	gore = on
	local state = context
	if state then
		settle(state)
	end
end

function FxController.SetColor(_self: any, color: Color3): boolean
	if GoreRules.Reddish(color.R, color.G, color.B) then
		return false
	end
	chosen = color
	local state = context
	if state then
		settle(state)
	end
	return true
end

function FxController.GetSettings(_self: any): (boolean, boolean, Color3)
	local state = context
	return if state then state.Settings.Low else false, gore, chosen
end

function FxController.Init(_self: any, controllers: { [string]: any })
	registry = controllers
end

function FxController.Start(_self: any)
	local folder = Instance.new("Folder")
	folder.Name = "SandboxFx"
	folder.Parent = workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = false
	local bodies = OverlapParams.new()
	bodies.FilterType = Enum.RaycastFilterType.Include
	bodies.FilterDescendantsInstances = {}
	bodies.MaxParts = 12
	local state: Context = {
		Settings = {
			Low = false,
			Gore = gore,
			Goo = chosen,
			Hole = chosen,
			Slash = chosen,
			Fluid = water,
		},
		Folder = folder,
		Audio = registry.AudioController,
		Bank = Emitters.New(chosen, water),
		Flats = Flats.New(folder),
		Pools = Pools.New(),
		Splats = Splats.New(),
		Pieces = Pieces.New(),
		Rubble = Rubble.New(),
		Marks = Marks.New(),
		Status = Status.New(),
		Shots = Shots.New(),
		Stuck = Stuck.New(),
		Areas = Blasts.New(),
		Params = params,
		Bodies = bodies,
		Eye = Vector3.zero,
		Now = os.clock(),
		Jolt = function(trauma: number, fov: number)
			FxController.Jolted:Fire(trauma, fov)
		end,
		Flash = flash,
		Tokens = 6,
	}
	context = state
	settle(state)
	exclude(state, nil)
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "SandboxFlash"
	effect.Parent = Lighting
	flashEffect = effect
	Emitters.Preload()
	watch(state)
	local cleanup = Trove.new()
	trove = cleanup
	cleanup:Add(Packets.SandboxFx.OnClientEvent:Connect(function(bytes: buffer)
		if context then
			Wire.Decode(bytes, visit)
		end
	end))
	cleanup:Add(Packets.SandboxRubble.OnClientEvent:Connect(function(model: Instance?, groups: buffer)
		local current = context
		if current and typeof(model) == "Instance" then
			Rubble.Spawn(current, model, groups)
		end
	end))
	cleanup:Add(
		Packets.SandboxTopple.OnClientEvent:Connect(
			function(model: Instance?, indices: buffer, pivot: Vector3, turn: Vector3, seconds: number)
				local current = context
				if current and typeof(model) == "Instance" then
					Topple.Spawn(current, model, indices, pivot, turn, seconds)
				end
			end
		)
	)
	cleanup:Add(
		Packets.SandboxMark.OnClientEvent:Connect(function(part: Instance?, kind: number, offset: Vector3)
			local current = context
			if current and typeof(part) == "Instance" and part:IsA("BasePart") then
				mark(current, part, kind, offset)
			end
		end)
	)
	cleanup:Add(
		Packets.SandboxShot.OnClientEvent:Connect(
			function(id: number, shooter: Instance?, origin: Vector3, velocity: Vector3, sent: number)
				local current = context
				local tool = Tools.Get(id)
				if not current or not tool then
					return
				end
				local skip = workspace:GetServerTimeNow() - sent
				Shots.Projectile(current, tool.Key, origin, velocity, skip, shooter)
				if tool.Family == "Launcher" then
					Shots.Muzzle(current, origin, velocity, tool.Key)
				else
					current.Audio:Play(Cues.Whoosh, origin, 0.8)
				end
			end
		)
	)
	cleanup:Add(Players.LocalPlayer.CharacterAdded:Connect(function()
		task.defer(function()
			if context == state then
				exclude(state, npcFolder)
			end
		end)
	end))
	cleanup:Add(RunService.Heartbeat:Connect(step))
end

function FxController.Destroy(_self: any)
	if trove then
		trove:Clean()
		trove = nil
	end
	local state = context
	context = nil
	if state then
		Stuck.Clear(state)
		Shots.Clear(state)
		Status.Clear(state)
		Marks.Clear(state)
		Blasts.Clear(state)
		Pools.Clear(state)
		Splats.Clear(state)
		Pieces.Clear(state)
		Rubble.Clear(state)
		Flats.Clear(state.Flats)
		state.Folder:Destroy()
	end
	npcFolder = nil
	if flashEffect then
		flashEffect:Destroy()
		flashEffect = nil
	end
end

return FxController
