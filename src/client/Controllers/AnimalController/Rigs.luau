--!strict

export type Segment = {
	Name: string,
	Mesh: string,
	Parent: string?,
	Center: Vector3,
	Size: Vector3,
	Joint: Vector3,
	Color: Color3,
	Shape: Enum.PartType?,
	Shadow: boolean?,
}

export type Rig = {
	Kind: string,
	Model: Model,
	Parts: { BasePart },
	Rest: { CFrame },
	Joints: { Vector3 },
	Parents: { number },
	Index: { [string]: number },
	Scale: number,
	Meshes: boolean,
}

local Rigs = {}

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function seg(
	name: string,
	parent: string?,
	center: Vector3,
	size: Vector3,
	joint: Vector3,
	color: Color3,
	shape: Enum.PartType?
): Segment
	return {
		Name = name,
		Mesh = name,
		Parent = parent,
		Center = center,
		Size = size,
		Joint = joint,
		Color = color,
		Shape = shape,
	}
end

local grey = Color3.fromRGB(112, 120, 130)
local belly = Color3.fromRGB(220, 222, 214)
local croc = Color3.fromRGB(78, 92, 54)
local brown = Color3.fromRGB(98, 66, 42)
local dark = Color3.fromRGB(44, 40, 38)
local bull = Color3.fromRGB(70, 46, 34)
local rex = Color3.fromRGB(92, 104, 70)
local spider = Color3.fromRGB(46, 34, 28)
local snake = Color3.fromRGB(122, 112, 62)
local dog = Color3.fromRGB(176, 140, 100)
local cat = Color3.fromRGB(196, 150, 96)
local ball = Enum.PartType.Ball

local layouts: { [string]: { Segment } } = {
	Shark = {
		seg("Body", nil, v(0, 4.5, -1.8), v(13.55, 9, 12.4), v(0, 4, -1.8), grey),
		seg("Head", "Body", v(0, 3.9, -9.88), v(4.58, 3.87, 4.24), v(0, 3.9, -7.76), grey),
		seg("Jaw", "Head", v(0, 2.45, -9.22), v(3.88, 0.82, 1.8), v(0, 2.86, -8.32), belly),
		seg("Tail", "Body", v(-0.09, 4, 6.34), v(2.07, 2.08, 4.11), v(0, 4, 4.29), grey),
		seg("Fin", "Tail", v(0.04, 4.44, 10.13), v(1.08, 5.9, 3.74), v(0, 4.3, 8.26), grey),
	},
	Croc = {
		seg("Body", nil, v(0, 1.3, -2.3), v(3.6, 2.34, 8.2), v(0, 1.3, -2.3), croc),
		seg("Head", "Body", v(0, 1.29, -8.09), v(2.38, 1.96, 3.82), v(0, 1.29, -6.18), croc),
		seg("Jaw", "Head", v(-0.01, 0.96, -8.34), v(1.96, 0.97, 2.88), v(0, 1.45, -6.9), croc),
		seg("Tail1", "Body", v(-0.01, 1.08, 3.6), v(2.11, 1.88, 4.41), v(0, 1.08, 1.4), croc),
		seg("Tail2", "Tail1", v(0.04, 0.84, 7.8), v(1.26, 1.4, 4.41), v(0, 0.84, 5.6), croc),
		seg("LegFL", "Body", v(-2.37, 0.72, -4.96), v(1.51, 1.43, 2.03), v(-1.7, 1.2, -4.96), croc),
		seg("LegFR", "Body", v(2.37, 0.72, -4.96), v(1.51, 1.43, 2.03), v(1.7, 1.2, -4.96), croc),
		seg("LegBL", "Body", v(-2.65, 0.9, 0.32), v(1.91, 1.63, 1.69), v(-1.8, 1.3, 0.32), croc),
		seg("LegBR", "Body", v(2.65, 0.9, 0.32), v(1.91, 1.63, 1.69), v(1.8, 1.3, 0.32), croc),
	},
	Bear = {
		seg("Body", nil, v(0, 5.02, 0.88), v(4.69, 5.62, 13.23), v(0, 2.6, 5.3), brown),
		seg("Head", "Body", v(0, 5.93, -6.08), v(3.2, 2.94, 2.84), v(0, 5.8, -4.66), brown),
		seg("Jaw", "Head", v(0, 4.73, -6.46), v(1.31, 0.65, 1.21), v(0, 5.05, -5.85), dark),
		seg("LegFL", "Body", v(-0.92, 1.25, -1.53), v(1.47, 2.37, 2.58), v(-0.92, 2.44, -1.53), brown),
		seg("LegFR", "Body", v(0.92, 1.25, -1.53), v(1.47, 2.37, 2.58), v(0.92, 2.44, -1.53), brown),
		seg("LegBL", "Body", v(-1.02, 1.22, 5.32), v(1.56, 2.44, 2.82), v(-1.02, 2.44, 5.32), brown),
		seg("LegBR", "Body", v(1.02, 1.22, 5.32), v(1.56, 2.44, 2.82), v(1.02, 2.44, 5.32), brown),
	},
	Gorilla = {
		seg("Body", nil, v(0, 4.74, 0.46), v(3.67, 4.1, 5.84), v(0, 3.4, 2.16), dark),
		seg("Head", "Body", v(0, 5.63, -2.87), v(2.66, 2.74, 1.66), v(0, 5.5, -2.04), dark),
		seg("ArmL", "Body", v(-1.2, 2.02, -1.82), v(1.44, 3.78, 1.45), v(-1.2, 3.91, -1.82), dark),
		seg("ArmR", "Body", v(1.2, 2.02, -1.82), v(1.44, 3.78, 1.45), v(1.2, 3.91, -1.82), dark),
		seg("LegL", "Body", v(-0.99, 1.77, 2.16), v(1.6, 3.46, 2.29), v(-0.99, 3.5, 2.16), dark),
		seg("LegR", "Body", v(0.99, 1.77, 2.16), v(1.6, 3.46, 2.29), v(0.99, 3.5, 2.16), dark),
	},
	Bull = {
		seg("Body", nil, v(0.02, 4.62, -0.65), v(3.68, 5.18, 11.9), v(0, 2.3, 2.3), bull),
		seg("Head", "Body", v(0.05, 6.17, -6.34), v(5.93, 3.66, 2.17), v(0, 6.1, -5.26), bull),
		seg("LegFL", "Body", v(-1.18, 1.17, -4.41), v(0.8, 2.33, 1.06), v(-1.18, 2.33, -4.41), bull),
		seg("LegFR", "Body", v(1.12, 1.17, -4.51), v(0.74, 2.32, 1.1), v(1.12, 2.33, -4.51), bull),
		seg("LegBL", "Body", v(-1.09, 1.19, 2.31), v(0.9, 2.27, 1.1), v(-1.09, 2.32, 2.31), bull),
		seg("LegBR", "Body", v(0.94, 1.19, 2.22), v(0.75, 2.27, 1.13), v(0.94, 2.32, 2.22), bull),
		seg("Tail", "Body", v(-0.08, 6.12, 6.36), v(0.52, 0.39, 2.13), v(0, 6.12, 5.3), bull),
	},
	Rex = {
		seg("Body", nil, v(0, 8.6, -5.5), v(6.2, 6.6, 15), v(0, 6, -4), rex),
		seg("Head", "Body", v(0, 10.13, -15.58), v(3, 4.06, 5.83), v(0, 10.1, -12.67), rex),
		seg("Jaw", "Head", v(0, 9.04, -15.86), v(3.01, 1.85, 4.73), v(0, 9.97, -13.5), rex),
		seg("Tail1", "Body", v(0, 8.56, 5.42), v(2.22, 2.96, 8.16), v(0, 8.56, 1.34), rex),
		seg("Tail2", "Tail1", v(0, 8.21, 13.99), v(0.88, 1.2, 8.99), v(0, 8.21, 9.5), rex),
		seg("ThighL", "Body", v(-2.28, 4.61, -3.99), v(1.63, 1.62, 2.26), v(-2.28, 5.42, -3.99), rex),
		seg("ThighR", "Body", v(2.28, 4.61, -3.99), v(1.63, 1.62, 2.26), v(2.28, 5.42, -3.99), rex),
		seg("ShinL", "ThighL", v(-2.93, 2, -4.32), v(2.93, 3.99, 3.45), v(-2.5, 3.9, -4.1), rex),
		seg("ShinR", "ThighR", v(2.93, 2, -4.32), v(2.93, 3.99, 3.45), v(2.5, 3.9, -4.1), rex),
	},
	Spider = {
		seg("Body", nil, v(0, 1.59, -0.78), v(3.24, 1.94, 4.29), v(0, 1.59, -0.78), spider, ball),
		seg("Abdomen", "Body", v(0, 2.4, 3.45), v(3.72, 3.26, 5.34), v(0, 2.2, 0.8), spider, ball),
	},
	Snake = {
		seg("Head", nil, v(0, 0.26, -1.52), v(1.59, 0.67, 2.74), v(0, 0, 0), snake),
		seg("Jaw", "Head", v(0, -0.26, -1.5), v(1.33, 0.58, 2.42), v(0, 0.03, -0.29), snake),
	},
	Dog = {
		seg("Body", nil, v(0, 1.53, -0.21), v(0.92, 1.46, 3.32), v(0, 1.2, 0.96), dog),
		seg("Head", "Body", v(0, 2.2, -1.99), v(0.73, 1.1, 1.03), v(0, 2.1, -1.48), dog),
		seg("Jaw", "Head", v(0, 1.7, -2.13), v(0.34, 0.12, 0.35), v(0, 1.76, -1.95), dog),
		seg("LegFL", "Body", v(-0.25, 0.43, -1.09), v(0.3, 0.84, 0.51), v(-0.25, 0.85, -1.09), dog),
		seg("LegFR", "Body", v(0.25, 0.43, -1.09), v(0.3, 0.84, 0.51), v(0.25, 0.85, -1.09), dog),
		seg("LegBL", "Body", v(-0.37, 0.42, 0.96), v(0.36, 0.85, 0.77), v(-0.37, 0.85, 0.96), dog),
		seg("LegBR", "Body", v(0.37, 0.42, 0.96), v(0.36, 0.85, 0.77), v(0.37, 0.85, 0.96), dog),
		seg("Tail", "Body", v(0, 1.42, 1.95), v(0.38, 0.42, 1.1), v(0, 1.42, 1.4), dog),
	},
	Cat = {
		seg("Body", nil, v(0, 1.01, -0.35), v(0.56, 0.9, 1.93), v(0, 0.8, 0.26), cat),
		seg("Head", "Body", v(0, 1.33, -1.36), v(0.52, 0.6, 0.48), v(0, 1.3, -1.12), cat),
		seg("LegFL", "Body", v(-0.14, 0.3, -0.87), v(0.23, 0.59, 0.46), v(-0.14, 0.59, -0.87), cat),
		seg("LegFR", "Body", v(0.14, 0.3, -0.87), v(0.23, 0.59, 0.46), v(0.14, 0.59, -0.87), cat),
		seg("LegBL", "Body", v(-0.2, 0.3, 0.26), v(0.26, 0.59, 0.44), v(-0.2, 0.59, 0.26), cat),
		seg("LegBR", "Body", v(0.2, 0.3, 0.26), v(0.26, 0.59, 0.44), v(0.2, 0.59, 0.26), cat),
		seg("Tail", "Body", v(0, 1.07, 1.08), v(0.21, 0.22, 1.03), v(0, 1.07, 0.57), cat),
	},
	Bee = {
		seg("Bee", nil, v(0, 0.16, 0), v(0.84, 0.3, 0.8), v(0, 0.16, 0), Color3.fromRGB(230, 180, 40), ball),
	},
}

Rigs.Pieces = table.freeze({
	Femur = { Mesh = "Spider_Femur", Size = v(0.68, 0.72, 6.5), Color = spider },
	Tibia = { Mesh = "Spider_Tibia", Size = v(0.59, 0.59, 8), Color = spider },
	Segment = { Mesh = "Snake_Segment", Size = v(1.7, 1.62, 1.3), Color = snake },
	Cocoon = { Mesh = "Cocoon", Size = v(3, 6, 2.98), Color = Color3.fromRGB(236, 234, 226) },
	Web = { Mesh = "Web", Size = v(39.99, 4.33, 39.99), Color = Color3.fromRGB(240, 240, 236) },
})

Rigs.Sockets = table.freeze({
	{ Tip = v(-1, 1.55, -1.52), Out = v(-0.65, 0.14, -0.75) },
	{ Tip = v(-1.53, 1.55, -0.68), Out = v(-0.95, 0.14, -0.28) },
	{ Tip = v(-1.55, 1.55, 0.33), Out = v(-0.96, 0.14, 0.25) },
	{ Tip = v(-1.05, 1.55, 1.18), Out = v(-0.68, 0.14, 0.72) },
	{ Tip = v(1, 1.55, -1.52), Out = v(0.65, 0.14, -0.75) },
	{ Tip = v(1.53, 1.55, -0.68), Out = v(0.95, 0.14, -0.28) },
	{ Tip = v(1.55, 1.55, 0.33), Out = v(0.96, 0.14, 0.25) },
	{ Tip = v(1.05, 1.55, 1.18), Out = v(0.68, 0.14, 0.72) },
})

export type Library = { [string]: MeshPart }

function Rigs.Library(model: Model?): Library
	local found: Library = {}
	if model then
		for _, item in model:GetDescendants() do
			if item:IsA("MeshPart") then
				found[item.Name] = item
			end
		end
	end
	return found
end

local function dress(part: BasePart, color: Color3, shadow: boolean)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = shadow
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Locked = true
end

function Rigs.Piece(
	library: Library,
	meshName: string,
	size: Vector3,
	color: Color3,
	tint: Color3?,
	shape: Enum.PartType?
): BasePart
	local mesh = library[meshName]
	local part: BasePart
	if mesh then
		local copy = mesh:Clone()
		copy.Size = size
		dress(copy, tint or Color3.new(1, 1, 1), size.Magnitude > 6)
		part = copy
	else
		local block = Instance.new("Part")
		block.Shape = shape or Enum.PartType.Block
		block.Size = size
		block.TopSurface = Enum.SurfaceType.Smooth
		block.BottomSurface = Enum.SurfaceType.Smooth
		dress(block, if tint then color:Lerp(tint, 0.5) else color, size.Magnitude > 6)
		part = block
	end
	part.Name = meshName
	return part
end

function Rigs.Build(library: Library, kind: string, layoutName: string, scale: number, tint: Color3?): Rig
	local layout = layouts[layoutName]
	local model = Instance.new("Model")
	model.Name = kind
	local rig: Rig = {
		Kind = kind,
		Model = model,
		Parts = {},
		Rest = {},
		Joints = {},
		Parents = {},
		Index = {},
		Scale = scale,
		Meshes = next(library) ~= nil,
	}
	local whiteTint = if tint then tint else nil
	for index, segment in layout do
		local meshName = if layoutName == "Bee" then "Bee" else `{layoutName}_{segment.Mesh}`
		local rotation = CFrame.identity
		local mesh = library[meshName]
		if mesh then
			rotation = mesh.CFrame.Rotation
		end
		local part =
			Rigs.Piece(library, meshName, segment.Size * scale, segment.Color, whiteTint, segment.Shape)
		part.Name = segment.Name
		part.Parent = model
		rig.Parts[index] = part
		rig.Rest[index] = CFrame.new(segment.Center * scale) * rotation
		rig.Joints[index] = segment.Joint * scale
		rig.Index[segment.Name] = index
		rig.Parents[index] = if segment.Parent then rig.Index[segment.Parent] else 0
	end
	return rig
end

function Rigs.Layout(layoutName: string): { Segment }
	return layouts[layoutName]
end

return Rigs
