--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Lightning = {}
local config = Config.Lightning
local random = Random.new()

local function strike(context: Context, player: Player, tool: Types.Tool, part: BasePart, power: number)
	Beam.Apply(
		context,
		part,
		Body.Shock,
		power,
		part.Position,
		-Vector3.yAxis,
		tool.Impulse * power / tool.Damage,
		player
	)
	if power >= 90 then
		Beam.Apply(context, part, Body.Fire, 6, part.Position, -Vector3.yAxis, 0, player)
	end
end

local function shove(context: Context, player: Player, center: Vector3, struck: Model?)
	local npcs = context.Services.NpcService
	for _, model in Query.Bodies(context) do
		local torso = Query.Torso(context, model)
		if not torso or model == struck then
			continue
		end
		local offset = torso.Position - center
		local distance = offset.Magnitude
		if distance < config.ShoveRadius and distance > 0.1 then
			local falloff = 1 - distance / config.ShoveRadius
			local push = (offset.Unit + Vector3.new(0, 0.5, 0)).Unit * config.Shove * 40 * falloff
			npcs:Hit(torso, Body.Blunt, 0, torso.Position, push, player)
		end
	end
end

function Lightning.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local result = Query.Cast(context, player, origin, direction, tool.Range)
	local point = if result then result.Position else origin + direction * tool.Range
	local bodies = Query.Bodies(context)
	local points: { Vector3 } = table.create(#bodies)
	local struckIndex: number? = nil
	local best = config.Strike
	for index, model in bodies do
		local torso = Query.Torso(context, model)
		points[index] = if torso then torso.Position else Vector3.new(0, -1e6, 0)
		local distance = (points[index] - point).Magnitude
		if distance <= best then
			struckIndex, best = index, distance
		end
	end
	local hitModel = if result then context.Services.NpcService:Find(result.Instance) else nil
	if hitModel then
		struckIndex = table.find(bodies, hitModel) or struckIndex
	end
	local sky = point + Vector3.new(random:NextNumber(-30, 30), config.Sky, random:NextNumber(-30, 30))
	context.Fx(Gadgets.Fx.Bolt, nil, sky, point, nil)
	local struck = if struckIndex then bodies[struckIndex] else nil
	local struckPart = if result and hitModel
		then result.Instance :: BasePart
		elseif struck then Query.Torso(context, struck)
		else nil
	if struckPart then
		strike(context, player, tool, struckPart, tool.Damage)
	end
	shove(context, player, point, struck)
	local from = if struckIndex then points[struckIndex] else point
	local hops = Fields.Chain(points, from, tool.Radius, config.Chains, struckIndex)
	local chained = #hops + (if struckPart then 1 else 0)
	if chained >= 2 then
		context.Services.ProgressService:Stunt(player, "Arc", chained)
	end
	local power = tool.Damage
	local previous = from
	for order, index in hops do
		power *= config.ChainFalloff
		local model = bodies[index]
		local start, finish, hopPower = previous, points[index], power
		previous = finish
		task.delay(config.ChainDelay * order, function()
			local torso = Query.Torso(context, model)
			if not torso or not model.Parent or not player.Parent then
				return
			end
			context.Fx(Gadgets.Fx.Arc, nil, start, finish, nil)
			strike(context, player, tool, torso, hopPower)
		end)
	end
end

return Lightning
