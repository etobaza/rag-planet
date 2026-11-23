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
	Drawn: number,
	Parts: { Part }?,
}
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
	Damage: number,
	Touched: number,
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
	Running: boolean,
	Meshes: boolean,
	EyeX: number,
	EyeZ: number,
}
local Skyline = {}
local width = Planet.SkylineChunk
local cell = Planet.Cell
local scale = Planet.SurfaceScale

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
				Drawn = -2,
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
		if not wreck then
			CityMesh.Far(batch, pos, plot.W, plot.H, plot.D, plot.N, plot.Plan, district.Atlas)
		elseif wreck.Alive > 0 then
			CityMesh.Ruin(batch, pos, plot.N, plot.Plan, district.Atlas, wreck)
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

local function near(district: District, chunk: Chunk, tone: number)
	local stamp = chunk.Stamp[tone]
	local batch = CityMesh.New()
	if not batch then
		district.Meshes = false
		return
	end
	local deadline = os.clock() + Planet.SkylineBudget
	local plots: { Plot } = chunk.Plots or {}
	for _, plot in plots do
		if plot.Plan.Tone ~= tone or plot.Alive == 0 then
			continue
		end
		local sheet: CityMesh.Sheet
		if plot.Sheet and plot.Drawn == plot.Alive then
			sheet = plot.Sheet
		else
			sheet = CityMesh.Sheath(tower(plot))
			plot.Sheet, plot.Drawn = sheet, plot.Alive
			deadline = pause(deadline)
		end
		CityMesh.Append(batch, Vector3.new(plot.X * cell, 0, plot.Z * cell) - chunk.Origin, sheet)
		if not district.Active or not chunk.Wanted then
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
			district.Atlas.Sheets[tone],
			true
		)
		else nil
	batch.Mesh:Destroy()
	if not district.Active or not chunk.Wanted then
		if part then
			part:Destroy()
		end
		return
	end
	if any and not part then
		district.Meshes = false
		return
	end
	local old = chunk.Near[tone]
	if old then
		old:Destroy()
	end
	if part then
		part.Name = "NearMesh"
		chunk.Near[tone] = part
	else
		chunk.Near[tone] = nil
	end
	chunk.NearStamp[tone] = stamp
	for _, built in chunk.NearStamp do
		if built < 0 then
			return
		end
	end
	chunk.Complete = true
	if chunk.Far then
		chunk.Far.Transparency = 1
	end
end

local function drop(chunk: Chunk)
	for _, part in chunk.Near do
		part:Destroy()
	end
	table.clear(chunk.Near)
	for tone in chunk.NearStamp do
		chunk.NearStamp[tone] = -1
	end
	local plots: { Plot } = chunk.Plots or {}
	for _, plot in plots do
		plot.Sheet = nil
	end
	chunk.Complete = false
	if chunk.Far then
		chunk.Far.Transparency = 0
	end
end

local function job(district: District, chunk: Chunk, now: number): number
	if chunk.FarStamp < 0 then
		return 0
	end
	local settled = now - chunk.Touched >= Planet.RebuildDelay
	local later = false
	if chunk.Wanted and district.Meshes then
		for tone, stamp in chunk.Stamp do
			local built = chunk.NearStamp[tone]
			if built ~= stamp then
				if built < 0 or settled then
					return tone
				end
				later = true
			end
		end
	end
	if chunk.FarStamp ~= chunk.Damage then
		if settled then
			return 0
		end
		later = true
	end
	return if later then -2 else -1
end

local function work(district: District)
	while district.Active do
		if not district.Atlas.Ready then
			task.wait()
			continue
		end
		local best: Chunk?, kind, range = nil, -1, math.huge
		local waiting, now = false, os.clock()
		for _, chunk in district.Chunks do
			local distance = (chunk.X - district.EyeX) ^ 2 + (chunk.Z - district.EyeZ) ^ 2
			local wanted = job(district, chunk, now)
			if wanted == -2 then
				waiting = true
			elseif wanted >= 0 and distance < range then
				best, kind, range = chunk, wanted, distance
			end
		end
		if not best then
			if not waiting then
				break
			end
			task.wait(0.1)
			continue
		end
		local repair = if kind == 0 then best.FarStamp >= 0 else best.NearStamp[kind] >= 0
		if kind == 0 then
			far(district, best)
		else
			near(district, best, kind)
		end
		task.wait(if repair then Planet.RebuildPause else 0)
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
	local chunk = plot.Chunk
	chunk.Damage += 1
	chunk.Touched = os.clock()
	chunk.Stamp[plot.Plan.Tone] += 1
	kick(district)
end

function Skyline.Focus(district: District, east: number, south: number, reach: number, grow: boolean)
	local x, z = east / cell, south / cell
	district.EyeX, district.EyeZ = x, z
	for _, chunk in district.Chunks do
		local distance = math.sqrt((chunk.X - x) ^ 2 + (chunk.Z - z) ^ 2)
		local wanted = reach > 0
			and distance < reach + (if chunk.Wanted then 2 else 0)
			and (chunk.Wanted or grow)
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
					Damage = 0,
					Touched = 0,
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
	table.clear(district.Shells)
	table.clear(district.Chunks)
end

return Skyline
