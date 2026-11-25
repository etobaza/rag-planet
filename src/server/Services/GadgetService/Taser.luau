--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Taser = {}
local config = Config.Taser
local random = Random.new()
local wireColor = Color3.fromRGB(30, 30, 34)

local function grip(player: Player): Attachment?
	local hand = Query.Hand(player)
	if not hand then
		return nil
	end
	local existing = hand:FindFirstChild("GadgetGrip")
	if existing and existing:IsA("Attachment") then
		return existing
	end
	return Query.Attach(hand, "GadgetGrip", Vector3.new(0, -0.6, 0))
end

local function wire(from: Attachment, part: BasePart, offset: Vector3, sag: number): { Instance }
	local tip = Query.Attach(part, "TaserProbe", offset)
	local line = Instance.new("Beam")
	line.Attachment0 = from
	line.Attachment1 = tip
	line.Width0, line.Width1 = 0.05, 0.05
	line.Color = ColorSequence.new(wireColor)
	line.LightInfluence = 1
	line.Segments = 10
	line.CurveSize0 = sag
	line.CurveSize1 = -sag * 0.5
	line.FaceCamera = true
	line.Parent = part
	return { tip, line }
end

local function finish(context: Context, player: Player, snapped: boolean)
	local link = context.Tasers[player]
	if not link then
		return
	end
	context.Tasers[player] = nil
	for _, item in link.Wires do
		item:Destroy()
	end
	if snapped then
		context.Fx(Gadgets.Fx.Snap, link.Part, link.Part.Position, Vector3.zero, nil)
	end
end

local function kick(model: Model)
	for _, item in model:GetChildren() do
		if item:IsA("BasePart") and Query.Owned(item) then
			local spin =
				Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
			item.AssemblyAngularVelocity += spin * config.Kick
		end
	end
end

local function pulse(context: Context, player: Player, link: Types.Taser, tool: Types.Tool, now: number)
	link.Pulsed = now
	local part = link.Part
	Beam.Apply(context, part, tool.Kind, tool.Damage, part.Position, Vector3.yAxis, tool.Impulse, player)
	context.Services.NpcService:Ragdoll(link.Model)
	kick(link.Model)
	context.Fx(
		Gadgets.Fx.Twitch,
		link.Model,
		part.Position,
		Vector3.new(random:NextInteger(1, 65535), 0, 0),
		nil
	)
end

function Taser.Hit(
	context: Context,
	player: Player,
	tool: Types.Tool,
	part: BasePart,
	_point: Vector3,
	_direction: Vector3
)
	if not Query.Timer(context, player, "Taser", tool.Cooldown * 0.7) then
		return
	end
	local model = context.Services.NpcService:Find(part)
	local from = grip(player)
	if not model or not from then
		return
	end
	finish(context, player, false)
	local wires = wire(from, part, Vector3.new(0.25, 0.3, 0), 1.2)
	for _, item in wire(from, part, Vector3.new(-0.25, -0.3, 0), -1) do
		table.insert(wires, item)
	end
	local now = os.clock()
	local link: Types.Taser =
		{ Model = model, Part = part, Started = now, Pulsed = 0, Held = true, Wires = wires }
	context.Tasers[player] = link
	pulse(context, player, link, tool, now)
end

function Taser.Use(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	verb: number,
	_target: Instance?,
	_point: Vector3,
	_direction: Vector3
)
	local link = context.Tasers[player]
	if link and verb == Gadgets.Verbs.Release then
		link.Held = false
	end
end

function Taser.Step(context: Context, _dt: number, now: number)
	local tool = Tools.ByKey.Taser
	for player, link in context.Tasers do
		local fighter = context.Services.CombatService:Fighter(player)
		local held = fighter and fighter.Tool
		if not held or held.Key ~= tool.Key then
			link.Held = false
		end
		local root = Query.Root(player)
		local part = link.Part
		if
			not root
			or not part.Parent
			or (root.Position - part.Position).Magnitude > tool.Range + config.Slack
		then
			finish(context, player, true)
			continue
		end
		local age = now - link.Started
		if age >= tool.Lasting or (not link.Held and age >= config.Min) then
			finish(context, player, false)
		elseif now - link.Pulsed >= config.Pulse then
			pulse(context, player, link, tool, now)
		end
	end
end

function Taser.Left(context: Context, player: Player)
	finish(context, player, false)
end

function Taser.Clear(context: Context)
	for player in context.Tasers do
		finish(context, player, false)
	end
end

return Taser
