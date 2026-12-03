--!strict

export type Name =
	"Grass"
	| "Wood"
	| "Dirt"
	| "Concrete"
	| "Tile"
	| "Sand"
	| "Rock"
	| "Metal"
	| "Ice"
	| "Rubber"
	| "Goo"
	| "Honey"
	| "Slide"
	| "Foam"
	| "Glass"

local function surface(
	density: number,
	friction: number,
	elasticity: number,
	weight: number?
): PhysicalProperties
	return PhysicalProperties.new(
		density,
		friction,
		elasticity,
		weight or 1,
		if elasticity > 0.3 then 50 else 1
	)
end

local properties: { [Name]: PhysicalProperties } = {
	Grass = surface(0.9, 0.55, 0.1),
	Wood = surface(0.7, 0.55, 0.15),
	Dirt = surface(1.2, 0.65, 0.05),
	Concrete = surface(2.4, 0.75, 0.1),
	Tile = surface(2.2, 0.5, 0.15),
	Sand = surface(1.6, 0.7, 0.02),
	Rock = surface(2.7, 0.7, 0.1),
	Metal = surface(7.8, 0.4, 0.2),
	Ice = surface(0.92, 0.015, 0.05, 100),
	Rubber = surface(1.3, 1, 0.9, 20),
	Goo = surface(1.1, 2, 0, 100),
	Honey = surface(1.4, 2, 0, 100),
	Slide = surface(0.7, 0.03, 0.05, 100),
	Foam = surface(0.2, 1.2, 0, 50),
	Glass = surface(2.4, 0.25, 0.2),
}

local materials: { [Name]: Enum.Material } = {
	Grass = Enum.Material.Grass,
	Wood = Enum.Material.WoodPlanks,
	Dirt = Enum.Material.Ground,
	Concrete = Enum.Material.Concrete,
	Tile = Enum.Material.Pavement,
	Sand = Enum.Material.Sand,
	Rock = Enum.Material.Slate,
	Metal = Enum.Material.DiamondPlate,
	Ice = Enum.Material.Ice,
	Rubber = Enum.Material.Rubber,
	Goo = Enum.Material.Mud,
	Honey = Enum.Material.SmoothPlastic,
	Slide = Enum.Material.SmoothPlastic,
	Foam = Enum.Material.Fabric,
	Glass = Enum.Material.SmoothPlastic,
}

local Surfaces = {}

function Surfaces.Get(name: Name): PhysicalProperties
	return properties[name]
end

function Surfaces.Material(name: Name): Enum.Material
	return materials[name]
end

function Surfaces.Apply(part: BasePart, name: Name)
	part.CustomPhysicalProperties = properties[name]
	part:SetAttribute("Surface", name)
end

return table.freeze(Surfaces)
