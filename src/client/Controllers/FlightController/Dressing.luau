--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Dress = require(script.Parent.Kit.Dress)
local Recipes = require(script.Parent.Kit.Recipes)
local Sheath = require(script.Parent.Kit.Sheath)
local Foundry = require(script.Parent.Foundry)
local Pace = require(script.Parent.Pace)
local Wrecks = require(script.Parent.Wrecks)

type Site = {
	Key: number,
	W: number,
	H: number,
	D: number,
	Shoulder: number,
	Plan: Recipes.Plan,
	Volumes: { Dress.Volume },
	Origin: CFrame,
	Colors: { [string]: Color3 },
	Masonry: Enum.Material,
	Scars: { number },
	Floors: { number },
	Mound: ((a: number, b: number) -> number)?,
	ScarMask: buffer?,
	ScarAlive: number,
}
type Flight = { Part: MeshPart, Origin: CFrame, Velocity: Vector3, Axis: Vector3, Rate: number, Age: number }
export type State = {
	Kit: Foundry.Kit,
	Root: Folder,
	Free: { [MeshPart]: { MeshPart } },
	Source: { [MeshPart]: MeshPart },
	Active: { [number]: MeshPart },
	Stamp: { [number]: number },
	Order: { [MeshPart]: { number } },
	Place: { [number]: number },
	Cursor: { [MeshPart]: number },
	Victim: MeshPart?,
	Touched: { [number]: boolean },
	Reach: number,
	Moves: number,
	Total: number,
	Cap: number,
	Sites: { [number]: Site },
	Generation: number,
	Radius: number,
	Budget: number,
	Count: number,
	Clones: number,
	Clock: number,
	Dirty: boolean,
	Settled: boolean,
	Starved: boolean,
	Eye: Vector3,
	Revision: number,
	Ready: number,
	Moved: { BasePart },
	Frames: { CFrame },
	Flying: { Flight },
	BlastSite: number,
	BlastAt: Vector3,
}
local Dressing = {}
local s = Planet.SurfaceScale
local cell = Planet.Cell
local limit = Planet.CityRadius
local placements = 262144
local scarKeys = 150000
local floorKeys = 175000
local heapKeys = 185000
local gravity = 185
local parked = CFrame.new(0, -4000, 0)
local turns = {
	CFrame.identity,
	CFrame.Angles(0, math.pi / 2, 0),
	CFrame.Angles(0, math.pi, 0),
	CFrame.Angles(0, -math.pi / 2, 0),
}
local masonry: { [string]: Enum.Material } = {
	Brick = Enum.Material.Brick,
	Limestone = Enum.Material.Limestone,
}

function Dressing.Create(parent: Instance, kit: Foundry.Kit): State
	local root = Instance.new("Folder")
	root.Name = "Dressing"
	root.Parent = parent
	return {
		Kit = kit,
		Root = root,
		Free = {},
		Source = {},
		Active = {},
		Stamp = {},
		Order = {},
		Place = {},
		Cursor = {},
		Victim = nil,
		Touched = {},
		Reach = Planet.DressMinRadius,
		Moves = 0,
		Total = 0,
		Cap = 0,
		Sites = {},
		Generation = 0,
		Radius = Planet.DressMinRadius,
		Budget = 0,
		Count = 0,
		Clones = 0,
		Clock = 1,
		Dirty = false,
		Settled = false,
		Starved = false,
		Eye = Vector3.zero,
		Revision = -1,
		Ready = 0,
		Moved = {},
		Frames = {},
		Flying = {},
		BlastSite = -1,
		BlastAt = Vector3.zero,
	}
end

local function tint(color: { number }): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

local function survey(state: State, city: number, x: number, z: number): Site
	local id = ((city - 1) * (2 * limit + 1) + x + limit) * (2 * limit + 1) + z + limit
	local site = state.Sites[id]
	if site then
		return site
	end
	local seed = Planet.Cities[city].Seed
	local w, h, d, noise = Layout.Tower(x, z, seed)
	local shoulder = Layout.Shoulder(h, noise)
	local plan = Recipes.Plan(x, z, seed)
	local created: Site = {
		Key = id,
		W = w,
		H = h,
		D = d,
		Shoulder = shoulder,
		Plan = plan,
		Volumes = Dress.Volumes(w, h, d, shoulder, Layout.Crown),
		Origin = CFrame.new(x * cell * s, Planet.RenderHeight, z * cell * s),
		Colors = {
			Wall = tint(plan.Palette.Wall),
			Trim = tint(plan.Palette.Trim),
			Glass = tint(plan.Palette.Glass),
			Metal = tint(plan.Palette.Metal),
			Dark = tint(plan.Palette.Dark),
		},
		Masonry = masonry[plan.Palette.Masonry],
		Scars = {},
		Floors = {},
		Mound = nil,
		ScarMask = nil,
		ScarAlive = -1,
	}
	state.Sites[id] = created
	return created
end

local function detach(state: State, id: number): MeshPart
	local part = state.Active[id]
	local order = state.Order[state.Source[part]]
	local at, last = state.Place[id], order[#order]
	order[at] = last
	state.Place[last] = at
	order[#order] = nil
	state.Active[id], state.Stamp[id], state.Place[id] = nil, nil, nil
	return part
end

local function idle(state: State, proto: MeshPart, probes: number): MeshPart?
	local order = state.Order[proto]
	local count = #order
	local cursor = state.Cursor[proto] or 0
	for _ = 1, math.min(count, probes) do
		cursor = cursor % count + 1
		local id = order[cursor]
		if state.Stamp[id] < state.Generation - 1 then
			state.Cursor[proto] = cursor
			return detach(state, id)
		end
	end
	state.Cursor[proto] = cursor
	return nil
end

local function reclaim(state: State, keep: MeshPart): boolean
	local proto = state.Victim
	for _ = 1, 8 do
		proto = next(state.Order, proto)
		if not proto or proto == keep then
			continue
		end
		local part = table.remove(state.Free[proto]) or idle(state, proto, 6)
		if part then
			state.Source[part] = nil
			part:Destroy()
			state.Total -= 1
			state.Victim = proto
			return true
		end
	end
	state.Victim = proto
	return false
end

local function acquire(state: State, proto: MeshPart): MeshPart?
	local free = state.Free[proto]
	if not free then
		free = {}
		state.Free[proto], state.Order[proto] = free, {}
	end
	local part = table.remove(free) or idle(state, proto, 12)
	if part then
		return part
	end
	if state.Clones <= 0 or (state.Total >= state.Cap and not reclaim(state, proto)) then
		return nil
	end
	state.Clones -= 1
	state.Total += 1
	local clone = proto:Clone()
	clone.CFrame = parked
	clone.Parent = state.Root
	state.Source[clone] = proto
	return clone
end

local function place(
	state: State,
	site: Site,
	key: number,
	name: string,
	x: number,
	y: number,
	z: number,
	turn: number,
	stretch: number
)
	local pieces = state.Kit.Modules[name]
	if not pieces then
		return
	end
	local frame: CFrame? = nil
	for slot, piece in pieces do
		local id = key * 8 + slot
		state.Count += 1
		if state.Active[id] then
			state.Stamp[id] = state.Generation
			continue
		end
		if state.Count > state.Budget then
			continue
		end
		local part = if state.Moves > 0 then acquire(state, piece.Proto) else nil
		if not part then
			state.Starved = true
			continue
		end
		state.Moves -= 1
		local anchor = frame or site.Origin * CFrame.new(x * s, y * s, z * s) * turns[turn + 1]
		frame = anchor
		local size = (Vector3.new(piece.Extent.X * stretch, piece.Extent.Y, piece.Extent.Z) * s):Max(
			Vector3.one * 0.02
		)
		if part.Size ~= size then
			part.Size = size
		end
		part.Color = site.Colors[piece.Slot]
		if piece.Slot == "Wall" and part.Material ~= site.Masonry then
			part.Material = site.Masonry
		end
		table.insert(state.Moved, part)
		table.insert(
			state.Frames,
			anchor * CFrame.new(piece.Offset.X * stretch * s, piece.Offset.Y * s, piece.Offset.Z * s)
		)
		local order = state.Order[piece.Proto]
		table.insert(order, id)
		state.Active[id], state.Stamp[id], state.Place[id] = part, state.Generation, #order
	end
end

local function scars(site: Site, wreck: Wrecks.Wreck): { number }
	if site.ScarMask == wreck.Mask and site.ScarAlive == wreck.Alive then
		return site.Scars
	end
	local grid, mask = wreck.Grid, wreck.Mask
	local list: { number } = {}
	local floors: { number } = {}
	local split = site.Shoulder // grid.SY
	local function open(i: number, j: number, k: number, side: number, ni: number, nk: number)
		if
			ni >= 0
			and nk >= 0
			and ni < grid.NX
			and nk < grid.NZ
			and not Structure.Live(grid, mask, ni, j, nk)
		then
			table.move({ i, j, k, side }, 1, 4, #list + 1, list)
		end
	end
	for j = 0, grid.NY - 1 do
		for k = 0, grid.NZ - 1 do
			for i = 0, grid.NX - 1 do
				if Structure.Live(grid, mask, i, j, k) then
					open(i, j, k, 0, i, k + 1)
					open(i, j, k, 1, i + 1, k)
					open(i, j, k, 2, i, k - 1)
					open(i, j, k, 3, i - 1, k)
					if j + 1 < split and not Structure.Live(grid, mask, i, j + 1, k) then
						table.move({ i, j, k }, 1, 3, #floors + 1, floors)
					end
				end
			end
		end
	end
	site.Scars, site.Floors, site.ScarMask, site.ScarAlive = list, floors, mask, wreck.Alive
	site.Mound = Sheath.Mound({
		Plan = site.Plan,
		W = site.W,
		H = site.H,
		D = site.D,
		Shoulder = site.Shoulder,
		Crown = Layout.Crown,
		NX = grid.NX,
		NY = grid.NY,
		NZ = grid.NZ,
		Alive = function(i, j, k)
			return Structure.Live(grid, mask, i, j, k)
		end,
	})
	return list
end

local function litter(state: State, site: Site, wreck: Wrecks.Wreck, eye: Vector3)
	local grid, mask = wreck.Grid, wreck.Mask
	local reach = state.Reach ^ 2
	local floors = site.Floors
	for at = 1, #floors, 3 do
		local i, j, k = floors[at], floors[at + 1], floors[at + 2]
		local x, y, z = i * grid.SX - grid.W / 2, (j + 1) * grid.SY, k * grid.SZ - grid.D / 2
		if eye.Y > y - 1 and (x + 3 - eye.X) ^ 2 + (y - eye.Y) ^ 2 + (z + 3 - eye.Z) ^ 2 <= reach then
			local key = site.Key * placements + floorKeys + (i * grid.NZ + k) * grid.NY + j
			place(state, site, key, "Floor", x, y, z, 0, 1)
		end
	end
	local mound = site.Mound
	if not mound then
		return
	end
	for k = -1, grid.NZ do
		for i = -1, grid.NX do
			local inner = i >= 0 and k >= 0 and i < grid.NX and k < grid.NZ
			if inner and Structure.Live(grid, mask, i, 0, k) then
				continue
			end
			local x, z = i * grid.SX - grid.W / 2, k * grid.SZ - grid.D / 2
			local y =
				math.max(0.36, math.min(mound(i, k), mound(i, k + 1), mound(i + 1, k + 1), mound(i + 1, k)))
			if (x + 3 - eye.X) ^ 2 + (y - eye.Y) ^ 2 + (z + 3 - eye.Z) ^ 2 <= reach then
				local key = site.Key * placements + heapKeys + (i + 1) * 12 + k + 1
				local turn = (i * 3 + k * 5 + site.Plan.Seed) % 4
				local cx, cz = Dress.Turn(turn, 3, 3)
				place(
					state,
					site,
					key,
					if inner then "Rubble" else "Scree",
					x + 3 - cx,
					y,
					z + 3 - cz,
					turn,
					1
				)
			end
		end
	end
end

local function wounds(state: State, site: Site, wreck: Wrecks.Wreck, eye: Vector3)
	local grid = wreck.Grid
	local list = scars(site, wreck)
	local reach = state.Reach ^ 2
	for at = 1, #list, 4 do
		local i, j, k, side = list[at], list[at + 1], list[at + 2], list[at + 3]
		local scale = if j * grid.SY >= site.Shoulder then Layout.Crown else 1
		local x0, x1 = (i * grid.SX - grid.W / 2) * scale, ((i + 1) * grid.SX - grid.W / 2) * scale
		local z0, z1 = (k * grid.SZ - grid.D / 2) * scale, ((k + 1) * grid.SZ - grid.D / 2) * scale
		local y = j * grid.SY
		local ox = if side == 0 or side == 3 then x0 else x1
		local oz = if side < 2 then z1 else z0
		local out = if side == 0
			then eye.Z - z1
			elseif side == 1 then eye.X - x1
			elseif side == 2 then z0 - eye.Z
			else x0 - eye.X
		local far = ((x0 + x1) / 2 - eye.X) ^ 2 + (y + 3 - eye.Y) ^ 2 + ((z0 + z1) / 2 - eye.Z) ^ 2
		if out > 0 and far <= reach then
			local width = (if side % 2 == 0 then grid.SX else grid.SZ) * scale
			local key = site.Key * placements + scarKeys + ((i * grid.NZ + k) * grid.NY + j) * 4 + side
			local name = Recipes.Wound(site.Plan, i, k)
			place(state, site, key, name, ox, y, oz, side, width / Dress.Tile)
		end
	end
end

local function dress(
	state: State,
	city: number,
	x: number,
	z: number,
	eye: Vector3,
	registry: Wrecks.Registry
)
	if math.abs(x) > limit or math.abs(z) > limit then
		return
	end
	if Layout.Kind(x, z, Planet.Cities[city].Seed, limit) ~= "Tower" then
		return
	end
	local site = survey(state, city, x, z)
	local near = Vector3.new(eye.X - x * cell, eye.Y, eye.Z - z * cell)
	local gap = Vector3.new(
		math.max(0, math.abs(near.X) - site.W / 2),
		math.max(0, near.Y - site.H),
		math.max(0, math.abs(near.Z) - site.D / 2)
	)
	if gap.Magnitude > state.Reach then
		return
	end
	local wreck = Wrecks.Standing(registry, city, x, z)
	if wreck and wreck.Alive == 0 then
		scars(site, wreck)
		litter(state, site, wreck, near)
		return
	end
	local function alive(lx: number, ly: number, lz: number): boolean
		if not wreck then
			return true
		end
		local grid = wreck.Grid
		local scale = if ly >= site.Shoulder then Layout.Crown else 1
		return Structure.Live(
			grid,
			wreck.Mask,
			math.floor((lx / scale + grid.W / 2) / grid.SX),
			math.floor(ly / grid.SY),
			math.floor((lz / scale + grid.D / 2) / grid.SZ)
		)
	end
	Dress.Visit({
		Plan = site.Plan,
		Volumes = site.Volumes,
		EyeX = near.X,
		EyeY = near.Y,
		EyeZ = near.Z,
		Radius = state.Reach,
		Alive = alive,
		Visit = function(key, name, lx, ly, lz, turn, stretch)
			place(state, site, site.Key * placements + key, name, lx, ly, lz, turn, stretch)
		end,
	})
	if wreck then
		wounds(state, site, wreck, near)
		litter(state, site, wreck, near)
	end
end

local function sweep(state: State)
	local room = state.Moves + 24
	for id, part in state.Active do
		local site = id // (placements * 8)
		if not state.Touched[site] or state.Stamp[id] == state.Generation then
			continue
		end
		if room <= 0 then
			return
		end
		room -= 1
		detach(state, id)
		if state.BlastSite == site and #state.Flying < 64 then
			local random = Random.new(id % 65536)
			local away = part.Position - state.BlastAt
			table.insert(state.Flying, {
				Part = part,
				Origin = part.CFrame,
				Velocity = (if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis)
						* random:NextNumber(30, 80)
					+ Vector3.yAxis * random:NextNumber(10, 45),
				Axis = random:NextUnitVector(),
				Rate = random:NextNumber(1.5, 5),
				Age = 0,
			})
			continue
		end
		table.insert(state.Moved, part)
		table.insert(state.Frames, parked)
		table.insert(state.Free[state.Source[part]], part)
	end
	table.clear(state.Touched)
	state.BlastSite = -1
end

local function address(city: number, x: number, z: number): number
	return ((city - 1) * (2 * limit + 1) + x + limit) * (2 * limit + 1) + z + limit
end

function Dressing.Touch(state: State, city: number, x: number, z: number)
	state.Touched[address(city, x, z)] = true
	state.Dirty = true
end

function Dressing.Blast(state: State, city: number, x: number, z: number, at: Vector3)
	state.BlastSite = address(city, x, z)
	state.BlastAt = at
	Dressing.Touch(state, city, x, z)
end

function Dressing.Update(
	state: State,
	city: number,
	east: number,
	south: number,
	altitude: number,
	speed: number,
	registry: Wrecks.Registry,
	revision: number,
	dt: number
)
	state.Clock += dt
	if not state.Kit.Supported or (state.Clock < 0.1 and not state.Dirty) then
		return
	end
	local eye = Vector3.new(east, altitude, south)
	local changed = state.Dirty
		or next(state.Touched) ~= nil
		or revision ~= state.Revision
		or state.Ready ~= state.Kit.Ready
	if state.Settled and not changed and (eye - state.Eye).Magnitude < 1.5 then
		return
	end
	local tier = Pace.Tier()
	local fast = speed > Planet.DressSpeed
	local radius = state.Radius
	state.Clock, state.Dirty, state.Starved = 0, false, false
	state.Eye, state.Revision, state.Ready = eye, revision, state.Kit.Ready
	state.Generation += 1
	state.Budget = math.floor(Planet.DressBudgets[tier] * Pace.Scale)
	state.Cap = math.ceil(Planet.DressBudgets[tier] * 1.2)
	state.Count, state.Clones = 0, Planet.DressClones[tier]
	state.Moves = if fast then Planet.DressMoves[tier] // 4 else Planet.DressMoves[tier]
	state.Reach = if fast then Planet.DressMinRadius else radius
	table.clear(state.Moved)
	table.clear(state.Frames)
	if altitude < Planet.DressCeiling then
		local x, z = math.round(east / cell), math.round(south / cell)
		for dz = -1, 1 do
			for dx = -1, 1 do
				dress(state, city, x + dx, z + dz, eye, registry)
			end
		end
	end
	if next(state.Touched) then
		sweep(state)
	end
	if #state.Moved > 0 then
		workspace:BulkMoveTo(state.Moved, state.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if not fast then
		if state.Count > state.Budget or state.Starved then
			state.Radius = math.max(Planet.DressMinRadius, radius * 0.95)
		elseif state.Count < state.Budget * 0.8 then
			state.Radius = math.min(Planet.DressRadius, radius * 1.06)
		end
	end
	state.Settled = #state.Moved == 0 and not state.Starved and (fast or state.Radius == radius)
end

function Dressing.Step(state: State, dt: number)
	local flying = state.Flying
	if #flying == 0 then
		return
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for index = #flying, 1, -1 do
		local item = flying[index]
		item.Age += dt
		local t = item.Age
		table.insert(parts, item.Part)
		if t > 2.4 then
			table.insert(frames, parked)
			table.insert(state.Free[state.Source[item.Part]], item.Part)
			flying[index] = flying[#flying]
			table.remove(flying)
		else
			table.insert(
				frames,
				CFrame.new(item.Origin.Position + item.Velocity * t - Vector3.yAxis * gravity * t * t)
					* CFrame.fromAxisAngle(item.Axis, item.Rate * t)
					* item.Origin.Rotation
			)
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Dressing.Destroy(state: State)
	state.Root:Destroy()
end

return Dressing
