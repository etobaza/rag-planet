--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Beam = require(script.Parent.Beam)
local Flame = require(script.Parent.Flame)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Water = {}
local config = Config.Water

function Water.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local result = Query.Cast(context, player, origin, direction, tool.Range)
	local finish = if result then result.Position else origin + direction * tool.Range
	Beam.Mark(context, player, finish)
	local services = context.Services
	local splash = Query.Timer(context, player, "Splash", config.SplashEvery)
	Beam.Cone(
		context,
		player,
		origin,
		direction,
		tool.Range,
		config.HalfAngle,
		config.Targets,
		function(part, _distance)
			Beam.Apply(context, part, tool.Kind, tool.Damage, part.Position, direction, tool.Impulse, player)
			local model = services.NpcService:Find(part)
			local state = model and services.NpcService:Body(model)
			if state and state.Burning > 0 then
				state.Burning = 0
				services.FxService:Emit(Wire.Steam, part.Position, Vector3.yAxis, 4)
			elseif splash then
				services.FxService:Emit(Wire.Steam, part.Position, Vector3.yAxis, 2)
			end
		end
	)
	Flame.Douse(context, finish, config.Douse)
	if splash and result then
		services.FxService:Emit(Wire.Splash, finish, result.Normal, 3, player)
	end
end

return Water
