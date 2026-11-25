--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Types = require(script.Parent.Parent.Types)

local Family: Types.Family = {
	Equip = function(context: Types.Context, tool: Tools.Tool)
		context.Controllers.GadgetController:Equip(context, tool)
	end,
	Unequip = function(context: Types.Context, tool: Tools.Tool)
		context.Controllers.GadgetController:Unequip(context, tool)
	end,
	Use = function(context: Types.Context, tool: Tools.Tool, down: boolean)
		context.Controllers.GadgetController:Use(context, tool, down)
	end,
	Alt = function(context: Types.Context, tool: Tools.Tool, down: boolean)
		context.Controllers.GadgetController:Alt(context, tool, down)
	end,
	Step = function(context: Types.Context, tool: Tools.Tool, dt: number)
		context.Controllers.GadgetController:Step(context, tool, dt)
	end,
}

return Family
