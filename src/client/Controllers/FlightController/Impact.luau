--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local ImpactWire = require(ReplicatedStorage.World.ImpactWire)
local CityScene = require(script.Parent.CityScene)
local Collapse = require(script.Parent.Collapse)
local Dressing = require(script.Parent.Dressing)
local Wrecks = require(script.Parent.Wrecks)

type Scene = typeof(CityScene.Create(Instance.new("Folder"), nil :: any))
type Item = { City: number, Now: number, Effects: boolean, Change: ImpactWire.Change }
local Impact = {}
local s = Planet.SurfaceScale
local queue: { Item } = {}
local head = 0

local function show(
	debris: Collapse.Pool,
	dressing: Dressing.State,
	city: number,
	change: ImpactWire.Change,
	wreck: Wrecks.Wreck,
	fallen: buffer,
	before: number
)
	local x, z, grid = change.X, change.Z, wreck.Grid
	if wreck.Alive == 0 and before == grid.Count then
		Collapse.Emit(debris, city, x, z)
		return
	end
	local dropped = Structure.Count(fallen)
	local blasted = before - wreck.Alive - dropped
	local shape = assert(change.Shape, "A hit needs a shape")
	if blasted > 0 then
		local center = Vector3.new(
			math.clamp((shape[1] + shape[4]) / 2, -grid.W / 2, grid.W / 2),
			math.clamp((shape[2] + shape[5]) / 2, 0, grid.H),
			math.clamp((shape[3] + shape[6]) / 2, -grid.D / 2, grid.D / 2)
		)
		local at = Vector3.new(x * Planet.Cell * s, Planet.RenderHeight, z * Planet.Cell * s) + center * s
		Collapse.Burst(debris, at, math.min(shape[7], grid.W) * s, math.clamp(blasted * 2, 6, 14))
		Dressing.Blast(dressing, city, x, z, at)
	end
	if dropped > 0 then
		local _, _, _, noise = Layout.Tower(x, z, Planet.Cities[city].Seed)
		Collapse.Fall(debris, city, x, z, grid, fallen, noise)
	end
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
		show(debris, dressing, city, change, wreck, fallen, if before < 0 then wreck.Grid.Count else before)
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
