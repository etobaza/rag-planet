--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Types = require(script.Parent.Parent.Types)

local Family = {}

function Family.Fire(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	origin: Vector3,
	direction: Vector3,
	charge: number
)
	context.Services.GadgetService:Fire(fighter, tool, origin, direction, charge)
end

function Family.Hit(
	context: Types.Context,
	fighter: Types.Fighter,
	tool: Tools.Tool,
	part: BasePart,
	point: Vector3,
	direction: Vector3
)
	context.Services.GadgetService:Hit(fighter, tool, part, point, direction)
end

return Family
