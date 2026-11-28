--!strict

local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)

local SnakeTrench = {}

local depth = 8

local function standIn(zone: Types.Zone): (model: Model) -> ()
	local hole = zone.Options.Hole :: { number }
	local w, d = hole[1], hole[2]
	return function(model: Model)
		local colors = Shape.Colors
		local earth = Enum.Material.Ground
		Shape.Part(model, "Earth", Vector3.new(w, 1, d), CFrame.new(0, -depth - 0.5, 0), colors.Dirt, earth)
		for _, sign in { -1, 1 } do
			Shape.Part(
				model,
				"Earth",
				Vector3.new(2, depth, d),
				CFrame.new(sign * (w / 2 - 1), -depth / 2, 0),
				colors.Dirt,
				earth
			)
			Shape.Part(
				model,
				"Shoring",
				Vector3.new(w - 4, depth, 2),
				CFrame.new(0, -depth / 2, sign * (d / 2 - 1)),
				colors.Wood,
				Enum.Material.WoodPlanks
			)
		end
		Shape.Wedge(
			model,
			"Ramp",
			Vector3.new(d - 4, depth, 13.6),
			CFrame.new(w / 2 - 2 - 6.8, -depth / 2, 0) * CFrame.Angles(0, math.pi / 2, 0),
			colors.Dirt,
			earth
		)
		Shape.Marker(model, "Den", CFrame.new(-w / 2 + 6, -depth, 0))
		Shape.Marker(model, "Exit", CFrame.new(w / 2 - 1, 0, 0))
	end
end

function SnakeTrench.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "SnakeTrench", Shape.Place(context, zone), context.Root, standIn(zone))
	model.Name = zone.Name
	local hole = zone.Options.Hole :: { number }
	local root = Shape.Root(model)
	Shape.Spot(context, "Climb", Shape.At(model, "Exit"))
	local climb = Shape.Attachment(model, "Climb1")
	if climb then
		Bed.Truss(model, root.CFrame:ToObjectSpace(climb.WorldCFrame), 8.75)
		Shape.Spot(context, "Climb", Shape.At(model, "Exit1"))
	end
	Shape.Spot(context, "Den", Shape.At(model, "Den"))
	Shape.Area(
		context,
		"Snake",
		"Animal",
		root.CFrame * CFrame.new(0, -depth / 2, 0),
		Vector3.new(hole[1] - 4, depth, hole[2] - 4),
		true
	)
	return { Name = zone.Name, Model = model }
end

return SnakeTrench
