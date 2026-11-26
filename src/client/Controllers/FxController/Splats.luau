--!strict

local Flats = require(script.Parent.Flats)
local GoreRules = require(script.Parent.GoreRules)
local Settle = require(script.Parent.Settle)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Splat = Types.Splat

local Splats = {}
local reach = 260
local behind = 7
local random = Random.new()
local black = Color3.new(0, 0, 0)
local scorchCore = Color3.fromRGB(26, 24, 22)
local scorchEdge = Color3.fromRGB(44, 40, 37)
local pit = Color3.fromRGB(46, 36, 28)
local soil = Color3.fromRGB(112, 88, 62)
local terrainHole = Color3.fromRGB(38, 34, 30)

local layouts: { { Stretch: number, Drops: { { number } } } } = {
	{
		Stretch = 0.92,
		Drops = { { 0.3, 1.3, 0.16, 1 }, { 1.9, 1.4, 0.12, 1 }, { 3.5, 1.25, 0.18, 1 }, { 5, 1.45, 0.1, 1 } },
	},
	{ Stretch = 1.7, Drops = { { 0, 1.55, 0.24, 1.6 }, { 0.16, 2.15, 0.15, 1.3 }, { -0.2, 2.7, 0.09, 1 } } },
	{
		Stretch = 1,
		Drops = {
			{ 0, 0.95, 0.3, 2.4 },
			{ 1.57, 0.95, 0.28, 2.2 },
			{ 3.14, 0.95, 0.3, 2.4 },
			{ 4.71, 0.95, 0.26, 2 },
		},
	},
	{ Stretch = 0.8, Drops = { { 0.8, 0.55, 0.72, 0.9 }, { 2.9, 0.6, 0.6, 1 }, { 4.8, 1.45, 0.15, 1 } } },
	{
		Stretch = 1,
		Drops = {
			{ 0.4, 1.15, 0.07, 1 },
			{ 1.4, 1.5, 0.06, 1 },
			{ 2.5, 1.25, 0.08, 1 },
			{ 3.6, 1.7, 0.05, 1 },
			{ 4.7, 1.3, 0.07, 1 },
		},
	},
}

function Splats.New(): Types.Splats
	return { List = {}, Holes = {}, HoleNext = 1, Ground = {}, GroundNext = 1, Serial = 0 }
end

local function surface(position: Vector3, normal: Vector3, direction: Vector3?, lift: number): CFrame
	local along = if direction then direction - normal * direction:Dot(normal) else Vector3.zero
	if along.Magnitude < 0.05 then
		local spin = random:NextNumber(0, math.pi * 2)
		along = normal:Cross(Vector3.new(math.cos(spin), 0.37, math.sin(spin)))
		if along.Magnitude < 0.05 then
			along = normal:Cross(Vector3.zAxis)
		end
	end
	local forward = along.Unit
	return CFrame.fromMatrix(position + normal * lift, forward:Cross(normal).Unit, normal, -forward)
end

local function fadeOldest(context: Context)
	local splat = table.remove(context.Splats.List, 1)
	if splat then
		Flats.Fade(context.Flats, splat.Parts, GoreRules.FadeSeconds, context.Now)
	end
end

function Splats.Add(context: Context, position: Vector3, normal: Vector3, radius: number, direction: Vector3?)
	if (position - context.Eye).Magnitude > reach then
		return
	end
	local state = context.Splats
	local cap = if context.Settings.Low then 15 else 30
	while #state.List >= cap do
		fadeOldest(context)
	end
	state.Serial += 1
	local frame = surface(position, normal, direction, 0.022 + (state.Serial % 10) * 0.003)
	local layout = layouts[random:NextInteger(1, #layouts)]
	local goo = context.Settings.Goo
	local parts: { BasePart } = {}
	local main = Flats.Take(context.Flats, "Blob", goo, 0.1, 0)
	main.Size = Vector3.new(radius * 2, 0.04, radius * 2 * layout.Stretch)
	main.CFrame = frame
	parts[1] = main
	for index, drop in layout.Drops do
		local angle, distance, size, stretch = drop[1], drop[2] * radius, drop[3] * radius * 2, drop[4]
		local part = Flats.Take(context.Flats, "Blob", goo, 0.1, 0)
		part.Size = Vector3.new(size, 0.04, size * stretch)
		part.CFrame = frame * CFrame.Angles(0, angle, 0) * CFrame.new(0, index * 0.003, -distance)
		parts[index + 1] = part
	end
	for _, part in parts do
		part.Parent = context.Folder
	end
	table.insert(state.List, { Parts = parts, Center = position, Radius = radius, Floor = normal.Y > 0.6 })
end

function Splats.Hit(context: Context, result: RaycastResult, radius: number, direction: Vector3?): boolean
	local part = result.Instance
	if not part.Anchored then
		return false
	end
	local position, fit = Settle.On(context, result, radius * 1.4)
	if not position then
		return false
	end
	Splats.Add(context, position, result.Normal, fit / 1.4, direction)
	return true
end

function Splats.Behind(context: Context, origin: Vector3, direction: Vector3, radius: number): boolean
	local result = workspace:Raycast(origin, direction.Unit * behind, context.Params)
	return result ~= nil and Splats.Hit(context, result, radius, direction)
end

function Splats.Below(context: Context, origin: Vector3, radius: number, spread: number): boolean
	local drift = Vector3.new(random:NextNumber(-spread, spread), 0, random:NextNumber(-spread, spread))
	local result = workspace:Raycast(origin + drift, Vector3.new(0, -10, 0), context.Params)
	return result ~= nil and Splats.Hit(context, result, radius, drift)
end

function Splats.Hole(context: Context, result: RaycastResult, size: number)
	local surfacePart = result.Instance
	if not surfacePart.Anchored or (result.Position - context.Eye).Magnitude > reach then
		return
	end
	local spot = Settle.On(context, result, size * 0.6)
	if not spot then
		return
	end
	local state = context.Splats
	local cap = if context.Settings.Low then 20 else 40
	local index = (state.HoleNext - 1) % cap + 1
	state.HoleNext = index % cap + 1
	local old = state.Holes[index]
	if old then
		Flats.Give(context.Flats, old)
	end
	local color = if surfacePart:IsA("Terrain") then terrainHole else surfacePart.Color:Lerp(black, 0.72)
	local hole = Flats.Take(context.Flats, "Disc", color, 0, 0)
	local normal = result.Normal
	local up = if math.abs(normal.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	hole.Size = Vector3.new(0.02, size, size)
	hole.CFrame = CFrame.fromMatrix(spot + normal * 0.012, normal, up:Cross(normal).Unit)
	hole.Parent = context.Folder
	state.Holes[index] = hole
end

function Splats.Ground(context: Context, position: Vector3, normal: Vector3, radius: number, dig: boolean)
	if (position - context.Eye).Magnitude > reach then
		return
	end
	local state = context.Splats
	local cap = if context.Settings.Low then 4 else 8
	local index = (state.GroundNext - 1) % cap + 1
	state.GroundNext = index % cap + 1
	local old = state.Ground[index]
	if old then
		Flats.Fade(context.Flats, old, GoreRules.FadeSeconds, context.Now)
	end
	state.Serial += 1
	local frame = surface(position, normal, nil, 0.026 + (state.Serial % 10) * 0.003)
	local outer =
		Flats.Take(context.Flats, "Blob", if dig then soil else scorchEdge, 0, if dig then 0 else 0.5)
	outer.Size = Vector3.new(radius * 2.9, 0.05, radius * 2.7)
	outer.CFrame = frame
	local inner =
		Flats.Take(context.Flats, "Blob", if dig then pit else scorchCore, 0, if dig then 0 else 0.12)
	inner.Size = Vector3.new(radius * 2, 0.05, radius * 1.85)
	inner.CFrame = frame * CFrame.new(0, 0.004, 0)
	outer.Parent = context.Folder
	inner.Parent = context.Folder
	state.Ground[index] = { outer, inner }
end

function Splats.Scar(context: Context, result: RaycastResult, radius: number, dig: boolean)
	local position, fit = Settle.On(context, result, radius * 1.4)
	if position then
		Splats.Ground(context, position, result.Normal, fit / 1.4, dig)
	end
end

function Splats.Wipe(context: Context, position: Vector3, radius: number): number
	local list = context.Splats.List
	local wiped = 0
	for index = #list, 1, -1 do
		local splat = list[index]
		if splat.Floor and (splat.Center - position).Magnitude <= radius + splat.Radius then
			table.remove(list, index)
			Flats.Fade(context.Flats, splat.Parts, GoreRules.ShrinkSeconds, context.Now)
			wiped += 1
		end
	end
	return wiped
end

function Splats.Recolor(context: Context)
	for _, splat in context.Splats.List do
		for _, part in splat.Parts do
			part.Color = context.Settings.Goo
		end
	end
end

function Splats.Clear(context: Context)
	local state = context.Splats
	table.clear(state.List)
	table.clear(state.Holes)
	table.clear(state.Ground)
	state.HoleNext, state.GroundNext = 1, 1
end

return table.freeze(Splats)
