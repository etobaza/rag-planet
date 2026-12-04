--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Decor = require(script.Decor)
local Effects = require(script.Effects)
local Forces = require(script.Forces)
local Lab = require(script.Lab)
local Out = require(script.Out)
local Remote = require(script.Remote)
local Time = require(script.Time)
local Types = require(script.Types)
local Visuals = require(script.Visuals)
local Common = require(script.Tools.Common)
local Gravity = require(script.Tools.Gravity)
local Shots = require(script.Tools.Shots)
local Specials = require(script.Tools.Specials)
local Streams = require(script.Tools.Streams)
local Targets = require(script.Tools.Targets)

type State = Types.State
type Context = Common.Context
type Module = {
	Equip: ((state: State, context: Context, tool: Types.Tool) -> ())?,
	Unequip: ((state: State, context: Context, tool: Types.Tool) -> ())?,
	Use: ((state: State, context: Context, tool: Types.Tool, down: boolean) -> ())?,
	Alt: ((state: State, context: Context, tool: Types.Tool, down: boolean) -> ())?,
	Step: ((state: State, context: Context, tool: Types.Tool, dt: number) -> ())?,
}

local GadgetController = { Name = "GadgetController" }

local streams: Module = Streams :: any
local shots: Module = Shots :: any
local targets: Module = Targets :: any
local gravity: Module = Gravity :: any
local specials: Module = Specials :: any

local modules: { [string]: Module } = {
	Flamethrower = streams,
	BoilingWater = streams,
	FreezeRay = streams,
	Laser = streams,
	GrowthRay = streams,
	ShrinkRay = streams,
	Magnet = streams,
	Lightning = shots,
	PushGun = shots,
	BlackHole = shots,
	PortalGun = shots,
	SwapRay = shots,
	PoisonDart = shots,
	SleepDart = shots,
	ZombieDart = shots,
	MedicineDart = shots,
	Banana = shots,
	Balloon = targets,
	Rope = targets,
	Handcuffs = targets,
	Cape = targets,
	Sign = targets,
	Taser = targets,
	BubbleWrap = targets,
	GravityGun = gravity,
	Lasso = specials,
	Megaphone = specials,
	Talk = specials,
}

local controllers: { [string]: any } = {}
local state: State? = nil
local equipped: Types.Tool? = nil
local connections: { RBXScriptConnection } = {}
local watched: { [Model]: RBXScriptConnection } = {}
local tickClock = 0
local labInputs: Instance? = nil

local function hold(): Types.Hold
	return {
		Key = "",
		Down = false,
		Alt = false,
		Next = 0,
		Since = 0,
		Ray = nil,
		Loop = nil,
		Stop = nil,
		Charge = 0,
		Last = 0,
		Target = nil,
		Order = 1,
	}
end

local function build(): State
	local folder = Instance.new("Folder")
	folder.Name = "GadgetFx"
	folder.Parent = workspace
	local flash = Instance.new("ColorCorrectionEffect")
	flash.Name = "GadgetFlash"
	flash.Enabled = false
	flash.Parent = Lighting
	local nozzle = Instance.new("Attachment")
	nozzle.Name = "GadgetNozzle"
	nozzle.Parent = workspace.Terrain
	return {
		Controllers = controllers,
		Player = Players.LocalPlayer,
		Folder = folder,
		Gadgets = nil,
		IdleRays = {},
		IdleSegments = {},
		IdleBalls = {},
		IdleRings = {},
		IdleGlows = {},
		Segments = 0,
		Flights = {},
		Rings = {},
		Bolts = {},
		Glows = {},
		Remotes = {},
		Fields = {},
		Portals = {},
		Peels = {},
		Ropes = {},
		Dressed = {},
		Crossed = {},
		Flash = flash,
		FlashUntil = 0,
		FlashPeak = 0,
		FlashLength = 0.3,
		Hold = hold(),
		Grip = nil,
		Reaching = nil,
		Caught = nil,
		Talking = nil,
		Twirl = nil,
		Nozzle = nozzle,
		Pending = nil,
		Time = Time.New(),
		Mode = 0,
		LabAt = 0,
		Now = os.clock(),
		Slipped = 0,
	}
end

local function current(): State
	return state :: State
end

local slowed = Vide.source(false)

local function walking(): boolean
	return Players.LocalPlayer:GetAttribute("Walking") == true
end

local function refreshInputs()
	local inputs = labInputs
	if not inputs then
		return
	end
	local click = inputs:FindFirstChild("Click")
	local time = inputs:FindFirstChild("Time")
	if click and click:IsA("InputContext") then
		click.Enabled = walking() and current().Mode ~= 0
	end
	if time and time:IsA("InputContext") then
		time.Enabled = walking()
	end
end

local extra: { [number]: (State, Instance?, Vector3, Vector3) -> () } = {
	[Gadgets.Fx.Grip] = function(live, subject, _a, _b)
		if not subject or not subject:IsA("BasePart") or not equipped then
			return
		end
		if equipped.Key == "GravityGun" then
			Gravity.Confirm(live, subject)
		elseif equipped.Key == "Lasso" then
			Specials.Caught(live, subject)
		end
	end,
	[Gadgets.Fx.Twitch] = function(live, _subject, _a, _b)
		if equipped and equipped.Key == "Taser" then
			Out.Shake(live, 0.07)
		end
	end,
	[Gadgets.Fx.Drop] = function(live, subject, _a, _b)
		Gravity.Dropped(live, subject)
		if live.Caught and subject and live.Caught:IsDescendantOf(subject) then
			live.Caught = nil
		end
	end,
}

local function watch(character: Model)
	local live = current()
	local link = Remote.Watch(live, character)
	if link then
		watched[character] = link
	end
end

local function unwatch(character: Model)
	local link = watched[character]
	if link then
		link:Disconnect()
		watched[character] = nil
	end
	Remote.Forget(current(), character)
end

local function joined(player: Player)
	table.insert(connections, player.CharacterAdded:Connect(watch))
	table.insert(connections, player.CharacterRemoving:Connect(unwatch))
	if player.Character then
		watch(player.Character)
	end
end

local function gadgets()
	local sandbox = workspace:WaitForChild("Sandbox", math.huge)
	local folder = sandbox and sandbox:WaitForChild("Gadgets", math.huge)
	local live = state
	if not folder or not live then
		return
	end
	live.Gadgets = folder
	table.insert(
		connections,
		folder.ChildAdded:Connect(function(item)
			Decor.Added(current(), item)
		end)
	)
	table.insert(
		connections,
		folder.ChildRemoved:Connect(function(item)
			Decor.Removed(current(), item)
		end)
	)
	for _, item in folder:GetChildren() do
		Decor.Added(live, item)
	end
end

local function step(dt: number)
	local live = current()
	live.Now = os.clock()
	debug.profilebegin("Sandbox Gadget Visuals")
	Visuals.Step(live, dt)
	Decor.Step(live)
	Remote.Step(live, dt)
	debug.profileend()
	debug.profilebegin("Sandbox Gadget Forces")
	tickClock += dt
	local tick = tickClock >= 0.05
	if tick then
		tickClock = 0
	end
	Forces.Step(live, dt, tick)
	if tick and next(live.Ropes) then
		Decor.Creak(live)
	end
	debug.profileend()
	local lost = Time.Step(live, dt)
	if lost then
		Out.Notice(live, lost)
		slowed(false)
	end
end

local function route(tool: Types.Tool): Module?
	return modules[tool.Key]
end

function GadgetController.Equip(_self: any, context: Context, tool: Types.Tool)
	local live = current()
	equipped = tool
	live.Hold = hold()
	local module = route(tool)
	if module and module.Equip then
		module.Equip(live, context, tool)
	end
end

function GadgetController.Unequip(_self: any, context: Context, tool: Types.Tool)
	local live = current()
	local module = route(tool)
	if module and module.Unequip then
		module.Unequip(live, context, tool)
	end
	equipped = nil
	live.Hold = hold()
end

function GadgetController.Use(_self: any, context: Context, tool: Types.Tool, down: boolean)
	local live = current()
	live.Now = os.clock()
	local module = route(tool)
	if module and module.Use then
		module.Use(live, context, tool, down)
	end
end

function GadgetController.Alt(_self: any, context: Context, tool: Types.Tool, down: boolean)
	local live = current()
	live.Now = os.clock()
	local module = route(tool)
	if module and module.Alt then
		module.Alt(live, context, tool, down)
	end
end

function GadgetController.Step(_self: any, context: Context, tool: Types.Tool, dt: number)
	local live = current()
	live.Now = os.clock()
	local module = route(tool)
	if module and module.Step then
		module.Step(live, context, tool, dt)
	end
end

function GadgetController.GetTalkTarget(_self: any): Model?
	local talking = current().Talking
	return if talking and talking.Parent then talking else nil
end

function GadgetController.Click(_self: any): boolean
	return state ~= nil and walking() and Lab.Click(current())
end

function GadgetController.SetMode(_self: any, mode: number)
	local live = current()
	live.Mode = if Lab.Verbs[mode] then mode else 0
	refreshInputs()
end

function GadgetController.GetMode(_self: any): (number, string?)
	local mode = current().Mode
	return mode, Lab.Verbs[mode]
end

function GadgetController.SetSlow(_self: any, on: boolean, scale: number?): boolean
	local live = current()
	local refused = Time.SetSlow(live, on, scale)
	if refused then
		Out.Notice(live, refused)
	end
	slowed(live.Time.Slow)
	return refused == nil
end

function GadgetController.IsSlow(_self: any): boolean
	return slowed()
end

function GadgetController.SetFreeze(_self: any, on: boolean): boolean
	local live = current()
	local refused = Time.SetFreeze(live, on)
	if refused then
		Out.Notice(live, refused)
	end
	return refused == nil
end

function GadgetController.SetGravity(_self: any, value: number): boolean
	local live = current()
	local refused = Time.SetGravity(live, value)
	if refused then
		Out.Notice(live, refused)
	end
	return refused == nil
end

function GadgetController.GetTime(_self: any): (boolean, number, boolean, number)
	local time = current().Time
	return time.Slow, time.Setting, time.Frozen, time.Gravity
end

function GadgetController.CanUseTime(_self: any): boolean
	return Time.Alone(current())
end

function GadgetController.Init(_self: any, registry: { [string]: any })
	for name, controller in registry do
		controllers[name] = controller
	end
end

function GadgetController.Start(_self: any)
	local live = build()
	state = live
	labInputs = ReplicatedStorage.Sandbox:FindFirstChild("LabInputs")
	table.insert(
		connections,
		controllers.DataController:Observe({ "Settings", "Gravity" }, function(value: any)
			Time.Want(current(), value)
		end)
	)
	table.insert(
		connections,
		Packets.GadgetFx.OnClientEvent:Connect(
			function(kind: number, subject: Instance?, a: Vector3, b: Vector3)
				Effects.Handle(current(), kind, subject, a, b, extra)
			end
		) :: any
	)
	local inputs = labInputs
	if inputs then
		local click = inputs:FindFirstChild("Click")
		local action = click and click:FindFirstChild("Click")
		if action and action:IsA("InputAction") then
			table.insert(
				connections,
				action.Pressed:Connect(function()
					GadgetController:Click()
				end)
			)
		end
		local time = inputs:FindFirstChild("Time")
		local slow = time and time:FindFirstChild("Slow")
		if slow and slow:IsA("InputAction") then
			table.insert(
				connections,
				slow.Pressed:Connect(function()
					GadgetController:SetSlow(not current().Time.Slow, nil)
				end)
			)
		end
	end
	table.insert(
		connections,
		Players.LocalPlayer:GetAttributeChangedSignal("Walking"):Connect(function()
			if not walking() then
				Time.Reset(current())
				slowed(false)
				current().Mode = 0
			end
			refreshInputs()
		end)
	)
	table.insert(connections, Players.PlayerAdded:Connect(joined))
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	table.insert(connections, RunService.Heartbeat:Connect(step))
	task.spawn(gadgets)
	refreshInputs()
end

function GadgetController.Destroy(_self: any)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, link in watched do
		link:Disconnect()
	end
	table.clear(watched)
	local live = state
	if live then
		Time.Reset(live)
		slowed(false)
		Remote.Clear(live)
		Decor.Clear(live)
		Visuals.Clear(live)
		live.Folder:Destroy()
		live.Flash:Destroy()
		live.Nozzle:Destroy()
		state = nil
	end
end

return GadgetController
