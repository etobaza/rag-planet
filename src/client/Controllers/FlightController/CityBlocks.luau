--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Geometry = require(script.Parent.Geometry)
local Facades = require(script.Parent.Facades)

local CityBlocks = {}
local s = Planet.SurfaceScale
local ground = Vector3.yAxis * Planet.RenderHeight
local palettes = {
	{ Color3.fromRGB(47, 66, 80), Color3.fromRGB(97, 119, 128), Color3.fromRGB(182, 151, 127) },
	{ Color3.fromRGB(47, 59, 77), Color3.fromRGB(108, 144, 152), Color3.fromRGB(183, 126, 119) },
	{ Color3.fromRGB(90, 115, 118), Color3.fromRGB(168, 157, 135), Color3.fromRGB(140, 117, 106) },
}
local glows = { Color3.fromRGB(255, 195, 126), Color3.fromRGB(150, 221, 228), Color3.fromRGB(255, 218, 157) }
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

local function architecture(
	model: Model,
	pos: Vector3,
	w: number,
	h: number,
	d: number,
	noise: number,
	city: number
)
	local pane = palettes[city][2]
	local lit = glows[city]
	local decks = math.clamp(math.floor(h / 32), 2, 6)
	for i = 1, decks do
		local y = h * i / (decks + 1)
		block(
			model,
			"Spandrel",
			pos + Vector3.yAxis * y,
			Vector3.new(w + 0.4, if i % 3 == 0 then 1.4 else 0.55, d + 0.4),
			if i % 4 == 0 then lit else pane,
			Enum.Material.Metal
		)
	end
	for side = -1, 1, 2 do
		block(
			model,
			"Fin",
			pos + Vector3.new(side * (w / 2 - 1.2), h / 2, 0),
			Vector3.new(1.3, h, d + 0.8),
			pane,
			Enum.Material.Metal
		)
	end
	block(model, "Lobby", pos + Vector3.yAxis * 2.3, Vector3.new(w + 3, 4, d + 3), pane)
	block(model, "Canopy", pos + Vector3.new(0, 4.9, d / 2 + 1.8), Vector3.new(w * 0.66, 0.65, 5), lit)
	if noise > 0.58 then
		block(model, "Mast", pos + Vector3.yAxis * (h - 4), Vector3.new(0.7, 7, 0.7), lit, Enum.Material.Neon)
	end
end

function CityBlocks.Facade(city: number, noise: number): (Color3, Color3)
	local palette = palettes[city]
	return palette[1]:Lerp(palette[if noise > 0.6 then 3 else 2], noise * 0.85), palette[2]
end

function CityBlocks.SetDetail(model: Model, city: number, x: number, z: number, enabled: boolean)
	local previous = model:FindFirstChild("StreetDetail")
	if previous then
		previous:Destroy()
	end
	local crown = model:FindFirstChild("Crown")
	if not enabled then
		if crown then
			for _, layer in crown:GetChildren() do
				if layer:IsA("SurfaceGui") then
					layer:Destroy()
				end
			end
		end
		return
	end
	if not model:FindFirstChild("Sidewalk") then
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
			glows[1]
		)
		block(
			extra,
			"LaneStripe",
			pos + Vector3.new(cell / 2 - 0.4, 0.08, sign * cell / 4),
			Vector3.new(0.18, 0.1, 7),
			glows[1]
		)
	end
	if crown and crown:IsA("Part") then
		local w, h, d, noise = Layout.Tower(x, z, Planet.Cities[city].Seed)
		Facades.Apply(crown, noise, true)
		architecture(extra, pos, w, h * (if noise > 0.46 then 0.78 else 0.94), d, noise, city)
	end
	extra.Parent = model
end

function CityBlocks.Build(city: number, x: number, z: number, detail: boolean, ruined: boolean): Model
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
	local pad = Vector3.new(cell - 17, 0.7, cell - 17)
	block(model, "Sidewalk", pos, pad, if kind == "Park" then moss else curb)
	if kind == "Park" then
		if detail then
			CityBlocks.SetDetail(model, city, x, z, true)
		end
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
	local facade = CityBlocks.Facade(city, noise)
	if ruined then
		if detail then
			CityBlocks.SetDetail(model, city, x, z, true)
		end
		block(model, "Foundation", pos + Vector3.yAxis * 1.8, Vector3.new(w, 3.6, d), facade)
		for i = 1, 4 do
			local shard = block(
				model,
				"Rubble",
				pos + Vector3.new((i % 2 - 0.5) * w * 0.6, 2, (math.floor((i - 1) / 2) - 0.5) * d * 0.63),
				Vector3.new(w * 0.38, 4 + i, d * 0.26),
				facade
			)
			shard.CFrame *= CFrame.Angles(i * 0.15, i, 0.3)
		end
		return model
	end
	local shoulder = if noise > 0.46 then 0.78 else 0.94
	local tower = block(
		model,
		"Tower",
		pos + Vector3.yAxis * h * shoulder / 2,
		Vector3.new(w, h * shoulder, d),
		facade,
		Enum.Material.SmoothPlastic
	)
	tower.CastShadow = true
	Facades.Apply(tower, noise, true)
	local crown = block(
		model,
		"Crown",
		pos + Vector3.yAxis * h * (1 + shoulder) / 2,
		Vector3.new(w * 0.84, h * (1 - shoulder), d * 0.84),
		facade:Lerp(palettes[city][2], 0.26)
	)
	Facades.Apply(crown, noise)
	block(
		model,
		"Roof",
		pos + Vector3.yAxis * (h + 0.3),
		Vector3.new(w * 0.85, 0.7, d * 0.85),
		facade:Lerp(curb, 0.34)
	)
	if noise > 0.6 then
		block(
			model,
			"MechanicalPenthouse",
			pos + Vector3.new(w * 0.12, h + 1.6, 0),
			Vector3.new(w * 0.41, 3.2, d * 0.5),
			facade
		)
	end
	block(
		model,
		"Cornice",
		pos + Vector3.yAxis * h * shoulder,
		Vector3.new(w + 0.5, 0.8, d + 0.5),
		palettes[city][2],
		Enum.Material.Metal
	)
	if noise > 0.81 and h > 105 then
		local crownHeight = math.clamp(h * 0.09, 7, 18)
		block(
			model,
			"Lantern",
			pos + Vector3.yAxis * (h + crownHeight * 0.5),
			Vector3.new(w * 0.26, crownHeight, d * 0.31),
			palettes[city][2],
			Enum.Material.Metal
		)
		block(
			model,
			"Spire",
			pos + Vector3.yAxis * (h + crownHeight + 5),
			Vector3.new(0.65, 10, 0.65),
			facade
		)
		block(
			model,
			"Beacon",
			pos + Vector3.yAxis * (h + crownHeight + 10),
			Vector3.one * 0.75,
			glows[city],
			Enum.Material.Neon
		)
	end
	if detail then
		CityBlocks.SetDetail(model, city, x, z, true)
	end
	return model
end

return CityBlocks
