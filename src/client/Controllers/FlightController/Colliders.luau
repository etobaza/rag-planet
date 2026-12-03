--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Works = require(ReplicatedStorage.World.Works)
local Wrecks = require(script.Parent.Wrecks)
local Blasts = require(script.Parent.Blasts)
local Downed = require(script.Parent.Downed)
local Solids = require(script.Parent.Solids)

type Block = {
	Lot: Layout.Site,
	Ground: { Part },
	Tower: { Part },
	Works: { Part },
	Names: { string },
	Spots: { number },
	Origin: CFrame,
	Mask: buffer?,
	Alive: number,
	Sign: string,
	StaleTower: boolean,
	StaleWorks: boolean,
}
export type State = {
	Root: Folder,
	Idle: { Part },
	Blocks: { [number]: Block },
	Props: { [number]: { Part } },
	Seen: { [number]: boolean },
	Plate: Part,
	X: number,
	Z: number,
	PropX: number,
	PropZ: number,
	Revision: number,
	Blast: number,
	Fallen: number,
}
local Colliders = {}
local s = Planet.SurfaceScale
local cell, limit = Planet.Cell, Planet.CityRadius
local base = Planet.RenderHeight
local reach = 34

local function fresh(state: State): Part
	local part = Instance.new("Part")
	part.Name = "Footing"
	part.Anchored, part.Transparency = true, 1
	part.CanTouch, part.CanQuery, part.CastShadow = false, false, false
	part.Parent = state.Root
	return part
end

local function take(state: State, list: { Part }, size: Vector3, frame: CFrame)
	local part: Part = table.remove(state.Idle) or fresh(state)
	part.Size, part.CFrame, part.CanCollide = size, frame, true
	table.insert(list, part)
end

local function release(state: State, list: { Part })
	for _, part in list do
		part.CanCollide = false
		table.insert(state.Idle, part)
	end
	table.clear(list)
end

local function sign(lot: Layout.Site, city: number, wrecks: Wrecks.Registry): string
	local marks: { string } = {}
	for _, site in Works.Covering(Planet.Cities[city].Seed, limit, lot.X, lot.Z) do
		local wreck = Wrecks.Standing(wrecks, city, site.X, site.Z)
		table.insert(marks, if wreck then tostring(wreck.Alive) else "-")
	end
	return table.concat(marks, ",")
end

local function tower(state: State, block: Block, city: number, wrecks: Wrecks.Registry)
	local lot = block.Lot
	local wreck = Wrecks.Standing(wrecks, city, lot.X, lot.Z)
	block.Mask, block.Alive, block.StaleTower =
		if wreck then wreck.Mask else nil, if wreck then wreck.Alive else -1, false
	release(state, block.Tower)
	Solids.Tower(lot, city, block.Origin, wreck, function(size, frame)
		take(state, block.Tower, size, frame)
	end)
end

local function works(state: State, block: Block, city: number, wrecks: Wrecks.Registry)
	local lot = block.Lot
	block.Sign, block.StaleWorks = sign(lot, city, wrecks), false
	release(state, block.Works)
	Solids.Works(lot, city, block.Origin, function(x, z)
		return Wrecks.Standing(wrecks, city, x, z)
	end, function(size, frame)
		take(state, block.Works, size, frame)
	end)
end

local function build(state: State, city: number, x: number, z: number, wrecks: Wrecks.Registry): Block
	local lot = Layout.Describe(x, z, Planet.Cities[city].Seed, limit, cell)
	local block: Block = {
		Lot = lot,
		Ground = {},
		Tower = {},
		Works = {},
		Names = {},
		Spots = {},
		Origin = Solids.Origin(x, z),
		Mask = nil,
		Alive = -1,
		Sign = "",
		StaleTower = false,
		StaleWorks = false,
	}
	Solids.Ground(lot, block.Origin, function(size, frame)
		take(state, block.Ground, size, frame)
	end)
	Solids.Spots(lot, block.Names, block.Spots)
	tower(state, block, city, wrecks)
	works(state, block, city, wrecks)
	return block
end

local function inspect(state: State, city: number, wrecks: Wrecks.Registry)
	for _, block in state.Blocks do
		local lot = block.Lot
		local wreck = Wrecks.Standing(wrecks, city, lot.X, lot.Z)
		local mask, alive = if wreck then wreck.Mask else nil, if wreck then wreck.Alive else -1
		block.StaleTower = block.StaleTower or mask ~= block.Mask or alive ~= block.Alive
		block.StaleWorks = block.StaleWorks or sign(lot, city, wrecks) ~= block.Sign
	end
end

local function furnish(state: State, east: number, south: number)
	state.PropX, state.PropZ = east, south
	local seen = state.Seen
	table.clear(seen)
	for id, block in state.Blocks do
		local x, z = id // 1024 - limit - 1, id % 1024 - limit - 1
		local ex, ez = east - x * cell, south - z * cell
		local spots = block.Spots
		for index, name in block.Names do
			local at = index * 5 - 4
			local far = (spots[at] - ex) ^ 2 + (spots[at + 2] - ez) ^ 2 > reach * reach
			if
				far
				or Blasts.Hit(x * cell + spots[at], z * cell + spots[at + 2])
				or Downed.Has(x, z, index)
			then
				continue
			end
			local key = id * 512 + index
			seen[key] = true
			if not state.Props[key] then
				local list: { Part } = {}
				state.Props[key] = list
				Solids.Furniture(Solids.Anchor(block.Origin, name, spots, at), name, function(size, frame)
					take(state, list, size, frame)
				end)
			end
		end
	end
	for key, list in state.Props do
		if not seen[key] then
			release(state, list)
			state.Props[key] = nil
		end
	end
end

function Colliders.Create(parent: Instance): State
	local root = Instance.new("Folder")
	root.Name = "Footing"
	root.Parent = parent
	local plate = Instance.new("Part")
	plate.Name = "Shelf"
	plate.Anchored, plate.Transparency, plate.CanCollide = true, 1, false
	plate.CanTouch, plate.CanQuery, plate.CastShadow = false, false, false
	plate.Size = Vector3.new(2048, 40, 2048)
	plate.Parent = root
	return {
		Root = root,
		Idle = {},
		Blocks = {},
		Props = {},
		Seen = {},
		Plate = plate,
		X = math.huge,
		Z = math.huge,
		PropX = math.huge,
		PropZ = math.huge,
		Revision = -1,
		Blast = -1,
		Fallen = -1,
	}
end

function Colliders.Update(
	state: State,
	city: number,
	east: number,
	south: number,
	wrecks: Wrecks.Registry,
	revision: number
)
	local plate = state.Plate
	local px, pz = math.round(east * s / 256) * 256, math.round(south * s / 256) * 256
	if not plate.CanCollide or plate.Position.X ~= px or plate.Position.Z ~= pz then
		plate.CFrame, plate.CanCollide = CFrame.new(px, base + Planet.Shelf * s - 20, pz), true
	end
	local x, z = math.round(east / cell), math.round(south / cell)
	local moved = x ~= state.X or z ~= state.Z
	if moved then
		state.X, state.Z = x, z
		for id, block in state.Blocks do
			local bx, bz = id // 1024 - limit - 1, id % 1024 - limit - 1
			if math.abs(bx - x) > 1 or math.abs(bz - z) > 1 then
				release(state, block.Ground)
				release(state, block.Tower)
				release(state, block.Works)
				state.Blocks[id] = nil
			end
		end
	end
	local home = (x + limit + 1) * 1024 + z + limit + 1
	if not state.Blocks[home] and math.abs(x) <= limit and math.abs(z) <= limit then
		state.Blocks[home] = build(state, city, x, z, wrecks)
	end
	if revision ~= state.Revision then
		state.Revision = revision
		inspect(state, city, wrecks)
	end
	local shaken = state.Blast ~= Blasts.Revision
	if moved or shaken or (east - state.PropX) ^ 2 + (south - state.PropZ) ^ 2 > 64 then
		state.Blast = Blasts.Revision
		furnish(state, east, south)
	end
end

local function shed(state: State)
	state.Fallen = Downed.Revision
	for key, list in state.Props do
		local id = key // 512
		if Downed.Has(id // 1024 - limit - 1, id % 1024 - limit - 1, key % 512) then
			release(state, list)
			state.Props[key] = nil
		end
	end
end

function Colliders.Step(state: State, city: number, wrecks: Wrecks.Registry)
	local x, z = state.X, state.Z
	if state.Fallen ~= Downed.Revision then
		shed(state)
	end
	if x == math.huge then
		return
	end
	local nearest: Block?, gap = nil, math.huge
	for bx = x - 1, x + 1 do
		for bz = z - 1, z + 1 do
			if math.abs(bx) > limit or math.abs(bz) > limit then
				continue
			end
			local id = (bx + limit + 1) * 1024 + bz + limit + 1
			local block = state.Blocks[id]
			if not block then
				state.Blocks[id] = build(state, city, bx, bz, wrecks)
				state.PropX = math.huge
				return
			end
			local far = math.abs(bx - x) + math.abs(bz - z)
			if (block.StaleTower or block.StaleWorks) and far < gap then
				nearest, gap = block, far
			end
		end
	end
	if nearest and nearest.StaleTower then
		tower(state, nearest, city, wrecks)
	elseif nearest then
		works(state, nearest, city, wrecks)
	end
end

function Colliders.Clear(state: State)
	for _, block in state.Blocks do
		release(state, block.Ground)
		release(state, block.Tower)
		release(state, block.Works)
	end
	table.clear(state.Blocks)
	for _, list in state.Props do
		release(state, list)
	end
	table.clear(state.Props)
	state.Plate.CanCollide = false
	state.X, state.Z, state.PropX, state.PropZ, state.Revision =
		math.huge, math.huge, math.huge, math.huge, -1
end

function Colliders.Drop(state: State, x: number, z: number, index: number)
	local key = ((x + limit + 1) * 1024 + z + limit + 1) * 512 + index
	local list = state.Props[key]
	if list then
		release(state, list)
		state.Props[key] = nil
	end
end

function Colliders.Spots(state: State, x: number, z: number): ({ string }?, { number }?)
	local block = state.Blocks[(x + limit + 1) * 1024 + z + limit + 1]
	if block then
		return block.Names, block.Spots
	end
	return nil, nil
end

function Colliders.Refresh(state: State)
	state.PropX = math.huge
end

function Colliders.Covers(state: State, x: number, z: number): boolean
	return state.Blocks[(x + limit + 1) * 1024 + z + limit + 1] ~= nil
end

return Colliders
