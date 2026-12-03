--!strict

local Types = require(script.Parent.Types)

type Context = Types.Context
type Shape = Types.Shape

type Piece = { string | Vector3 | CFrame | Color3 | Enum.Material | number }

type Spec = {
	Tip: number,
	Embed: number,
	Spin: number,
	Faces: boolean,
	Group: string?,
	Tail: number?,
	Fire: boolean?,
	Parts: { Piece },
}

local Shapes = {}
local idleLimit = 12
local along = CFrame.Angles(0, math.pi / 2, 0)
local steel = Color3.fromRGB(196, 200, 206)
local dark = Color3.fromRGB(58, 56, 54)
local wood = Color3.fromRGB(150, 110, 70)
local pale = Color3.fromRGB(196, 164, 118)
local feather = Color3.fromRGB(236, 236, 230)
local metal, timber, plastic = Enum.Material.Metal, Enum.Material.Wood, Enum.Material.SmoothPlastic

local function dart(tuft: Color3): Spec
	return {
		Tip = 0.25,
		Embed = 0.15,
		Spin = 0,
		Faces = true,
		Group = "General",
		Parts = {
			{ "Cylinder", Vector3.new(0.5, 0.05, 0.05), along, steel, metal },
			{ "Block", Vector3.new(0.12, 0.12, 0.18), CFrame.new(0, 0, 0.28), tuft, Enum.Material.Fabric },
		},
	}
end

local specs: { [string]: Spec } = {
	Knife = {
		Tip = 0.55,
		Embed = 0.3,
		Spin = 18,
		Faces = false,
		Group = "General",
		Parts = {
			{ "Block", Vector3.new(0.04, 0.16, 0.6), CFrame.new(0, 0, -0.25), steel, metal },
			{ "Block", Vector3.new(0.08, 0.14, 0.36), CFrame.new(0, 0, 0.23), dark, plastic },
		},
	},
	Star = {
		Tip = 0.3,
		Embed = 0.12,
		Spin = 30,
		Faces = false,
		Group = "Stars",
		Parts = {
			{ "Block", Vector3.new(0.6, 0.04, 0.14), CFrame.Angles(0, 0.785, 0), steel, metal },
			{ "Block", Vector3.new(0.6, 0.04, 0.14), CFrame.Angles(0, -0.785, 0), steel, metal },
		},
	},
	Spear = {
		Tip = 2.75,
		Embed = 0.7,
		Spin = 0,
		Faces = true,
		Group = "General",
		Parts = {
			{ "Cylinder", Vector3.new(4.6, 0.14, 0.14), along, wood, timber },
			{ "Block", Vector3.new(0.05, 0.22, 0.5), CFrame.new(0, 0, -2.5), steel, metal },
		},
	},
	Bow = {
		Tip = 1.35,
		Embed = 0.5,
		Spin = 0,
		Faces = true,
		Group = "General",
		Parts = {
			{ "Cylinder", Vector3.new(2.4, 0.07, 0.07), along, pale, timber },
			{ "Block", Vector3.new(0.04, 0.12, 0.22), CFrame.new(0, 0, -1.25), steel, metal },
			{ "Block", Vector3.new(0.02, 0.22, 0.4), CFrame.new(0, 0, 1), feather, plastic },
			{ "Block", Vector3.new(0.22, 0.02, 0.4), CFrame.new(0, 0, 1), feather, plastic },
		},
	},
	Crossbow = {
		Tip = 0.95,
		Embed = 0.4,
		Spin = 0,
		Faces = true,
		Group = "General",
		Parts = {
			{ "Cylinder", Vector3.new(1.5, 0.08, 0.08), along, wood, timber },
			{ "Block", Vector3.new(0.05, 0.14, 0.24), CFrame.new(0, 0, -0.82), steel, metal },
			{ "Block", Vector3.new(0.02, 0.18, 0.3), CFrame.new(0, 0, 0.6), dark, plastic },
		},
	},
	Harpoon = {
		Tip = 1.75,
		Embed = 0.6,
		Spin = 0,
		Faces = true,
		Group = "General",
		Parts = {
			{ "Cylinder", Vector3.new(3.2, 0.12, 0.12), along, steel, metal },
			{ "Block", Vector3.new(0.04, 0.45, 0.3), CFrame.new(0, 0, -1.55), steel, metal },
			{ "Block", Vector3.new(0.45, 0.04, 0.3), CFrame.new(0, 0, -1.55), steel, metal },
		},
	},
	NailGun = {
		Tip = 0.25,
		Embed = 0.2,
		Spin = 0,
		Faces = true,
		Group = "Nails",
		Parts = {
			{ "Cylinder", Vector3.new(0.5, 0.05, 0.05), along, steel, metal },
			{ "Cylinder", Vector3.new(0.03, 0.14, 0.14), along * CFrame.new(-0.25, 0, 0), steel, metal },
		},
	},
	PoisonDart = dart(Color3.fromRGB(110, 200, 80)),
	SleepDart = dart(Color3.fromRGB(100, 160, 255)),
	ZombieDart = dart(Color3.fromRGB(120, 140, 60)),
	Brick = {
		Tip = 0.5,
		Embed = 0,
		Spin = 6,
		Faces = false,
		Parts = {
			{
				"Block",
				Vector3.new(1, 0.5, 0.5),
				CFrame.identity,
				Color3.fromRGB(163, 98, 72),
				Enum.Material.Brick,
			},
		},
	},
	Rock = {
		Tip = 0.4,
		Embed = 0,
		Spin = 6,
		Faces = false,
		Parts = {
			{
				"Ball",
				Vector3.one * 0.8,
				CFrame.identity,
				Color3.fromRGB(120, 118, 114),
				Enum.Material.Slate,
			},
		},
	},
	Grenade = {
		Tip = 0.35,
		Embed = 0,
		Spin = 8,
		Faces = false,
		Parts = {
			{ "Ball", Vector3.one * 0.7, CFrame.identity, Color3.fromRGB(78, 96, 58), metal },
			{ "Block", Vector3.new(0.1, 0.25, 0.1), CFrame.new(0, 0.4, 0), steel, metal },
		},
	},
	FireJar = {
		Tip = 0.4,
		Embed = 0,
		Spin = 6,
		Faces = false,
		Parts = {
			{
				"Ball",
				Vector3.one * 0.8,
				CFrame.identity,
				Color3.fromRGB(240, 150, 50),
				Enum.Material.SmoothPlastic,
				0.2,
			},
			{
				"Cylinder",
				Vector3.new(0.3, 0.3, 0.3),
				CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.pi / 2),
				pale,
				plastic,
			},
		},
	},
	Boomerang = {
		Tip = 0.55,
		Embed = 0,
		Spin = 20,
		Faces = false,
		Parts = {
			{
				"Block",
				Vector3.new(1.1, 0.08, 0.25),
				CFrame.new(0.3, 0, 0) * CFrame.Angles(0, 0.5, 0),
				wood,
				timber,
			},
			{
				"Block",
				Vector3.new(1.1, 0.08, 0.25),
				CFrame.new(-0.3, 0, 0) * CFrame.Angles(0, -0.5, 0),
				wood,
				timber,
			},
		},
	},
	Slingshot = {
		Tip = 0.15,
		Embed = 0,
		Spin = 4,
		Faces = false,
		Parts = {
			{
				"Ball",
				Vector3.one * 0.3,
				CFrame.identity,
				Color3.fromRGB(110, 108, 104),
				Enum.Material.Slate,
			},
		},
	},
	Rocket = {
		Tip = 1,
		Embed = 0,
		Spin = 0,
		Faces = true,
		Tail = 0.9,
		Fire = true,
		Parts = {
			{ "Cylinder", Vector3.new(1.6, 0.35, 0.35), along, Color3.fromRGB(86, 98, 70), metal },
			{ "Ball", Vector3.one * 0.35, CFrame.new(0, 0, -0.8), Color3.fromRGB(170, 60, 50), metal },
			{ "Block", Vector3.new(0.6, 0.04, 0.3), CFrame.new(0, 0, 0.7), dark, metal },
			{ "Block", Vector3.new(0.04, 0.6, 0.3), CFrame.new(0, 0, 0.7), dark, metal },
		},
	},
	Fireworks = {
		Tip = 0.5,
		Embed = 0,
		Spin = 0,
		Faces = true,
		Tail = 0.5,
		Fire = true,
		Parts = {
			{ "Cylinder", Vector3.new(1, 0.2, 0.2), along, Color3.fromRGB(150, 90, 220), plastic },
			{ "Ball", Vector3.one * 0.22, CFrame.new(0, 0, -0.5), Color3.fromRGB(250, 210, 90), plastic },
		},
	},
	Default = {
		Tip = 0.2,
		Embed = 0,
		Spin = 4,
		Faces = false,
		Parts = { { "Ball", Vector3.one * 0.4, CFrame.identity, Color3.fromRGB(150, 150, 150), plastic } },
	},
}

for _, spec in specs do
	table.freeze(spec)
end

Shapes.Specs = table.freeze(specs)

function Shapes.Spec(key: string): Spec
	return specs[key] or specs.Default
end

local function piece(entry: Piece): BasePart
	local shape = entry[1] :: string
	local part = Instance.new("Part")
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		part.Shape = Enum.PartType.Ball
	end
	part.Size = entry[2] :: Vector3
	part.Color = entry[4] :: Color3
	part.Material = entry[5] :: Enum.Material
	local fade = entry[6]
	part.Transparency = if type(fade) == "number" then fade else 0
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function build(key: string): Shape
	local spec = Shapes.Spec(key)
	local model = Instance.new("Model")
	model.Name = key
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.1
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false
	root.Massless = true
	root.Parent = model
	model.PrimaryPart = root
	local parts: { BasePart } = {}
	for _, entry in spec.Parts do
		local part = piece(entry)
		part.CFrame = entry[3] :: CFrame
		local joint = Instance.new("WeldConstraint")
		joint.Part0 = root
		joint.Part1 = part
		joint.Parent = part
		part.Parent = model
		table.insert(parts, part)
	end
	local hold = Instance.new("WeldConstraint")
	hold.Name = "Hold"
	hold.Part0 = root
	hold.Parent = root
	return { Key = key, Model = model, Root = root, Hold = hold, Parts = parts }
end

function Shapes.Take(context: Context, key: string): Shape
	local idle = context.Shots.Shapes[key]
	local pooled: Shape? = if idle then table.remove(idle) else nil
	local made = if pooled then pooled else build(key)
	made.Root.Anchored = true
	made.Model.Parent = context.Folder
	return made
end

function Shapes.Give(context: Context, shape: Shape)
	shape.Hold.Part1 = nil :: any
	shape.Model.Parent = nil
	shape.Root.Anchored = true
	local idle = context.Shots.Shapes[shape.Key]
	if not idle then
		idle = {}
		context.Shots.Shapes[shape.Key] = idle
	end
	if #idle < idleLimit then
		table.insert(idle, shape)
	else
		shape.Model:Destroy()
	end
end

return table.freeze(Shapes)
