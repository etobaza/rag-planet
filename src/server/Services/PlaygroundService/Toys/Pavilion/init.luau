--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Door = require(script.Door)
local Piano = require(script.Piano)

local Pavilion = {}

local colors = Shape.Colors

local function standIn(model: Model)
	local base = Shape.Part(
		model,
		"Base",
		Vector3.new(40, 1, 28),
		CFrame.new(0, 0.5, 0),
		colors.Concrete,
		Enum.Material.Pavement
	)
	Surfaces.Apply(base, "Tile")
	local first = true
	for _, x in { -19, 19 } do
		for _, z in { -13, 13 } do
			local pier = Shape.Part(
				model,
				"Piers",
				Vector3.new(2, 13, 2),
				CFrame.new(x, 7.5, z),
				colors.White,
				Enum.Material.Concrete
			)
			if not first then
				pier:SetAttribute("Owner", "Piers")
			end
			first = false
		end
	end
	local panes: { { Size: Vector3, At: CFrame } } = {
		{ Size = Vector3.new(36, 13, 0.3), At = CFrame.new(0, 7.5, 13.4) },
		{ Size = Vector3.new(0.3, 13, 24), At = CFrame.new(-19.4, 7.5, 0) },
		{ Size = Vector3.new(0.3, 13, 24), At = CFrame.new(19.4, 7.5, 0) },
		{ Size = Vector3.new(11.5, 13, 0.3), At = CFrame.new(-12.25, 7.5, -13.4) },
		{ Size = Vector3.new(11.5, 13, 0.3), At = CFrame.new(12.25, 7.5, -13.4) },
	}
	for index, pane in panes do
		local part = Shape.Part(model, "Glass", pane.Size, pane.At, colors.Glass, Enum.Material.SmoothPlastic)
		part.Transparency = 0.55
		if index > 1 then
			part:SetAttribute("Owner", "Glass")
		end
	end
	Shape.Part(
		model,
		"Roof",
		Vector3.new(44, 2.2, 32),
		CFrame.new(0, 15, 0),
		colors.Green,
		Enum.Material.SmoothPlastic
	)
	Shape.Part(
		model,
		"Counter",
		Vector3.new(20, 3.2, 2.4),
		CFrame.new(0, 2.6, 8),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Shape.Part(
		model,
		"CounterTop",
		Vector3.new(20.6, 0.3, 2.8),
		CFrame.new(0, 4.35, 8),
		colors.White,
		nil,
		false
	)
	Shape.Marker(model, "Door", CFrame.new(0, 1, -13))
	Shape.Marker(model, "Roof", CFrame.new(14, 16.1, -12))
end

function Pavilion.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "Pavilion", place, context.Root, standIn)
	model.Name = zone.Name
	local door = Door.Build(context, model, Shape.At(model, "Door"))
	local piano = Piano.Build(context, model, Shape.At(model, "Roof"), place)
	Shape.Spot(context, "Watch", place * CFrame.new(0, 0, -22) * CFrame.Angles(0, math.pi, 0))

	local function reset()
		door.Reset()
		piano.Reset()
	end

	local function stop()
		door.Stop()
		piano.Stop()
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = stop }
end

return Pavilion
