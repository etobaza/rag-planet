--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Wrecks = require(script.Parent.Wrecks)
local Blasts = require(script.Parent.Blasts)
local Solids = require(script.Parent.Solids)

type Block = {
	Ground: { Part },
	Tower: { Part },
	Works: { Part },
	Names: { string },
	Spots: { number },
	Origin: CFrame,
}
export type State = {
	Root: Folder,
	Idle: { Part },
	Blocks: { [number]: Block },
	Props: { Part },
	Plate: Part,
	X: number,
	Z: number,
	PropX: number,
	PropZ: number,
	Revision: number,
	Blast: number,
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

local function tower(state: State, block: Block, lot: Layout.Site, city: number, wrecks: Wrecks.Registry)
	release(state, block.Tower)
	Solids.Tower(lot, city, block.Origin, Wrecks.Standing(wrecks, city, lot.X, lot.Z), function(size, frame)
		take(state, block.Tower, size, frame)
	end)
end

local function works(state: State, block: Block, lot: Layout.Site, city: number, wrecks: Wrecks.Registry)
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
		Ground = {},
		Tower = {},
		Works = {},
		Names = {},
		Spots = {},
		Origin = Solids.Origin(x, z),
	}
	Solids.Ground(lot, block.Origin, function(size, frame)
		take(state, block.Ground, size, frame)
	end)
	Solids.Spots(lot, block.Names, block.Spots)
	tower(state, block, lot, city, wrecks)
	works(state, block, lot, city, wrecks)
	return block
end

local function furnish(state: State, east: number, south: number)
	release(state, state.Props)
	state.PropX, state.PropZ = east, south
	local function emit(size: Vector3, frame: CFrame)
		take(state, state.Props, size, frame)
	end
	for id, block in state.Blocks do
		local x, z = id // 1024 - limit - 1, id % 1024 - limit - 1
		local ex, ez = east - x * cell, south - z * cell
		local spots = block.Spots
		for index, name in block.Names do
			local at = index * 5 - 4
			local far = (spots[at] - ex) ^ 2 + (spots[at + 2] - ez) ^ 2 > reach * reach
			if far or Blasts.Hit(x * cell + spots[at], z * cell + spots[at + 2]) then
				continue
			end
			Solids.Furniture(Solids.Anchor(block.Origin, name, spots, at), name, emit)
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
		Plate = plate,
		X = math.huge,
		Z = math.huge,
		PropX = math.huge,
		PropZ = math.huge,
		Revision = -1,
		Blast = -1,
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
	for bx = x - 1, x + 1 do
		for bz = z - 1, z + 1 do
			if math.abs(bx) > limit or math.abs(bz) > limit then
				continue
			end
			local id = (bx + limit + 1) * 1024 + bz + limit + 1
			local block = state.Blocks[id]
			if not block then
				state.Blocks[id] = build(state, city, bx, bz, wrecks)
			elseif revision ~= state.Revision then
				local lot = Layout.Describe(bx, bz, Planet.Cities[city].Seed, limit, cell)
				tower(state, block, lot, city, wrecks)
				works(state, block, lot, city, wrecks)
			end
		end
	end
	state.Revision = revision
	local shaken = state.Blast ~= Blasts.Revision
	if moved or shaken or (east - state.PropX) ^ 2 + (south - state.PropZ) ^ 2 > 64 then
		state.Blast = Blasts.Revision
		furnish(state, east, south)
	end
end

function Colliders.Clear(state: State)
	for _, block in state.Blocks do
		release(state, block.Ground)
		release(state, block.Tower)
		release(state, block.Works)
	end
	table.clear(state.Blocks)
	release(state, state.Props)
	state.Plate.CanCollide = false
	state.X, state.Z, state.PropX, state.PropZ, state.Revision =
		math.huge, math.huge, math.huge, math.huge, -1
end

return Colliders
