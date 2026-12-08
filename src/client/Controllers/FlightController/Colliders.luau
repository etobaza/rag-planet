--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Works = require(ReplicatedStorage.World.Works)
local Pace = require(script.Parent.Pace)
local Wrecks = require(script.Parent.Wrecks)
local Blasts = require(script.Parent.Blasts)
local Downed = require(script.Parent.Downed)
local Solids = require(script.Parent.Solids)
local Footing = require(script.Parent.Kit.Footing)

type Block = {
	Lot: Layout.Site,
	Parts: { [string]: { Part } },
	Stale: { [string]: boolean },
	Names: { string },
	Spots: { number },
	Origin: CFrame,
	Slabs: { number }?,
	Mask: buffer?,
	Alive: number,
	Sign: string,
}
type Fill = { Block: Block, Kind: string, Sizes: { Vector3 }, Frames: { CFrame }, Parts: { Part } }
export type State = {
	Root: Folder,
	Idle: { Part },
	Spent: { Part },
	Fill: Fill?,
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
local batch = 16
local sink = 1.5
local kinds = { "Ground", "Tower", "Works" }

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

local function spend(state: State, list: { Part })
	table.move(list, 1, #list, #state.Spent + 1, state.Spent)
end

local function retire(state: State)
	for _ = 1, math.min(batch, #state.Spent) do
		local part = table.remove(state.Spent) :: Part
		part.CanCollide = false
		table.insert(state.Idle, part)
	end
end

local function sign(lot: Layout.Site, city: number, wrecks: Wrecks.Registry): string
	local marks: { string } = {}
	for _, site in Works.Covering(Planet.Cities[city].Seed, limit, lot.X, lot.Z) do
		local wreck = Wrecks.Standing(wrecks, city, site.X, site.Z)
		table.insert(marks, if wreck then tostring(wreck.Alive) else "-")
	end
	return table.concat(marks, ",")
end

local function survey(city: number, x: number, z: number): Block
	local lot = Layout.Describe(x, z, Planet.Cities[city].Seed, limit, cell)
	local block: Block = {
		Lot = lot,
		Parts = {},
		Stale = { Ground = true, Tower = true, Works = true },
		Names = {},
		Spots = {},
		Origin = Solids.Origin(x, z),
		Slabs = nil,
		Mask = nil,
		Alive = -1,
		Sign = "",
	}
	Solids.Spots(lot, block.Names, block.Spots)
	return block
end

local function gather(block: Block, kind: string, city: number, wrecks: Wrecks.Registry): Fill
	local lot, origin = block.Lot, block.Origin
	local sizes: { Vector3 }, frames: { CFrame } = {}, {}
	local function emit(size: Vector3, frame: CFrame)
		table.insert(sizes, size)
		table.insert(frames, frame)
	end
	block.Stale[kind] = false
	if kind == "Ground" then
		local slabs = Solids.Slabs(lot)
		block.Slabs = slabs
		Solids.Lay(slabs, origin, emit)
	elseif kind == "Tower" then
		local wreck = Wrecks.Standing(wrecks, city, lot.X, lot.Z)
		block.Mask, block.Alive = if wreck then wreck.Mask else nil, if wreck then wreck.Alive else -1
		Solids.Tower(lot, city, origin, wreck, emit)
	else
		block.Sign = sign(lot, city, wrecks)
		Solids.Works(lot, city, origin, function(x, z)
			return Wrecks.Standing(wrecks, city, x, z)
		end, emit)
	end
	return { Block = block, Kind = kind, Sizes = sizes, Frames = frames, Parts = {} }
end

local function lay(state: State, fill: Fill, count: number)
	local parts, sizes, frames = fill.Parts, fill.Sizes, fill.Frames
	local last = math.min(#sizes, #parts + count)
	for index = #parts + 1, last do
		take(state, parts, sizes[index], frames[index])
	end
	if last < #sizes then
		return
	end
	local old = fill.Block.Parts[fill.Kind]
	if old then
		spend(state, old)
	end
	fill.Block.Parts[fill.Kind] = parts
	if state.Fill == fill then
		state.Fill = nil
	end
end

local function built(block: Block): boolean
	local parts = block.Parts
	return parts.Ground ~= nil and parts.Tower ~= nil and parts.Works ~= nil
end

local function finish(state: State, block: Block, city: number, wrecks: Wrecks.Registry)
	if built(block) then
		return
	end
	local fill = state.Fill
	if fill and fill.Block == block then
		lay(state, fill, #fill.Sizes)
	end
	for _, kind in kinds do
		if not block.Parts[kind] then
			local rest = gather(block, kind, city, wrecks)
			lay(state, rest, #rest.Sizes)
		end
	end
end

local function forget(state: State, block: Block)
	for _, list in block.Parts do
		spend(state, list)
	end
	local fill = state.Fill
	if fill and fill.Block == block then
		spend(state, fill.Parts)
		state.Fill = nil
	end
end

local function inspect(state: State, city: number, wrecks: Wrecks.Registry)
	for _, block in state.Blocks do
		local lot = block.Lot
		local wreck = Wrecks.Standing(wrecks, city, lot.X, lot.Z)
		local mask, alive = if wreck then wreck.Mask else nil, if wreck then wreck.Alive else -1
		local stale = block.Stale
		stale.Tower = stale.Tower or mask ~= block.Mask or alive ~= block.Alive
		stale.Works = stale.Works or sign(lot, city, wrecks) ~= block.Sign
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
		Spent = {},
		Fill = nil,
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
				forget(state, block)
				state.Blocks[id] = nil
			end
		end
	end
	if math.abs(x) <= limit and math.abs(z) <= limit then
		local home = (x + limit + 1) * 1024 + z + limit + 1
		local block = state.Blocks[home] or survey(city, x, z)
		state.Blocks[home] = block
		finish(state, block, city, wrecks)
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

local function due(block: Block): string?
	for _, kind in kinds do
		if block.Stale[kind] then
			return kind
		end
	end
	return nil
end

local function seek(state: State, city: number, wrecks: Wrecks.Registry): boolean
	local x, z = state.X, state.Z
	local nearest: Block?, wanted, gap = nil, "Ground", math.huge
	for bx = x - 1, x + 1 do
		for bz = z - 1, z + 1 do
			if math.abs(bx) > limit or math.abs(bz) > limit then
				continue
			end
			local id = (bx + limit + 1) * 1024 + bz + limit + 1
			local block = state.Blocks[id]
			if not block then
				state.Blocks[id] = survey(city, bx, bz)
				state.PropX = math.huge
				return true
			end
			local kind = due(block)
			local far = math.abs(bx - x) + math.abs(bz - z) + (if kind == "Ground" then 0 else 4)
			if kind and far < gap then
				nearest, wanted, gap = block, kind, far
			end
		end
	end
	if not nearest then
		return false
	end
	state.Fill = gather(nearest, wanted, city, wrecks)
	return true
end

function Colliders.Step(state: State, city: number, wrecks: Wrecks.Registry)
	if state.Fallen ~= Downed.Revision then
		shed(state)
	end
	if state.X == math.huge then
		return
	end
	local deadline = os.clock() + math.min(Planet.FootingSlice, Pace.Slice(Planet.FootingSlice))
	repeat
		local fill = state.Fill
		if #state.Spent > 0 then
			retire(state)
		elseif fill then
			lay(state, fill, batch)
		elseif not seek(state, city, wrecks) then
			return
		end
	until os.clock() >= deadline
end

function Colliders.Clear(state: State)
	for _, block in state.Blocks do
		forget(state, block)
	end
	table.clear(state.Blocks)
	release(state, state.Spent)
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

function Colliders.Sunk(state: State, at: Vector3): number?
	local x, z = math.round(at.X / s / cell), math.round(at.Z / s / cell)
	local block = state.Blocks[(x + limit + 1) * 1024 + z + limit + 1]
	local slabs = block and block.Slabs
	if not block or not slabs or not block.Parts.Ground then
		return nil
	end
	local origin = block.Origin.Position
	local top, bottom = Footing.Floor(slabs, (at.X - origin.X) / s, (at.Z - origin.Z) / s, s)
	if top and bottom and at.Y < origin.Y + bottom - sink then
		return origin.Y + top
	end
	return nil
end

function Colliders.Covers(state: State, x: number, z: number): boolean
	local block = state.Blocks[(x + limit + 1) * 1024 + z + limit + 1]
	return block ~= nil and built(block)
end

return Colliders
