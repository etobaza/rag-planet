--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Structure = require(ReplicatedStorage.World.Structure)
local ImpactWire = require(ReplicatedStorage.World.ImpactWire)
local CityMesh = require(script.Parent.CityMesh)
local CityScene = require(script.Parent.CityScene)
local Collapse = require(script.Parent.Collapse)
local Dressing = require(script.Parent.Dressing)
local Wrecks = require(script.Parent.Wrecks)
local Recipes = require(script.Parent.Kit.Recipes)

type Scene = typeof(CityScene.Create(Instance.new("Folder"), nil :: any))
type Item = { City: number, Now: number, Effects: boolean, Change: ImpactWire.Change }
local Impact = {}
local s = Planet.SurfaceScale
local queue: { Item } = {}
local head = 0

local function landing(grid: Structure.Grid, mask: buffer, fallen: buffer): (number, number, number)
	local rest, low, high = 0, grid.NY, 0
	for k = 0, grid.NZ - 1 do
		for i = 0, grid.NX - 1 do
			local bottom, top, stand = -1, -1, 0
			for j = 0, grid.NY - 1 do
				if Structure.Live(grid, fallen, i, j, k) then
					bottom, top = if bottom < 0 then j else bottom, j
				elseif bottom < 0 and Structure.Live(grid, mask, i, j, k) then
					stand = j + 1
				end
			end
			if bottom >= 0 then
				rest, low, high = math.max(rest, stand), math.min(low, bottom), math.max(high, top + 1)
			end
		end
	end
	return rest * grid.SY, low * grid.SY, high * grid.SY
end

local function inside(grid: Structure.Grid, x: number, y: number, z: number): Vector3
	return Vector3.new(
		math.clamp(x, -grid.W / 2, grid.W / 2),
		math.clamp(y, 0, grid.H),
		math.clamp(z, -grid.D / 2, grid.D / 2)
	)
end

local function show(
	scene: Scene,
	debris: Collapse.Pool,
	dressing: Dressing.State,
	city: number,
	change: ImpactWire.Change,
	wreck: Wrecks.Wreck,
	fallen: buffer,
	before: number
)
	local x, z, grid = change.X, change.Z, wreck.Grid
	local origin = Vector3.new(x * Planet.Cell * s, Planet.RenderHeight, z * Planet.Cell * s)
	local wall = CityMesh.Wall(Recipes.Plan(x, z, Planet.Cities[city].Seed))
	local whole = wreck.Alive == 0 and before == grid.Count
	local dropped = Structure.Count(fallen)
	local blasted = before - wreck.Alive - dropped
	local shape = assert(change.Shape, "A hit needs a shape")
	if blasted > 0 and not whole then
		local from, to =
			inside(grid, shape[1], shape[2], shape[3]), inside(grid, shape[4], shape[5], shape[6])
		local shock = (to - from).Magnitude < 0.5
		if shock then
			local away = to - Vector3.new(shape[1], shape[2], shape[3])
			from = to - (if away.Magnitude > 0.5 then away.Unit else Vector3.yAxis) * 3
		end
		local at = origin + to * s
		Collapse.Burst(debris, origin + from * s, at, math.min(shape[7], grid.W) * s, blasted, wall, shock)
		Dressing.Blast(dressing, city, x, z, at)
	end
	if dropped == 0 and not whole then
		return
	end
	local rest, low, high = 0, 0, grid.H
	if not whole then
		rest, low, high = landing(grid, wreck.Mask, fallen)
	end
	Collapse.Fall(debris, {
		Origin = origin,
		Width = grid.W * s,
		Depth = grid.D * s,
		Low = low * s,
		High = high * s,
		Rest = rest * s,
		Whole = whole,
		Wall = wall,
		Carve = function(done)
			CityScene.Section(scene, city, x, z, if whole then nil else fallen, debris.Root, done)
		end,
		Fresh = function()
			return CityScene.Fresh(scene, city, x, z)
		end,
	})
end

local function apply(scene: Scene, debris: Collapse.Pool, dressing: Dressing.State, item: Item)
	local city, change = item.City, item.Change
	local x, z = change.X, change.Z
	local near = item.Effects and scene.City == city and (scene.X - x) ^ 2 + (scene.Z - z) ^ 2 < 36
	local standing = Wrecks.Standing(scene.Wrecks, city, x, z)
	local before = if standing and change.Kind == ImpactWire.Hit then standing.Alive else -1
	local wreck, fallen = Wrecks.Apply(scene.Wrecks, city, change, item.Now, near)
	CityScene.Damage(scene, city, x, z)
	Dressing.Touch(dressing, city, x, z)
	if wreck and fallen and wreck.Alive < (if before < 0 then wreck.Grid.Count else before) then
		show(
			scene,
			debris,
			dressing,
			city,
			change,
			wreck,
			fallen,
			if before < 0 then wreck.Grid.Count else before
		)
	end
end

function Impact.Receive(city: number, now: number, bytes: buffer, effects: boolean)
	ImpactWire.Decode(bytes, function(change)
		table.insert(queue, { City = city, Now = now, Effects = effects, Change = change })
	end)
end

function Impact.Forget(city: number)
	local kept: { Item } = {}
	for index = head + 1, #queue do
		if queue[index].City ~= city then
			table.insert(kept, queue[index])
		end
	end
	queue, head = kept, 0
end

function Impact.Step(scene: Scene, debris: Collapse.Pool, dressing: Dressing.State)
	if head >= #queue then
		return
	end
	local deadline = os.clock() + Planet.ImpactBudget
	repeat
		head += 1
		apply(scene, debris, dressing, queue[head])
	until head >= #queue or os.clock() >= deadline
	if head >= #queue then
		table.clear(queue)
		head = 0
	end
end

function Impact.Reset()
	table.clear(queue)
	head = 0
end

return Impact
