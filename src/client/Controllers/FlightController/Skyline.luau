--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Atlas = require(script.Parent.Atlas)
local CityMesh = require(script.Parent.CityMesh)
local Geometry = require(script.Parent.Geometry)
local Wrecks = require(script.Parent.Wrecks)
local Recipes = require(script.Parent.Kit.Recipes)
local Sheath = require(script.Parent.Kit.Sheath)

type Plot = {
	X: number,
	Z: number,
	W: number,
	H: number,
	D: number,
	N: number,
	Plan: Recipes.Plan,
	Wreck: Wrecks.Wreck?,
	Alive: number,
	Chunk: Chunk,
	Sheet: CityMesh.Sheet?,
	Ruin: CityMesh.Sheet?,
	Drawn: number,
	Revision: number,
	Parts: { Part }?,
}
type Section = { Key: string, Fallen: buffer?, Parent: Instance, Done: (part: MeshPart?) -> () }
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
	Damage: number,
	Wanted: boolean,
	Complete: boolean,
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
	Running: boolean,
	Meshes: boolean,
	EyeX: number,
	EyeZ: number,
}
local Skyline = {}
local width = Planet.SkylineChunk
local cell = Planet.Cell
local scale = Planet.SurfaceScale
local ruinLayer = #Recipes.Palettes + 1

local function pause(deadline: number): number
	if os.clock() < deadline then
		return deadline
	end
	task.wait()
	return os.clock() + Planet.SkylineBudget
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
			local w, h, d, n = Layout.Tower(x, z, seed)
			local wreck = Wrecks.Standing(district.Wrecks, district.City, x, z)
			local plot: Plot = {
				X = x,
				Z = z,
				W = w,
				H = h,
				D = d,
				N = n,
				Plan = Recipes.Plan(x, z, seed),
				Wreck = wreck,
				Alive = if wreck then wreck.Alive else -1,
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

local function boxes(district: District, plots: { Plot })
	local deadline = os.clock() + Planet.SkylineBudget
	for _, plot in plots do
		local parts = plot.Parts
		if not parts then
			local color = CityMesh.Wall(plot.Plan)
			local shoulder = Layout.Shoulder(plot.H, plot.N)
			local frame = CFrame.new(plot.X * cell * scale, Planet.RenderHeight, plot.Z * cell * scale)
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
			deadline = pause(deadline)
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

local function far(district: District, chunk: Chunk)
	local plots = chunk.Plots or survey(district, chunk)
	local stamp = chunk.Damage
	local batch = if district.Meshes then CityMesh.New() else nil
	if not batch then
		district.Meshes = false
		boxes(district, plots)
		chunk.FarStamp = stamp
		return
	end
	local deadline = os.clock() + Planet.SkylineBudget
	for _, plot in plots do
		local pos = Vector3.new(plot.X * cell, 0, plot.Z * cell) - chunk.Origin
		local wreck = plot.Wreck
		if wreck then
			CityMesh.Ruin(batch, pos, plot.N, plot.Plan, district.Atlas, wreck)
		else
			CityMesh.Far(batch, pos, plot.W, plot.H, plot.D, plot.N, plot.Plan, district.Atlas)
		end
		deadline = pause(deadline)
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

local function tower(plot: Plot): Sheath.Tower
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
	}
end

local function sheets(plot: Plot): (CityMesh.Sheet, CityMesh.Sheet, boolean)
	local sheet, ruin = plot.Sheet, plot.Ruin
	if sheet and ruin and plot.Drawn == plot.Revision then
		return sheet, ruin, false
	end
	local built, wreckage = CityMesh.Sheath(tower(plot), false)
	plot.Sheet, plot.Ruin, plot.Drawn = built, wreckage, plot.Revision
	return built, wreckage, true
end

local function gather(district: District, chunk: Chunk, layer: number, batch: CityMesh.Batch): boolean
	local deadline = os.clock() + Planet.SkylineBudget
	local plots: { Plot } = chunk.Plots or {}
	for _, plot in plots do
		if if layer == ruinLayer then plot.Alive < 0 else plot.Plan.Tone ~= layer then
			continue
		end
		local sheet, ruin, fresh = sheets(plot)
		if fresh then
			deadline = pause(deadline)
		end
		CityMesh.Append(
			batch,
			Vector3.new(plot.X * cell, 0, plot.Z * cell) - chunk.Origin,
			if layer == ruinLayer then ruin else sheet
		)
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

local function carve(district: District, section: Section)
	local plot = district.Shells[section.Key]
	local batch = if plot and district.Meshes then CityMesh.New() else nil
	if not plot or not batch then
		section.Done(nil)
		return
	end
	local shape = tower(plot)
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
			Vector3.new(plot.X * cell, 0, plot.Z * cell),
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

local function drop(chunk: Chunk)
	for _, part in chunk.Near do
		part:Destroy()
	end
	table.clear(chunk.Near)
	for tone in chunk.NearStamp do
		chunk.NearStamp[tone] = -1
	end
	if chunk.Ruin then
		chunk.Ruin:Destroy()
	end
	chunk.Ruin, chunk.RuinStamp = nil, -1
	local plots: { Plot } = chunk.Plots or {}
	for _, plot in plots do
		plot.Sheet, plot.Ruin = nil, nil
	end
	chunk.Complete = false
	if chunk.Far then
		chunk.Far.Transparency = 0
	end
end

local function job(district: District, chunk: Chunk): number
	if chunk.FarStamp < 0 then
		return 0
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
	end
	return if chunk.FarStamp ~= chunk.Damage then 0 else -1
end

local function work(district: District)
	while district.Active do
		if not district.Atlas.Ready then
			task.wait()
			continue
		end
		local section = table.remove(district.Sections, 1)
		if section then
			carve(district, section)
			task.wait()
			continue
		end
		local best: Chunk?, kind, range = nil, -1, math.huge
		for _, chunk in district.Chunks do
			local distance = (chunk.X - district.EyeX) ^ 2 + (chunk.Z - district.EyeZ) ^ 2
			if distance < range then
				local wanted = job(district, chunk)
				if wanted >= 0 then
					best, kind, range = chunk, wanted, distance
				end
			end
		end
		if not best then
			break
		end
		if kind == 0 then
			far(district, best)
			task.wait()
		elseif near(district, best, kind) then
			task.wait()
		end
	end
	district.Running = false
end

local function kick(district: District)
	if district.Active and not district.Running then
		district.Running = true
		task.defer(work, district)
	end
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
	kick(district)
end

function Skyline.Section(
	district: District,
	key: string,
	fallen: buffer?,
	parent: Instance,
	done: (part: MeshPart?) -> ()
)
	table.insert(district.Sections, { Key = key, Fallen = fallen, Parent = parent, Done = done })
	kick(district)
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
				drop(chunk)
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
	local deadline = os.clock() + Planet.SkylineBudget
	for z = -Planet.CityRadius, Planet.CityRadius, width do
		for x = -Planet.CityRadius, Planet.CityRadius, width do
			deadline = pause(deadline)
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
					local _, h = Layout.Tower(x + dx, z + dz, seed)
					if h > peak then
						peak, tx, tz = h, x + dx, z + dz
					end
				end
			end
			if peak == 0 then
				continue
			end
			local w, h, d, n = Layout.Tower(tx, tz, seed)
			local plan = Recipes.Plan(tx, tz, seed)
			table.insert(placements, { X = tx, Z = tz, W = w, H = h, D = d, Plan = plan })
			if batch then
				CityMesh.Far(batch, Vector3.new(tx * cell, 0, tz * cell), w, h, d, n, plan, atlas)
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
			CFrame.new(Vector3.new(plot.X * cell, plot.H / 2, plot.Z * cell) * mini)
		)
		deadline = pause(deadline)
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
		Running = false,
		Meshes = true,
		EyeX = east / cell,
		EyeZ = south / cell,
	}
	local radius = Planet.CityRadius
	for z = -radius, radius, width do
		for x = -radius, radius, width do
			local middle = Vector2.new(x + (width - 1) / 2, z + (width - 1) / 2)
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
					Damage = 0,
					Wanted = false,
					Complete = false,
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
