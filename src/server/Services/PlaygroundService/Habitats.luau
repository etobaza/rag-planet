--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Shape = require(script.Parent.Shape)
local Types = require(script.Parent.Types)

local Habitats = {}
local rock = Color3.fromRGB(104, 98, 87)
local shade = Color3.fromRGB(77, 70, 60)
local timber = Color3.fromRGB(101, 70, 43)

local function dirt(model: Model, center: Vector3, size: Vector3, color: Color3)
	local floor = Shape.Part(model, "Dressing", size, CFrame.new(center), color, Enum.Material.Ground)
	Surfaces.Apply(floor, "Dirt")
end

local function cave(model: Model, depth: number)
	local back = depth / 2 - 9
	local material = Enum.Material.Slate
	dirt(model, Vector3.new(0, 0.02, back - 3), Vector3.new(31, 0.12, 18), Color3.fromRGB(111, 93, 69))
	for _, side in { -1, 1 } do
		Shape.Part(
			model,
			"DenWall",
			Vector3.new(4.9, 9.8, 13),
			CFrame.new(side * 7.8, 4.9, back),
			rock,
			material
		)
		Shape.Part(
			model,
			"DenShoulder",
			Vector3.new(6, 5.5, 7.4),
			CFrame.new(side * 10.1, 2.7, back + 2) * CFrame.Angles(0, side * 0.31, 0),
			shade,
			material
		)
	end
	Shape.Part(model, "DenBack", Vector3.new(16, 9, 4), CFrame.new(0, 4.5, back + 6), shade, material)
	Shape.Part(model, "DenRoof", Vector3.new(20.5, 3.1, 14.2), CFrame.new(0, 10.4, back), rock, material)
	Shape.Part(
		model,
		"DenCrown",
		Vector3.new(15, 2.3, 10.1),
		CFrame.new(0.8, 12.7, back + 1) * CFrame.Angles(0, -0.17, 0),
		shade,
		material
	)
end

local function corral(model: Model, depth: number)
	local back = depth / 2 - 7
	dirt(model, Vector3.new(0, 0.02, 0), Vector3.new(31, 0.12, depth - 13), Color3.fromRGB(137, 112, 71))
	for _, x in { -8.3, 8.3 } do
		Shape.Part(
			model,
			"ShelterPost",
			Vector3.new(1, 11.2, 1),
			CFrame.new(x, 5.6, back - 3),
			timber,
			Enum.Material.Wood
		)
		Shape.Part(
			model,
			"ShelterPost",
			Vector3.new(1, 10, 1),
			CFrame.new(x, 5, back + 3),
			timber,
			Enum.Material.Wood
		)
	end
	Shape.Part(
		model,
		"ShelterRoof",
		Vector3.new(19, 0.6, 10),
		CFrame.new(0, 10.7, back) * CFrame.Angles(math.rad(11), 0, 0),
		Color3.fromRGB(72, 68, 62),
		Enum.Material.WoodPlanks
	)
	Shape.Part(
		model,
		"Trough",
		Vector3.new(6.5, 1.15, 2.4),
		CFrame.new(-10, 0.58, back - 4),
		timber,
		Enum.Material.Wood
	)
end

function Habitats.Dress(context: Types.Context, model: Model, animal: string, depth: number)
	local name: string? = if animal == "Bear"
		then "BearDen"
		elseif animal == "Bull" then "BullShelter"
		elseif animal == "Pen" or animal == "Gorilla" then "GorillaHabitat"
		else nil
	local kit = context.Kit
	if name and kit and kit.Has(name) then
		local offset = depth / 2 - (if animal == "Bear" then 8.9 else 8.1)
		local made = kit.Spawn(name, model:GetPivot() * CFrame.new(0, 0, offset), model)
		if made then
			return
		end
	end
	if animal == "Bear" then
		cave(model, depth)
	elseif animal == "Bull" then
		corral(model, depth)
	end
end

return Habitats
