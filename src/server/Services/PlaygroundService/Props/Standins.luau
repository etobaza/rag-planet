--!strict

local Shape = require(script.Parent.Parent.Shape)

type Builder = (model: Model) -> ()

local Standins = {}

local colors = Shape.Colors
local brickA, brickB = Color3.fromRGB(166, 84, 62), Color3.fromRGB(150, 74, 56)
local leafy = Color3.fromRGB(74, 132, 62)
local pine = Color3.fromRGB(42, 96, 58)
local bark = Color3.fromRGB(104, 76, 52)
local rust = Color3.fromRGB(150, 92, 60)
local ice = Color3.fromRGB(178, 220, 240)
local stoneA, stoneB = Color3.fromRGB(132, 128, 120), Color3.fromRGB(118, 114, 108)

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
	BrickWall = function(model)
		local index = 0
		for course = 0, 3 do
			local widths: { number } = if course % 2 == 0 then { 8, 8 } else { 6, 10 }
			local left = -8
			for half, width in widths do
				index += 1
				Shape.Part(
					model,
					"Piece" .. index,
					Vector3.new(width, 2, 1.6),
					CFrame.new(left + width / 2, 1 + course * 2, 0),
					if (course + half) % 2 == 0 then brickA else brickB,
					Enum.Material.Brick
				)
				left += width
			end
		end
	end,
	ConcreteWall = function(model)
		for side, x in { -9.4, 9.4 } do
			Shape.Part(
				model,
				"Post" .. side,
				Vector3.new(1.2, 10, 2),
				CFrame.new(x, 5, 0),
				colors.Stone,
				Enum.Material.Concrete
			)
		end
		local width = 17.6 / 3
		local index = 0
		for row = 0, 1 do
			for slot = -1, 1 do
				index += 1
				Shape.Part(
					model,
					"Piece" .. index,
					Vector3.new(width, 5, 1.6),
					CFrame.new(slot * width, 2.5 + row * 5, 0),
					colors.Concrete,
					Enum.Material.Concrete
				)
			end
		end
	end,
	WoodFence = function(model)
		for side, x in { -5.7, 5.7 } do
			Shape.Part(
				model,
				"Post" .. side,
				Vector3.new(0.6, 4.5, 0.6),
				CFrame.new(x, 2.25, 0),
				colors.Wood,
				Enum.Material.WoodPlanks
			)
		end
		for index, y in { 1.2, 3.5 } do
			Shape.Part(
				model,
				"Rail" .. index,
				Vector3.new(11.4, 0.4, 0.3),
				CFrame.new(0, y, 0.25),
				colors.Wood,
				Enum.Material.WoodPlanks
			)
		end
		for index, x in { -4.2, -1.4, 1.4, 4.2 } do
			Shape.Part(
				model,
				"Board" .. index,
				Vector3.new(2.6, 3.8, 0.2),
				CFrame.new(x, 2.15, -0.1),
				colors.White,
				Enum.Material.WoodPlanks
			)
		end
	end,
	Shed = function(model)
		local wood = Enum.Material.WoodPlanks
		Shape.Part(
			model,
			"Base",
			Vector3.new(10, 0.4, 8),
			CFrame.new(0, 0.2, 0),
			colors.Concrete,
			Enum.Material.Concrete
		)
		Shape.Part(model, "WallBack", Vector3.new(10, 7, 0.4), CFrame.new(0, 3.9, 3.8), colors.Wood, wood)
		Shape.Part(model, "WallLeft", Vector3.new(0.4, 7, 7.2), CFrame.new(-4.8, 3.9, 0), colors.Wood, wood)
		Shape.Part(model, "WallRight", Vector3.new(0.4, 7, 7.2), CFrame.new(4.8, 3.9, 0), colors.Wood, wood)
		Shape.Part(
			model,
			"WallFront1",
			Vector3.new(3.3, 7, 0.4),
			CFrame.new(-3.35, 3.9, -3.8),
			colors.Wood,
			wood
		)
		Shape.Part(
			model,
			"WallFront2",
			Vector3.new(3.3, 7, 0.4),
			CFrame.new(3.35, 3.9, -3.8),
			colors.Wood,
			wood
		)
		Shape.Part(model, "Lintel", Vector3.new(3.4, 1.4, 0.4), CFrame.new(0, 6.7, -3.8), colors.Wood, wood)
		Shape.Part(model, "Door", Vector3.new(3.2, 5.6, 0.2), CFrame.new(0, 3.2, -3.6), bark, wood)
		for side = -1, 1, 2 do
			Shape.Part(
				model,
				if side < 0 then "Roof1" else "Roof2",
				Vector3.new(5.8, 0.4, 8.8),
				CFrame.new(side * 2.6, 8.3, 0) * CFrame.Angles(0, 0, -side * math.rad(22)),
				colors.Dark,
				Enum.Material.CorrodedMetal
			)
		end
	end,
	Sign = function(model)
		Shape.Part(
			model,
			"Post",
			Vector3.new(0.4, 8, 0.4),
			CFrame.new(0, 4, 0),
			colors.Steel,
			Enum.Material.Metal
		)
		Shape.Part(
			model,
			"Panel",
			Vector3.new(4, 2.6, 0.2),
			CFrame.new(0, 8.3, -0.3),
			colors.Yellow,
			Enum.Material.Plastic
		)
	end,
	IceBlock = function(model)
		local block =
			Shape.Part(model, "Block", Vector3.new(6, 6, 6), CFrame.new(0, 3, 0), ice, Enum.Material.Ice)
		block.Transparency = 0.2
	end,
	OldCar = function(model)
		local metal = Enum.Material.Metal
		Shape.Part(model, "Body", Vector3.new(7, 2.2, 14), CFrame.new(0, 1.6, 0), rust, metal)
		Shape.Part(model, "Cabin", Vector3.new(6.4, 1.8, 6.4), CFrame.new(0, 3.6, 0.6), rust, metal)
		local glass = Shape.Part(
			model,
			"Glass",
			Vector3.new(6, 1.6, 0.2),
			CFrame.new(0, 3.55, -2.75) * CFrame.Angles(math.rad(-20), 0, 0),
			colors.Glass,
			Enum.Material.Glass
		)
		glass.Transparency = 0.4
		Shape.Part(model, "Hood", Vector3.new(6.6, 0.25, 3.6), CFrame.new(0, 2.82, -5), rust, metal)
		Shape.Part(model, "DoorL", Vector3.new(0.25, 1.8, 3.2), CFrame.new(-3.6, 2.3, 0.6), rust, metal)
		Shape.Part(model, "DoorR", Vector3.new(0.25, 1.8, 3.2), CFrame.new(3.6, 2.3, 0.6), rust, metal)
		local wheels = { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }
		for index, name in wheels do
			local x = if index % 2 == 1 then -3.1 else 3.1
			local z = if index <= 2 then -4.6 else 4.6
			Shape.Cylinder(model, name, 1.2, 2.4, CFrame.new(x, 1.2, z), colors.Rubber, Enum.Material.Rubber)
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
	StoneTower = function(model)
		for storey = 1, 4 do
			Shape.Part(
				model,
				"Piece" .. storey,
				Vector3.new(13, 9, 13),
				CFrame.new(0, 4.5 + (storey - 1) * 9, 0),
				if storey % 2 == 0 then stoneA else stoneB,
				Enum.Material.Slate
			)
		end
		Shape.Part(model, "Piece5", Vector3.new(14, 4, 14), CFrame.new(0, 38, 0), stoneA, Enum.Material.Slate)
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
			Vector3.new(1.6, 0.2, 1.6),
			CFrame.new(0, 0.1, 0),
			colors.Orange,
			Enum.Material.Rubber
		)
		column(model, "Cone", 2.2, 0.9, Vector3.new(0, 0.2, 0), colors.Orange, Enum.Material.Rubber)
		column(model, "Stripe", 0.35, 0.95, Vector3.new(0, 1.4, 0), colors.White, Enum.Material.SmoothPlastic)
	end,
}

function Standins.Get(name: string): Builder?
	return builders[name]
end

return Standins
