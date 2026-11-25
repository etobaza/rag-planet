--!strict

local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Water = require(script.Parent.Water)

local CrocPit = {}

local depth = 8
local murk = Color3.fromRGB(150, 150, 100)
local mud = Color3.fromRGB(96, 80, 56)
local bridgeX = 10
local dockX, dockZ = -12, 12

local function pond(zone: Types.Zone): (model: Model) -> ()
	local hole = zone.Options.Hole :: { number }
	local w, d = hole[1], hole[2]
	return function(model: Model)
		local ground = Enum.Material.Mud
		Shape.Part(
			model,
			"Banks",
			Vector3.new(w, 1, d),
			CFrame.new(0, -depth - 0.5, 0),
			Color3.fromRGB(70, 60, 42),
			ground
		)
		for _, sign in { -1, 1 } do
			Shape.Part(
				model,
				"Banks",
				Vector3.new(2, depth, d),
				CFrame.new(sign * (w / 2 - 1), -depth / 2, 0),
				mud,
				ground
			)
			Shape.Part(
				model,
				"Banks",
				Vector3.new(w - 4, depth, 2),
				CFrame.new(0, -depth / 2, sign * (d / 2 - 1)),
				mud,
				ground
			)
		end
		for index, at in { Vector3.new(-20, 0.6, -17), Vector3.new(19, 0.5, 16), Vector3.new(-18, 0.4, 15) } do
			Shape.Part(
				model,
				"Rocks",
				Vector3.new(4 + index, 1.4, 3 + index),
				CFrame.new(at) * CFrame.Angles(0, index, 0),
				Shape.Colors.Stone,
				Enum.Material.Slate
			)
		end
		for _, at in { Vector3.new(-6, -2.1, -8), Vector3.new(8, -2.1, 9) } do
			Shape.Cylinder(
				model,
				"Logs",
				9,
				1.6,
				CFrame.new(at) * CFrame.Angles(0, 0.6, 0),
				Shape.Colors.Wood,
				Enum.Material.Wood
			)
		end
		Shape.Part(
			model,
			"Water",
			Vector3.new(w - 4.3, 0.4, d - 4.3),
			CFrame.new(0, -2.2, 0),
			murk,
			Enum.Material.SmoothPlastic,
			false
		)
		Shape.Marker(model, "Exit1", CFrame.new(-w / 2 + 2, 0.2, 0))
		Shape.Marker(model, "Exit2", CFrame.new(w / 2 - 2, 0.2, 0))
		Shape.Marker(model, "Water", CFrame.new(0, -2, 0))
	end
end

local function bridge(model: Model)
	local colors = Shape.Colors
	for _, x in { -2.6, 2.6 } do
		for _, z in { -29.5, 29.5 } do
			Shape.Part(
				model,
				"Posts",
				Vector3.new(0.8, 6, 0.8),
				CFrame.new(x, 3, z),
				colors.Wood,
				Enum.Material.Wood
			)
		end
		Shape.Part(
			model,
			"Ropes",
			Vector3.new(0.25, 0.25, 59),
			CFrame.new(x, 4.2, 0),
			colors.Dirt,
			Enum.Material.Fabric,
			false
		)
	end
	for index = 0, 11 do
		local z = -25.3 + index * 4.6
		local sag = 0.6 * (1 - (z / 27) ^ 2)
		Shape.Part(
			model,
			"Deck",
			Vector3.new(5, 0.35, 4),
			CFrame.new(0, 1.2 - sag, z),
			colors.Wood,
			Enum.Material.WoodPlanks
		)
	end
	for _, z in { -28.6, 28.6 } do
		Shape.Part(
			model,
			"Deck",
			Vector3.new(5, 0.35, 2.8),
			CFrame.new(0, 1.2, z),
			colors.Wood,
			Enum.Material.WoodPlanks
		)
	end
	Shape.Marker(model, "EndA", CFrame.new(0, 1.4, -29))
	Shape.Marker(model, "EndB", CFrame.new(0, 1.4, 29))
end

local function dock(model: Model)
	local colors = Shape.Colors
	Shape.Part(
		model,
		"Deck",
		Vector3.new(14, 0.6, 40),
		CFrame.new(0, 0.7, 0),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	for _, x in { -6, 6 } do
		for _, z in { -18, -6, 6 } do
			Shape.Cylinder(
				model,
				"Piles",
				depth + 0.4,
				1.2,
				CFrame.new(x, -depth / 2 + 0.2, z) * CFrame.Angles(0, 0, math.pi / 2),
				colors.Dirt,
				Enum.Material.Wood
			)
		end
		Shape.Cylinder(
			model,
			"Bollards",
			1.2,
			1,
			CFrame.new(x, 1.6, -18) * CFrame.Angles(0, 0, math.pi / 2),
			colors.Dark,
			Enum.Material.Metal
		)
	end
	Shape.Marker(model, "End", CFrame.new(0, 1, -20))
	Shape.Marker(model, "Ladder", CFrame.new(6.5, 0, -18))
end

function CrocPit.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "CrocPit", place, context.Root, pond(zone))
	model.Name = zone.Name
	local root = Shape.Root(model)
	local top = Shape.At(model, "Water").Position.Y - root.Position.Y
	local box, size = Water.Volume(model, top, -depth)
	local silt = Shape.Part(
		model,
		"Silt",
		Vector3.new(size.X - 0.4, 0.3, size.Z - 0.4),
		root.CFrame:ToObjectSpace(box) * CFrame.new(0, size.Y / 2 - 0.4, 0),
		murk,
		Enum.Material.SmoothPlastic,
		false
	)
	silt.Transparency = 0.3
	silt.CastShadow = false
	local exits = Shape.Numbered(model, "Exit")
	for _, exit in exits do
		local offset = root.CFrame:ToObjectSpace(exit).Position
		local side = if offset.X < 0 then -1 else 1
		Bed.Truss(model, CFrame.new(side * (size.X / 2 - 1), -depth / 2, offset.Z), depth)
	end
	local span = Shape.Spawn(context, "RopeBridge", place * CFrame.new(bridgeX, 0, 0), model, bridge)
	span.Name = "RopeBridge"
	Shape.Spot(context, "Drop", (Shape.At(span, "EndA"):Lerp(Shape.At(span, "EndB"), 0.5)))
	local jetty = Shape.Spawn(context, "Dock", place * CFrame.new(dockX, 0, dockZ), model, dock)
	jetty.Name = "Dock"
	local ladder = Shape.At(jetty, "Ladder")
	Bed.Truss(model, root.CFrame:ToObjectSpace(ladder) * CFrame.new(0, -depth / 2 + 0.4, 0), depth + 0.8)
	Shape.Spot(context, "Drop", Shape.At(jetty, "End"))
	Shape.Spot(context, "Climb", ladder)
	Shape.Area(context, "Croc", "Animal", box, size, true)
	local bed = Water.Attach(context, model, zone.Name, box, size, exits)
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

return CrocPit
