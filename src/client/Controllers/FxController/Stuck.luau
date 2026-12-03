--!strict

local Cues = require(script.Parent.Cues)
local Emitters = require(script.Parent.Emitters)
local Shapes = require(script.Parent.Shapes)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Shape = Types.Shape

local Stuck = {}
local caps: { [string]: number } = { General = 40, Nails = 30, Stars = 16 }

function Stuck.New(): Types.Stuck
	return { Live = { General = {}, Nails = {}, Stars = {} }, Hosts = {}, Clock = 0 }
end

local function release(context: Context, shape: Shape)
	context.Stuck.Hosts[shape] = nil
	Shapes.Give(context, shape)
end

function Stuck.Lodge(
	context: Context,
	shape: Shape,
	spec: { Group: string?, Tip: number, Embed: number },
	part: BasePart,
	point: Vector3,
	direction: Vector3
)
	local group = spec.Group or "General"
	local live = context.Stuck.Live[group]
	local cap = caps[group]
	if context.Settings.Low then
		cap //= 2
	end
	while #live >= cap do
		release(context, table.remove(live, 1) :: Shape)
	end
	local root = point + direction * (spec.Embed - spec.Tip)
	shape.Root.CFrame = CFrame.lookAt(root, root + direction)
	if not part.Anchored then
		shape.Root.Anchored = false
		shape.Hold.Part1 = part
	end
	table.insert(live, shape)
	context.Stuck.Hosts[shape] = part
	context.Audio:Play(Cues.Stick, point)
end

local function pull(context: Context, live: { Shape }, index: number, part: BasePart)
	local shape = table.remove(live, index) :: Shape
	local at = shape.Root.CFrame
	release(context, shape)
	if part.Anchored then
		Emitters.Burst(context, "Chips", at, 3, 0.6, part.Color)
	else
		Emitters.Burst(context, "GooSpray", at, 2, 0.8)
		Emitters.Burst(context, "GooDrops", at, 4)
	end
end

function Stuck.Unstick(context: Context, part: BasePart, near: Vector3?): number
	local hosts = context.Stuck.Hosts
	local removed = 0
	if near then
		local bestList: { Shape }? = nil
		local bestIndex, bestDistance = 0, math.huge
		for _, live in context.Stuck.Live do
			for index, shape in live do
				local distance = (shape.Root.Position - near).Magnitude
				if hosts[shape] == part and distance < bestDistance then
					bestList, bestIndex, bestDistance = live, index, distance
				end
			end
		end
		if bestList then
			pull(context, bestList, bestIndex, part)
			removed = 1
		end
	else
		for _, live in context.Stuck.Live do
			for index = #live, 1, -1 do
				if hosts[live[index]] == part then
					pull(context, live, index, part)
					removed += 1
				end
			end
		end
	end
	if removed > 0 then
		context.Audio:Play(if part.Anchored then Cues.Pry else Cues.Squish, part)
	end
	return removed
end

function Stuck.Drop(context: Context, part: BasePart)
	local hosts = context.Stuck.Hosts
	for _, live in context.Stuck.Live do
		for index = #live, 1, -1 do
			if hosts[live[index]] == part then
				release(context, table.remove(live, index) :: Shape)
			end
		end
	end
end

function Stuck.Restore(context: Context, model: Model)
	local hosts = context.Stuck.Hosts
	for _, live in context.Stuck.Live do
		for index = #live, 1, -1 do
			local host = hosts[live[index]]
			if host and host.Parent == model then
				release(context, table.remove(live, index) :: Shape)
			end
		end
	end
end

function Stuck.Step(context: Context, dt: number)
	local state = context.Stuck
	state.Clock += dt
	if state.Clock < 1 then
		return
	end
	state.Clock = 0
	for _, live in state.Live do
		for index = #live, 1, -1 do
			local shape = live[index]
			local host = state.Hosts[shape]
			if not host or host.Parent == nil then
				table.remove(live, index)
				release(context, shape)
			end
		end
	end
end

function Stuck.Clear(context: Context)
	for _, live in context.Stuck.Live do
		for _, shape in live do
			release(context, shape)
		end
		table.clear(live)
	end
	table.clear(context.Stuck.Hosts)
end

return table.freeze(Stuck)
