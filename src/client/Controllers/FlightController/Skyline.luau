--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Works = require(ReplicatedStorage.World.Works)
local Atlas = require(script.Parent.Atlas)
local CityMesh = require(script.Parent.CityMesh)
local Geometry = require(script.Parent.Geometry)
local Wrecks = require(script.Parent.Wrecks)
local Lots = require(script.Parent.Lots)
local Pace = require(script.Parent.Pace)
local Blasts = require(script.Parent.Blasts)
local Downed = require(script.Parent.Downed)
local Recipes = require(script.Parent.Kit.Recipes)
local Ground = require(script.Parent.Kit.Ground)
local Landmarks = require(script.Parent.Kit.Landmarks)
local Sheath = require(script.Parent.Kit.Sheath)

type Plot = {
	X: number,
	Z: number,
	East: number,
	South: number,
	W: number,
	H: number,
	D: number,
	N: number,
	Plan: Recipes.Plan,
	Wreck: Wrecks.Wreck?,
	Alive: number,
	Room: { number }?,
	Chunk: Chunk,
	Sheet: CityMesh.Sheet?,
	Ruin: CityMesh.Sheet?,
	Drawn: number,
	Revision: number,
	Parts: { Part }?,
}
type Section = {
	Key: string,
	Fallen: buffer?,
	Parent: Instance,
	Done: (part: MeshPart?) -> (),
	Site: Works.Site?,
}
type Stand = { Parts: { MeshPart }, Stamp: number, Want: number, Mark: number }
type Chunk = {
	X: number,
	Z: number,
	Origin: Vector3,
	Plots: { Plot }?,
	Far: MeshPart?,
	FarStamp: number,
	Near: { [number]: MeshPart },
	NearStamp: { [number]: number },
	Stamp: { [number]: number },
	Ruin: MeshPart?,
	RuinStamp: number,
	Ground: { MeshPart }?,
	Paving: { MeshPart },
	Paved: number,
	Sheets: { CityMesh.Sheet }?,
	Props: { Stand },
	PropStamp: number,
	PropWant: number,
	Damage: number,
	Wanted: boolean,
	Complete: boolean,
	Sites: { Works.Site },
	Works: { MeshPart },
	WorksStamp: number,
	Built: { MeshPart },
	BuiltStamp: number,
	Strain: number,
}
export type District = {
	Active: boolean,
	City: number,
	Shells: { [string]: Plot },
	Chunks: { Chunk },
	Parent: Folder,
	Atlas: Atlas.Atlas,
	Wrecks: Wrecks.Registry,
	Sections: { Section },
	Scrap: { MeshPart },
	Running: boolean,
	Rush: boolean,
	Close: boolean,
	Mender: thread?,
	Meshes: boolean,
	EyeX: number,
	EyeZ: number,
}
local Skyline = {}
local width = Planet.SkylineChunk
local cell = Planet.Cell
local scale = Planet.SurfaceScale
local ruinLayer = #Recipes.Palettes + 1
local patch = 2
local stands = math.ceil(width / patch)
local materials: { Enum.Material } = {}
for index, name in Ground.Materials do
	materials[index] = (Enum.Material :: any)[name]
end

local function mending(district: District): boolean
	local mender = district.Mender
	return mender ~= nil and coroutine.status(mender) ~= "dead"
end

local function rest(district: District)
	local mender = district.Mender == coroutine.running()
	while mending(district) and mender ~= (district.Close or not district.Rush) do
		task.wait()
	end
	Pace.Pause(Planet.SkylineBudget)
end

local function breathe(district: District)
	if Pace.Rush > 0 then
		rest(district)
	else
		task.wait()
	end
end

local function pace(district: District, rush: boolean, loading: boolean)
	district.Rush = rush or loading
	local full = Pace.Slice(Planet.SkylineFill)
	if loading then
		Pace.Rush = full
	elseif rush then
		Pace.Rush = math.min(full, Planet.SkylineFill)
	else
		Pace.Rush = if mending(district) then Planet.SkylineMend[Pace.Tier()] else 0
	end
end

local function survey(district: District, chunk: Chunk): { Plot }
	local seed = Planet.Cities[district.City].Seed
	local plots: { Plot } = {}
	for dz = 0, width - 1 do
		for dx = 0, width - 1 do
			local x, z = chunk.X - width / 2 + 0.5 + dx, chunk.Z - width / 2 + 0.5 + dz
			if Layout.Kind(x, z, seed, Planet.CityRadius) ~= "Tower" then
				continue
			end
			local w, h, d, n = Layout.Tower(x, z, seed, Planet.CityRadius, Planet.Cell)
			local wreck = Wrecks.Standing(district.Wrecks, district.City, x, z)
			local plan, east, south = Lots.Plan(district.City, x, z)
			local plot: Plot = {
				X = x,
				Z = z,
				East = east,
				South = south,
				W = w,
				H = h,
				D = d,
				N = n,
				Plan = plan,
				Wreck = wreck,
				Alive = if wreck then wreck.Alive else -1,
				Room = nil,
				Chunk = chunk,
				Sheet = nil,
				Ruin = nil,
				Drawn = -2,
				Revision = 0,
				Parts = nil,
			}
			table.insert(plots, plot)
			district.Shells[`{x}/{z}`] = plot
			chunk.Stamp[plot.Plan.Tone] = 0
			chunk.NearStamp[plot.Plan.Tone] = -1
		end
	end
	chunk.Plots = plots
	return plots
end

local function room(district: District, plot: Plot): { number }
	local found = plot.Room or Lots.Room(district.City, plot.X, plot.Z)
	plot.Room = found
	return found
end

local function boxes(district: District, plots: { Plot })
	for _, plot in plots do
		local parts = plot.Parts
		if not parts then
			local color = CityMesh.Wall(plot.Plan)
			local shoulder = Layout.Shoulder(plot.H, plot.N)
			local frame = CFrame.new(plot.East * scale, Planet.RenderHeight, plot.South * scale)
			local created = {
				Geometry.Part(
					district.Parent,
					"Skyline",
					Vector3.new(plot.W, shoulder, plot.D) * scale,
					color,
					frame * CFrame.new(0, shoulder * scale / 2, 0)
				),
			}
			if plot.H > shoulder then
				table.insert(
					created,
					Geometry.Part(
						district.Parent,
						"Setback",
						Vector3.new(plot.W * Layout.Crown, plot.H - shoulder, plot.D * Layout.Crown) * scale,
						color,
						frame * CFrame.new(0, (plot.H + shoulder) * scale / 2, 0)
					)
				)
			end
			plot.Parts = created
			rest(district)
			if not district.Active then
				return
			end
		end
		local shown: { Part } = plot.Parts or {}
		for _, part in shown do
			part.Transparency = if plot.Wreck then 1 else 0
		end
	end
end

local function terrain(district: District, chunk: Chunk, distant: boolean): { CityMesh.Sheet }?
	local seed = Planet.Cities[district.City].Seed
	local sheets: { CityMesh.Sheet } = {}
	for _ = 1, if distant then 1 else #materials do
		table.insert(sheets, CityMesh.Blank())
	end
	for dz = 0, width - 1 do
		for dx = 0, width - 1 do
			local x, z = chunk.X - width / 2 + 0.5 + dx, chunk.Z - width / 2 + 0.5 + dz
			local site = Layout.Describe(x, z, seed, Planet.CityRadius, cell)
			local pos = Vector3.new(x * cell, 0, z * cell) - chunk.Origin
			CityMesh.Ground(sheets, pos, site, distant)
			rest(district)
			if not district.Active then
				return nil
			end
		end
	end
	return sheets
end

local function lay(
	district: District,
	chunk: Chunk,
	sheet: CityMesh.Sheet,
	material: Enum.Material?,
	shine: number?,
	loose: boolean?
): { MeshPart }?
	local parts: { MeshPart } = {}
	local count = #sheet.Sides
	for first = 1, count, CityMesh.Patch do
		local batch = CityMesh.New()
		local part: MeshPart? = nil
		if batch then
			local slice = if count <= CityMesh.Patch
				then sheet
				else CityMesh.Slice(sheet, first, math.min(count, first + CityMesh.Patch - 1))
			batch.Points, batch.Coords, batch.Sides, batch.Tints =
				slice.Points, slice.Coords, slice.Sides, slice.Tints
			part = CityMesh.Bake(
				batch,
				if loose then nil else district.Parent,
				chunk.Origin,
				district,
				scale,
				Planet.RenderHeight,
				nil,
				false,
				material,
				shine
			)
			batch.Mesh:Destroy()
		end
		if not part then
			if district.Active then
				district.Meshes = false
			end
			for _, made in parts do
				made:Destroy()
			end
			return nil
		end
		table.insert(parts, part)
	end
	return parts
end

local function pave(district: District, chunk: Chunk, index: number)
	local sheets = chunk.Sheets or terrain(district, chunk, false)
	if not sheets then
		return
	end
	chunk.Sheets = sheets
	local parts = lay(district, chunk, sheets[index], materials[index], Ground.Shine[index])
	if not parts then
		return
	end
	if not chunk.Wanted then
		for _, part in parts do
			part:Destroy()
		end
		chunk.Sheets = nil
		return
	end
	for _, part in parts do
		part.Name = "Paving"
		table.insert(chunk.Paving, part)
	end
	chunk.Paved = index
	if index == #materials then
		chunk.Sheets = nil
	end
end

local function far(district: District, chunk: Chunk)
	local plots = chunk.Plots or survey(district, chunk)
	local stamp = chunk.Damage
	if district.Meshes and not chunk.Ground then
		local sheets = terrain(district, chunk, true)
		local parts = if sheets then lay(district, chunk, sheets[1], nil) else nil
		if not district.Active then
			return
		end
		if parts then
			for _, part in parts do
				part.Name = "Ground"
			end
			chunk.Ground = parts
		end
	end
	local batch = if district.Meshes then CityMesh.New() else nil
	if not batch then
		district.Meshes = false
		boxes(district, plots)
		chunk.FarStamp = stamp
		return
	end
	for _, plot in plots do
		local pos = Vector3.new(plot.East, 0, plot.South) - chunk.Origin
		local wreck = plot.Wreck
		if wreck then
			CityMesh.Ruin(batch, pos, plot.N, plot.Plan, district.Atlas, wreck, room(district, plot))
		else
			CityMesh.Far(batch, pos, plot.W, plot.H, plot.D, plot.N, plot.Plan, district.Atlas)
		end
		rest(district)
		if not district.Active then
			batch.Mesh:Destroy()
			return
		end
	end
	local any = #batch.Sides > 0
	local part = if any
		then CityMesh.Bake(
			batch,
			district.Parent,
			chunk.Origin,
			district,
			scale,
			Planet.RenderHeight,
			district.Atlas.Far,
			false
		)
		else nil
	batch.Mesh:Destroy()
	if not district.Active then
		return
	end
	if any and not part then
		district.Meshes = false
		return
	end
	if chunk.Far then
		chunk.Far:Destroy()
	end
	chunk.Far, chunk.FarStamp = part, stamp
	if part and chunk.Complete then
		part.Transparency = 1
	end
end

local function tower(district: District, plot: Plot): Sheath.Tower
	local wreck = plot.Wreck
	local nx, ny, nz = Layout.Cells(plot.W, plot.H, plot.D)
	local alive: ((i: number, j: number, k: number) -> boolean)? = nil
	if wreck then
		local grid, mask = wreck.Grid, wreck.Mask
		alive = function(i, j, k)
			return Structure.Live(grid, mask, i, j, k)
		end
	end
	return {
		Plan = plot.Plan,
		W = plot.W,
		H = plot.H,
		D = plot.D,
		Shoulder = Layout.Shoulder(plot.H, plot.N),
		Crown = Layout.Crown,
		NX = nx,
		NY = ny,
		NZ = nz,
		Alive = alive,
		Room = if wreck then room(district, plot) else nil,
	}
end

local function sheets(district: District, plot: Plot): (CityMesh.Sheet, CityMesh.Sheet)
	local sheet, ruin = plot.Sheet, plot.Ruin
	if sheet and ruin and plot.Drawn == plot.Revision then
		return sheet, ruin
	end
	local built, wreckage = CityMesh.Sheath(tower(district, plot), false)
	if not plot.Wreck then
		CityMesh.Crest(built, Vector3.zero, plot.W, plot.H, plot.D, plot.N, plot.Plan, CityMesh.Plain())
	end
	plot.Sheet, plot.Ruin, plot.Drawn = built, wreckage, plot.Revision
	return built, wreckage
end

local function gather(district: District, chunk: Chunk, layer: number, batch: CityMesh.Batch): boolean
	local plots: { Plot } = chunk.Plots or {}
	for _, plot in plots do
		if if layer == ruinLayer then plot.Alive < 0 else plot.Plan.Tone ~= layer then
			continue
		end
		local sheet, ruin = sheets(district, plot)
		CityMesh.Append(
			batch,
			Vector3.new(plot.East, 0, plot.South) - chunk.Origin,
			if layer == ruinLayer then ruin else sheet
		)
		rest(district)
		if not district.Active or not chunk.Wanted then
			return false
		end
	end
	return true
end

local function wrecked(chunk: Chunk): boolean
	local plots: { Plot } = chunk.Plots or {}
	for _, plot in plots do
		if plot.Alive >= 0 then
			return true
		end
	end
	return false
end

local function cast(district: District, chunk: Chunk, layer: number): (boolean, MeshPart?)
	local batch = CityMesh.New()
	if not batch then
		district.Meshes = false
		return false, nil
	end
	local part: MeshPart? = nil
	local whole = gather(district, chunk, layer, batch)
	if whole and #batch.Sides > 0 then
		part = CityMesh.Bake(
			batch,
			district.Parent,
			chunk.Origin,
			district,
			scale,
			Planet.RenderHeight,
			if layer == ruinLayer then district.Atlas.Ruin else district.Atlas.Sheets[layer],
			layer ~= ruinLayer
		)
		if not part and district.Active then
			district.Meshes = false
			whole = false
		end
	end
	batch.Mesh:Destroy()
	if not whole or not district.Active or not chunk.Wanted then
		if part then
			part:Destroy()
		end
		return false, nil
	end
	return true, part
end

local function stage(chunk: Chunk, part: MeshPart?, name: string): MeshPart?
	if part then
		part.Name = name
		part.Transparency = if chunk.Complete then 0 else 1
	end
	return part
end

local function reveal(chunk: Chunk)
	chunk.Complete = true
	for _, part in chunk.Near do
		part.Transparency = 0
	end
	if chunk.Ruin then
		chunk.Ruin.Transparency = 0
	end
	if chunk.Far then
		chunk.Far.Transparency = 1
	end
end

local function near(district: District, chunk: Chunk, layer: number): boolean
	if layer == ruinLayer then
		local stamp = chunk.Damage
		local heavy = wrecked(chunk)
		local done, part = true, nil :: MeshPart?
		if heavy then
			done, part = cast(district, chunk, layer)
		end
		if done then
			if chunk.Ruin then
				chunk.Ruin:Destroy()
			end
			chunk.Ruin, chunk.RuinStamp = stage(chunk, part, "RuinMesh"), stamp
		end
		return heavy
	end
	local stamp = chunk.Stamp[layer]
	local done, part = cast(district, chunk, layer)
	if not done then
		return true
	end
	local old = chunk.Near[layer]
	if old then
		old:Destroy()
	end
	chunk.Near[layer] = stage(chunk, part, "NearMesh") :: MeshPart
	chunk.NearStamp[layer] = stamp
	for _, built in chunk.NearStamp do
		if built < 0 then
			return true
		end
	end
	reveal(chunk)
	return true
end

local fell: (district: District, section: Section, site: Works.Site) -> ()

local function carve(district: District, section: Section)
	local wreckage = section.Site
	if wreckage then
		fell(district, section, wreckage)
		return
	end
	local plot = district.Shells[section.Key]
	local batch = if plot and district.Meshes then CityMesh.New() else nil
	if not plot or not batch then
		section.Done(nil)
		return
	end
	local shape = tower(district, plot)
	local fallen = section.Fallen
	shape.Alive = nil
	if fallen then
		local grid = Wrecks.Grid(district.City, plot.X, plot.Z)
		shape.Alive = function(i, j, k)
			return Structure.Live(grid, fallen, i, j, k)
		end
	end
	CityMesh.Append(batch, Vector3.zero, (CityMesh.Sheath(shape, true)))
	local part = if #batch.Sides > 0
		then CityMesh.Bake(
			batch,
			section.Parent,
			Vector3.new(plot.East, 0, plot.South),
			district,
			scale,
			Planet.RenderHeight,
			district.Atlas.Sheets[plot.Plan.Tone],
			false
		)
		else nil
	batch.Mesh:Destroy()
	section.Done(part)
end

local function scrap(district: District, part: MeshPart)
	part.Transparency = 1
	table.insert(district.Scrap, part)
end

local function drop(district: District, chunk: Chunk)
	for _, part in chunk.Near do
		scrap(district, part)
	end
	table.clear(chunk.Near)
	for tone in chunk.NearStamp do
		chunk.NearStamp[tone] = -1
	end
	if chunk.Ruin then
		scrap(district, chunk.Ruin)
	end
	chunk.Ruin, chunk.RuinStamp = nil, -1
	for _, part in chunk.Paving do
		scrap(district, part)
	end
	table.clear(chunk.Paving)
	chunk.Paved, chunk.Sheets = 0, nil
	for _, stand in chunk.Props do
		for _, part in stand.Parts do
			scrap(district, part)
		end
	end
	chunk.Props, chunk.PropStamp = {}, -1
	for _, part in chunk.Built do
		scrap(district, part)
	end
	chunk.Built, chunk.BuiltStamp = {}, -1
	local plots: { Plot } = chunk.Plots or {}
	for _, plot in plots do
		plot.Sheet, plot.Ruin = nil, nil
	end
	chunk.Complete = false
	if chunk.Far then
		chunk.Far.Transparency = 0
	end
end

local function cleared(x: number, z: number): boolean
	return Blasts.Hit(x, z) or Downed.Gone(x, z)
end

local function stock(district: District, chunk: Chunk, stand: Stand, column: number, row: number): boolean
	local seed = Planet.Cities[district.City].Seed
	local sheet = CityMesh.Blank()
	local stamp = stand.Want
	local mark, count = 0, 0
	local function gone(x: number, z: number): boolean
		count += 1
		local hit = cleared(x, z)
		if hit then
			mark = (mark * 31 + count) % 1e12
		end
		return hit
	end
	for dz = row * patch, math.min(width, row * patch + patch) - 1 do
		for dx = column * patch, math.min(width, column * patch + patch) - 1 do
			local x, z = chunk.X - width / 2 + 0.5 + dx, chunk.Z - width / 2 + 0.5 + dz
			local site = Layout.Describe(x, z, seed, Planet.CityRadius, cell)
			CityMesh.Props(sheet, Vector3.new(x * cell, 0, z * cell) - chunk.Origin, site, gone)
			rest(district)
			if not district.Active then
				return false
			end
		end
	end
	if mark == stand.Mark then
		stand.Stamp = stamp
		return true
	end
	local parts: { MeshPart } = {}
	if #sheet.Sides > 0 then
		local laid = lay(district, chunk, sheet, Enum.Material.SmoothPlastic, nil, true)
		if not laid then
			return false
		end
		parts = laid
		task.wait()
	end
	if chunk.Props[row * stands + column + 1] ~= stand then
		for _, part in parts do
			part:Destroy()
		end
		return false
	end
	local kept = stand.Parts
	for index, part in parts do
		local old = kept[index]
		if old then
			old:ApplyMesh(part)
			old.Size, old.CFrame = part.Size, part.CFrame
			part:Destroy()
			parts[index] = old
		else
			part.Name = "Furniture"
			part.Parent = district.Parent
		end
	end
	for index = #parts + 1, #kept do
		scrap(district, kept[index])
	end
	stand.Parts, stand.Stamp, stand.Mark = parts, stamp, mark
	return true
end

local function scatter(district: District, chunk: Chunk)
	local want = chunk.PropWant
	for index = 1, stands * stands do
		local stand = chunk.Props[index]
		if not stand then
			stand = { Parts = {}, Stamp = -1, Want = 0, Mark = -1 }
			chunk.Props[index] = stand
		end
		local ready = stand.Stamp == stand.Want
			or stock(district, chunk, stand, (index - 1) % stands, (index - 1) // stands)
		if not ready then
			return
		end
	end
	if chunk.Wanted and #chunk.Props > 0 then
		chunk.PropStamp = want
	end
end

local function keeper(district: District, x: number, z: number): CityMesh.Keep
	local seed = Planet.Cities[district.City].Seed
	return function(owner, piece)
		local ax, az = Works.Anchor(x, z, owner)
		local site = Works.Find(seed, Planet.CityRadius, ax, az)
		return not site or Wrecks.Alive(district.Wrecks, district.City, site, piece)
	end
end

local function rubble(district: District, chunk: Chunk, sheet: CityMesh.Sheet)
	local reach = cell / 2
	for _, site in chunk.Sites do
		local wreck = Wrecks.Standing(district.Wrecks, district.City, site.X, site.Z)
		if not wreck or site.Kind ~= Works.Landmark then
			continue
		end
		local pos = Vector3.new(site.X * cell, 0, site.Z * cell) - chunk.Origin
		for piece = 1, site.Count do
			local x0, z0, x1, z1, y0, _, support = Works.Box(site, piece)
			local mx, mz = pos.X + (x0 + x1) / 2, pos.Z + (z0 + z1) / 2
			local inside = mx >= -reach
				and mx < width * cell - reach
				and mz >= -reach
				and mz < width * cell - reach
			if support >= 0 and y0 <= 1 and inside and not Works.Live(site, wreck.Mask, piece) then
				local ix, iz = (x1 - x0) * 0.15, (z1 - z0) * 0.15
				local layer, tone = Landmarks.Tint(site.Id, piece)
				local high = Works.Heap(site, piece)
				CityMesh.Rubble(sheet, pos, x0 + ix, z0 + iz, x1 - ix, z1 - iz, high, layer, tone, piece)
			end
		end
	end
end

local function erect(district: District, chunk: Chunk, distant: boolean)
	local stamp = chunk.Strain
	local layers: { CityMesh.Sheet } = {}
	for _ = 1, if distant then 1 else #materials do
		table.insert(layers, CityMesh.Blank())
	end
	local seed = Planet.Cities[district.City].Seed
	for dz = 0, width - 1 do
		for dx = 0, width - 1 do
			local x, z = chunk.X - width / 2 + 0.5 + dx, chunk.Z - width / 2 + 0.5 + dz
			if #Works.Covering(seed, Planet.CityRadius, x, z) == 0 then
				continue
			end
			local site = Layout.Describe(x, z, seed, Planet.CityRadius, cell)
			local pos = Vector3.new(x * cell, 0, z * cell) - chunk.Origin
			CityMesh.Works(layers, pos, site, distant, keeper(district, x, z))
			rest(district)
			if not district.Active then
				return
			end
		end
	end
	rubble(district, chunk, layers[if distant then 1 else Ground.Stone])
	local made: { MeshPart } = {}
	for layer, sheet in layers do
		if #sheet.Sides == 0 then
			continue
		end
		local material = if distant then nil else materials[layer]
		local parts = lay(district, chunk, sheet, material, if distant then nil else Ground.Shine[layer])
		if not parts then
			for _, part in made do
				part:Destroy()
			end
			return
		end
		for _, part in parts do
			part.Name, part.CastShadow = "Works", not distant
			table.insert(made, part)
		end
	end
	local old: { MeshPart } = if distant then chunk.Works else chunk.Built
	for _, part in old do
		scrap(district, part)
	end
	if distant then
		chunk.Works, chunk.WorksStamp = made, stamp
	elseif chunk.Wanted then
		chunk.Built, chunk.BuiltStamp = made, stamp
	else
		for _, part in made do
			part:Destroy()
		end
		chunk.Built, chunk.BuiltStamp = {}, -1
	end
end

function fell(district: District, section: Section, site: Works.Site)
	local batch = if district.Meshes then CityMesh.New() else nil
	local fallen = section.Fallen
	if not batch or not fallen then
		section.Done(nil)
		return
	end
	local seed = Planet.Cities[district.City].Seed
	local origin = Vector3.new(site.X * cell, 0, site.Z * cell)
	local huge = math.huge
	local x0, z0, x1, z1 = huge, huge, -huge, -huge
	for piece = 1, site.Count do
		if Works.Live(site, fallen, piece) then
			local a, b, c, d = Works.Box(site, piece)
			x0, z0, x1, z1 = math.min(x0, a), math.min(z0, b), math.max(x1, c), math.max(z1, d)
		end
	end
	for at = 1, #site.Cells, 2 do
		local x, z = site.Cells[at], site.Cells[at + 1]
		local cx, cz = (x - site.X) * cell, (z - site.Z) * cell
		if cx + cell / 2 < x0 or cx - cell / 2 > x1 or cz + cell / 2 < z0 or cz - cell / 2 > z1 then
			continue
		end
		local owner = if site.Kind == Works.Landmark then 0 else (at + 1) // 2
		local lot = Layout.Describe(x, z, seed, Planet.CityRadius, cell)
		rest(district)
		if not district.Active then
			batch.Mesh:Destroy()
			section.Done(nil)
			return
		end
		CityMesh.Works(
			{ batch },
			Vector3.new(x * cell, 0, z * cell) - origin,
			lot,
			false,
			function(who, piece)
				return who == owner and Works.Live(site, fallen, piece)
			end
		)
	end
	local part = if #batch.Sides > 0
		then CityMesh.Bake(
			batch,
			section.Parent,
			origin,
			district,
			scale,
			Planet.RenderHeight,
			nil,
			false,
			Enum.Material.SmoothPlastic
		)
		else nil
	batch.Mesh:Destroy()
	section.Done(part)
end

local propLayer = ruinLayer + #materials + 1
local worksFar = propLayer + 1
local worksNear = worksFar + 1

local function job(district: District, chunk: Chunk): number
	if chunk.FarStamp < 0 then
		return 0
	end
	local hasWorks = #chunk.Sites > 0 and district.Meshes
	if hasWorks and chunk.WorksStamp ~= chunk.Strain then
		return worksFar
	end
	if chunk.Wanted and district.Meshes then
		if chunk.RuinStamp ~= chunk.Damage then
			return ruinLayer
		end
		for tone, stamp in chunk.Stamp do
			if chunk.NearStamp[tone] ~= stamp then
				return tone
			end
		end
		if hasWorks and chunk.BuiltStamp ~= chunk.Strain then
			return worksNear
		end
		if chunk.Paved < #materials then
			return ruinLayer + 1 + chunk.Paved
		end
		if chunk.PropStamp < 0 then
			return propLayer
		end
	end
	return if chunk.FarStamp ~= chunk.Damage then 0 else -1
end

local function mend(district: District)
	while district.Active and district.Meshes do
		local best: Chunk?, slot, range = nil, 0, math.huge
		for _, chunk in district.Chunks do
			if chunk.PropStamp < 0 or chunk.PropStamp == chunk.PropWant then
				continue
			end
			local settled = true
			for index, stand in chunk.Props do
				if stand.Stamp ~= stand.Want then
					settled = false
					local x = chunk.X - width / 2 + ((index - 1) % stands + 0.5) * patch
					local z = chunk.Z - width / 2 + ((index - 1) // stands + 0.5) * patch
					local distance = (x - district.EyeX) ^ 2 + (z - district.EyeZ) ^ 2
					if distance < range then
						best, slot, range = chunk, index, distance
					end
				end
			end
			if settled then
				chunk.PropStamp = chunk.PropWant
			end
		end
		if not best then
			break
		end
		district.Close = range < Planet.SkylineClose ^ 2
		if district.Close or not district.Rush then
			Pace.Rush = Planet.SkylineMend[Pace.Tier()]
			stock(district, best, best.Props[slot], (slot - 1) % stands, (slot - 1) // stands)
		else
			pace(district, true, false)
		end
		task.wait()
	end
	district.Mender = nil
	pace(district, district.Rush, false)
end

local function tend(district: District)
	if district.Active and not mending(district) then
		district.Mender = task.defer(mend, district)
	end
end

local function work(district: District)
	while district.Active do
		if not district.Atlas.Ready then
			task.wait()
			continue
		end
		local section = table.remove(district.Sections, 1)
		if section then
			pace(district, true, false)
			carve(district, section)
			rest(district)
			continue
		end
		local spent = table.remove(district.Scrap)
		if spent then
			spent:Destroy()
			rest(district)
			continue
		end
		local best: Chunk?, kind, range, urgent = nil, -1, math.huge, false
		local bare: Chunk?, gap = nil, math.huge
		for _, chunk in district.Chunks do
			local distance = (chunk.X - district.EyeX) ^ 2 + (chunk.Z - district.EyeZ) ^ 2
			if chunk.FarStamp < 0 then
				if distance < gap then
					bare, gap = chunk, distance
				end
				continue
			end
			local wanted = job(district, chunk)
			if wanted < 0 then
				continue
			end
			local repair = if wanted == 0
				then true
				elseif wanted == worksFar then chunk.WorksStamp >= 0
				elseif wanted == worksNear then chunk.BuiltStamp >= 0
				else chunk.Complete and wanted <= ruinLayer
			if (repair and not urgent) or (repair == urgent and distance < range) then
				best, kind, range, urgent = chunk, wanted, distance, repair
			end
		end
		pace(district, urgent, bare ~= nil)
		if bare and not urgent then
			far(district, bare)
			rest(district)
		elseif not best then
			break
		elseif kind == 0 then
			far(district, best)
			breathe(district)
		elseif kind == worksFar or kind == worksNear then
			erect(district, best, kind == worksFar)
			breathe(district)
		elseif kind == propLayer then
			scatter(district, best)
			tend(district)
			breathe(district)
		elseif kind > ruinLayer then
			pave(district, best, kind - ruinLayer)
			breathe(district)
		elseif near(district, best, kind) then
			breathe(district)
		end
	end
	pace(district, false, false)
	district.Running = false
end

local function kick(district: District)
	if district.Active and not district.Running then
		district.Running = true
		task.defer(work, district)
	end
end

local function hasten(district: District)
	district.Rush = true
	kick(district)
end

function Skyline.Damage(district: District, key: string, wreck: Wrecks.Wreck?)
	local plot = district.Shells[key]
	local alive = if wreck then wreck.Alive else -1
	if not plot or plot.Alive == alive then
		return
	end
	plot.Wreck, plot.Alive = wreck, alive
	plot.Revision += 1
	local chunk = plot.Chunk
	chunk.Damage += 1
	chunk.Stamp[plot.Plan.Tone] += 1
	hasten(district)
end

function Skyline.Works(district: District, site: Works.Site)
	for _, chunk in district.Chunks do
		if table.find(chunk.Sites, site) then
			chunk.Strain += 1
		end
	end
	hasten(district)
end

function Skyline.Mended(district: District, site: Works.Site): boolean
	for _, chunk in district.Chunks do
		if table.find(chunk.Sites, site) then
			local close = not chunk.Wanted or chunk.BuiltStamp == chunk.Strain
			if chunk.WorksStamp ~= chunk.Strain or not close then
				return false
			end
		end
	end
	return true
end

function Skyline.Wreckage(
	district: District,
	site: Works.Site,
	fallen: buffer,
	parent: Instance,
	done: (part: MeshPart?) -> ()
)
	table.insert(
		district.Sections,
		{ Key = `{site.X}/{site.Z}`, Fallen = fallen, Parent = parent, Done = done, Site = site }
	)
	hasten(district)
end

function Skyline.Blast(district: District, x: number, z: number, radius: number)
	local half = width * cell / 2
	for _, chunk in district.Chunks do
		if math.abs(chunk.X * cell - x) < half + radius and math.abs(chunk.Z * cell - z) < half + radius then
			local west, north = chunk.X * cell - half, chunk.Z * cell - half
			for index, stand in chunk.Props do
				local low = west + (index - 1) % stands * patch * cell
				local front = north + (index - 1) // stands * patch * cell
				local dx = math.max(low - x, 0, x - low - patch * cell)
				local dz = math.max(front - z, 0, z - front - patch * cell)
				if dx * dx + dz * dz <= radius * radius then
					stand.Want += 1
				end
			end
			chunk.PropWant += 1
		end
	end
	tend(district)
end

function Skyline.Settled(district: District, x: number, z: number): boolean
	local half = width * cell / 2
	local span = patch * cell
	for _, chunk in district.Chunks do
		local column = (x - chunk.X * cell + half) // span
		local row = (z - chunk.Z * cell + half) // span
		if column >= 0 and column < stands and row >= 0 and row < stands then
			local stand = chunk.Props[row * stands + column + 1]
			return not stand or stand.Stamp == stand.Want
		end
	end
	return true
end

function Skyline.Section(
	district: District,
	key: string,
	fallen: buffer?,
	parent: Instance,
	done: (part: MeshPart?) -> ()
)
	table.insert(district.Sections, { Key = key, Fallen = fallen, Parent = parent, Done = done })
	hasten(district)
end

function Skyline.Fresh(district: District, key: string): boolean
	local plot = district.Shells[key]
	if not plot then
		return true
	end
	local chunk, tone = plot.Chunk, plot.Plan.Tone
	if chunk.Complete then
		return chunk.RuinStamp == chunk.Damage and chunk.NearStamp[tone] == chunk.Stamp[tone]
	end
	return chunk.FarStamp == chunk.Damage
end

function Skyline.Focus(
	district: District,
	east: number,
	south: number,
	reach: number,
	leadEast: number,
	leadSouth: number
)
	local x, z = east / cell, south / cell
	local aheadX, aheadZ = x + leadEast / cell, z + leadSouth / cell
	district.EyeX, district.EyeZ = x, z
	for _, chunk in district.Chunks do
		local distance = math.sqrt((chunk.X - x) ^ 2 + (chunk.Z - z) ^ 2)
		local stays = chunk.Wanted or (chunk.X - aheadX) ^ 2 + (chunk.Z - aheadZ) ^ 2 < reach ^ 2
		local wanted = reach > 0 and stays and distance < reach + (if chunk.Wanted then 2 else 0)
		if wanted ~= chunk.Wanted then
			chunk.Wanted = wanted
			if not wanted then
				drop(district, chunk)
			end
		end
	end
	kick(district)
end

function Skyline.Landmarks(parent: Model, city: number, lifetime: { Active: boolean }, atlas: Atlas.Atlas)
	while not atlas.Ready do
		task.wait()
		if not lifetime.Active then
			return
		end
	end
	local batch = CityMesh.New()
	local seed = Planet.Cities[city].Seed
	local mini = scale / Planet.HorizonScale
	local placements: { { X: number, Z: number, W: number, H: number, D: number, Plan: Recipes.Plan } } = {}
	for z = -Planet.CityRadius, Planet.CityRadius, width do
		for x = -Planet.CityRadius, Planet.CityRadius, width do
			Pace.Pause(Planet.SkylineBudget)
			if not lifetime.Active then
				if batch then
					batch.Mesh:Destroy()
				end
				return
			end
			local peak, tx, tz = 0, x, z
			for dz = 0, width - 1 do
				for dx = 0, width - 1 do
					if Layout.Kind(x + dx, z + dz, seed, Planet.CityRadius) ~= "Tower" then
						continue
					end
					local _, h = Layout.Tower(x + dx, z + dz, seed, Planet.CityRadius, Planet.Cell)
					if h > peak then
						peak, tx, tz = h, x + dx, z + dz
					end
				end
			end
			if peak == 0 then
				continue
			end
			local w, h, d, n = Layout.Tower(tx, tz, seed, Planet.CityRadius, Planet.Cell)
			local plan, east, south = Lots.Plan(city, tx, tz)
			table.insert(placements, { X = east, Z = south, W = w, H = h, D = d, Plan = plan })
			if batch then
				CityMesh.Far(batch, Vector3.new(east, 0, south), w, h, d, n, plan, atlas)
			end
		end
	end
	if batch then
		local part = CityMesh.Bake(batch, parent, Vector3.zero, lifetime, mini, 0, atlas.Far, false)
		batch.Mesh:Destroy()
		if part then
			part.Name = "Landmarks"
			return
		end
	end
	for _, plot in placements do
		if not lifetime.Active then
			return
		end
		Geometry.Part(
			parent,
			"Landmark",
			Vector3.new(plot.W, plot.H, plot.D) * mini,
			CityMesh.Wall(plot.Plan),
			CFrame.new(Vector3.new(plot.X, plot.H / 2, plot.Z) * mini)
		)
		Pace.Pause(Planet.SkylineBudget)
	end
end

function Skyline.Create(
	parent: Folder,
	city: number,
	east: number,
	south: number,
	damage: Wrecks.Registry,
	atlas: Atlas.Atlas
): District
	local district: District = {
		Active = true,
		City = city,
		Shells = {},
		Chunks = {},
		Parent = parent,
		Atlas = atlas,
		Wrecks = damage,
		Sections = {},
		Scrap = {},
		Running = false,
		Rush = false,
		Close = false,
		Mender = nil,
		Meshes = true,
		EyeX = east / cell,
		EyeZ = south / cell,
	}
	local radius = Planet.CityRadius
	local seed = Planet.Cities[city].Seed
	for z = -radius, radius, width do
		for x = -radius, radius, width do
			local middle = Vector2.new(x + (width - 1) / 2, z + (width - 1) / 2)
			local sites: { Works.Site } = {}
			for dz = 0, width - 1 do
				for dx = 0, width - 1 do
					for _, site in Works.Covering(seed, radius, x + dx, z + dz) do
						if not table.find(sites, site) then
							table.insert(sites, site)
						end
					end
				end
			end
			if middle.Magnitude <= radius + width then
				table.insert(district.Chunks, {
					X = middle.X,
					Z = middle.Y,
					Origin = Vector3.new(x * cell, 0, z * cell),
					Plots = nil,
					Far = nil,
					FarStamp = -1,
					Near = {},
					NearStamp = {},
					Stamp = {},
					Ruin = nil,
					RuinStamp = -1,
					Ground = nil,
					Paving = {},
					Paved = 0,
					Sheets = nil,
					Props = {},
					PropStamp = -1,
					PropWant = 0,
					Damage = 0,
					Wanted = false,
					Complete = false,
					Sites = sites,
					Works = {},
					WorksStamp = -1,
					Built = {},
					BuiltStamp = -1,
					Strain = 0,
				})
			end
		end
	end
	kick(district)
	return district
end

function Skyline.Destroy(district: District)
	district.Active = false
	for _, section in district.Sections do
		section.Done(nil)
	end
	table.clear(district.Sections)
	table.clear(district.Shells)
	table.clear(district.Chunks)
end

return Skyline
