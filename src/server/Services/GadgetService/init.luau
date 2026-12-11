--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local Balloons = require(script.Balloons)
local Beam = require(script.Beam)
local Crowd = require(script.Crowd)
local Cuffs = require(script.Cuffs)
local Darts = require(script.Darts)
local Flame = require(script.Flame)
local Frost = require(script.Frost)
local Gravity = require(script.Gravity)
local Growth = require(script.Growth)
local Lab = require(script.Lab)
local Laser = require(script.Laser)
local Lasso = require(script.Lasso)
local Lightning = require(script.Lightning)
local Magnet = require(script.Magnet)
local Peels = require(script.Peels)
local Portals = require(script.Portals)
local Push = require(script.Push)
local Query = require(script.Query)
local Ropes = require(script.Ropes)
local Swap = require(script.Swap)
local Taser = require(script.Taser)
local Types = require(script.Types)
local Void = require(script.Void)
local Water = require(script.Water)
local Wrap = require(script.Wrap)

type Context = Types.Context
type Schedule = {
	Label: string,
	Every: number,
	Step: (context: Context, dt: number, now: number) -> (),
	Elapsed: number,
}

local GadgetService = { Name = "GadgetService" }

local handlers: { [string]: Types.Handler } = {
	Flamethrower = Flame :: any,
	BoilingWater = Water :: any,
	FreezeRay = Frost :: any,
	Taser = Taser :: any,
	Lightning = Lightning :: any,
	Laser = Laser :: any,
	GrowthRay = Growth :: any,
	ShrinkRay = Growth :: any,
	SwapRay = Swap :: any,
	GravityGun = Gravity :: any,
	PushGun = Push :: any,
	BlackHole = Void :: any,
	Magnet = Magnet :: any,
	Balloon = Balloons :: any,
	Rope = Ropes :: any,
	Lasso = Lasso :: any,
	Handcuffs = Cuffs :: any,
	PortalGun = Portals :: any,
	PoisonDart = Darts :: any,
	SleepDart = Darts :: any,
	ZombieDart = Darts :: any,
	MedicineDart = Darts :: any,
	BubbleWrap = Wrap :: any,
	Megaphone = Crowd :: any,
	Cape = Crowd :: any,
	Sign = Crowd :: any,
	Banana = Peels :: any,
}

local modules: { Types.Handler } = {
	Flame :: any,
	Water :: any,
	Frost :: any,
	Taser :: any,
	Lightning :: any,
	Laser :: any,
	Growth :: any,
	Swap :: any,
	Gravity :: any,
	Push :: any,
	Void :: any,
	Magnet :: any,
	Balloons :: any,
	Ropes :: any,
	Lasso :: any,
	Cuffs :: any,
	Portals :: any,
	Darts :: any,
	Wrap :: any,
	Crowd :: any,
	Peels :: any,
	Lab :: any,
}

local schedule: { Schedule } = {}
for _, entry in
	{
		{ "Beam", 0.1, Beam.Step },
		{ "Flame", Config.Flame.PatchTick, Flame.Step },
		{ "Taser", 0.1, Taser.Step },
		{ "Laser", 1, Laser.Step },
		{ "Gravity", 0.2, Gravity.Step },
		{ "Void", 0, Void.Step },
		{ "Magnet", 0, Magnet.Step },
		{ "Balloons", 0.5, Balloons.Step },
		{ "Ropes", Config.Rope.Check, Ropes.Step },
		{ "Lasso", 0, Lasso.Step },
		{ "Cuffs", 1, Cuffs.Step },
		{ "Portals", Config.Portal.Scan, Portals.Step },
		{ "Darts", 0, Darts.Step },
		{ "Wrap", Config.Wrap.Check, Wrap.Step },
		{ "Crowd", 0.5, Crowd.Step },
		{ "Peels", Config.Banana.Scan, Peels.Step },
		{ "Lab", 0.1, Lab.Step },
	} :: { { any } }
do
	table.insert(
		schedule,
		{ Label = "Sandbox Gadget " .. entry[1], Every = entry[2], Step = entry[3], Elapsed = 0 }
	)
end

local connections: { RBXScriptConnection } = {}
local limits: { [string]: RateLimit.RateLimit } = {
	Use = RateLimit.new(20, 1),
	Lab = RateLimit.new(8, 1),
}

local function send(kind: number, subject: Instance?, a: Vector3, b: Vector3, except: Player?)
	local range = Config.FxRange
	for _, player in Players:GetPlayers() do
		if player == except then
			continue
		end
		local root = Query.Root(player)
		if root and math.min((root.Position - a).Magnitude, (root.Position - b).Magnitude) <= range then
			Packets.GadgetFx:FireClient(player, kind, subject :: any, a, b)
		end
	end
end

local context: Context = {
	Services = {},
	Folder = nil :: any,
	Bodies = {},
	BodiesAt = 0,
	Torsos = setmetatable({}, { __mode = "k" }) :: any,
	Beams = {},
	Timers = {},
	Every = {},
	Patches = {},
	Tasers = {},
	Holds = {},
	Voids = {},
	Fields = {},
	Balloons = {},
	Ropes = {},
	Pending = {},
	Lassos = {},
	Cuffs = {},
	Portals = {},
	Crossed = {},
	Cuts = {},
	Darts = {},
	Stuck = {},
	Wraps = {},
	Wrapping = {},
	Capes = {},
	Signs = {},
	Peels = {},
	Barrels = {},
	Fx = send,
	Grip = function(player: Player, part: BasePart, detail: Vector3)
		Packets.GadgetFx:FireClient(player, Gadgets.Fx.Grip, part, part.Position, detail)
	end,
}

local function finite(value: Vector3): boolean
	return value == value and value.Magnitude < 1e6
end

local function equipped(player: Player, id: number): Types.Tool?
	local fighter = context.Services.CombatService:Fighter(player)
	local tool = fighter and fighter.Tool
	return if tool and tool.Id == id then tool else nil
end

local function use(
	player: Player,
	id: number,
	verb: number,
	target: Instance?,
	point: Vector3,
	direction: Vector3
)
	if not limits.Use:Allow(player) or typeof(id) ~= "number" or typeof(verb) ~= "number" then
		return
	end
	if
		typeof(point) ~= "Vector3"
		or typeof(direction) ~= "Vector3"
		or not finite(point)
		or not finite(direction)
	then
		return
	end
	if target ~= nil and typeof(target) ~= "Instance" then
		return
	end
	local tool = equipped(player, id)
	local handler = tool and handlers[tool.Key]
	if tool and handler and handler.Use then
		handler.Use(context, player, tool, verb, target, point, direction)
	end
end

local function click(player: Player, mode: number, target: Instance?, point: Vector3)
	if
		not limits.Lab:Allow(player)
		or typeof(mode) ~= "number"
		or typeof(point) ~= "Vector3"
		or not finite(point)
	then
		return
	end
	if (target ~= nil and typeof(target) ~= "Instance") or player:GetAttribute("Walking") ~= true then
		return
	end
	local progress = context.Services.ProgressService
	if
		not progress:Perk(player, "Lab")
		and not (mode == Gadgets.Lab.Barrel and progress:Perk(player, "Barrels"))
	then
		return
	end
	Lab.Click(context, player, mode, target, point)
end

local function left(player: Player)
	for _, module in modules do
		if module.Left then
			module.Left(context, player)
		end
	end
	context.Timers[player] = nil
	context.Beams[player] = nil
	for _, limit in limits do
		limit:Remove(player)
	end
end

local function heartbeat(dt: number)
	local now = os.clock()
	local step = math.min(dt, 0.1)
	for _, entry in schedule do
		entry.Elapsed += step
		if entry.Elapsed >= entry.Every then
			debug.profilebegin(entry.Label)
			entry.Step(context, entry.Elapsed, now)
			debug.profileend()
			entry.Elapsed = 0
		end
	end
end

function GadgetService.Fire(
	_self: any,
	fighter: { Player: Player },
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local handler = handlers[tool.Key]
	if handler and handler.Fire then
		handler.Fire(context, fighter.Player, tool, origin, direction, charge)
	end
end

function GadgetService.Hit(
	_self: any,
	fighter: { Player: Player },
	tool: Types.Tool,
	part: BasePart,
	point: Vector3,
	direction: Vector3
)
	local handler = handlers[tool.Key]
	if handler and handler.Hit and finite(point) then
		handler.Hit(context, fighter.Player, tool, part, point, direction)
	end
end

function GadgetService.Handles(_self: any, tool: Types.Tool): boolean
	return handlers[tool.Key] ~= nil
end

function GadgetService.Sign(_self: any, model: Model): boolean
	return Crowd.Sign(context, model)
end

function GadgetService.Unsign(_self: any, model: Model)
	Crowd.Unsign(context, model)
end

function GadgetService.Float(_self: any, part: BasePart, point: Vector3)
	Balloons.Hit(context, nil, Tools.ByKey.Balloon, part, point, Vector3.yAxis)
end

function GadgetService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
	for key in handlers do
		assert(Tools.ByKey[key], `GadgetService handles unknown tool {key}`)
	end
end

function GadgetService.Start(_self: any)
	context.Folder = Folders.Get("Gadgets")
	table.insert(connections, Packets.GadgetUse.OnServerEvent:Connect(use) :: any)
	table.insert(connections, Packets.LabClick.OnServerEvent:Connect(click) :: any)
	table.insert(connections, Players.PlayerRemoving:Connect(left))
	table.insert(connections, RunService.Heartbeat:Connect(heartbeat))
end

function GadgetService.Destroy(_self: any)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if context.Folder then
		for _, module in modules do
			if module.Clear then
				module.Clear(context)
			end
		end
		context.Folder:Destroy()
	end
end

return GadgetService
