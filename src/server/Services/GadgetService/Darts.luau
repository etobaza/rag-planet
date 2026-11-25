--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Darts = {}
local config = Config.Dart
local flights = 24

local function stick(context: Context, tool: Types.Tool, part: BasePart, point: Vector3, direction: Vector3)
	if #context.Stuck >= config.Global then
		local oldest = table.remove(context.Stuck, 1)
		if oldest then
			oldest:Destroy()
		end
	end
	local dart = Query.Part(
		context,
		"Dart",
		Vector3.new(0.12, 0.12, 0.9),
		Gadgets.Darts[tool.Key] or Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	dart.CFrame = CFrame.lookAlong(point - direction * 0.15, direction)
	if part.Anchored then
		dart.Parent = context.Folder
		task.delay(config.Life, function()
			local index = table.find(context.Stuck, dart)
			if index then
				table.remove(context.Stuck, index)
			end
			dart:Destroy()
		end)
	else
		dart.Anchored = false
		dart.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = part, dart
		weld.Parent = dart
		dart.Parent = part
	end
	table.insert(context.Stuck, dart)
end

local function glow(context: Context, model: Model, kind: number, seconds: number)
	context.Fx(Gadgets.Fx.Glow, model, model:GetPivot().Position, Vector3.new(kind, seconds, 0), nil)
end

local function affect(context: Context, dart: Types.Dart, part: BasePart, point: Vector3, direction: Vector3)
	local tool = dart.Tool
	local owner = dart.Owner
	local npcs = context.Services.NpcService
	local model = npcs:Find(part)
	if not model then
		if tool.Damage > 0 then
			Beam.Apply(context, part, Body.Sharp, tool.Damage, point, direction, tool.Impulse, owner)
		end
		return
	end
	if tool.Damage > 0 then
		Beam.Apply(context, part, Body.Sharp, tool.Damage, point, direction, tool.Impulse, owner)
	end
	local key = tool.Key
	if key == "PoisonDart" then
		Beam.Apply(context, part, Body.Poison, tool.Lasting, point, direction, 0, owner)
		glow(context, model, Gadgets.Glows.Poison, config.Glow)
	elseif key == "SleepDart" then
		npcs:Treat(model, "Sleep", part, owner)
		glow(context, model, Gadgets.Glows.Sleep, config.Glow)
	elseif key == "ZombieDart" then
		glow(context, model, Gadgets.Glows.Zombie, config.Glow)
		task.delay(config.Glow, function()
			if model.Parent then
				npcs:Treat(model, "Zombie", part, owner)
			end
		end)
	elseif key == "MedicineDart" then
		npcs:Treat(model, key, part, owner)
		glow(context, model, Gadgets.Glows.Mend, config.Glow)
	end
end

function Darts.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	if #context.Darts >= flights then
		table.remove(context.Darts, 1)
	end
	local velocity = direction * tool.Speed
	table.insert(
		context.Darts,
		{ Owner = player, Tool = tool, Position = origin, Velocity = velocity, Age = 0 }
	)
	context.Fx(Gadgets.Fx.Shot, player.Character, origin, velocity, player)
end

function Darts.Step(context: Context, dt: number, _now: number)
	for index = #context.Darts, 1, -1 do
		local dart = context.Darts[index]
		dart.Age += dt
		local to, velocity = Ballistics.Step(dart.Position, dart.Velocity, dt, dart.Tool.Key)
		local delta = to - dart.Position
		local length = delta.Magnitude
		local result = if length > 0
			then Query.Cast(context, dart.Owner, dart.Position, delta / length, length)
			else nil
		if result then
			table.remove(context.Darts, index)
			local direction = velocity.Unit
			stick(context, dart.Tool, result.Instance, result.Position, direction)
			if dart.Owner.Parent then
				affect(context, dart, result.Instance, result.Position, direction)
			end
		elseif dart.Age > 3 then
			table.remove(context.Darts, index)
		else
			dart.Position, dart.Velocity = to, velocity
		end
	end
end

function Darts.Clear(context: Context)
	table.clear(context.Darts)
	for _, dart in context.Stuck do
		dart:Destroy()
	end
	table.clear(context.Stuck)
end

return Darts
