--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Geometry = require(script.Parent.Geometry)
local Recipes = require(script.Parent.Kit.Recipes)

local CityBlocks = {}
local s = Planet.SurfaceScale
local ground = Vector3.yAxis * Planet.RenderHeight
local glow = Color3.fromRGB(255, 195, 126)
local curb = Color3.fromRGB(115, 119, 117)
local asphalt = Color3.fromRGB(44, 49, 57)
local moss = Color3.fromRGB(79, 117, 91)
local water = Color3.fromRGB(40, 107, 125)

local function block(
	model: Model,
	label: string,
	pos: Vector3,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return Geometry.Part(model, label, size * s, color, CFrame.new(ground + pos * s), material)
end

function CityBlocks.SetDetail(model: Model, x: number, z: number, enabled: boolean)
	local previous = model:FindFirstChild("StreetDetail")
	if previous then
		previous:Destroy()
	end
	if not enabled or not model:FindFirstChild("Sidewalk") then
		return
	end
	local cell = Planet.Cell
	local pos = Vector3.new(x * cell, 0, z * cell)
	local extra = Instance.new("Model")
	extra.Name = "StreetDetail"
	for sign = -1, 1, 2 do
		block(
			extra,
			"LaneStripe",
			pos + Vector3.new(sign * cell / 4, 0.08, cell / 2 - 0.4),
			Vector3.new(7, 0.1, 0.18),
			glow
		)
		block(
			extra,
			"LaneStripe",
			pos + Vector3.new(cell / 2 - 0.4, 0.08, sign * cell / 4),
			Vector3.new(0.18, 0.1, 7),
			glow
		)
	end
	extra.Parent = model
end

local function crown(model: Model, pos: Vector3, w: number, h: number, d: number, wall: Color3)
	local height = math.clamp(h * 0.09, 7, 18)
	block(
		model,
		"Lantern",
		pos + Vector3.yAxis * (h + height * 0.5),
		Vector3.new(w * 0.26, height, d * 0.31),
		wall:Lerp(curb, 0.5),
		Enum.Material.Metal
	)
	block(model, "Spire", pos + Vector3.yAxis * (h + height + 5), Vector3.new(0.65, 10, 0.65), wall)
	block(
		model,
		"Beacon",
		pos + Vector3.yAxis * (h + height + 10),
		Vector3.one * 0.75,
		glow,
		Enum.Material.Neon
	)
end

function CityBlocks.Build(city: number, x: number, z: number, detail: boolean, state: number): Model
	local seed, cell = Planet.Cities[city].Seed, Planet.Cell
	local pos = Vector3.new(x * cell, 0, z * cell)
	local model = Instance.new("Model")
	model.Name = `Block_{x}_{z}`
	local kind = Layout.Kind(x, z, seed, Planet.CityRadius)
	if kind == "Water" or kind == "Wild" then
		block(
			model,
			kind,
			pos - Vector3.yAxis,
			Vector3.new(cell, 1.8, cell),
			if kind == "Water" then water else moss
		)
		return model
	end
	block(model, "Crossroads", pos - Vector3.yAxis, Vector3.new(cell, 2, cell), asphalt)
	block(
		model,
		"Sidewalk",
		pos,
		Vector3.new(cell - 17, 0.7, cell - 17),
		if kind == "Park" then moss else curb
	)
	if detail then
		CityBlocks.SetDetail(model, x, z, true)
	end
	if kind == "Park" then
		for i = 1, 4 do
			local offset = Vector3.new((i % 2 - 0.5) * 32, 4, (math.floor((i - 1) / 2) - 0.5) * 36)
			Geometry.Sphere(
				model,
				"Canopy",
				Vector3.new(10, 12, 10) * s,
				moss:Lerp(Color3.fromRGB(30, 77, 64), i / 6),
				CFrame.new(ground + (pos + offset) * s)
			)
		end
		return model
	end
	local w, h, d, noise = Layout.Tower(x, z, seed)
	local tone = Recipes.Plan(x, z, seed).Palette.Wall
	local wall = Color3.fromRGB(tone[1], tone[2], tone[3])
	if state == 0 then
		for i = 1, 4 do
			local shard = block(
				model,
				"Rubble",
				pos + Vector3.new((i % 2 - 0.5) * w * 0.6, 2, (math.floor((i - 1) / 2) - 0.5) * d * 0.63),
				Vector3.new(w * 0.38, 4 + i, d * 0.26),
				wall
			)
			shard.CFrame *= CFrame.Angles(i * 0.15, i, 0.3)
		end
	elseif state < 0 and noise > 0.81 and h > 105 then
		crown(model, pos, w, h, d, wall)
	end
	return model
end

return CityBlocks
