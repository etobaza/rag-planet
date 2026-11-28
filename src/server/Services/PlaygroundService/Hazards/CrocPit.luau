--!strict

local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Water = require(script.Parent.Water)

local CrocPit = {}

local depth = 8
local murk = Color3.fromRGB(106, 126, 82)
local mud = Color3.fromRGB(96, 80, 56)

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

function CrocPit.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "CrocPit", place, context.Root, pond(zone))
	model.Name = zone.Name
	local root = Shape.Root(model)
	local top = Shape.At(model, "Water").Position.Y - root.Position.Y
	local box, size = Water.Volume(model, top, -depth)
	local exits = Shape.Numbered(model, "Exit")
	local climbs = Shape.Numbered(model, "Climb")
	if #climbs > 0 then
		for _, climb in climbs do
			Bed.Truss(model, root.CFrame:ToObjectSpace(climb), 8)
		end
	else
		for _, exit in exits do
			local offset = root.CFrame:ToObjectSpace(exit).Position
			local side = if offset.X < 0 then -1 else 1
			Bed.Truss(model, CFrame.new(side * (size.X / 2 - 1), -depth / 2, offset.Z), depth)
		end
	end
	Shape.Area(context, "Croc", "Animal", box, size, true)
	local bed = Water.Attach(context, model, zone.Name, box, size, exits, murk)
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
