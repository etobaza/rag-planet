--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Common = require(script.Parent.Common)
local Effects = require(script.Parent.Parent.Effects)
local Out = require(script.Parent.Parent.Out)
local Types = require(script.Parent.Parent.Types)
local Visuals = require(script.Parent.Parent.Visuals)

type State = Types.State
type Context = Common.Context

local Specials = {}
local verbs = Gadgets.Verbs
local lasso = Config.Lasso

local function verb(tool: Types.Tool, which: number, point: Vector3, direction: Vector3)
	Packets.GadgetUse:Fire(tool.Id, which, nil :: any, point, direction)
end

local function untwirl(state: State)
	local hold = state.Hold
	local twirl = state.Twirl
	state.Twirl = nil
	if twirl then
		Visuals.Unball(state, twirl)
	end
	Out.Stop(state, hold.Loop)
	hold.Loop = nil
end

local function lassoUse(state: State, context: Context, tool: Types.Tool, down: boolean)
	local hold = state.Hold
	if state.Caught then
		if down then
			state.Caught = nil
			verb(tool, verbs.Release, Vector3.zero, Vector3.zero)
			Out.Sound(state, "Gadget", "Untie", state.Nozzle)
		end
		return
	end
	if down then
		if not Common.Ready(state, tool.Cooldown * 0.5) then
			return
		end
		hold.Down, hold.Since = true, state.Now
		state.Twirl = Visuals.Ball(
			state,
			Config.Rope.Color,
			Vector3.new(0.18, 3.2, 3.2),
			Enum.PartType.Cylinder,
			Enum.Material.Fabric
		)
		hold.Loop = Out.Loop(state, "Gadget", "LassoSpin", state.Nozzle)
		return
	end
	if not hold.Down then
		return
	end
	hold.Down = false
	untwirl(state)
	local power = math.clamp((state.Now - hold.Since) / tool.Hold, lasso.MinPower, 1)
	local muzzle, direction = Common.Aim(context, tool.Range)
	Packets.ToolFire:Fire(tool.Id, muzzle, direction, power)
	Effects.Shot(state, "Lasso", muzzle, direction * tool.Speed * power)
	Out.Sound(state, "Gadget", "LassoThrow", muzzle, 1, 0.9 + power * 0.2)
	context.Feedback.Kick(tool.Weight)
end

local function megaphoneUse(state: State, context: Context, tool: Types.Tool, down: boolean)
	local hold = state.Hold
	if down then
		hold.Down, hold.Since = true, state.Now
		hold.Loop = Out.Loop(state, "Gadget", "MegaphoneCharge", state.Nozzle)
		return
	end
	if not hold.Down then
		return
	end
	hold.Down = false
	Out.Stop(state, hold.Loop)
	hold.Loop = nil
	if not Common.Ready(state, tool.Cooldown) then
		return
	end
	local held = state.Now - hold.Since
	local order = math.max(1, hold.Order)
	local origin, direction = context.Aim()
	verb(tool, verbs.Order, Vector3.new(order, held, 0), direction)
	local character = context.Character()
	Effects.Handle(
		state,
		Gadgets.Fx.Shout,
		character,
		origin + direction * 2,
		Vector3.new(order, if held >= Config.Megaphone.Charge then 1 else 0, 0),
		{}
	)
	context.Feedback.Shake(if held >= Config.Megaphone.Charge then 0.3 else 0.12)
end

local function talk(state: State, context: Context, tool: Types.Tool, down: boolean)
	if not down then
		return
	end
	local hit = context.Target(tool.Range)
	local model = hit and Common.Body(hit.Instance)
	if not model then
		Out.Sound(state, "UI", "Toast", nil)
		return
	end
	state.Talking = model
	Visuals.Glow(state, model, Color3.fromRGB(255, 245, 200), 0.6)
	Out.Sound(state, "UI", "Click", nil)
	state.Controllers.TalkController:Open(model)
end

function Specials.Use(state: State, context: Context, tool: Types.Tool, down: boolean)
	if tool.Key == "Talk" then
		talk(state, context, tool, down)
	elseif tool.Key == "Lasso" then
		lassoUse(state, context, tool, down)
	elseif tool.Key == "Megaphone" then
		megaphoneUse(state, context, tool, down)
	end
end

function Specials.Alt(state: State, _context: Context, tool: Types.Tool, down: boolean)
	if not down then
		return
	end
	if tool.Key == "Lasso" and state.Caught then
		state.Caught = nil
		verb(tool, verbs.TieOff, Vector3.zero, Vector3.zero)
		Out.Sound(state, "Gadget", "RopeTie", state.Nozzle)
	elseif tool.Key == "Megaphone" then
		local hold = state.Hold
		hold.Order = hold.Order % #Gadgets.Orders + 1
		Out.Notice(state, "Megaphone: " .. Gadgets.Orders[hold.Order])
		Out.Sound(state, "UI", "Tick", nil)
	end
end

function Specials.Caught(state: State, part: BasePart)
	state.Caught = part
	Out.Sound(state, "Gadget", "LassoCatch", part)
end

function Specials.Step(state: State, context: Context, tool: Types.Tool, _dt: number)
	local twirl = state.Twirl
	if tool.Key ~= "Lasso" or not twirl then
		return
	end
	local character = context.Character()
	local head = character and character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local spin = (state.Now - state.Hold.Since) * 14
	twirl.CFrame = CFrame.new(head.Position + Vector3.new(0, 2.4, 0))
		* CFrame.Angles(0, spin, math.pi / 2 + 0.25)
end

function Specials.Unequip(state: State, _context: Context, tool: Types.Tool)
	untwirl(state)
	state.Hold.Down = false
	if tool.Key == "Lasso" and state.Caught then
		state.Caught = nil
		verb(tool, verbs.Release, Vector3.zero, Vector3.zero)
	end
end

return Specials
