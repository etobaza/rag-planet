--!strict

local Flats = require(script.Parent.Flats)
local GoreRules = require(script.Parent.GoreRules)
local Settle = require(script.Parent.Settle)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Pool = Types.Pool

local Pools = {}
local thickness = 0.06
local flatness = math.cos(math.rad(52))
local crowdRadius = 8
local reach = 300
local random = Random.new()

local shapes: { { { number } } } = {
	{ { 0, 0, 1, 0.88 }, { 0.6, 0.62, 0.55, 0.8 }, { 3.4, 0.55, 0.45, 0.9 } },
	{ { 0, 0, 1, 0.7 }, { 1.6, 0.5, 0.62, 0.85 }, { 4.4, 0.7, 0.38, 1 } },
	{ { 0, 0, 0.92, 0.95 }, { 2.2, 0.66, 0.5, 0.75 }, { 5, 0.6, 0.5, 0.9 }, { 0.9, 1.3, 0.14, 1 } },
}

function Pools.New(): Types.Pools
	return { List = {}, Growing = {}, Serial = 0, Drips = {}, DripCount = 0 }
end

local function layout(pool: Pool, radius: number)
	local lobes = shapes[pool.Shape]
	for index, part in pool.Parts do
		local lobe = lobes[index]
		local angle, distance, size, stretch = lobe[1], lobe[2] * radius, lobe[3] * radius * 2, lobe[4]
		part.Size = Vector3.new(size, thickness, size * stretch)
		part.CFrame = pool.Frame
			* CFrame.new(math.cos(angle) * distance, index * 0.004, math.sin(angle) * distance)
			* CFrame.Angles(0, angle, 0)
	end
	pool.Radius = radius
end

local function fade(context: Context, pool: Pool, seconds: number)
	pool.Alive = false
	Flats.Fade(context.Flats, pool.Parts, seconds, context.Now)
end

local function remove(context: Context, index: number, seconds: number)
	local list = context.Pools.List
	local pool = table.remove(list, index) :: Pool
	fade(context, pool, seconds)
end

local function grow(context: Context, pool: Pool, target: number, seconds: number)
	pool.From, pool.Target, pool.Started, pool.Duration = pool.Radius, target, context.Now, seconds
	if not table.find(context.Pools.Growing, pool) then
		table.insert(context.Pools.Growing, pool)
	end
end

local function crowd(context: Context, position: Vector3)
	local list = context.Pools.List
	local limit = if context.Settings.Low then 4 else 8
	local count, oldest = 0, 0
	for index, pool in list do
		if (pool.Frame.Position - position).Magnitude <= crowdRadius then
			count += 1
			if oldest == 0 then
				oldest = index
			end
		end
	end
	if count >= limit and oldest > 0 then
		remove(context, oldest, GoreRules.FadeSeconds)
	end
end

function Pools.Add(context: Context, position: Vector3, normal: Vector3, radius: number)
	if normal.Y < flatness or (position - context.Eye).Magnitude > reach then
		return
	end
	local state = context.Pools
	for _, pool in state.List do
		local offset = position - pool.Frame.Position
		local level = math.abs(offset:Dot(normal))
		if
			level < 0.5 and GoreRules.Touches((offset - normal * offset:Dot(normal)).Magnitude, pool.Target)
		then
			grow(context, pool, GoreRules.Merge(pool.Target, radius), GoreRules.PoolGrowSeconds)
			return
		end
	end
	crowd(context, position)
	local cap = if context.Settings.Low then 30 else 60
	while #state.List >= cap do
		remove(context, 1, GoreRules.FadeSeconds)
	end
	state.Serial += 1
	local right = normal:Cross(Vector3.xAxis)
	if right.Magnitude < 0.1 then
		right = normal:Cross(Vector3.zAxis)
	end
	local turn = CFrame.fromAxisAngle(normal, random:NextNumber(0, math.pi * 2))
	local lift = 0.032 + (state.Serial % 8) * 0.004
	local frame = CFrame.fromMatrix(position + normal * lift, turn:VectorToWorldSpace(right.Unit), normal)
	local shape = random:NextInteger(1, #shapes)
	local parts: { BasePart } = {}
	for index = 1, #shapes[shape] do
		local part = Flats.Take(context.Flats, "Blob", context.Settings.Goo, 0.12, 0)
		parts[index] = part
	end
	local pool: Pool = {
		Parts = parts,
		Shape = shape,
		Frame = frame,
		Radius = radius * GoreRules.PoolStart,
		From = radius * GoreRules.PoolStart,
		Target = radius,
		Started = context.Now,
		Duration = GoreRules.PoolGrowSeconds,
		Alive = true,
	}
	layout(pool, pool.Radius)
	for _, part in parts do
		part.Parent = context.Folder
	end
	table.insert(state.List, pool)
	table.insert(state.Growing, pool)
end

function Pools.Drop(context: Context, result: RaycastResult, radius: number)
	if not result.Instance.Anchored then
		return
	end
	local position, fit = Settle.On(context, result, radius)
	if position then
		Pools.Add(context, position, result.Normal, fit)
	end
end

function Pools.Bleed(context: Context, position: Vector3, bleed: number)
	local state = context.Pools
	local cell = Vector3.new(math.floor(position.X / 2), 0, math.floor(position.Z / 2))
	local last = state.Drips[cell]
	if last and context.Now - last < GoreRules.PoolEvery then
		return
	elseif not last then
		state.DripCount += 1
		if state.DripCount > 256 then
			table.clear(state.Drips)
			state.DripCount = 1
		end
	end
	state.Drips[cell] = context.Now
	local result = workspace:Raycast(position, Vector3.new(0, -9, 0), context.Params)
	if result then
		Pools.Drop(context, result, GoreRules.PoolRadius(bleed))
	end
end

function Pools.Wipe(context: Context, position: Vector3, radius: number): number
	local list = context.Pools.List
	local wiped = 0
	for index = #list, 1, -1 do
		local pool = list[index]
		if (pool.Frame.Position - position).Magnitude > radius + pool.Target then
			continue
		end
		wiped += 1
		local left = GoreRules.Wiped(pool.Target)
		if left <= 0 then
			remove(context, index, GoreRules.ShrinkSeconds)
		else
			grow(context, pool, left, GoreRules.ShrinkSeconds)
		end
	end
	return wiped
end

function Pools.Recolor(context: Context)
	for _, pool in context.Pools.List do
		for _, part in pool.Parts do
			part.Color = context.Settings.Goo
		end
	end
end

function Pools.Step(context: Context)
	local state = context.Pools
	local growing = state.Growing
	for index = #growing, 1, -1 do
		local pool = growing[index]
		if not pool.Alive then
			growing[index] = growing[#growing]
			growing[#growing] = nil
			continue
		end
		local t = (context.Now - pool.Started) / pool.Duration
		layout(pool, pool.From + (pool.Target - pool.From) * GoreRules.Ease(t))
		if t >= 1 then
			growing[index] = growing[#growing]
			growing[#growing] = nil
		end
	end
end

function Pools.Clear(context: Context)
	table.clear(context.Pools.List)
	table.clear(context.Pools.Growing)
	table.clear(context.Pools.Drips)
	context.Pools.DripCount = 0
end

return table.freeze(Pools)
