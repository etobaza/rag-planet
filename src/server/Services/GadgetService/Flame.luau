--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Config = require(ReplicatedStorage.Config.Gadgets)
local Beam = require(script.Parent.Beam)
local Query = require(script.Parent.Query)
local Types = require(script.Parent.Types)

type Context = Types.Context

local Flame = {}
local config = Config.Flame

local function removePatch(context: Context, index: number)
	local patch = table.remove(context.Patches, index)
	if patch then
		patch.Part:Destroy()
	end
end

local function place(context: Context, player: Player, point: Vector3, lasting: number)
	local now = os.clock()
	for _, patch in context.Patches do
		if (patch.Part.Position - point).Magnitude < config.PatchSpacing then
			patch.Ends = now + lasting
			patch.Part:SetAttribute("Ends", workspace:GetServerTimeNow() + lasting)
			return
		end
	end
	if #context.Patches >= config.PatchLimit then
		removePatch(context, 1)
	end
	local part = Query.Part(
		context,
		"Fire",
		Vector3.new(config.PatchRadius * 2, 0.2, config.PatchRadius * 2),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	part.Transparency = 1
	part.Position = point + Vector3.new(0, 0.1, 0)
	part:SetAttribute("Gadget", "Fire")
	part:SetAttribute("Ends", workspace:GetServerTimeNow() + lasting)
	part.Parent = context.Folder
	local patch: Types.Patch = { Part = part, Owner = player, Ends = now + lasting, Next = now }
	table.insert(context.Patches, patch)
end

function Flame.Fire(
	context: Context,
	player: Player,
	tool: Types.Tool,
	origin: Vector3,
	direction: Vector3,
	_charge: number
)
	local result = Query.Cast(context, player, origin, direction, tool.Range)
	local finish = if result then result.Position else origin + direction * tool.Range
	Beam.Mark(context, player, finish)
	Beam.Cone(
		context,
		player,
		origin,
		direction,
		tool.Range,
		config.HalfAngle,
		config.Targets,
		function(part, _distance)
			Beam.Apply(context, part, Body.Fire, tool.Damage, part.Position, direction, 0, player)
		end
	)
	if result and result.Normal.Y > 0.6 and Query.Timer(context, player, "Patch", config.PatchEvery) then
		place(context, player, result.Position, tool.Lasting)
	end
end

local function burnPatches(context: Context, now: number)
	for index = #context.Patches, 1, -1 do
		local patch = context.Patches[index]
		if now >= patch.Ends or not patch.Part.Parent then
			removePatch(context, index)
		end
	end
	if #context.Patches == 0 then
		return
	end
	local reach = config.PatchRadius + 1
	for _, model in Query.Bodies(context) do
		local torso = Query.Torso(context, model)
		if not torso then
			continue
		end
		local at = torso.Position
		for _, patch in context.Patches do
			local offset = at - patch.Part.Position
			if math.abs(offset.Y) < 4 and Vector2.new(offset.X, offset.Z).Magnitude < reach then
				if patch.Owner and patch.Owner.Parent then
					Beam.Apply(context, torso, Body.Fire, config.PatchBurn, at, Vector3.yAxis, 0, patch.Owner)
				end
				break
			end
		end
	end
end

local function spread(context: Context)
	local bodies = Query.Bodies(context)
	for _, model in bodies do
		if model:GetAttribute("Burning") ~= true then
			continue
		end
		local torso = Query.Torso(context, model)
		if not torso then
			continue
		end
		for _, other in bodies do
			if other == model or other:GetAttribute("Burning") == true then
				continue
			end
			local near = Query.Torso(context, other)
			if near and (near.Position - torso.Position).Magnitude < config.SpreadRadius then
				context.Services.NpcService:Hit(
					near,
					Body.Fire,
					config.SpreadBurn,
					near.Position,
					Vector3.zero,
					nil
				)
			end
		end
	end
end

function Flame.Step(context: Context, _dt: number, now: number)
	burnPatches(context, now)
	if Query.Every(context, "Spread", config.SpreadEvery, now) then
		spread(context)
	end
end

function Flame.Douse(context: Context, center: Vector3, radius: number): number
	local count = 0
	for index = #context.Patches, 1, -1 do
		if (context.Patches[index].Part.Position - center).Magnitude <= radius + config.PatchRadius then
			removePatch(context, index)
			count += 1
		end
	end
	return count
end

function Flame.Clear(context: Context)
	for index = #context.Patches, 1, -1 do
		removePatch(context, index)
	end
end

return Flame
