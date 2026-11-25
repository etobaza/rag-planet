--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Packets = require(ReplicatedStorage.Packets)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Lob = require(script.Parent.Lob)
local Strike = require(script.Parent.Strike)
local Types = require(script.Parent.Parent.Types)

local state = { Holding = false, At = 0, Next = 0 }

local function place(context: Types.Context, tool: Tools.Tool)
	local root = Strike.Root(context)
	if not root then
		return
	end
	local _, aim = context.Aim()
	Packets.ToolFire:Fire(tool.Id, root.Position, aim, Combat.Pack(1, 0, false))
	Strike.Play(context, "Throw", 0.6, 0.1)
	Strike.Sound(context, "Gadget/Place", root.Position, 0.8)
end

local Explosive: Types.Family = {}

function Explosive.Equip(context: Types.Context, tool: Tools.Tool)
	state.Holding = false
	Strike.Hold(context, tool, true)
	Strike.Speed(context, Tools.SpeedFactor(tool))
end

function Explosive.Unequip(context: Types.Context, tool: Tools.Tool)
	state.Holding = false
	Lob.Hide()
	Strike.Hold(context, tool, false)
	Strike.Speed(context, 1)
end

function Explosive.Use(context: Types.Context, tool: Tools.Tool, down: boolean)
	local now = os.clock()
	if down then
		if now < state.Next or state.Holding then
			return
		end
		if tool.Key == "Mine" then
			state.Next = now + tool.Cooldown
			place(context, tool)
			return
		end
		state.Holding, state.At = true, now
		if tool.Key == "TNT" or tool.Key == "Fireworks" then
			Strike.Sound(context, "Gadget/Light", Strike.Root(context), 0.7)
		end
	elseif state.Holding then
		state.Holding = false
		state.Next = now + tool.Cooldown
		Lob.Throw(context, tool, 0, 1)
	end
end

function Explosive.Alt(context: Types.Context, tool: Tools.Tool, down: boolean)
	if not down or (tool.Key ~= "C4" and tool.Key ~= "TNT") then
		return
	end
	local now = os.clock()
	if tool.Key == "TNT" and now < state.Next then
		return
	end
	state.Holding = false
	Lob.Hide()
	Lob.Alt(context, tool)
	if tool.Key == "C4" then
		Strike.Sound(context, "Gadget/Detonator", Strike.Root(context), 0.9)
		context.Feedback.Haptic("Light")
	else
		state.Next = now + tool.Cooldown
		Strike.Play(context, "Throw", 0.6, 0.1)
		Strike.Sound(context, "Gadget/Place", Strike.Root(context), 0.8)
	end
end

function Explosive.Step(context: Types.Context, tool: Tools.Tool, _dt: number)
	Strike.Step(context)
	Lob.Reveal()
	if state.Holding and os.clock() - state.At >= 0.09 then
		Lob.Preview(context, tool, Lob.Origin(context))
	end
end

return Explosive
