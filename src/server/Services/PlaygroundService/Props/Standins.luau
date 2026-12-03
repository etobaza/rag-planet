--!strict

local Shape = require(script.Parent.Parent.Shape)
local Chunked = require(script.Parent.Chunked)

type Builder = (model: Model) -> ()

local Standins = {}

local colors = Shape.Colors
local leafy = Color3.fromRGB(74, 132, 62)
local pine = Color3.fromRGB(42, 96, 58)
local bark = Color3.fromRGB(104, 76, 52)
local rust = Color3.fromRGB(150, 92, 60)
local ice = Color3.fromRGB(178, 220, 240)

local function upright(at: Vector3): CFrame
	return CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
end

local function column(
	model: Model,
	name: string,
	height: number,
	diameter: number,
	at: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	return Shape.Cylinder(
		model,
		name,
		height,
		diameter,
		upright(at + Vector3.new(0, height / 2, 0)),
		color,
		material
	)
end

local function tree(model: Model, trunkHeight: number, trunkWidth: number)
	column(model, "Stump", 1.4, trunkWidth + 0.6, Vector3.zero, bark, Enum.Material.Wood)
	local trunk =
		column(model, "Trunk", trunkHeight, trunkWidth, Vector3.new(0, 1.4, 0), bark, Enum.Material.Wood)
	Shape.Moving(trunk, "Hinge", Vector3.xAxis, 90, Shape.Root(model).CFrame * CFrame.new(0, 1.4, 0))
end

local builders: { [string]: Builder } = {
	IceBlock = function(model)
		local block =
			Shape.Part(model, "Block", Vector3.new(6, 6, 6), CFrame.new(0, 3, 0), ice, Enum.Material.Ice)
		block.Transparency = 0.2
	end,
	OldCar = function(model)
		local metal = Enum.Material.CorrodedMetal
		local faded = Color3.fromRGB(106, 142, 148)
		Shape.Part(model, "Body", Vector3.new(8.8, 2.6, 19.1), CFrame.new(0, 2.2, 0), faded, metal)
		Shape.Part(model, "Chassis", Vector3.new(7.6, 0.35, 5.2), CFrame.new(0, 6.25, 0.9), faded, metal)
		Shape.Part(
			model,
			"Hood",
			Vector3.new(6.6, 0.3, 6),
			CFrame.new(0, 3.75, -6.5) * CFrame.Angles(math.rad(6), 0, 0),
			rust,
			metal
		)
		Shape.Part(model, "DoorL", Vector3.new(0.3, 3, 4.2), CFrame.new(-4.25, 2.5, -1.45), faded, metal)
		Shape.Part(model, "DoorR", Vector3.new(0.3, 3, 4.2), CFrame.new(4.25, 2.5, -1.45), faded, metal)
		Shape.Part(model, "DoorRearR", Vector3.new(0.3, 3, 3.3), CFrame.new(4.25, 2.5, 2.35), faded, metal)
		Shape.Part(model, "BumperF", Vector3.new(8.8, 0.6, 0.6), CFrame.new(0, 1.6, -9.8), colors.Dark, metal)
		Shape.Part(model, "BumperR", Vector3.new(8.8, 0.6, 0.6), CFrame.new(0, 1.87, 9.6), colors.Dark, metal)
		local glass = Shape.Part(
			model,
			"Glass",
			Vector3.new(7.4, 2.3, 0.2),
			CFrame.new(0, 5.1, -2.3) * CFrame.Angles(math.rad(38.5), 0, 0),
			colors.Glass,
			Enum.Material.SmoothPlastic
		)
		glass.Transparency = 0.4
		local wheels = { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }
		for index, name in wheels do
			local left = index % 2 == 1
			local diameter = if left then 2.7 else 3.06
			local x = if left then -3.9 else 3.9
			local z = if index <= 2 then -5.8 else 5.8
			Shape.Cylinder(
				model,
				name,
				1,
				diameter,
				CFrame.new(x, diameter / 2, z),
				colors.Rubber,
				Enum.Material.Rubber
			)
		end
	end,
	Oak = function(model)
		tree(model, 14, 2.2)
		Shape.Ball(model, "Crown", 16, CFrame.new(0, 19, 0), leafy, Enum.Material.Grass)
		Shape.Ball(model, "Crown2", 11, CFrame.new(3, 23.5, 2), leafy, Enum.Material.Grass)
	end,
	Pine = function(model)
		tree(model, 20, 1.6)
		for index, layer in { { 9, 8, 13 }, { 7, 8, 20 }, { 4, 7, 27 } } do
			column(
				model,
				if index == 1 then "Crown" else "Crown" .. index,
				layer[2],
				layer[1],
				Vector3.new(0, layer[3] - layer[2] / 2, 0),
				pine,
				Enum.Material.Grass
			)
		end
	end,
	Palm = function(model)
		tree(model, 24, 1.3)
		Shape.Ball(model, "Crown", 3, CFrame.new(0, 25.6, 0), bark, Enum.Material.Wood)
		Shape.Part(
			model,
			"Crown2",
			Vector3.new(14, 0.3, 2.4),
			CFrame.new(0, 25.9, 0),
			leafy,
			Enum.Material.Grass
		)
		Shape.Part(
			model,
			"Crown3",
			Vector3.new(2.4, 0.3, 14),
			CFrame.new(0, 26, 0),
			leafy,
			Enum.Material.Grass
		)
	end,
	BuildingFrame = function(model)
		local concrete = Enum.Material.Concrete
		for floor = 1, 5 do
			local base = (floor - 1) * 16
			local name = "Floor" .. floor
			Shape.Part(
				model,
				name,
				Vector3.new(48, 1.2, 40),
				CFrame.new(0, base + 0.6, 0),
				colors.Concrete,
				concrete
			)
			for x = -1, 1, 2 do
				for z = -1, 1, 2 do
					Shape.Part(
						model,
						name,
						Vector3.new(1.6, 14.8, 1.6),
						CFrame.new(x * 23.2, base + 1.2 + 7.4, z * 19.2),
						colors.Stone,
						concrete
					)
				end
			end
		end
	end,
	Crate = function(model)
		Shape.Part(
			model,
			"Crate",
			Vector3.new(4, 4, 4),
			CFrame.new(0, 2, 0),
			Color3.fromRGB(170, 124, 78),
			Enum.Material.WoodPlanks
		)
	end,
	Pallet = function(model)
		Shape.Part(
			model,
			"Pallet",
			Vector3.new(4.5, 0.7, 4),
			CFrame.new(0, 0.35, 0),
			Color3.fromRGB(186, 150, 104),
			Enum.Material.WoodPlanks
		)
	end,
	Barrel = function(model)
		column(model, "Drum", 4, 2.9, Vector3.zero, colors.Blue, Enum.Material.SmoothPlastic)
		column(model, "Lid", 0.2, 2.7, Vector3.new(0, 4, 0), colors.Dark, Enum.Material.Metal)
	end,
	ExplosiveBarrel = function(model)
		column(model, "Drum", 4, 2.9, Vector3.zero, Color3.fromRGB(176, 34, 28), Enum.Material.SmoothPlastic)
		column(model, "Band", 1, 3.05, Vector3.new(0, 1.5, 0), colors.Yellow, Enum.Material.SmoothPlastic)
		column(model, "Lid", 0.2, 2.7, Vector3.new(0, 4, 0), colors.Dark, Enum.Material.Metal)
	end,
	Cone = function(model)
		Shape.Part(
			model,
			"Base",
			Vector3.new(1.66, 0.25, 1.66),
			CFrame.new(0, 0.125, 0),
			colors.Orange,
			Enum.Material.Rubber
		)
		column(model, "Cone", 2.25, 0.9, Vector3.new(0, 0.25, 0), colors.Orange, Enum.Material.Rubber)
		column(
			model,
			"Band",
			0.375,
			0.95,
			Vector3.new(0, 1.125, 0),
			colors.White,
			Enum.Material.SmoothPlastic
		)
		column(
			model,
			"TopBand",
			0.23,
			0.95,
			Vector3.new(0, 1.82, 0),
			colors.White,
			Enum.Material.SmoothPlastic
		)
	end,
}

function Standins.Get(name: string): Builder?
	return Chunked.Get(name) or builders[name]
end

return Standins
