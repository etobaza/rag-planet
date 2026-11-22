--!strict

local AssetService = game:GetService("AssetService")
local Geography = require(script.Parent.Geography)
local Geometry = require(script.Parent.Geometry)
local radius = 880

local Globe = {}

local function normal(lat: number, lon: number): Vector3
	local parallel = math.cos(lat)
	return Vector3.new(parallel * math.sin(lon), math.sin(lat), parallel * math.cos(lon))
end

local function surface(mesh: EditableMesh, model: Model): MeshPart?
	local rings, slices = 64, 136
	local previous, previousColors = {}, {}
	for j = 0, rings do
		if not model.Parent then
			return nil
		end
		local row, colors = {}, {}
		local lat = (j / rings - 0.5) * math.pi
		for i = 0, slices - 1 do
			local lon = (i / slices * 2 - 1) * math.pi
			row[i + 1] = mesh:AddVertex(normal(lat, lon) * radius)
			local color = Geography.Sample(math.deg(lat), math.deg(lon))
			colors[i + 1] = mesh:AddColor(color, 1)
		end
		if j > 0 then
			for i = 1, slices do
				local k = i % slices + 1
				if j < rings then
					local a = mesh:AddTriangle(previous[i], row[k], row[i])
					mesh:SetFaceColors(a, { previousColors[i], colors[k], colors[i] })
				end
				if j > 1 then
					local b = mesh:AddTriangle(previous[i], previous[k], row[k])
					mesh:SetFaceColors(b, { previousColors[i], previousColors[k], colors[k] })
				end
			end
		end
		previous, previousColors = row, colors
		task.wait()
	end
	local part = AssetService:CreateMeshPartAsync(
		Content.fromObject(mesh),
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	part.Name = "BlueMarble"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow =
		true, false, false, false, false
	part.Color = Color3.new(1, 1, 1)
	part.CFrame = model:GetPivot()
	if not model.Parent then
		part:Destroy()
		return nil
	end
	part.Parent = model
	return part
end

local function continents(model: Model, fallback: Model)
	for latitude = -78, 78, 6 do
		if not model.Parent then
			return
		end
		local slices = math.max(10, math.round(62 * math.cos(math.rad(latitude))))
		for i = 0, slices - 1 do
			local longitude = i / slices * 360 - 180
			local color, land, cloud = Geography.Sample(latitude, longitude)
			if land or cloud > 0.45 then
				local up = normal(math.rad(latitude), math.rad(longitude))
				local east = Vector3.new(math.cos(math.rad(longitude)), 0, -math.sin(math.rad(longitude)))
				local cf = CFrame.fromMatrix(up * (radius + 0.4), east, up)
				Geometry.Part(
					fallback,
					if land then "Coast" else "Cloud",
					Vector3.new(
						radius * math.cos(math.rad(latitude)) * 2 * math.pi / slices * 1.02,
						1.2,
						radius * math.rad(6.1)
					),
					color,
					model:GetPivot() * cf
				)
			end
		end
		task.wait()
	end
end

function Globe.Create(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Earth"
	local sea = Geometry.Sphere(
		model,
		"Ocean",
		Vector3.one * radius * 2,
		Color3.fromRGB(17, 71, 127),
		CFrame.identity
	)
	model.PrimaryPart = sea
	local halo = Geometry.Sphere(
		model,
		"AtmosphericLimb",
		Vector3.one * radius * 2.019,
		Color3.fromRGB(66, 168, 255),
		CFrame.identity,
		Enum.Material.Neon
	)
	halo.Transparency = 0.88
	model.Parent = parent
	local fallback = Instance.new("Model")
	fallback.Name = "Continents"
	fallback.Parent = model
	task.spawn(continents, model, fallback)
	task.spawn(function()
		local ok, mesh = pcall(function()
			return AssetService:CreateEditableMesh()
		end)
		if not ok or not mesh then
			return
		end
		local built, part = pcall(surface, mesh, model)
		if built and part then
			fallback:Destroy()
			sea.Transparency = 1
		else
			mesh:Destroy()
		end
	end)
	return model
end

function Globe.Position(
	model: Model,
	eye: Vector3,
	lat: number,
	lon: number,
	alt: number,
	earthRadius: number
)
	local up = normal(lat, lon)
	local east = Vector3.new(math.cos(lon), 0, -math.sin(lon))
	local basis = CFrame.fromMatrix(Vector3.zero, east, up)
	model:PivotTo(CFrame.new(eye - Vector3.yAxis * radius * (1 + alt / earthRadius)) * basis:Inverse())
end

return Globe
