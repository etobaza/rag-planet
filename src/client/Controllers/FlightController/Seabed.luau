--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Geometry = require(script.Parent.Geometry)
local Seabed = {}

function Seabed.Create(parent: Folder, cleanup: any)
	local model = Instance.new("Model")
	model.Name = "Shelf"
	cleanup:Add(model)
	local ground = Geometry.Part(
		model,
		"Seafloor",
		Vector3.new(1900, 3, 1900),
		Color3.fromRGB(91, 110, 102),
		CFrame.identity,
		Enum.Material.Sand
	)
	model.PrimaryPart = ground
	local random = Random.new(Planet.UniverseSeed)
	for i = 1, 54 do
		local x, z = random:NextNumber(-840, 840), random:NextNumber(-840, 840)
		local s = random:NextNumber(8, 50)
		Geometry.Sphere(
			model,
			"Basalt",
			Vector3.new(s * 1.6, s * 0.52, s),
			Color3.fromRGB(53 + i % 19, 77 + i % 12, 78 + i % 16),
			CFrame.new(x, 1, z) * CFrame.Angles(0, random:NextNumber(-3, 3), 0),
			Enum.Material.Slate
		)
	end
	return function(state: Flight.State, anchor: Vector3)
		if state.Altitude >= 0 or Flight.Floor(state) ~= Planet.SeaFloor then
			model.Parent = nil
			return
		end
		model.Parent = parent
		local scrollX = (state.Longitude * Planet.Radius * math.cos(state.Latitude) * Planet.SurfaceScale)
			% 220
		local scrollZ = (-state.Latitude * Planet.Radius * Planet.SurfaceScale) % 220
		model:PivotTo(
			CFrame.new(
				anchor.X - scrollX,
				Planet.RenderHeight + (Planet.SeaFloor - 2.4) * Planet.SurfaceScale,
				anchor.Z - scrollZ
			)
		)
	end
end

return Seabed
