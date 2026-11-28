--!strict

local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Water = require(script.Parent.Water)

local DeepPool = {}

local depth = 26
local aqua = Color3.fromRGB(130, 200, 215)
local tile = Color3.fromRGB(176, 216, 228)
local coping = Color3.fromRGB(214, 214, 206)

local function standIn(zone: Types.Zone): (model: Model) -> ()
	local hole = zone.Options.Hole :: { number }
	local w, d = hole[1], hole[2]
	return function(model: Model)
		local tiles = Enum.Material.CeramicTiles
		Shape.Part(model, "Shell", Vector3.new(w, 1, d), CFrame.new(0, -depth - 0.5, 0), tile, tiles)
		for _, sign in { -1, 1 } do
			Shape.Part(
				model,
				"Shell",
				Vector3.new(2, depth, d),
				CFrame.new(sign * (w / 2 - 1), -depth / 2, 0),
				tile,
				tiles
			)
			Shape.Part(
				model,
				"Shell",
				Vector3.new(w - 4, depth, 2),
				CFrame.new(0, -depth / 2, sign * (d / 2 - 1)),
				tile,
				tiles
			)
			Shape.Part(
				model,
				"Coping",
				Vector3.new(3, 0.8, d),
				CFrame.new(sign * (w / 2 - 1.5), -0.4, 0),
				coping,
				Enum.Material.Granite
			)
			Shape.Part(
				model,
				"Coping",
				Vector3.new(w - 6, 0.8, 3),
				CFrame.new(0, -0.4, sign * (d / 2 - 1.5)),
				coping,
				Enum.Material.Granite
			)
		end
		for _, x in { -15, 0, 15 } do
			Shape.Part(
				model,
				"Lines",
				Vector3.new(1, 0.1, d - 16),
				CFrame.new(x, -depth + 0.05, 0),
				Shape.Colors.Blue,
				Enum.Material.SmoothPlastic,
				false
			)
		end
		Shape.Part(
			model,
			"Water",
			Vector3.new(w - 4.3, 0.4, d - 4.3),
			CFrame.new(0, -1.4, 0),
			aqua,
			Enum.Material.SmoothPlastic,
			false
		)
		local index = 0
		for _, x in { -1, 1 } do
			for _, z in { -20, 20 } do
				index += 1
				Shape.Marker(model, "Exit" .. index, CFrame.new(x * (w / 2 - 2.4), 0.4, z))
			end
		end
		Shape.Marker(model, "Water", CFrame.new(0, -1.2, 0))
	end
end

function DeepPool.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "DeepPool", Shape.Place(context, zone), context.Root, standIn(zone))
	model.Name = zone.Name
	local hole = zone.Options.Hole :: { number }
	local info = if model:GetAttribute("Kit") and context.Kit then context.Kit.Info("DeepPool") else nil
	if info and info.Hole then
		Bed.Lip(model, Vector2.new(hole[1], hole[2]), info.Hole, coping)
	end
	local root = Shape.Root(model)
	local top = Shape.At(model, "Water").Position.Y - root.Position.Y
	local box, size = Water.Volume(model, top, -depth)
	local exits = Shape.Numbered(model, "Exit")
	local climbs = Shape.Numbered(model, "Climb")
	if #climbs > 0 then
		for _, climb in climbs do
			Bed.Truss(model, root.CFrame:ToObjectSpace(climb), 12)
		end
	else
		for _, exit in exits do
			local offset = root.CFrame:ToObjectSpace(exit)
			local side = if offset.Position.X < 0 then -1 else 1
			Bed.Truss(model, CFrame.new(side * (size.X / 2 - 1), -6.5, offset.Position.Z), 12)
		end
	end
	local bed = Water.Attach(context, model, zone.Name, box, size, exits, aqua)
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

return DeepPool
