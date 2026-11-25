--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Works = require(ReplicatedStorage.World.Works)
local Catalog = require(script.Parent.Kit.Catalog)
local Footing = require(script.Parent.Kit.Footing)
local Street = require(script.Parent.Kit.Street)
local Wrecks = require(script.Parent.Wrecks)
local Blasts = require(script.Parent.Blasts)
local Lots = require(script.Parent.Lots)
local Sheath = require(script.Parent.Kit.Sheath)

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
local middles: { [string]: Vector3 } = {}
for _, module in Catalog do
	middles[module.Name] = Vector3.new(module.Size[1] / 2, 0, module.Size[3] / 2) * s
end
local turns = {
	CFrame.identity,
	CFrame.Angles(0, math.pi / 2, 0),
	CFrame.Angles(0, math.pi, 0),
	CFrame.Angles(0, -math.pi / 2, 0),
}
local scratch: { number } = {}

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

local function slab(
	state: State,
	list: { Part },
	origin: CFrame,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	top: number,
	deep: number
)
	take(
		state,
		list,
		Vector3.new((x1 - x0) * s, deep, (z1 - z0) * s),
		origin * CFrame.new((x0 + x1) / 2 * s, top * s - deep / 2, (z0 + z1) / 2 * s)
	)
end

local function tower(state: State, block: Block, lot: Layout.Site, city: number, wrecks: Wrecks.Registry)
	release(state, block.Tower)
	local plot = lot.Tower
	if not plot then
		return
	end
	local wreck = Wrecks.Standing(wrecks, city, lot.X, lot.Z)
	local grid = if wreck then wreck.Grid else Wrecks.Grid(city, lot.X, lot.Z)
	local middle = block.Origin * CFrame.new((plot[1] + plot[2]) / 2 * s, 0, (plot[3] + plot[4]) / 2 * s)
	if not wreck then
		take(
			state,
			block.Tower,
			Vector3.new(grid.W, grid.H, grid.D) * s,
			middle * CFrame.new(0, grid.H / 2 * s, 0)
		)
		return
	end
	local dx, dy, dz = grid.W / grid.NX, grid.H / grid.NY, grid.D / grid.NZ
	local _, tall, _, noise = Layout.Tower(lot.X, lot.Z, lot.Seed, limit, cell)
	local mound = Sheath.Mound({
		Plan = Lots.Plan(city, lot.X, lot.Z),
		W = grid.W,
		H = grid.H,
		D = grid.D,
		Shoulder = Layout.Shoulder(tall, noise),
		Crown = Layout.Crown,
		NX = grid.NX,
		NY = grid.NY,
		NZ = grid.NZ,
		Alive = function(i, j, k)
			return Structure.Live(grid, wreck.Mask, i, j, k)
		end,
	})
	for k = -1, if mound then grid.NZ else -2 do
		for i = -1, grid.NX do
			local inner = i >= 0 and k >= 0 and i < grid.NX and k < grid.NZ
			local heap = if mound
				then math.min(mound(i, k), mound(i, k + 1), mound(i + 1, k + 1), mound(i + 1, k))
				else 0
			if heap > 0.3 and not (inner and Structure.Live(grid, wreck.Mask, i, 0, k)) then
				take(
					state,
					block.Tower,
					Vector3.new(dx, heap, dz) * s,
					middle
						* CFrame.new(
							((i + 0.5) * dx - grid.W / 2) * s,
							heap / 2 * s,
							((k + 0.5) * dz - grid.D / 2) * s
						)
				)
			end
		end
	end
	for index = 0, Structure.Boxes(grid, wreck.Mask, scratch) - 1 do
		local at = index * 6
		local i0, i1, j0, j1, k0, k1 =
			scratch[at + 1],
			scratch[at + 2],
			scratch[at + 3],
			scratch[at + 4],
			scratch[at + 5],
			scratch[at + 6]
		take(
			state,
			block.Tower,
			Vector3.new((i1 - i0) * dx, (j1 - j0) * dy, (k1 - k0) * dz) * s,
			middle
				* CFrame.new(
					((i0 + i1) / 2 * dx - grid.W / 2) * s,
					(j0 + j1) / 2 * dy * s,
					((k0 + k1) / 2 * dz - grid.D / 2) * s
				)
		)
	end
end

local function rubble(state: State, block: Block, lot: Layout.Site, city: number, wrecks: Wrecks.Registry)
	for _, site in Works.Covering(Planet.Cities[city].Seed, limit, lot.X, lot.Z) do
		local wreck = Wrecks.Standing(wrecks, city, site.X, site.Z)
		if not wreck or site.Kind ~= Works.Landmark then
			continue
		end
		local shift = Vector3.new(site.X - lot.X, 0, site.Z - lot.Z) * cell
		for piece = 1, site.Count do
			local x0, z0, x1, z1, y0, y1, support = Works.Box(site, piece)
			local mx, mz = shift.X + (x0 + x1) / 2, shift.Z + (z0 + z1) / 2
			local inside = math.abs(mx) <= cell / 2 and math.abs(mz) <= cell / 2
			if support < 0 or y0 > 1 or not inside or Works.Live(site, wreck.Mask, piece) then
				continue
			end
			local high = math.clamp((y1 - y0) * 0.12, 0.6, 4)
			take(
				state,
				block.Works,
				Vector3.new((x1 - x0) * 0.55, high, (z1 - z0) * 0.55) * s,
				block.Origin * CFrame.new(mx * s, high / 2 * s, mz * s)
			)
		end
	end
end

local function works(state: State, block: Block, lot: Layout.Site, city: number, wrecks: Wrecks.Registry)
	release(state, block.Works)
	local seed = Planet.Cities[city].Seed
	local blocks = Footing.Blocks(lot)
	for at = 1, #blocks, 10 do
		local piece = blocks[at + 8]
		if piece > 0 then
			local ax, az = Works.Anchor(lot.X, lot.Z, blocks[at + 9])
			local site = Works.Find(seed, limit, ax, az)
			if site and not Wrecks.Alive(wrecks, city, site, piece) then
				continue
			end
		end
		local a = Vector3.new(blocks[at], blocks[at + 1], blocks[at + 2]) * s
		local b = Vector3.new(blocks[at + 3], blocks[at + 4], blocks[at + 5]) * s
		local thick = blocks[at + 7] * s
		local middle = (a + b) / 2
		take(
			state,
			block.Works,
			Vector3.new(blocks[at + 6] * s, thick, (b - a).Magnitude),
			block.Origin * CFrame.lookAt(middle, b, Vector3.yAxis) * CFrame.new(0, -thick / 2, 0)
		)
	end
	rubble(state, block, lot, city, wrecks)
end

local function build(state: State, city: number, x: number, z: number, wrecks: Wrecks.Registry): Block
	local lot = Layout.Describe(x, z, Planet.Cities[city].Seed, limit, cell)
	local block: Block = {
		Ground = {},
		Tower = {},
		Works = {},
		Names = {},
		Spots = {},
		Origin = CFrame.new(x * cell * s, base, z * cell * s),
	}
	local rects = Footing.Slabs(lot)
	for at = 1, #rects, 6 do
		slab(
			state,
			block.Ground,
			block.Origin,
			rects[at],
			rects[at + 1],
			rects[at + 2],
			rects[at + 3],
			rects[at + 4],
			rects[at + 5]
		)
	end
	if lot.Kind ~= "Wild" then
		Street.Visit(lot, function(name, px, py, pz, turn, sway)
			table.insert(block.Names, name)
			table.move({ px, py, pz, turn, sway }, 1, 5, #block.Spots + 1, block.Spots)
		end)
	end
	tower(state, block, lot, city, wrecks)
	works(state, block, lot, city, wrecks)
	return block
end

local function furnish(state: State, east: number, south: number)
	release(state, state.Props)
	state.PropX, state.PropZ = east, south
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
			local anchor = block.Origin
				* CFrame.new(spots[at] * s, spots[at + 1] * s, spots[at + 2] * s)
				* turns[spots[at + 3] + 1]
			local middle = middles[name]
			if spots[at + 4] ~= 0 and middle then
				anchor = anchor
					* CFrame.new(middle)
					* CFrame.Angles(0, spots[at + 4], 0)
					* CFrame.new(-middle)
			end
			local solids = Street.Solids(name)
			for solid = 1, #solids, 6 do
				local low = Vector3.new(solids[solid], solids[solid + 1], solids[solid + 2])
				local high = Vector3.new(solids[solid + 3], solids[solid + 4], solids[solid + 5])
				take(
					state,
					state.Props,
					((high - low) * s):Max(Vector3.one * 0.3),
					anchor * CFrame.new((low + high) / 2 * s)
				)
			end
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
