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

local Push = {}
local config = Config.Push

local function props(
	context: Context,
	player: Player,
	origin: Vector3,
	direction: Vector3,
	range: number,
	speed: number
)
	local sandbox = Query.Sandbox()
	if not sandbox then
		return
	end
	local combat = context.Services.CombatService
	local seen: { [BasePart]: boolean } = {}
	for _, part in Query.Near({ sandbox }, origin + direction * range * 0.5, range * 0.55, 64) do
		local root = part.AssemblyRootPart
		if not root or seen[root] or not Query.Loose(context, part) then
			continue
		end
		seen[root] = true
		local distance = Fields.Cone(origin, direction, part.Position, range, config.HalfAngle)
		if distance then
			local push = speed * Fields.Falloff(distance, range, config.Exponent)
			combat.Hits.Prop(combat:Context(), part, part.Position, direction * push * 40, 0, player)
		end
	end
end

function Push.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local speed = tool.Impulse / 40 * config.Gain
	local npcs = context.Services.NpcService
	local lift = (direction + Vector3.new(0, config.Lift, 0)).Unit
	Beam.Cone(context, player, origin, direction, tool.Range, config.HalfAngle, 24, function(part, distance)
		local push = speed * config.Body * Fields.Falloff(distance, tool.Range, config.Exponent)
		Beam.Apply(context, part, Body.Blunt, 0, part.Position, lift, push * 40, player)
		local model = npcs:Find(part)
		if model then
			npcs:Ragdoll(model)
		end
	end)
	props(context, player, origin, direction, tool.Range, speed)
	local character = player.Character
	context.Fx(Gadgets.Fx.Push, character, origin, direction, player)
end

return Push
