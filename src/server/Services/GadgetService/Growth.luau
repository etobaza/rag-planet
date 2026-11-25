--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Fields = require(ReplicatedStorage.Sandbox.Fields)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Growth = {}
local config = Config.Growth

local function resize(part: BasePart, grow: boolean): number?
	local base = part:GetAttribute("BaseSize")
	if typeof(base) ~= "Vector3" then
		base = part.Size
		part:SetAttribute("BaseSize", base)
	end
	local current = part.Size.Magnitude / (base :: Vector3).Magnitude
	local scale = Fields.Scale(current, grow, config.Step, config.Min, config.Max)
	if math.abs(scale - current) < 1e-3 then
		return nil
	end
	part.Size = (base :: Vector3) * scale
	return scale
end

function Growth.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	local grow = (tool.Key == "GrowthRay") == (charge > 0.5)
	local result, model = Beam.First(context, player, origin, direction, tool.Range, config.Radius)
	Beam.Mark(context, player, if result then result.Position else origin + direction * tool.Range)
	if not result then
		return
	end
	local scale: number? = nil
	local subject: Instance = result.Instance
	if model then
		local current = model:GetScale()
		local nextScale = Fields.Scale(current, grow, config.Step, config.Min, config.Max)
		if math.abs(nextScale - current) > 1e-3 then
			model:ScaleTo(nextScale)
			model:SetAttribute("Scale", nextScale)
			scale, subject = nextScale, model
			local progress = context.Services.ProgressService
			if current < NpcConfig.Giant and nextScale >= NpcConfig.Giant then
				progress:Stunt(player, "Giant", 1)
			elseif current > NpcConfig.Mini and nextScale <= NpcConfig.Mini then
				progress:Stunt(player, "Shrink", 1)
			end
		end
	elseif Query.Loose(context, result.Instance :: BasePart) then
		scale = resize(result.Instance :: BasePart, grow)
	end
	if scale then
		context.Fx(
			Gadgets.Fx.Scale,
			subject,
			result.Position,
			Vector3.new(scale, if grow then 1 else 0, 0),
			nil
		)
	end
end

return Growth
