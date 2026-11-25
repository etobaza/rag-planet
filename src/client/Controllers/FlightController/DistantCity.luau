--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Atlas = require(script.Parent.Atlas)
local Skyline = require(script.Parent.Skyline)
local Flight = require(ReplicatedStorage.World.Flight)
local DistantCity = {}

function DistantCity.Create(parent: Folder, cleanup: any, atlas: Atlas.Atlas)
	local models: { Model } = {}
	local towers: { { BasePart } } = {}
	local fades: { number } = {}
	for city in Planet.Cities do
		local model = Instance.new("Model")
		model.Name = "Distant" .. Planet.Cities[city].Name
		model.WorldPivot = CFrame.identity
		cleanup:Add(model)
		models[city], towers[city], fades[city] = model, {}, -1
	end
	local active = 0
	local lifetime = { Active = true }
	cleanup:Add(function()
		lifetime.Active = false
	end)
	task.defer(function()
		for city, model in models do
			Skyline.Landmarks(model, city, lifetime, atlas)
			if not lifetime.Active then
				return
			end
			for _, item in model:GetChildren() do
				if item:IsA("BasePart") then
					table.insert(towers[city], item)
				end
			end
		end
	end)
	local function update(
		city: number,
		east: number,
		south: number,
		distance: number,
		alt: number,
		anchor: Vector3
	)
		local fadeIn = math.clamp((distance - Planet.CityRadius * Planet.Cell) / 4200, 0, 1)
		local horizon = math.sqrt(2 * Planet.Radius * math.max(0, alt)) + math.sqrt(2 * Planet.Radius * 300)
		local visibility = fadeIn
			* math.clamp((horizon - distance) / 20000, 0, 1)
			* math.clamp((95000 - alt) / 20000, 0, 1)
			* math.clamp((Flight.Reach(alt) - 2500 - distance) / 5000, 0, 1)
		local nextCity = if visibility > 0 and #towers[city] > 0 then city else 0
		if active ~= nextCity then
			if active > 0 then
				models[active].Parent = nil
			end
			active = nextCity
		end
		if active == 0 then
			return
		end
		local drop = anchor.Y - Planet.RenderHeight + distance ^ 2 / (2 * Planet.Radius) * Planet.SurfaceScale
		local model = models[city]
		local offset = Vector3.new(east * Planet.SurfaceScale, drop, south * Planet.SurfaceScale)
		local tier = math.max(
			0,
			math.ceil(
				math.log(math.max(1, offset.Magnitude / (Planet.HorizonScale * Planet.HorizonDepth)), 2)
			)
		)
		local factor = 2 ^ -tier
		if model:GetScale() ~= factor then
			model:ScaleTo(factor)
		end
		local target = anchor - offset * (factor / Planet.HorizonScale)
		if (model:GetPivot().Position - target).Magnitude > 0.002 then
			model:PivotTo(CFrame.new(target))
		end
		if model.Parent ~= parent then
			model.Parent = parent
		end
		local fade = math.round((1 - visibility * 0.83) * 24) / 24
		if fades[city] ~= fade then
			fades[city] = fade
			for _, tower in towers[city] do
				tower.Transparency = fade
			end
		end
	end
	return update
end

return DistantCity
