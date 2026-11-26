--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Packets = require(ReplicatedStorage.Packets)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Types = require(script.Parent.Parent.Types)

local chargeStart = 0
local charged = false
local lastPress = 0
local reachSlack = 1

local function target(context: Types.Context, tool: Tools.Tool): RaycastResult?
	local result = context.Target(tool.Range + reachSlack)
	if not result or not result.Instance:IsA("BasePart") then
		return nil
	end
	return result
end

local function apply(context: Types.Context, tool: Tools.Tool): boolean
	local result = target(context, tool)
	local origin, direction = context.Aim()
	if not result then
		return false
	end
	local aim = if direction.Magnitude > 0.01 then direction.Unit else (result.Position - origin).Unit
	Packets.ToolHit:Fire(tool.Id, result.Instance, result.Position, aim)
	context.Act("Use")
	context.Feedback.Haptic("Light")
	return true
end

local function selfUse(context: Types.Context, tool: Tools.Tool)
	local character = context.Character()
	local root = character and character.PrimaryPart
	if root then
		Packets.ToolFire:Fire(tool.Id, root.Position, root.CFrame.LookVector, Combat.Pack(1, 0, false))
	end
end

local Family: Types.Family = {
	Equip = function(_context: Types.Context, _tool: Tools.Tool)
		chargeStart, charged = 0, false
	end,
	Unequip = function(context: Types.Context, tool: Tools.Tool)
		if tool.Key == "CPR" then
			selfUse(context, tool)
		end
		chargeStart, charged = 0, false
	end,
	Use = function(context: Types.Context, tool: Tools.Tool, down: boolean)
		local now = os.clock()
		if tool.Key == "Defibrillator" then
			if down then
				chargeStart, charged = now, false
				context.Feedback.Kick(0.4)
			elseif chargeStart > 0 then
				local ready = now - chargeStart >= NpcConfig.DefibCharge * 0.625
				chargeStart = 0
				if ready and apply(context, tool) then
					context.Feedback.Shake(0.25)
					context.Feedback.Haptic("Medium")
				end
			end
			return
		end
		if not down or now - lastPress < 0.15 then
			return
		end
		lastPress = now
		if not apply(context, tool) and tool.Key == "CPR" then
			selfUse(context, tool)
		end
	end,
	Alt = function(context: Types.Context, tool: Tools.Tool, down: boolean)
		if down and tool.Key ~= "CPR" and tool.Key ~= "Defibrillator" then
			selfUse(context, tool)
		end
	end,
	Step = function(context: Types.Context, tool: Tools.Tool, _dt: number)
		if tool.Key ~= "Defibrillator" or chargeStart <= 0 or charged then
			return
		end
		if os.clock() - chargeStart >= NpcConfig.DefibCharge * 0.625 then
			charged = true
			context.Feedback.Kick(0.8)
			context.Feedback.Haptic("Light")
		end
	end,
}

return Family
