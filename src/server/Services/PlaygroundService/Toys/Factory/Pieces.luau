--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Shape = require(script.Parent.Parent.Parent.Shape)

local Pieces = {}

local colors = Shape.Colors
local metal = Enum.Material.Metal

local function gantry(model: Model, height: number)
	for _, x in { -6.5, 6.5 } do
		Shape.Part(
			model,
			"Gantry",
			Vector3.new(1.4, height, 3),
			CFrame.new(x, height / 2, 0),
			colors.Yellow,
			metal
		)
	end
	Shape.Part(model, "Gantry", Vector3.new(14.4, 2, 3), CFrame.new(0, height - 1, 0), colors.Yellow, metal)
end

function Pieces.Conveyor(length: number): (model: Model) -> ()
	return function(model: Model)
		Shape.Part(model, "Frame", Vector3.new(7.6, 3.1, length), CFrame.new(0, 1.55, 0), colors.Dark, metal)
		local belt = Shape.Part(
			model,
			"Belt",
			Vector3.new(6.4, 0.5, length),
			CFrame.new(0, 3.35, 0),
			colors.Rubber,
			Enum.Material.Rubber
		)
		Surfaces.Apply(belt, "Rubber")
		belt.CustomPhysicalProperties = PhysicalProperties.new(1.3, 1, 0, 20, 1)
		Shape.Marker(model, "Start", CFrame.new(0, 3.6, length / 2))
		Shape.Marker(model, "End", CFrame.new(0, 3.6, -length / 2))
	end
end

function Pieces.StampStation(model: Model)
	gantry(model, 15.5)
	local head = Shape.Part(model, "Head", Vector3.new(5, 4.6, 5), CFrame.new(0, 11, 0), colors.Dark, metal)
	Shape.Moving(head, "Slide", Vector3.new(0, -1, 0), 5.6, Shape.Root(model).CFrame * CFrame.new(0, 9.5, 0))
	Shape.Part(model, "Stripes", Vector3.new(13.6, 0.3, 1.7), CFrame.new(0, 13, 1.6), colors.Dark, nil, false)
	Shape.Marker(model, "Bed", CFrame.new(0, 3.6, 0))
	Shape.Marker(model, "Head", CFrame.new(0, 8.7, 0))
end

function Pieces.RollerStation(model: Model)
	gantry(model, 12.2)
	local roller = Shape.Cylinder(model, "Roller", 10, 3.4, CFrame.new(0, 6.4, 0), colors.Steel, metal)
	Shape.Moving(roller, "Spin", Vector3.xAxis, 0, Shape.Root(model).CFrame * CFrame.new(0, 6.4, 0))
	Shape.Marker(model, "Roller", CFrame.new(0, 6.4, 0))
end

function Pieces.SawStation(model: Model)
	gantry(model, 14.2)
	Shape.Part(model, "Guard", Vector3.new(1.6, 2.4, 8.6), CFrame.new(0, 10.4, 0), colors.Red, metal, false)
	Shape.Part(model, "Arm", Vector3.new(0.8, 1.8, 0.8), CFrame.new(0, 12.4, 0), colors.Dark, metal, false)
	local blade = Shape.Cylinder(model, "Blade", 0.6, 7.7, CFrame.new(0, 7.2, 0), colors.Steel, metal, false)
	Shape.Moving(blade, "Spin", Vector3.xAxis, 0, Shape.Root(model).CFrame * CFrame.new(0, 7.2, 0))
	Shape.Marker(model, "Blade", CFrame.new(0, 7.2, 0))
end

function Pieces.PaintBooth(model: Model)
	for _, x in { -6.5, 6.5 } do
		Shape.Part(model, "Booth", Vector3.new(1, 14, 16), CFrame.new(x, 7, 0), colors.Blue, metal)
	end
	Shape.Part(model, "Booth", Vector3.new(14, 1, 16), CFrame.new(0, 13.5, 0), colors.Blue, metal)
	Shape.Part(model, "Glow", Vector3.new(12, 0.4, 14), CFrame.new(0, 12.8, 0), colors.White, nil, false)
	Shape.Part(model, "Nozzles", Vector3.new(11, 0.6, 0.6), CFrame.new(0, 11.8, 0), colors.Dark, metal, false)
	Shape.Marker(model, "In", CFrame.new(0, 3.6, 8))
	Shape.Marker(model, "Out", CFrame.new(0, 3.6, -8))
	Shape.Marker(model, "Spray", CFrame.new(0, 8, 0))
end

function Pieces.XrayArch(model: Model)
	for _, x in { -6, 6 } do
		Shape.Part(model, "Arch", Vector3.new(2, 13, 4), CFrame.new(x, 6.5, 0), colors.White, metal)
	end
	Shape.Part(model, "Arch", Vector3.new(14, 2, 4), CFrame.new(0, 12, 0), colors.White, metal)
	Shape.Neon(
		Shape.Part(
			model,
			"Glow",
			Vector3.new(9, 0.4, 0.4),
			CFrame.new(0, 10.8, -2.1),
			colors.Glass,
			nil,
			false
		),
		Color3.fromRGB(120, 220, 255)
	)
	Shape.Part(model, "Screen", Vector3.new(0.6, 5, 7), CFrame.new(9.6, 7, 0), colors.Rubber, nil, false)
	Shape.Part(model, "Stand", Vector3.new(2, 4.8, 2.6), CFrame.new(9.4, 2.4, 0), colors.Dark, metal)
	Shape.Marker(model, "Scan", CFrame.new(0, 5, 0))
	Shape.Marker(model, "Screen", CFrame.new(9.95, 7, 0) * CFrame.Angles(0, -math.pi / 2, 0))
end

function Pieces.Tipper(model: Model)
	Shape.Part(model, "Frame", Vector3.new(9.1, 3.2, 12.3), CFrame.new(0, 1.6, -0.15), colors.Dark, metal)
	local plate = Shape.Part(
		model,
		"Plate",
		Vector3.new(7.68, 0.32, 12.24),
		CFrame.new(0, 3.47, 0.18),
		colors.Yellow,
		Enum.Material.DiamondPlate
	)
	Shape.Moving(plate, "Hinge", Vector3.xAxis, 50, Shape.Root(model).CFrame * CFrame.new(0, 3.9, -5.8))
	Shape.Marker(model, "Dump", CFrame.new(0, 3.6, -7))
	Shape.Marker(model, "Hinge", CFrame.new(0, 3.9, -5.8))
end

function Pieces.Skip(model: Model)
	Shape.Part(model, "Skip", Vector3.new(14, 0.6, 6.6), CFrame.new(0, 0.3, 0), colors.Yellow, metal)
	for _, z in { -3.05, 3.05 } do
		Shape.Part(model, "Skip", Vector3.new(14, 4.8, 0.5), CFrame.new(0, 2.4, z), colors.Yellow, metal)
	end
	for _, x in { -6.75, 6.75 } do
		Shape.Part(model, "Skip", Vector3.new(0.5, 4.8, 6.6), CFrame.new(x, 2.4, 0), colors.Yellow, metal)
	end
end

return Pieces
