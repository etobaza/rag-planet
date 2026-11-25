--!strict

local Aim = require(script.Parent.Parent.Aim)
local Hand = require(script.Parent.Parent.Hand)
local Types = require(script.Parent.Parent.Types)

local function dog(context: Types.Context): any
	local animals = context.Controllers.AnimalController
	return if animals and animals:DogOut() then animals else nil
end

return function(hand: Hand.State, aim: Aim.State): Types.Family
	return {
		Unequip = function(_context: Types.Context, _tool)
			Hand.Drop(hand, aim)
		end,
		Use = function(context: Types.Context, _tool, down: boolean)
			if not down then
				return
			end
			if Hand.Busy(hand) then
				Hand.Drop(hand, aim)
				return
			end
			local animals = dog(context)
			local hit = animals and context.Target(120)
			local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
			if animals and hit and model and model:GetAttribute("Npc") ~= nil then
				animals:SendDog(hit.Instance)
			else
				Hand.Grab(hand, context, aim)
			end
		end,
		Alt = function(context: Types.Context, tool, down: boolean)
			local animals = not Hand.Busy(hand) and dog(context)
			if animals then
				if down then
					animals:RecallDog()
				end
			elseif down then
				Hand.AltDown(hand, context, aim, tool.Id)
			else
				Hand.AltUp(hand, context, aim, tool.Id)
			end
		end,
	}
end
