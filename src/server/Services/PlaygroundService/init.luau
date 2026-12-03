--!strict

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Layout = require(ReplicatedStorage.Sandbox.Layout)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local Base = require(script.Base)
local Crowd = require(script.Crowd)
local Jobs = require(script.Jobs)
local Stray = require(script.Stray)
local Structures = require(script.Structures)
local Types = require(script.Types)

local PlaygroundService = {
	Name = "PlaygroundService",
	Best = Signal.new(),
	Stunt = Signal.new(),
	Gate = Signal.new(),
	Kennel = Signal.new(),
}

type Entry = { Name: string, Value: number }

local originalGravity = workspace.Gravity
local built: Instance? = nil
local heartbeat: RBXScriptConnection? = nil
local lastReset = 0
local alive = false
local bests: { [string]: { Entry } } = {}
local context: Types.Context = {
	Services = {},
	Root = nil :: any,
	Origin = CFrame.identity,
	Floor = Site.Floor,
	Random = Random.new(),
	Jobs = {},
	Machines = {},
	Spots = {},
	Zones = {},
	Kit = nil,
	Sounds = {},
	Silent = {},
	Flights = {},
	Busy = {},
	Areas = {},
	Boards = {},
	Bury = nil,
	Overlap = OverlapParams.new(),
	Npcs = nil :: any,
	Best = function() end,
	Stunt = function() end,
	Emit = function() end,
	Now = os.clock,
}

local function board(kind: string)
	local model = context.Boards[kind]
	local list = bests[kind]
	if not model or not list then
		return
	end
	for index = 1, 5 do
		local entry = list[index]
		model:SetAttribute("Top" .. index, if entry then `{entry.Name}  {entry.Value}` else nil)
	end
end

local function best(player: Player?, kind: string, value: number, _model: Model?)
	if not player or value <= 0 then
		return
	end
	PlaygroundService.Best:Fire(player, kind, value)
	local list = bests[kind]
	if not list then
		list = {}
		bests[kind] = list
	end
	local name = player.DisplayName
	for index, entry in list do
		if entry.Name == name then
			if entry.Value >= value then
				return
			end
			table.remove(list, index)
			break
		end
	end
	local worst = list[5]
	if worst and worst.Value >= value then
		return
	end
	table.insert(list, { Name = name, Value = value })
	table.sort(list, function(a: Entry, b: Entry)
		return a.Value > b.Value
	end)
	list[6] = nil
	board(kind)
end

local function registerGroups()
	if not PhysicsService:IsCollisionGroupRegistered("SandboxDebris") then
		PhysicsService:RegisterCollisionGroup("SandboxDebris")
	end
	PhysicsService:CollisionGroupSetCollidable("SandboxDebris", "SandboxDebris", false)
	if not PhysicsService:IsCollisionGroupRegistered("SandboxRubble") then
		PhysicsService:RegisterCollisionGroup("SandboxRubble")
	end
	PhysicsService:CollisionGroupSetCollidable("SandboxRubble", "SandboxDebris", false)
	for _, name in { Ragdoll.DownGroup, Ragdoll.LooseGroup, Ragdoll.CrawlGroup } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
		PhysicsService:CollisionGroupSetCollidable("SandboxRubble", name, false)
	end
end

local props: any = nil

local function moduleFor(zone: Types.Zone): ModuleScript?
	local folder = if zone.Kind == "Toy"
		then script:FindFirstChild("Toys")
		elseif zone.Kind == "Hazard" then script:FindFirstChild("Hazards")
		else nil
	local found = folder and zone.Module and folder:FindFirstChild(zone.Module)
	return if found and found:IsA("ModuleScript") then found else nil
end

local function buildZone(zone: Types.Zone, builder: any)
	local machine: Types.Machine? = nil
	if zone.Kind == "Structure" then
		machine = Structures.Build(context, zone)
	elseif zone.Kind == "Prop" or zone.Kind == "Breakable" then
		if builder then
			machine = builder.Build(context, zone)
		end
	else
		local module = moduleFor(zone)
		if not module then
			warn(`[PlaygroundService] no module for {zone.Name}`)
			return
		end
		machine = (require :: any)(module).Build(context, zone)
	end
	if machine and alive then
		table.insert(context.Machines, machine)
	end
end

local function markers()
	local open = Layout.Open(Layout.Zones, Site.Size.X, Site.Size.Y, 16, 6)
	for _, point in Layout.Pick(open, 43, 0) do
		Structures.Point(context, "Spawn", point.X, point.Z)
	end
	for _, point in Layout.Pick(open, 44, 0.5) do
		Structures.Point(context, "Wander", point.X, point.Z)
	end
	local vehicles = context.Services.VehicleService
	for index, lane in Layout.Lanes(Layout.Zones, Site.Size.X, Site.Size.Y, 9) do
		Structures.Point(context, "Lane" .. index, lane.From.X, lane.From.Z)
		Structures.Point(context, "Lane" .. index, lane.To.X, lane.To.Z)
		if vehicles and vehicles.Lane then
			vehicles:Lane({ Site.World(lane.From.X, lane.From.Z), Site.World(lane.To.X, lane.To.Z) })
		end
	end
end

function PlaygroundService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
	context.Best = best
	context.Stunt = function(player: Player?, key: string)
		if player then
			PlaygroundService.Stunt:Fire(player, key)
		end
	end
	context.Emit = function(name: string, ...: any)
		local signal = (PlaygroundService :: any)[name]
		if signal and signal.Fire then
			signal:Fire(...)
		end
	end
end

function PlaygroundService.Start(_self: any)
	alive = true
	originalGravity = workspace.Gravity
	workspace.Gravity = Sandbox.Gravity
	registerGroups()
	context.Root = Folders.Get("Playground")
	context.Npcs = Folders.Get("Npcs")
	context.Origin = CFrame.new(Site.Center.X, Site.Floor, Site.Center.Z)
	context.Overlap.FilterType = Enum.RaycastFilterType.Include
	context.Overlap.MaxParts = 200
	local kit = script:FindFirstChild("Kit")
	context.Kit = if kit and kit:IsA("ModuleScript") then (require :: any)(kit) else nil
	if context.Kit then
		context.Kit.Preload({ "ExplosiveBarrelFragments" })
	end
	for _, zone in Layout.Zones do
		context.Zones[zone.Name] = zone
	end
	built = Base.Build(Folders.Get("Ground"), Site, Layout.Sunken())
	markers()
	local propsModule = script:FindFirstChild("Props")
	props = if propsModule and propsModule:IsA("ModuleScript") then (require :: any)(propsModule) else nil
	for _, zone in Layout.Zones do
		task.spawn(buildZone, zone, props)
	end
	heartbeat = RunService.Heartbeat:Connect(function()
		Jobs.Run(context)
	end)
	Stray.Start(context)
end

function PlaygroundService.Destroy(_self: any)
	alive = false
	workspace.Gravity = originalGravity
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	for _, machine in context.Machines do
		if machine.Stop then
			machine.Stop()
		end
	end
	table.clear(context.Machines)
	table.clear(context.Jobs)
	if built then
		built:Destroy()
		built = nil
	end
	if context.Root then
		context.Root:Destroy()
	end
end

function PlaygroundService.Reset(_self: any): boolean
	local now = os.clock()
	if now - lastReset < 1 then
		return false
	end
	lastReset = now
	for model in context.Busy do
		Crowd.Free(context, model)
	end
	table.clear(context.Flights)
	for _, machine in context.Machines do
		local reset = machine.Reset
		if reset then
			task.spawn(reset)
		end
	end
	return true
end

function PlaygroundService.Record(_self: any, player: Player, kind: string, value: number)
	best(player, kind, value, nil)
end

function PlaygroundService.Spots(_self: any, kind: string): { CFrame }
	return context.Spots[kind] or {}
end

function PlaygroundService.Areas(_self: any, kind: string?): { Types.Area }
	if not kind then
		return context.Areas
	end
	local list = {}
	for _, area in context.Areas do
		if area.Kind == kind then
			table.insert(list, area)
		end
	end
	return list
end

function PlaygroundService.HazardAt(_self: any, position: Vector3, margin: number?): Types.Area?
	local pad = margin or 0
	for _, area in context.Areas do
		if area.Deadly then
			local offset = area.CFrame:PointToObjectSpace(position)
			local half = area.Size / 2
			if
				math.abs(offset.X) <= half.X + pad
				and math.abs(offset.Z) <= half.Z + pad
				and offset.Y <= half.Y + 6
			then
				return area
			end
		end
	end
	return nil
end

function PlaygroundService.Graveyard(_self: any): { CFrame }
	return context.Spots.Grave or {}
end

function PlaygroundService.Bury(_self: any, model: Model): boolean
	local bury = context.Bury
	return bury ~= nil and bury(model)
end

function PlaygroundService.Busy(_self: any, model: Model): string?
	return context.Busy[model]
end

function PlaygroundService.Damage(
	_self: any,
	part: BasePart,
	kind: number,
	amount: number,
	point: Vector3,
	push: Vector3,
	by: Player?,
	weight: number?
): boolean
	return props ~= nil and props.Damage(context, part, kind, amount, point, by, push, weight)
end

function PlaygroundService.Blast(
	_self: any,
	center: Vector3,
	radius: number,
	damage: number,
	kind: number,
	by: Player?
)
	if props then
		props.Blast(context, center, radius, damage, kind, by)
	end
end

function PlaygroundService.Structural(_self: any, part: BasePart): boolean
	return props ~= nil and props.Owns(context, part)
end

function PlaygroundService.Context(_self: any): Types.Context
	return context
end

return PlaygroundService
