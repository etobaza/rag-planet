--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Images = require(ReplicatedStorage.Assets.Images)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Roads = require(ReplicatedStorage.World.Roads)
local Structure = require(ReplicatedStorage.World.Structure)
local Catalog = require(script.Parent.Kit.Catalog)
local Dress = require(script.Parent.Kit.Dress)
local Recipes = require(script.Parent.Kit.Recipes)
local Sheath = require(script.Parent.Kit.Sheath)
local Street = require(script.Parent.Kit.Street)
local Foundry = require(script.Parent.Foundry)
local Blasts = require(script.Parent.Blasts)
local Downed = require(script.Parent.Downed)
local Pace = require(script.Parent.Pace)
local Lots = require(script.Parent.Lots)
local Wrecks = require(script.Parent.Wrecks)

type Site = {
	Key: number,
	East: number,
	South: number,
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
	Room: { number },
	Heap: { number },
	ScarMask: buffer?,
	ScarAlive: number,
}
type Anchor = { Origin: CFrame, Colors: { [string]: Color3 }, Masonry: Enum.Material }
type Block = Anchor & { Names: { string }, Spots: { number } }
type Flight = {
	Part: MeshPart,
	Turn: CFrame,
	Position: Vector3,
	Velocity: Vector3,
	Axis: Vector3,
	Rate: number,
	Angle: number,
	Floor: number,
	Half: number,
	Probed: boolean,
	Age: number,
	Rest: number,
}
type Lamp = { Node: Roads.Node, Axis: number, Lit: number, On: boolean? }

export type State = {
	Kit: Foundry.Kit,
	Roads: Roads.Map,
	Lamps: { [number]: Lamp },
	Beat: number,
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
	Due: { [number]: boolean },
	Reach: number,
	Moves: number,
	Total: number,
	Cap: number,
	Sites: { [number]: Site },
	Blocks: { [number]: Block },
	Stored: number,
	Vents: { Vector3 },
	Steam: { Attachment },
	Generation: number,
	Mark: number,
	Patches: number,
	Radius: number,
	Budget: number,
	Count: number,
	Clones: number,
	Clock: number,
	Dirty: boolean,
	Settled: boolean,
	Starved: boolean,
	Shifted: boolean,
	Pass: thread?,
	Deadline: number,
	Credit: number,
	Spare: number,
	MoveRate: number,
	CloneRate: number,
	Eye: Vector3,
	Revision: number,
	Ready: number,
	Moved: { BasePart },
	Frames: { CFrame },
	Flying: { Flight },
	Probe: RaycastParams?,
	Wet: ((x: number, z: number) -> boolean)?,
	BlastSite: number,
	BlastAt: Vector3,
	Wave: { [number]: Vector3 },
}
local Dressing = {}
local s = Planet.SurfaceScale
local cell = Planet.Cell
local lamps = table.freeze({ Wall = Roads.Stop, Trim = Roads.Slow, Glass = Roads.Go })
local glow = table.freeze({
	[Roads.Go] = Color3.fromRGB(70, 235, 120),
	[Roads.Slow] = Color3.fromRGB(255, 184, 48),
	[Roads.Stop] = Color3.fromRGB(255, 70, 48),
})
local dull = table.freeze({
	[Roads.Go] = Color3.fromRGB(24, 56, 34),
	[Roads.Slow] = Color3.fromRGB(70, 52, 20),
	[Roads.Stop] = Color3.fromRGB(72, 26, 20),
})
local limit = Planet.CityRadius
local placements = 262144
local scarKeys = 150000
local floorKeys = 175000
local heapKeys = 185000
local streetKeys = 200000
local footprints: { [string]: Vector3 } = {}
for _, module in Catalog do
	footprints[module.Name] = Vector3.new(module.Size[1] / 2, 0, module.Size[3] / 2) * Planet.SurfaceScale
end
local stored = 96
local neutral: { [string]: Color3 } = {
	Wall = Color3.fromRGB(150, 150, 150),
	Trim = Color3.fromRGB(200, 200, 196),
	Glass = Color3.fromRGB(60, 80, 96),
	Metal = Color3.fromRGB(60, 62, 66),
	Dark = Color3.fromRGB(28, 28, 30),
}
local gravity, bounce, rested, sinking, flights = 370, 0.32, 3.5, 0.9, 64
local probeBudget = 6
local unlimited = 1e9
local patchCells = 3
local around = { 0, 0, 0, 1, 1, 0, 0, -1, -1, 0, 1, 1, 1, -1, -1, 1, -1, -1 }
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

local function plume(holder: Instance): Attachment
	local nozzle = Instance.new("Attachment")
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Steam"
	ParticleTexture.Apply(steam, Images.Effects.DustPuffs)
	steam.Rate = 8
	steam.Lifetime = NumberRange.new(2.5, 4)
	steam.Speed = NumberRange.new(4, 7)
	steam.SpreadAngle = Vector2.new(14, 14)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.Acceleration = Vector3.new(2.5, 1.5, 1)
	steam.Drag = 0.6
	steam.Rotation = NumberRange.new(0, 360)
	steam.RotSpeed = NumberRange.new(-18, 18)
	steam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.4, 4.5),
		NumberSequenceKeypoint.new(1, 9),
	})
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.72),
		NumberSequenceKeypoint.new(0.6, 0.88),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Color = ColorSequence.new(Color3.fromRGB(244, 244, 242))
	steam.LightEmission = 0.15
	steam.LightInfluence = 0.8
	steam.Enabled = false
	steam.Parent = nozzle
	nozzle.Parent = holder
	return nozzle
end

function Dressing.Create(parent: Instance, kit: Foundry.Kit): State
	local root = Instance.new("Folder")
	root.Name = "Dressing"
	root.Parent = parent
	local holder = Instance.new("Part")
	holder.Name = "Vents"
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery = true, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(0, Planet.RenderHeight, 0)
	holder.Parent = root
	local steam: { Attachment } = {}
	for _ = 1, 4 do
		table.insert(steam, plume(holder))
	end
	return {
		Kit = kit,
		Roads = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, cell),
		Lamps = {},
		Beat = -1,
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
		Due = {},
		Reach = Planet.DressMinRadius,
		Moves = 0,
		Total = 0,
		Cap = 0,
		Sites = {},
		Blocks = {},
		Stored = 0,
		Vents = {},
		Steam = steam,
		Generation = 0,
		Mark = 0,
		Patches = 0,
		Radius = Planet.DressMinRadius,
		Budget = 0,
		Count = 0,
		Clones = 0,
		Clock = 1,
		Dirty = false,
		Settled = false,
		Starved = false,
		Shifted = false,
		Pass = nil,
		Deadline = 0,
		Credit = 0,
		Spare = 0,
		MoveRate = 0,
		CloneRate = 0,
		Eye = Vector3.zero,
		Revision = -1,
		Ready = 0,
		Moved = {},
		Frames = {},
		Flying = {},
		Probe = nil,
		Wet = nil,
		BlastSite = -1,
		BlastAt = Vector3.zero,
		Wave = {},
	}
end

local function tint(color: { number }): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

local function address(city: number, x: number, z: number): number
	return ((city - 1) * (2 * limit + 1) + x + limit) * (2 * limit + 1) + z + limit
end

local function survey(state: State, city: number, x: number, z: number): Site
	local id = address(city, x, z)
	local site = state.Sites[id]
	if site then
		return site
	end
	local seed = Planet.Cities[city].Seed
	local w, h, d, noise = Layout.Tower(x, z, seed, Planet.CityRadius, Planet.Cell)
	local shoulder = Layout.Shoulder(h, noise)
	local plan, east, south = Lots.Plan(city, x, z)
	local created: Site = {
		Key = id,
		East = east,
		South = south,
		W = w,
		H = h,
		D = d,
		Shoulder = shoulder,
		Plan = plan,
		Volumes = Dress.Volumes(w, h, d, shoulder, Layout.Crown),
		Origin = CFrame.new(east * s, Planet.RenderHeight, south * s),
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
		Room = Lots.Room(city, x, z),
		Heap = {},
		ScarMask = nil,
		ScarAlive = -1,
	}
	state.Sites[id] = created
	return created
end

local function shift(state: State, part: BasePart, frame: CFrame)
	state.Shifted = true
	table.insert(state.Moved, part)
	table.insert(state.Frames, frame)
end

local function flush(state: State)
	if #state.Moved > 0 then
		workspace:BulkMoveTo(state.Moved, state.Frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(state.Moved)
		table.clear(state.Frames)
	end
end

local function rest(state: State)
	flush(state)
	coroutine.yield()
end

local function detach(state: State, id: number): MeshPart
	local part = state.Active[id]
	local order = state.Order[state.Source[part]]
	local at, last = state.Place[id], order[#order]
	order[at] = last
	state.Place[last] = at
	order[#order] = nil
	state.Active[id], state.Stamp[id], state.Place[id] = nil, nil, nil
	state.Lamps[id] = nil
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
	while state.Spare < 1 do
		rest(state)
	end
	state.Spare -= 1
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
	site: Anchor,
	key: number,
	name: string,
	x: number,
	y: number,
	z: number,
	turn: number,
	stretch: number,
	sway: number?
)
	local pieces = state.Kit.Modules[name]
	if not pieces then
		return
	end
	if os.clock() >= state.Deadline then
		rest(state)
	end
	local frame: CFrame? = nil
	for slot, piece in pieces do
		local id = key * 8 + slot
		state.Count += 1
		local active = state.Active[id]
		if active then
			if state.Source[active] == piece.Proto then
				state.Stamp[id] = state.Mark
				continue
			end
			detach(state, id)
			state.Source[active] = nil
			active:Destroy()
			state.Total -= 1
		end
		if state.Count > state.Budget then
			continue
		end
		if state.Moves <= 0 then
			state.Starved = true
			continue
		end
		while state.Credit < 1 do
			rest(state)
		end
		local part = acquire(state, piece.Proto)
		if not part then
			state.Starved = true
			continue
		end
		state.Moves -= 1
		state.Credit -= 1
		local anchor = frame or site.Origin * CFrame.new(x * s, y * s, z * s) * turns[turn + 1]
		if not frame and sway and sway ~= 0 then
			local middle = footprints[name]
			anchor = anchor * CFrame.new(middle) * CFrame.Angles(0, sway, 0) * CFrame.new(-middle)
		end
		frame = anchor
		local size = (Vector3.new(piece.Extent.X * stretch, piece.Extent.Y, piece.Extent.Z) * s):Max(
			Vector3.one * 0.02
		)
		if part.Size ~= size then
			part.Size = size
		end
		part.Color = piece.Color or site.Colors[piece.Slot]
		if piece.Slot == "Wall" and not piece.Color and part.Material ~= site.Masonry then
			part.Material = site.Masonry
		end
		shift(
			state,
			part,
			anchor * CFrame.new(piece.Offset.X * stretch * s, piece.Offset.Y * s, piece.Offset.Z * s)
		)
		local order = state.Order[piece.Proto]
		table.insert(order, id)
		state.Active[id], state.Stamp[id], state.Place[id] = part, state.Mark, #order
		local lit = if name == "Signal" then lamps[piece.Slot] else nil
		if lit then
			local at, facing = anchor.Position, anchor.RightVector
			state.Lamps[id] = {
				Node = Roads.Node(state.Roads, at.X // (cell * s), at.Z // (cell * s)),
				Axis = if math.abs(facing.X) > math.abs(facing.Z) then 0 else 1,
				Lit = lit,
			}
			state.Beat = -1
		end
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
	local heap: { number } = {}
	Sheath.Heap({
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
		Room = site.Room,
	}, function(i, k, x0, z0, _x1, _z1, a, b, c, d)
		table.move({ i, k, x0, z0, math.max(math.min(a, b, c, d), 0) - 0.28 }, 1, 5, #heap + 1, heap)
	end)
	site.Scars, site.Floors, site.Heap, site.ScarMask, site.ScarAlive = list, floors, heap, mask, wreck.Alive
	return list
end

local function litter(state: State, site: Site, wreck: Wrecks.Wreck, eye: Vector3)
	local grid = wreck.Grid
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
	local heap = site.Heap
	for at = 1, #heap, 5 do
		local i, k, x, z, y = heap[at], heap[at + 1], heap[at + 2], heap[at + 3], heap[at + 4]
		if (x + 3 - eye.X) ^ 2 + (y - eye.Y) ^ 2 + (z + 3 - eye.Z) ^ 2 <= reach then
			local inner = i >= 0 and k >= 0 and i < grid.NX and k < grid.NZ
			local key = site.Key * placements + heapKeys + (i + 1) * 12 + k + 1
			local turn = (i * 3 + k * 5 + site.Plan.Seed) % 4
			local cx, cz = Dress.Turn(turn, 3, 3)
			place(state, site, key, if inner then "Rubble" else "Scree", x + 3 - cx, y, z + 3 - cz, turn, 1)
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

local function furnish(state: State, city: number, x: number, z: number, eye: Vector3)
	if math.abs(x) > limit or math.abs(z) > limit then
		return
	end
	local id = address(city, x, z)
	local block = state.Blocks[id]
	if not block then
		if state.Stored >= stored then
			table.clear(state.Blocks)
			state.Stored = 0
		end
		local names: { string }, spots: { number } = {}, {}
		local lot = Layout.Describe(x, z, Planet.Cities[city].Seed, limit, cell)
		Street.Visit(lot, function(name, px, py, pz, turn, sway)
			table.insert(names, name)
			table.move({ px, py, pz, turn, sway }, 1, 5, #spots + 1, spots)
		end)
		block = {
			Origin = CFrame.new(x * cell * s, Planet.RenderHeight, z * cell * s),
			Colors = neutral,
			Masonry = Enum.Material.Brick,
			Names = names,
			Spots = spots,
		}
		state.Blocks[id] = block
		state.Stored += 1
	end
	local ex, ey, ez = eye.X - x * cell, eye.Y, eye.Z - z * cell
	local reach = state.Reach ^ 2
	local spots = block.Spots
	for index, name in block.Names do
		local at = index * 5 - 4
		local px, py, pz = spots[at], spots[at + 1], spots[at + 2]
		if
			(px - ex) ^ 2 + (py - ey) ^ 2 + (pz - ez) ^ 2 <= reach
			and not Blasts.Hit(x * cell + px, z * cell + pz)
			and not Downed.Has(x, z, index)
		then
			local key = id * placements + streetKeys + index
			place(state, block, key, name, px, py, pz, spots[at + 3], 1, spots[at + 4])
			if name == "SteamStack" or (name == "Manhole" and index % 3 == 0) then
				local rise = if name == "SteamStack" then 1.5 else 0.1
				table.insert(
					state.Vents,
					block.Origin * Vector3.new((px + 0.4) * s, (py + rise) * s, (pz + 0.4) * s)
				)
			end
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
	local near = Vector3.new(eye.X - site.East, eye.Y, eye.Z - site.South)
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

local function hurl(state: State, part: MeshPart, velocity: Vector3, random: Random)
	local size = part.Size
	table.insert(state.Flying, {
		Part = part,
		Turn = part.CFrame.Rotation,
		Position = part.Position,
		Velocity = velocity,
		Axis = random:NextUnitVector(),
		Rate = random:NextNumber(1.5, 5),
		Angle = 0,
		Floor = Planet.RenderHeight + math.min(size.X, size.Y, size.Z) / 2,
		Half = math.min(size.X, size.Y, size.Z) / 2,
		Probed = false,
		Age = 0,
		Rest = 0,
	})
end

local function sweep(state: State)
	local room = state.Moves + 24
	for id, part in state.Active do
		local site = id // (placements * 8)
		if not state.Due[site] or state.Stamp[id] == state.Mark then
			continue
		end
		if room <= 0 then
			return
		end
		room -= 1
		detach(state, id)
		local origin = if state.BlastSite == site then state.BlastAt else state.Wave[site]
		if origin and #state.Flying < flights then
			local random = Random.new(id % 65536)
			local away = part.Position - origin
			hurl(
				state,
				part,
				(if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis) * random:NextNumber(30, 80)
					+ Vector3.yAxis * random:NextNumber(10, 45),
				random
			)
			continue
		end
		shift(state, part, parked)
		table.insert(state.Free[state.Source[part]], part)
	end
	for site in state.Due do
		state.Touched[site], state.Wave[site] = nil, nil
		if state.BlastSite == site then
			state.BlastSite = -1
		end
	end
end

function Dressing.Touch(state: State, city: number, x: number, z: number)
	state.Touched[address(city, x, z)] = true
	state.Dirty = true
end

function Dressing.Shock(state: State, city: number, east: number, south: number, radius: number, at: Vector3)
	for x = math.floor((east - radius) / cell + 0.5), math.floor((east + radius) / cell + 0.5) do
		for z = math.floor((south - radius) / cell + 0.5), math.floor((south + radius) / cell + 0.5) do
			if math.abs(x) <= limit and math.abs(z) <= limit then
				state.Wave[address(city, x, z)] = at
				Dressing.Touch(state, city, x, z)
			end
		end
	end
end

function Dressing.Blast(state: State, city: number, x: number, z: number, at: Vector3)
	state.BlastSite = address(city, x, z)
	state.BlastAt = at
	Dressing.Touch(state, city, x, z)
end

local function pass(
	state: State,
	city: number,
	eye: Vector3,
	registry: Wrecks.Registry,
	fast: boolean,
	radius: number
)
	if eye.Y < Planet.DressCeiling then
		local x, z = math.round(eye.X / cell), math.round(eye.Z / cell)
		local reach = state.Reach
		for _, span in { math.min(reach, Planet.DressNear), reach } do
			if span == reach then
				state.Count = 0
				table.clear(state.Vents)
			end
			state.Reach = span
			for dz = -1, 1 do
				for dx = -1, 1 do
					furnish(state, city, x + dx, z + dz, eye)
				end
			end
			for dz = -1, 1 do
				for dx = -1, 1 do
					dress(state, city, x + dx, z + dz, eye, registry)
				end
			end
			if span == reach then
				break
			end
		end
	end
	flush(state)
	if not fast then
		if state.Count > state.Budget or state.Starved then
			state.Radius = math.max(Planet.DressMinRadius, radius * 0.95)
		elseif state.Count < state.Budget * 0.8 then
			state.Radius = math.min(Planet.DressRadius, radius * 1.06)
		end
	end
	local origin = Vector3.new(eye.X * s, Planet.RenderHeight + eye.Y * s, eye.Z * s)
	table.sort(state.Vents, function(a, b)
		return (a - origin).Magnitude < (b - origin).Magnitude
	end)
	for index, nozzle in state.Steam do
		local live = index <= #state.Vents
		local emitter = nozzle:FindFirstChildOfClass("ParticleEmitter")
		if live then
			nozzle.WorldPosition = state.Vents[index]
		end
		if emitter then
			emitter.Enabled = live
		end
	end
	state.Settled = not state.Shifted and not state.Starved and (fast or state.Radius == radius)
end

local function begin(
	state: State,
	city: number,
	eye: Vector3,
	speed: number,
	registry: Wrecks.Registry,
	revision: number
): thread?
	if state.Clock < 0.1 then
		return nil
	end
	local changed = revision ~= state.Revision or state.Ready ~= state.Kit.Ready
	if state.Settled and not changed and (eye - state.Eye).Magnitude < 1.5 then
		return nil
	end
	local tier = Pace.Tier()
	local fast = speed > Planet.DressSpeed
	local radius = state.Radius
	state.Clock, state.Starved, state.Shifted = 0, false, false
	state.Eye, state.Revision, state.Ready = eye, revision, state.Kit.Ready
	state.Generation += 1
	state.Mark = state.Generation
	state.Budget = math.floor(Planet.DressBudgets[tier] * Pace.Scale)
	state.Cap = math.ceil(Planet.DressBudgets[tier] * 1.2)
	state.Count, state.Clones = 0, Planet.DressClones[tier]
	state.Moves = if fast then Planet.DressMoves[tier] // 4 else Planet.DressMoves[tier]
	state.MoveRate, state.CloneRate = state.Moves * 10, state.Clones * 10
	state.Reach = if fast then Planet.DressMinRadius else radius
	table.clear(state.Vents)
	return coroutine.create(function()
		pass(state, city, eye, registry, fast, radius)
	end)
end

local function redress(
	state: State,
	city: number,
	cells: { number },
	eye: Vector3,
	speed: number,
	registry: Wrecks.Registry
)
	local running = state.Pass
	if running then
		coroutine.close(running)
		state.Pass = nil
		state.Generation -= 1
	end
	local tier = Pace.Tier()
	local fast = speed > Planet.DressSpeed
	state.Deadline, state.Credit, state.Spare = math.huge, unlimited, unlimited
	state.Count, state.Clones = 0, Planet.DressClones[tier]
	state.Moves = if fast then Planet.DressMoves[tier] // 4 else Planet.DressMoves[tier]
	state.Reach = if fast then Planet.DressMinRadius else state.Radius
	for at = 1, #cells, 2 do
		furnish(state, city, cells[at], cells[at + 1], eye)
		dress(state, city, cells[at], cells[at + 1], eye, registry)
	end
end

local function patch(state: State, city: number, eye: Vector3, speed: number, registry: Wrecks.Registry)
	local x, z = math.round(eye.X / cell), math.round(eye.Z / cell)
	local touched, due = state.Touched, state.Due
	local cells: { number } = {}
	table.clear(due)
	for id in touched do
		due[id] = true
	end
	for at = 1, #around, 2 do
		local cx, cz = x + around[at], z + around[at + 1]
		local id = address(city, cx, cz)
		if math.abs(cx) > limit or math.abs(cz) > limit or not touched[id] then
			continue
		elseif #cells < patchCells * 2 then
			table.insert(cells, cx)
			table.insert(cells, cz)
		else
			due[id] = nil
		end
	end
	state.Patches = state.Patches % 1000 + 1
	state.Mark = state.Generation + state.Patches / 1024
	if #cells > 0 and eye.Y < Planet.DressCeiling then
		redress(state, city, cells, eye, speed, registry)
	end
	sweep(state)
	flush(state)
	state.Dirty, state.Settled = next(touched) ~= nil, false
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
	if not state.Kit.Supported then
		return
	end
	local eye = Vector3.new(east, altitude, south)
	if state.Dirty then
		patch(state, city, eye, speed, registry)
	end
	local running = state.Pass or begin(state, city, eye, speed, registry, revision)
	if not running then
		return
	end
	state.Deadline = os.clock() + Pace.Slice(Planet.DressSlice)
	state.Credit = state.Credit % 1 + state.MoveRate * dt
	state.Spare = state.Spare % 1 + state.CloneRate * dt
	state.Pass = running
	local ok, problem = coroutine.resume(running)
	if not ok or coroutine.status(running) == "dead" then
		state.Pass = nil
	end
	if not ok then
		error(debug.traceback(running, tostring(problem)), 0)
	end
end

local function footing(state: State, position: Vector3, level: number, half: number): number
	local probe, wet = state.Probe, state.Wet
	local hit = if probe
		then workspace:Raycast(position, Vector3.new(0, level - half - 12 - position.Y, 0), probe)
		else nil
	if hit then
		return hit.Position.Y + half
	elseif wet and wet(position.X, position.Z) then
		return Planet.RenderHeight + Planet.SeaLevel * s + half
	end
	return level
end

function Dressing.Ground(state: State, probe: RaycastParams, wet: (x: number, z: number) -> boolean)
	state.Probe, state.Wet = probe, wet
end

function Dressing.Step(state: State, dt: number)
	local now = workspace:GetServerTimeNow()
	local beat = now * 2 // 1
	if beat ~= state.Beat then
		state.Beat = beat
		for id, lamp in state.Lamps do
			local on = Roads.Phase(lamp.Node, lamp.Axis, now) == lamp.Lit
			if on ~= lamp.On then
				lamp.On = on
				state.Active[id].Color = (if on then glow else dull)[lamp.Lit]
			end
		end
	end
	local flying = state.Flying
	if #flying == 0 then
		return
	end
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local probes = probeBudget
	for index = #flying, 1, -1 do
		local item = flying[index]
		item.Age += dt
		if item.Rest > 0 then
			item.Rest += dt
			if item.Rest < rested then
				continue
			end
			table.insert(parts, item.Part)
			if item.Rest > rested + sinking then
				table.insert(frames, parked)
				table.insert(state.Free[state.Source[item.Part]], item.Part)
				flying[index] = flying[#flying]
				table.remove(flying)
			else
				local sunk = (item.Rest - rested) / sinking * item.Part.Size.Magnitude
				table.insert(
					frames,
					CFrame.new(item.Position - Vector3.yAxis * sunk)
						* CFrame.fromAxisAngle(item.Axis, item.Angle)
						* item.Turn
				)
			end
			continue
		end
		local velocity = item.Velocity - Vector3.yAxis * gravity * dt
		local position = item.Position + velocity * dt
		if not item.Probed and probes > 0 and velocity.Y < 0 and position.Y < item.Floor + 60 then
			item.Probed = true
			probes -= 1
			item.Floor = footing(state, position, item.Floor, item.Half)
		end
		item.Angle += item.Rate * dt
		if position.Y <= item.Floor and velocity.Y < 0 then
			position = Vector3.new(position.X, item.Floor, position.Z)
			if velocity.Y > -40 or item.Age > 8 then
				velocity, item.Rest = Vector3.zero, dt
			else
				velocity = Vector3.new(velocity.X * 0.55, -velocity.Y * bounce, velocity.Z * 0.55)
				item.Rate *= 0.5
			end
		end
		item.Position, item.Velocity = position, velocity
		table.insert(parts, item.Part)
		table.insert(frames, CFrame.new(position) * CFrame.fromAxisAngle(item.Axis, item.Angle) * item.Turn)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Dressing.Take(state: State, city: number, x: number, z: number, index: number): { MeshPart }
	local key = address(city, x, z) * placements + streetKeys + index
	local taken: { MeshPart } = {}
	for slot = 1, 7 do
		if state.Active[key * 8 + slot] then
			table.insert(taken, detach(state, key * 8 + slot))
		end
	end
	return taken
end

function Dressing.Give(state: State, parts: { MeshPart })
	for _, part in parts do
		local proto = state.Source[part]
		if proto then
			table.insert(state.Free[proto], part)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, table.create(#parts, parked), Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Dressing.Fling(state: State, parts: { MeshPart }, velocity: Vector3, seed: number)
	local random = Random.new(seed)
	local kept: { MeshPart } = {}
	for _, part in parts do
		if #state.Flying < flights and state.Source[part] then
			hurl(state, part, velocity + random:NextUnitVector() * velocity.Magnitude * 0.15, random)
		else
			table.insert(kept, part)
		end
	end
	Dressing.Give(state, kept)
end

function Dressing.Spots(state: State, city: number, x: number, z: number): ({ string }?, { number }?)
	local block = state.Blocks[address(city, x, z)]
	if block then
		return block.Names, block.Spots
	end
	return nil, nil
end

function Dressing.Refresh(state: State)
	state.Settled = false
end

function Dressing.Destroy(state: State)
	state.Root:Destroy()
end

return Dressing
