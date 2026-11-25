--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Wrap = {}
local config = Config.Wrap
local shells = { "Head", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg" }

local function unwrap(context: Context, wrap: Types.Wrap)
	local index = table.find(context.Wraps, wrap)
	if not index then
		return
	end
	table.remove(context.Wraps, index)
	for part, saved in wrap.Saved do
		if part.Parent then
			part.CustomPhysicalProperties = if saved then saved else nil :: any
		end
	end
	local model = wrap.Model
	if model.Parent then
		model:SetAttribute("Wrapped", nil)
	end
end

function Wrap.Use(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	verb: number,
	target: Instance?,
	_point: Vector3,
	_direction: Vector3
)
	if verb ~= Gadgets.Verbs.Start or not target then
		return
	end
	local model = context.Services.NpcService:Find(target)
	if model then
		context.Wrapping[player] = { Model = model, At = os.clock() }
	end
end

function Wrap.Hit(
	context: Context,
	player: Player,
	_tool: Types.Tool,
	part: BasePart,
	_point: Vector3,
	_direction: Vector3
)
	local pending = context.Wrapping[player]
	context.Wrapping[player] = nil
	local model = context.Services.NpcService:Find(part)
	if
		not pending
		or not model
		or pending.Model ~= model
		or os.clock() - pending.At < config.Seconds * 0.8
	then
		return
	end
	if model:GetAttribute("Wrapped") then
		return
	end
	if #context.Wraps >= config.Global then
		unwrap(context, context.Wraps[1])
	end
	local saved: { [BasePart]: PhysicalProperties | false } = {}
	for _, name in shells do
		local shell = model:FindFirstChild(name)
		if shell and shell:IsA("BasePart") then
			saved[shell] = shell.CustomPhysicalProperties or false
			local current = shell.CurrentPhysicalProperties
			shell.CustomPhysicalProperties =
				PhysicalProperties.new(current.Density, config.Friction, config.Elasticity, 100, 100)
		end
	end
	local torso = Query.Torso(context, model)
	table.insert(context.Wraps, {
		Model = model,
		Bubbles = config.Bubbles,
		Last = if torso then torso.AssemblyLinearVelocity else Vector3.zero,
		Saved = saved,
	})
	model:SetAttribute("Wrapped", config.Bubbles)
	context.Fx(Gadgets.Fx.Wrap, model, model:GetPivot().Position, Vector3.zero, nil)
end

function Wrap.Step(context: Context, _dt: number, _now: number)
	for index = #context.Wraps, 1, -1 do
		local wrap = context.Wraps[index]
		local torso = Query.Torso(context, wrap.Model)
		if not torso or not wrap.Model.Parent then
			unwrap(context, wrap)
			continue
		end
		local velocity = torso.AssemblyLinearVelocity
		local change = (velocity - wrap.Last).Magnitude
		wrap.Last = velocity
		if change <= config.Pop then
			continue
		end
		local pops = math.clamp(math.floor(change / config.Pop), 1, 5)
		wrap.Bubbles = math.max(0, wrap.Bubbles - pops)
		context.Fx(Gadgets.Fx.Bubble, wrap.Model, torso.Position, Vector3.new(pops, wrap.Bubbles, 0), nil)
		if wrap.Bubbles <= 0 then
			unwrap(context, wrap)
		else
			wrap.Model:SetAttribute("Wrapped", wrap.Bubbles)
		end
	end
end

function Wrap.Left(context: Context, player: Player)
	context.Wrapping[player] = nil
end

function Wrap.Clear(context: Context)
	for index = #context.Wraps, 1, -1 do
		unwrap(context, context.Wraps[index])
	end
	table.clear(context.Wrapping)
end

return Wrap
