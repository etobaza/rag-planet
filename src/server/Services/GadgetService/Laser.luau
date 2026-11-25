--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Laser = {}
local config = Config.Laser

function Laser.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local npcs = context.Services.NpcService
	local crossed: { Instance } = {}
	local from = origin
	local remaining = tool.Range
	local finish = origin + direction * tool.Range
	local first: Vector3? = nil
	local now = os.clock()
	while #crossed < config.Parts and remaining > 0 do
		local result = Query.Cast(context, player, from, direction, remaining, nil, crossed)
		if not result then
			break
		end
		local part = result.Instance
		local model = npcs:Find(part)
		first = first or result.Position
		if not model or not part:IsA("BasePart") then
			finish = result.Position
			break
		end
		table.insert(crossed, part)
		remaining -= (result.Position - from).Magnitude
		from = result.Position
		if now - (context.Cuts[part] or 0) >= config.PartCooldown then
			context.Cuts[part] = now
			Beam.Apply(
				context,
				part,
				tool.Kind,
				config.Damage,
				result.Position,
				direction,
				tool.Impulse,
				player
			)
			npcs:Cut(part, direction * tool.Impulse, player)
		end
	end
	Beam.Mark(context, player, finish)
	if first and Query.Timer(context, player, "Sparks", config.SparkEvery) then
		context.Services.FxService:Emit(Wire.Spark, first, -direction, 3, player)
	end
end

function Laser.Step(context: Context, _dt: number, now: number)
	for part, at in context.Cuts do
		if now - at > 1 then
			context.Cuts[part] = nil
		end
	end
end

return Laser
