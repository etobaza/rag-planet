--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Geometry = require(script.Parent.Geometry)
local Shell = require(script.Parent.Shell)
local Recipes = require(script.Parent.Kit.Recipes)

type Fragment = {
	Part: Part,
	Origin: CFrame,
	Pivot: Vector3,
	Axis: Vector3,
	Rate: number,
	Velocity: Vector3,
	Age: number,
	Life: number,
	Fade: number,
	Busy: boolean,
	Settled: boolean,
}
type Puff = { Part: Part, Origin: Vector3, Width: number, Angle: number, Age: number, Busy: boolean }
type Ring<T> = { Items: { T }, Next: number, Limit: number }
export type Pool = {
	Root: Folder,
	Shards: Ring<Fragment>,
	Chunks: Ring<Fragment>,
	Puffs: Ring<Puff>,
	Parts: { BasePart },
	Frames: { CFrame },
	Queue: { { Cost: number, Run: () -> () } },
	Head: number,
}
local Collapse = {}
local stone = Color3.fromRGB(76, 80, 91)
local glass = Color3.fromRGB(113, 157, 170)
local dustColor = Color3.fromRGB(147, 128, 111)
local gravity = 185
local s = Planet.SurfaceScale

function Collapse.New(parent: Instance): Pool
	local root = Instance.new("Folder")
	root.Name = "StructuralFailure"
	root.Parent = parent
	return {
		Root = root,
		Shards = { Items = {}, Next = 1, Limit = 120 },
		Chunks = { Items = {}, Next = 1, Limit = 48 },
		Puffs = { Items = {}, Next = 1, Limit = 24 },
		Parts = {},
		Frames = {},
		Queue = {},
		Head = 0,
	}
end

local function later(pool: Pool, cost: number, run: () -> ())
	if #pool.Queue - pool.Head < 40 then
		table.insert(pool.Queue, { Cost = cost, Run = run })
	end
end

local function fragment(pool: Pool, name: string): Fragment
	local part = Geometry.Part(pool.Root, name, Vector3.one, stone, CFrame.identity)
	part.Transparency = 1
	return {
		Part = part,
		Origin = CFrame.identity,
		Pivot = Vector3.zero,
		Axis = Vector3.yAxis,
		Rate = 0,
		Velocity = Vector3.zero,
		Age = 0,
		Life = 0,
		Fade = 0,
		Busy = false,
		Settled = false,
	}
end

function Collapse.Prepare(pool: Pool)
	for _ = 1, 4 do
		if #pool.Shards.Items < pool.Shards.Limit then
			table.insert(pool.Shards.Items, fragment(pool, "FacadeShard"))
		elseif #pool.Chunks.Items < pool.Chunks.Limit then
			table.insert(pool.Chunks.Items, fragment(pool, "FallingStorey"))
		elseif #pool.Puffs.Items < pool.Puffs.Limit then
			local part = Geometry.Sphere(pool.Root, "DustPlume", Vector3.one, dustColor, CFrame.identity)
			part.Transparency = 1
			table.insert(pool.Puffs.Items, {
				Part = part,
				Origin = Vector3.zero,
				Width = 0,
				Angle = 0,
				Age = 0,
				Busy = false,
			})
		end
	end
end

local function take<T>(ring: Ring<T>): T?
	local item = ring.Items[ring.Next]
	if item then
		ring.Next = ring.Next % #ring.Items + 1
	end
	return item
end

local function launch(
	item: Fragment,
	origin: CFrame,
	size: Vector3,
	velocity: Vector3,
	axis: Vector3,
	rate: number,
	delay: number
)
	local floor = Planet.RenderHeight + size.Y * 0.28
	local fall = math.max(0, origin.Position.Y - floor)
	item.Origin, item.Pivot = origin, origin.Position
	item.Velocity, item.Axis, item.Rate = velocity, axis, rate
	item.Age = -delay
	item.Life = (velocity.Y + math.sqrt(velocity.Y ^ 2 + 4 * gravity * fall)) / (2 * gravity)
	item.Fade = 0.9
	item.Busy, item.Settled = true, false
	item.Part.Size = size
	item.Part.Transparency = 0
	item.Part.CFrame = origin
end

local function plume(pool: Pool, origin: Vector3, width: number, count: number)
	for index = 1, count do
		local puff = take(pool.Puffs)
		if not puff then
			return
		end
		puff.Origin, puff.Width, puff.Angle = origin, width, index * 2.4
		puff.Age, puff.Busy = -0.1 * index, true
	end
end

local function emit(pool: Pool, city: number, x: number, z: number)
	local w, h, d = Layout.Tower(x, z, Planet.Cities[city].Seed)
	local origin = Vector3.new(x * Planet.Cell * s, Planet.RenderHeight, z * Planet.Cell * s)
	local random = Random.new((x + 61) * 191 + (z + 61) * 389)
	local tone = Recipes.Plan(x, z, Planet.Cities[city].Seed).Palette.Wall
	local body = Color3.fromRGB(tone[1], tone[2], tone[3])
	for index = 1, 25 do
		local item = take(pool.Shards)
		if not item then
			break
		end
		local slab = index <= 10
		local level = if slab then (index - 0.5) / 10 else random:NextNumber(0.14, 0.96)
		local side = random:NextUnitVector()
		local offset = if slab then Vector3.zero else Vector3.new(side.X * w * 0.47, 0, side.Z * d * 0.47)
		local size = if slab
			then Vector3.new(w * (1 - level * 0.15), h * 0.095, d)
			else Vector3.new(1.5, random:NextNumber(2, 9), random:NextNumber(2, 6))
		item.Part.Color = if slab then body:Lerp(stone, 0.2 + 0.12 * (index % 2)) else glass
		launch(
			item,
			CFrame.new(origin + (offset + Vector3.yAxis * h * level) * s),
			size * s,
			(side * (if slab then 14 else 70) + Vector3.yAxis * (if slab then 3 else 23)) * s,
			side,
			if slab then 0.48 else 3.8,
			if slab then level * 0.38 else 0
		)
	end
	plume(pool, origin, w * s, 6)
end

local function burst(pool: Pool, center: Vector3, spread: number, count: number)
	local random = Random.new(math.round(center.X + center.Y * 7 + center.Z * 13))
	for _ = 1, count do
		local item = take(pool.Shards)
		if not item then
			break
		end
		local side = random:NextUnitVector()
		item.Part.Color = if random:NextNumber() > 0.5 then stone else glass
		launch(
			item,
			CFrame.new(center + side * spread * random:NextNumber(0.1, 0.6)),
			Vector3.new(random:NextNumber(1, 2.4), random:NextNumber(1.5, 6), random:NextNumber(1.5, 5)) * s,
			(side * random:NextNumber(18, 55) + Vector3.yAxis * random:NextNumber(4, 22)) * s,
			random:NextUnitVector(),
			random:NextNumber(1.5, 4),
			0
		)
	end
	plume(pool, Vector3.new(center.X, math.max(Planet.RenderHeight, center.Y - spread), center.Z), spread, 2)
end

local function fall(
	pool: Pool,
	city: number,
	x: number,
	z: number,
	grid: Structure.Grid,
	fallen: buffer,
	noise: number
)
	local boxes: { number } = {}
	local count = math.min(32, Shell.Boxes(grid, fallen, Layout.Shoulder(grid.H, noise), boxes))
	if count == 0 then
		return
	end
	local origin = Vector3.new(x * Planet.Cell * s, Planet.RenderHeight, z * Planet.Cell * s)
	local low, high = math.huge, 0
	for index = 0, count - 1 do
		low, high = math.min(low, boxes[index * 6 + 3]), math.max(high, boxes[index * 6 + 4])
	end
	local random = Random.new((x + 61) * 191 + (z + 61) * 389 + math.round(low))
	local lean = random:NextNumber(0, math.pi * 2)
	local axis = Vector3.new(math.cos(lean), 0, math.sin(lean))
	local rate = random:NextNumber(0.05, 0.12)
	local pivot = origin + Vector3.yAxis * low * s
	local life = math.sqrt(high * s / gravity)
	local tone = Recipes.Plan(x, z, Planet.Cities[city].Seed).Palette.Wall
	local body = Color3.fromRGB(tone[1], tone[2], tone[3])
	for index = 0, count - 1 do
		local item = take(pool.Chunks)
		if not item then
			break
		end
		local at = index * 6
		local size = Vector3.new(
			boxes[at + 2] - boxes[at + 1],
			boxes[at + 4] - boxes[at + 3],
			boxes[at + 6] - boxes[at + 5]
		)
		local middle = Vector3.new(
			boxes[at + 1] + boxes[at + 2],
			boxes[at + 3] + boxes[at + 4],
			boxes[at + 5] + boxes[at + 6]
		)
		item.Part.Color = body
		launch(item, CFrame.new(origin + middle / 2 * s), size * s, Vector3.zero, axis, rate, 0)
		item.Pivot, item.Life, item.Fade = pivot, life, 0
	end
	plume(pool, pivot, grid.W * s * 0.8, 4)
	plume(pool, origin, grid.W * s, 2)
end

local function advance(pool: Pool, ring: Ring<Fragment>, dt: number)
	for _, item in ring.Items do
		if not item.Busy then
			continue
		end
		item.Age += dt
		local age = item.Age
		if age <= 0 then
			continue
		end
		if age >= item.Life + item.Fade then
			item.Busy = false
			item.Part.Transparency = 1
			continue
		end
		if age > item.Life then
			item.Part.Transparency = (age - item.Life) / item.Fade
			if item.Settled then
				continue
			end
			item.Settled = true
		end
		local t = math.min(age, item.Life)
		table.insert(pool.Parts, item.Part)
		table.insert(
			pool.Frames,
			CFrame.new(item.Velocity * t - Vector3.yAxis * gravity * t * t + item.Pivot)
				* CFrame.fromAxisAngle(item.Axis, item.Rate * t)
				* CFrame.new(-item.Pivot)
				* item.Origin
		)
	end
end

function Collapse.Emit(pool: Pool, city: number, x: number, z: number)
	later(pool, 25, function()
		emit(pool, city, x, z)
	end)
end

function Collapse.Burst(pool: Pool, center: Vector3, spread: number, count: number)
	later(pool, count, function()
		burst(pool, center, spread, count)
	end)
end

function Collapse.Fall(
	pool: Pool,
	city: number,
	x: number,
	z: number,
	grid: Structure.Grid,
	fallen: buffer,
	noise: number
)
	later(pool, 16, function()
		fall(pool, city, x, z, grid, fallen, noise)
	end)
end

function Collapse.Update(pool: Pool, dt: number)
	local credit = 36
	while credit > 0 and pool.Head < #pool.Queue do
		pool.Head += 1
		local item = pool.Queue[pool.Head]
		credit -= item.Cost
		item.Run()
	end
	if pool.Head > 0 and pool.Head >= #pool.Queue then
		table.clear(pool.Queue)
		pool.Head = 0
	end
	table.clear(pool.Parts)
	table.clear(pool.Frames)
	advance(pool, pool.Shards, dt)
	advance(pool, pool.Chunks, dt)
	for _, puff in pool.Puffs.Items do
		if not puff.Busy then
			continue
		end
		puff.Age += dt
		local age = math.max(0, puff.Age)
		if age > 3.3 then
			puff.Busy = false
			puff.Part.Transparency = 1
			continue
		end
		local radius = (0.3 + math.sqrt(age) * 0.7) * puff.Width
		local direction = Vector3.new(math.cos(puff.Angle), 0, math.sin(puff.Angle))
		puff.Part.Size = Vector3.new(radius, 0.40 * radius, radius)
		puff.Part.Transparency = 1 - math.min(age * 2, 0.54) * math.clamp(1 - (age - 1) / 2.3, 0, 1)
		table.insert(pool.Parts, puff.Part)
		table.insert(
			pool.Frames,
			CFrame.new(puff.Origin + direction * radius * 0.63 + Vector3.yAxis * radius * 0.12)
		)
	end
	if #pool.Parts > 0 then
		workspace:BulkMoveTo(pool.Parts, pool.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Collapse.Destroy(pool: Pool)
	pool.Root:Destroy()
end

return Collapse
