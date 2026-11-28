--!strict

local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)

local SpiderPit = {}

local depth = 16
local concrete = Color3.fromRGB(150, 146, 138)

local function standIn(zone: Types.Zone): (model: Model) -> ()
	local hole = zone.Options.Hole :: { number }
	local w, d = hole[1], hole[2]
	return function(model: Model)
		local colors = Shape.Colors
		local material = Enum.Material.Concrete
		Shape.Part(
			model,
			"Floor",
			Vector3.new(w, 1, d),
			CFrame.new(0, -depth - 0.5, 0),
			colors.Dirt,
			Enum.Material.Ground
		)
		for _, sign in { -1, 1 } do
			Shape.Part(
				model,
				"Shell",
				Vector3.new(2, depth, d),
				CFrame.new(sign * (w / 2 - 1), -depth / 2, 0),
				concrete,
				material
			)
			Shape.Part(
				model,
				"Shell",
				Vector3.new(w - 4, depth, 2),
				CFrame.new(0, -depth / 2, sign * (d / 2 - 1)),
				concrete,
				material
			)
			Shape.Part(
				model,
				"Rim",
				Vector3.new(2.6, 0.8, d),
				CFrame.new(sign * (w / 2 - 1.3), -0.4, 0),
				colors.Concrete,
				material
			)
			Shape.Part(
				model,
				"Rim",
				Vector3.new(w - 5.2, 0.8, 2.6),
				CFrame.new(0, -0.4, sign * (d / 2 - 1.3)),
				colors.Concrete,
				material
			)
		end
		local index = 0
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				index += 1
				local at = Vector3.new(x * (w / 2 - 2.35), 4, z * (d / 2 - 1.5))
				Shape.Part(
					model,
					"WebPosts",
					Vector3.new(1, 8, 1),
					CFrame.new(at),
					colors.Wood,
					Enum.Material.Wood
				)
				Shape.Marker(model, "Post" .. index, CFrame.new(at + Vector3.new(0, 3, 0)))
			end
		end
		Shape.Part(
			model,
			"Ladder",
			Vector3.new(2.4, depth + 3, 0.3),
			CFrame.new(0, -depth / 2 + 1.5, -d / 2 + 2.2),
			colors.Steel,
			Enum.Material.Metal,
			false
		)
		Shape.Marker(model, "Exit", CFrame.new(0, 0.4, -d / 2 + 0.4))
		Shape.Marker(model, "Web", CFrame.new(0, -4, 0))
	end
end

function SpiderPit.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "SpiderPit", Shape.Place(context, zone), context.Root, standIn(zone))
	model.Name = zone.Name
	local hole = zone.Options.Hole :: { number }
	local info = if model:GetAttribute("Kit") and context.Kit then context.Kit.Info("SpiderPit") else nil
	if info and info.Hole then
		Bed.Lip(model, Vector2.new(hole[1], hole[2]), info.Hole, concrete)
	end
	local root = Shape.Root(model)
	local climbs = Shape.Numbered(model, "Climb")
	if #climbs > 0 then
		for _, climb in climbs do
			Bed.Truss(model, root.CFrame:ToObjectSpace(climb), depth + 0.8)
		end
		for _, exit in Shape.Numbered(model, "Exit") do
			Shape.Spot(context, "Climb", exit)
		end
	else
		local exit = Shape.At(model, "Exit")
		local offset = root.CFrame:ToObjectSpace(exit).Position
		Bed.Truss(model, CFrame.new(offset.X, -depth / 2, offset.Z + 1.9), depth + 0.8)
		Shape.Spot(context, "Climb", exit)
	end
	Shape.Spot(context, "Web", Shape.At(model, "Web"))
	Shape.Area(
		context,
		"Spider",
		"Animal",
		root.CFrame * CFrame.new(0, -depth / 2, 0),
		Vector3.new(hole[1] - 4, depth, hole[2] - 4),
		true
	)
	return { Name = zone.Name, Model = model }
end

return SpiderPit
