--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Common = require(script.Parent.Common)
local Out = require(script.Parent.Parent.Out)
local Types = require(script.Parent.Parent.Types)
local Visuals = require(script.Parent.Parent.Visuals)

type State = Types.State
type Context = Common.Context

local Targets = {}
local verbs = Gadgets.Verbs
local wireColor = Color3.fromRGB(30, 30, 34)
local cues: { [string]: { string } } = {
	Balloon = { "Gadget", "Tie" },
	Rope = { "Gadget", "RopeTie" },
	Handcuffs = { "Gadget", "Cuff" },
	Cape = { "Gadget", "Strap" },
	Sign = { "Gadget", "Strap" },
}

local function send(tool: Types.Tool, hit: RaycastResult, direction: Vector3)
	Packets.ToolHit:Fire(tool.Id, hit.Instance, hit.Position, direction)
end

local function use(tool: Types.Tool, verb: number, target: Instance?)
	Packets.GadgetUse:Fire(tool.Id, verb, target :: any, Vector3.zero, Vector3.zero)
end

local function wires(state: State, muzzle: Vector3, point: Vector3)
	for side = -1, 1, 2 do
		local offset = Vector3.new(side * 0.25, side * 0.2, 0)
		local part = Visuals.Ball(
			state,
			wireColor,
			Vector3.new(0.08, 0.08, 0.6),
			Enum.PartType.Block,
			Enum.Material.SmoothPlastic
		)
		local velocity = (point + offset - muzzle).Unit * Config.Taser.Wire
		Visuals.Fly(state, part, muzzle, velocity, 0, (point - muzzle).Magnitude / Config.Taser.Wire, 0)
	end
end

local function taser(state: State, context: Context, tool: Types.Tool, down: boolean)
	local hold = state.Hold
	if not down then
		if hold.Loop then
			Out.Stop(state, hold.Loop)
			hold.Loop = nil
			use(tool, verbs.Release, nil)
		end
		return
	end
	if not Common.Ready(state, tool.Cooldown) then
		return
	end
	local muzzle, direction, point, hit = Common.Aim(context, tool.Range)
	wires(state, muzzle, point)
	context.Feedback.Kick(tool.Weight)
	Out.Sound(state, "Gadget", "TaserFire", muzzle)
	if hit and Common.Body(hit.Instance) then
		send(tool, hit, direction)
		hold.Loop = Out.Loop(state, "Gadget", "TaserLoop", state.Nozzle)
	else
		task.delay(0.15, function()
			Out.Sound(state, "Gadget", "Snap", point)
		end)
	end
end

local function wrap(state: State, context: Context, tool: Types.Tool, down: boolean)
	local hold = state.Hold
	if not down then
		if hold.Target then
			hold.Target = nil
			Out.Stop(state, hold.Loop)
			hold.Loop = nil
		end
		return
	end
	local hit = context.Target(tool.Range)
	if not hit or not Common.Body(hit.Instance) then
		Out.Sound(state, "UI", "Error", nil)
		return
	end
	hold.Target = hit.Instance
	hold.Since = state.Now
	use(tool, verbs.Start, hit.Instance)
	hold.Loop = Out.Loop(state, "Gadget", "Wrap", state.Nozzle)
end

local function rope(state: State, hit: RaycastResult)
	if state.Pending then
		state.Pending = nil
		local ray = state.Hold.Ray
		state.Hold.Ray = nil
		Visuals.Free(state, ray)
	else
		state.Pending = hit.Position
		state.Hold.Ray = Visuals.Ray(state, "Rope")
	end
end

function Targets.Use(state: State, context: Context, tool: Types.Tool, down: boolean)
	local key = tool.Key
	if key == "Taser" then
		taser(state, context, tool, down)
		return
	elseif key == "BubbleWrap" then
		wrap(state, context, tool, down)
		return
	end
	if not down or not Common.Ready(state, tool.Cooldown * 0.5) then
		return
	end
	local _muzzle, direction, _point, hit = Common.Aim(context, tool.Range)
	if not hit then
		Out.Sound(state, "UI", "Error", nil)
		return
	end
	send(tool, hit, direction)
	local cue = cues[key]
	if cue then
		Out.Sound(state, cue[1], cue[2], hit.Position)
	end
	if key == "Rope" then
		rope(state, hit)
	elseif key == "Balloon" then
		Out.Burst(state, "Glints", hit.Position, Vector3.yAxis, 4)
	end
end

function Targets.Alt(state: State, context: Context, tool: Types.Tool, down: boolean)
	if not down then
		return
	end
	local key = tool.Key
	local hit = context.Target(tool.Range + 10)
	if key == "Rope" then
		if state.Pending then
			state.Pending = nil
			Visuals.Free(state, state.Hold.Ray)
			state.Hold.Ray = nil
			use(tool, verbs.Cancel, nil)
		else
			use(tool, verbs.Untie, if hit then hit.Instance else nil)
			Out.Sound(state, "Gadget", "Untie", if hit then hit.Position else nil)
		end
	elseif key == "Handcuffs" then
		use(tool, verbs.Open, if hit then hit.Instance else nil)
		Out.Sound(state, "Gadget", "Uncuff", if hit then hit.Position else nil)
	end
end

function Targets.Step(state: State, context: Context, tool: Types.Tool, _dt: number)
	local hold = state.Hold
	if tool.Key == "Rope" and state.Pending and hold.Ray then
		local _muzzle, _direction, point = Common.Aim(context, tool.Range)
		Visuals.Aim(hold.Ray, state.Pending, point, state.Now)
	elseif tool.Key == "BubbleWrap" and hold.Target then
		local hit = context.Target(tool.Range + 2)
		local target = hold.Target
		if not hit or Common.Body(hit.Instance) ~= Common.Body(target) then
			hold.Target = nil
			Out.Stop(state, hold.Loop)
			hold.Loop = nil
		elseif state.Now - hold.Since >= Config.Wrap.Seconds then
			hold.Target = nil
			Out.Stop(state, hold.Loop)
			hold.Loop = nil
			send(tool, hit, (hit.Position - context.Muzzle()).Unit)
		end
	end
end

function Targets.Unequip(state: State, _context: Context, tool: Types.Tool)
	local hold = state.Hold
	if hold.Loop then
		Out.Stop(state, hold.Loop)
		hold.Loop = nil
		if tool.Key == "Taser" then
			use(tool, verbs.Release, nil)
		end
	end
	hold.Target = nil
	if state.Pending then
		state.Pending = nil
		Visuals.Free(state, hold.Ray)
		hold.Ray = nil
	end
end

return Targets
