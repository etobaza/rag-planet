--!strict

local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Water = require(script.Parent.Water)

local SharkTank = {}

local base = 0.8
local wall = 15.2
local tint = Color3.fromRGB(120, 180, 190)

local function standIn(zone: Types.Zone): (model: Model) -> ()
	local w, d = zone.W, zone.D
	return function(model: Model)
		local colors = Shape.Colors
		local metal = Enum.Material.DiamondPlate
		Shape.Part(
			model,
			"Base",
			Vector3.new(w, base, d),
			CFrame.new(0, base / 2, 0),
			colors.Concrete,
			Enum.Material.Concrete
		)
		local top = base + wall
		for _, sign in { -1, 1 } do
			local side = Shape.Part(
				model,
				"Glass",
				Vector3.new(1, wall, d - 2),
				CFrame.new(sign * (w / 2 - 0.5), base + wall / 2, 0),
				tint,
				Enum.Material.SmoothPlastic
			)
			side.Transparency = 0.55
			local front = Shape.Part(
				model,
				"Glass",
				Vector3.new(w - 2, wall, 1),
				CFrame.new(0, base + wall / 2, sign * (d / 2 - 0.5)),
				tint,
				Enum.Material.SmoothPlastic
			)
			front.Transparency = 0.55
			Shape.Part(
				model,
				"Walkway",
				Vector3.new(3, 0.5, d + 2),
				CFrame.new(sign * (w / 2 - 0.5), top + 0.25, 0),
				colors.Steel,
				metal
			)
			Shape.Part(
				model,
				"Walkway",
				Vector3.new(w - 4, 0.5, 3),
				CFrame.new(0, top + 0.25, sign * (d / 2 - 0.5)),
				colors.Steel,
				metal
			)
			Shape.Part(
				model,
				"Rails",
				Vector3.new(0.3, 0.3, d + 2),
				CFrame.new(sign * (w / 2 + 0.9), top + 3, 0),
				colors.Yellow
			)
			Shape.Part(
				model,
				"Rails",
				Vector3.new(w + 2, 0.3, 0.3),
				CFrame.new(0, top + 3, sign * (d / 2 + 0.9)),
				colors.Yellow
			)
			for _, z in { -1, 1 } do
				Shape.Part(
					model,
					"Frame",
					Vector3.new(1.6, wall + 0.4, 1.6),
					CFrame.new(sign * (w / 2 - 0.5), base + wall / 2, z * (d / 2 - 0.5)),
					colors.Dark,
					Enum.Material.Metal
				)
			end
		end
		Shape.Wedge(
			model,
			"Steps",
			Vector3.new(3.6, top, 22),
			CFrame.new(-10, top / 2, -d / 2 - 1.9) * CFrame.Angles(0, math.pi / 2, 0),
			colors.Steel,
			metal
		)
		Shape.Part(
			model,
			"Water",
			Vector3.new(w - 2.3, 0.4, d - 2.3),
			CFrame.new(0, 14.6, 0),
			tint,
			Enum.Material.SmoothPlastic,
			false
		)
		Shape.Marker(model, "Water", CFrame.new(0, 14.8, 0))
		Shape.Marker(model, "Exit", CFrame.new(0, top + 0.5, -d / 2 + 0.5))
	end
end

function SharkTank.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "SharkTank", Shape.Place(context, zone), context.Root, standIn(zone))
	model.Name = zone.Name
	local root = Shape.Root(model)
	local top = Shape.At(model, "Water").Position.Y - root.Position.Y
	local box, size = Water.Volume(model, top, base)
	local climbs = Shape.Numbered(model, "Climb")
	local exits = Shape.Numbered(model, "Exit")
	if #climbs == 0 then
		local exit = Shape.At(model, "Exit")
		local offset = root.CFrame:ToObjectSpace(exit).Position
		local side = if offset.Z < 0 then -1 else 1
		Bed.Truss(
			model,
			CFrame.new(offset.X, base + (top - base) / 2 + 0.6, side * (size.Z / 2 - 1)),
			top - base + 1.2
		)
		exits = { exit }
	else
		for _, climb in climbs do
			Bed.Truss(model, root.CFrame:ToObjectSpace(climb), 14.4)
		end
	end
	Shape.Area(context, "Shark", "Animal", box, size, true)
	local bed = Water.Attach(context, model, zone.Name, box, size, exits, tint, 0)
	return {
		Name = zone.Name,
		Model = model,
		Reset = function()
			Bed.Reset(bed)
		end,
		Stop = function()
			Bed.Stop(bed)
		end,
	}
end

return SharkTank
