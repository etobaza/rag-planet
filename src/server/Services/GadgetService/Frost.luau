--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Frost = {}
local config = Config.Frost

function Frost.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local result = Beam.First(context, player, origin, direction, tool.Range, config.Radius)
	local finish = if result then result.Position else origin + direction * tool.Range
	Beam.Mark(context, player, finish)
	if not result then
		return
	end
	local part = result.Instance
	if part:IsA("BasePart") and (context.Services.NpcService:Find(part) or Query.Victim(part)) then
		Beam.Apply(context, part, tool.Kind, tool.Damage, result.Position, direction, tool.Impulse, player)
	end
	if Query.Timer(context, player, "Mist", config.MistEvery) then
		context.Services.FxService:Emit(Wire.Frost, result.Position, result.Normal, 3, player)
	end
end

return Frost
