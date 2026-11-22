--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local CityBlocks = require(script.Parent.CityBlocks)
local Geometry = require(script.Parent.Geometry)

local CityMesh = require(script.Parent.CityMesh)
type Plot = {
	X: number,
	Z: number,
	W: number,
	H: number,
	D: number,
	N: number,
	Hidden: boolean,
	Parts: { Part }?,
	Chunk: Chunk?,
}
type Chunk = {
	Base: MeshPart,
	Origin: Vector3,
	City: number,
	Tiles: { [string]: Plot },
	Count: number,
	Version: number,
	Staging: Folder?,
	Replacement: MeshPart?,
}
type District = {
	Active: boolean,
	Shells: { [string]: Plot },
	Dirty: { [Chunk]: boolean },
	Running: boolean,
	Parent: Folder,
}
local Skyline = {}
local width = Planet.SkylineChunk
local cell = Planet.Cell
local scale = Planet.SurfaceScale

local function native(
	parent: Instance,
	pos: Vector3,
	w: number,
	h: number,
	d: number,
	n: number,
	city: number
): { Part }
	local color, pane = CityBlocks.Facade(city, n)
	local y = if h > 50 then h * (if n > 0.46 then 0.78 else 0.94) else h
	local frame = CFrame.new(pos + Vector3.yAxis * Planet.RenderHeight)
	local parts = {
		Geometry.Part(
			parent,
			"Skyline",
			Vector3.new(w, y, d) * scale,
			color,
			frame * CFrame.new(0, y * scale / 2, 0)
		),
	}
	if h > y then
		table.insert(
			parts,
			Geometry.Part(
				parent,
				"Setback",
				Vector3.new(w * 0.84, h - y, d * 0.84) * scale,
				color:Lerp(pane, 0.26),
				frame * CFrame.new(0, (h + y) * scale / 2, 0)
			)
		)
	end
	return parts
end

local function show(plot: Plot)
	if plot.Parts then
		for _, part in plot.Parts do
			part.Transparency = if plot.Hidden then 1 else 0
		end
	end
end

local function pieces(parent: Instance, city: number, plot: Plot)
	plot.Parts = native(
		parent,
		Vector3.new(plot.X * cell, 0, plot.Z * cell) * scale,
		plot.W,
		plot.H,
		plot.D,
		plot.N,
		city
	)
	show(plot)
end

local function stage(chunk: Chunk)
	local previous = chunk.Staging
	if previous then
		previous.Parent = chunk.Base.Parent
	else
		local group = Instance.new("Folder")
		group.Name = "ImpactBlocks"
		for _, plot in chunk.Tiles do
			pieces(group, chunk.City, plot)
		end
		group.Parent = chunk.Base.Parent
		chunk.Staging = group
	end
	chunk.Base.Transparency = 1
	if chunk.Replacement then
		chunk.Replacement:Destroy()
		chunk.Replacement = nil
	end
end

local function discardStage(chunk: Chunk)
	if chunk.Staging then
		chunk.Staging:Destroy()
		chunk.Staging = nil
	end
	for _, plot in chunk.Tiles do
		plot.Parts = nil
	end
end

local function remesh(district: District, chunk: Chunk)
	if chunk.Count == 0 then
		chunk.Base.Transparency = 0
		if chunk.Replacement then
			chunk.Replacement:Destroy()
			chunk.Replacement = nil
		end
		discardStage(chunk)
		return
	end
	local version = chunk.Version
	stage(chunk)
	local batch = CityMesh.New()
	if not batch then
		return
	end
	local any = false
	local deadline = os.clock() + Planet.SkylineBudget
	for _, plot in chunk.Tiles do
		if not plot.Hidden then
			local pos = Vector3.new(plot.X * cell, 0, plot.Z * cell) - chunk.Origin
			CityMesh.Tower(batch, pos, plot.W, plot.H, plot.D, plot.N, chunk.City)
			any = true
		end
		if os.clock() >= deadline then
			task.wait()
			deadline = os.clock() + Planet.SkylineBudget
		end
		if not district.Active or version ~= chunk.Version then
			batch.Mesh:Destroy()
			return
		end
	end
	local part = if any
		then CityMesh.Bake(batch, district.Parent, chunk.Origin, district, scale, Planet.RenderHeight)
		else nil
	batch.Mesh:Destroy()
	if not district.Active or version ~= chunk.Version then
		if part then
			part:Destroy()
		end
		return
	end
	if part or not any then
		if part then
			part.Name = "DamagedCityMesh"
		end
		chunk.Replacement = part
		discardStage(chunk)
	end
end

local function refresh(district: District)
	while district.Active do
		local chunk = next(district.Dirty)
		if not chunk then
			break
		end
		district.Dirty[chunk] = nil
		remesh(district, chunk)
		task.wait()
	end
	district.Running = false
end

function Skyline.Hide(district: District, key: string, hidden: boolean)
	local plot = district.Shells[key]
	if not plot or hidden == plot.Hidden then
		return
	end
	plot.Hidden = hidden
	show(plot)
	local chunk = plot.Chunk
	if not chunk then
		return
	end
	chunk.Count += if hidden then 1 else -1
	chunk.Version += 1
	district.Dirty[chunk] = true
	if not district.Running then
		district.Running = true
		task.defer(refresh, district)
	end
end

function Skyline.Landmarks(parent: Model, city: number, lifetime: { Active: boolean })
	local batch = CityMesh.New()
	local seed = Planet.Cities[city].Seed
	local mini = scale / Planet.HorizonScale
	local placements: { { X: number, Z: number, W: number, H: number, D: number, N: number } } = {}
	local deadline = os.clock() + Planet.SkylineBudget
	for z = -Planet.CityRadius, Planet.CityRadius, width do
		for x = -Planet.CityRadius, Planet.CityRadius, width do
			if os.clock() >= deadline then
				task.wait()
				deadline = os.clock() + Planet.SkylineBudget
			end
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
			table.insert(placements, { X = tx, Z = tz, W = w, H = h, D = d, N = n })
			if batch then
				CityMesh.Tower(batch, Vector3.new(tx * cell, 0, tz * cell), w, h, d, n, city)
			end
		end
	end
	if batch then
		local part = CityMesh.Bake(batch, parent, Vector3.zero, lifetime, mini, 0)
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
			CityBlocks.Facade(city, plot.N),
			CFrame.new(Vector3.new(plot.X * cell, plot.H / 2, plot.Z * cell) * mini)
		)
		if os.clock() >= deadline then
			task.wait()
			deadline = os.clock() + Planet.SkylineBudget
		end
	end
end

function Skyline.Create(
	parent: Folder,
	city: number,
	east: number,
	south: number,
	damage: { [string]: number }
): District
	local district: District = { Active = true, Shells = {}, Dirty = {}, Running = false, Parent = parent }
	local order: { Vector2 } = {}
	local radius = Planet.CityRadius
	for z = -radius, radius, width do
		for x = -radius, radius, width do
			if Vector2.new(x + width / 2, z + width / 2).Magnitude <= radius + width then
				table.insert(order, Vector2.new(x, z))
			end
		end
	end
	local eye = Vector2.new(east, south) / cell - Vector2.one * ((width - 1) / 2)
	table.sort(order, function(a, b)
		return (a - eye).Magnitude < (b - eye).Magnitude
	end)
	task.defer(function()
		local useMesh = true
		local seed = Planet.Cities[city].Seed
		local deadline = os.clock() + Planet.SkylineBudget
		for _, chunk in order do
			if not district.Active then
				break
			end
			local batch = if useMesh then CityMesh.New() else nil
			useMesh = batch ~= nil
			local origin = Vector3.new(chunk.X * cell, 0, chunk.Y * cell)
			local tiles: { [string]: Plot } = {}
			for dz = 0, width - 1 do
				for dx = 0, width - 1 do
					if os.clock() >= deadline then
						task.wait()
						deadline = os.clock() + Planet.SkylineBudget
					end
					if not district.Active then
						if batch then
							batch.Mesh:Destroy()
						end
						return
					end
					local x, z = chunk.X + dx, chunk.Y + dz
					if Layout.Kind(x, z, seed, radius) ~= "Tower" then
						continue
					end
					local w, h, d, n = Layout.Tower(x, z, seed)
					local plot: Plot =
						{ X = x, Z = z, W = w * 0.985, H = h * 0.995, D = d * 0.985, N = n, Hidden = false }
					tiles[`{x}/{z}`] = plot
					if batch then
						CityMesh.Tower(
							batch,
							Vector3.new(dx * cell, 0, dz * cell),
							plot.W,
							plot.H,
							plot.D,
							n,
							city
						)
					end
				end
			end
			local base: MeshPart? = nil
			if batch then
				if next(tiles) then
					base = CityMesh.Bake(batch, parent, origin, district, scale, Planet.RenderHeight)
				end
				batch.Mesh:Destroy()
			end
			if not district.Active then
				return
			end
			if not next(tiles) then
				continue
			end
			local section: Chunk? = if base
				then { Base = base, Origin = origin, City = city, Tiles = tiles, Count = 0, Version = 0 }
				else nil
			useMesh = base ~= nil
			for key, plot in tiles do
				plot.Chunk = section
				district.Shells[key] = plot
				if not section then
					pieces(parent, city, plot)
					if os.clock() >= deadline then
						task.wait()
						deadline = os.clock() + Planet.SkylineBudget
					end
					if not district.Active then
						return
					end
				end
				Skyline.Hide(district, key, damage[`{city}/{key}`] ~= nil)
			end
		end
	end)
	return district
end

function Skyline.Destroy(district: District)
	district.Active = false
	table.clear(district.Shells)
	table.clear(district.Dirty)
end

return Skyline
