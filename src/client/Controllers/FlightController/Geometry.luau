--!strict

local Geometry = {}

function Geometry.Part(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	frame: CFrame,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CFrame = frame
	part.Parent = parent
	return part
end

function Geometry.Sphere(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	frame: CFrame,
	material: Enum.Material?
): Part
	local part = Geometry.Part(parent, name, size, color, frame, material)
	part.Shape = Enum.PartType.Ball
	return part
end

return Geometry
