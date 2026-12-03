--!strict

local Kit = require(script.Parent.Kit)

export type Piece = {
	Shape: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	At: CFrame,
	Swing: string?,
	Hang: number?,
	Shadow: boolean?,
}

export type Figure = {
	Parts: { BasePart },
	Pieces: { Piece },
	Scale: number,
	Puppet: any?,
}

local Figures = {}

local function piece(
	shape: string,
	size: Vector3,
	color: Color3,
	x: number,
	y: number,
	z: number,
	swing: string?,
	hang: number?,
	material: Enum.Material?
): Piece
	return {
		Shape = shape,
		Size = size,
		Color = color,
		Material = material,
		At = CFrame.new(x, y, z),
		Swing = swing,
		Hang = hang,
	}
end

local brown = Color3.fromRGB(92, 58, 40)
local ivory = Color3.fromRGB(230, 222, 200)
local tan = Color3.fromRGB(150, 112, 72)
local bearBrown = Color3.fromRGB(70, 48, 34)
local charcoal = Color3.fromRGB(48, 48, 54)
local crocGreen = Color3.fromRGB(64, 86, 52)
local spiderBlack = Color3.fromRGB(30, 28, 34)
local sharkGrey = Color3.fromRGB(108, 118, 130)
local rexGreen = Color3.fromRGB(86, 104, 62)
local steel = Color3.fromRGB(122, 128, 138)

local specs: { [string]: { Piece } } = {
	Bull = {
		piece("Block", Vector3.new(3.6, 3.4, 7.5), brown, 0, 3.7, 0),
		piece("Block", Vector3.new(2.4, 2.4, 2.6), brown, 0, 4.2, -4.6, "Head"),
		piece("Block", Vector3.new(4.8, 0.5, 0.5), ivory, 0, 5.6, -4.8, "Head"),
		piece("Block", Vector3.new(3, 2.8, 0.9), brown, 0, 2.4, -2.6, "LegA", 1.3),
		piece("Block", Vector3.new(3, 2.8, 0.9), brown, 0, 2.4, 2.6, "LegB", 1.3),
	},
	Dog = {
		piece("Block", Vector3.new(1.4, 1.5, 3.2), tan, 0, 2.1, 0),
		piece("Block", Vector3.new(1.2, 1.2, 1.5), tan, 0, 2.9, -2, "Head"),
		piece("Block", Vector3.new(0.7, 0.6, 0.9), Color3.fromRGB(60, 44, 34), 0, 2.6, -2.9, "Head"),
		piece("Block", Vector3.new(1.2, 1.5, 0.5), tan, 0, 1.5, -1.1, "LegA", 0.7),
		piece("Block", Vector3.new(1.2, 1.5, 0.5), tan, 0, 1.5, 1.1, "LegB", 0.7),
		piece("Block", Vector3.new(0.3, 0.3, 1.4), tan, 0, 2.5, 1.6, "Tail", 0.7),
	},
	Bear = {
		piece("Block", Vector3.new(3.8, 3.8, 6.2), bearBrown, 0, 3.8, 0, "Body"),
		piece("Block", Vector3.new(2.6, 2.4, 2.4), bearBrown, 0, 4.8, -3.9, "Head"),
		piece("Block", Vector3.new(1.3, 1.1, 1.3), Color3.fromRGB(120, 92, 70), 0, 4.3, -5.3, "Head"),
		piece("Block", Vector3.new(2.8, 0.7, 0.5), bearBrown, 0, 6.2, -3.7, "Head"),
		piece("Block", Vector3.new(3.4, 2.6, 1.3), bearBrown, 0, 2.4, -2, "LegA", 1.2),
		piece("Block", Vector3.new(3.4, 2.6, 1.3), bearBrown, 0, 2.4, 2, "LegB", 1.2),
	},
	Gorilla = {
		piece("Block", Vector3.new(4.2, 4.4, 3), charcoal, 0, 5.4, 0, "Body"),
		piece("Block", Vector3.new(2.8, 2.6, 0.2), Color3.fromRGB(92, 92, 100), 0, 5.2, -1.55, "Body"),
		piece("Block", Vector3.new(2.1, 2.1, 2.1), charcoal, 0, 8.2, -0.7, "Head"),
		piece("Block", Vector3.new(1.4, 4.8, 1.4), charcoal, -2.8, 7, -0.3, "ArmA", 2.4),
		piece("Block", Vector3.new(1.4, 4.8, 1.4), charcoal, 2.8, 7, -0.3, "ArmB", 2.4),
		piece("Block", Vector3.new(3.2, 3, 1.4), charcoal, 0, 3.2, 0.4, "LegA", 1.4),
	},
	Croc = {
		piece("Block", Vector3.new(2.6, 1.2, 6.2), crocGreen, 0, 0.9, 0),
		piece("Block", Vector3.new(2, 0.9, 3.4), crocGreen, 0, 1, -4.6, "Head"),
		piece("Block", Vector3.new(1.9, 0.4, 3.2), Color3.fromRGB(150, 160, 110), 0, 0.5, -4.6, "Jaw"),
		piece("Block", Vector3.new(1.5, 0.9, 5.4), crocGreen, 0, 0.8, 3.1, "Tail", 2.7),
		piece("Block", Vector3.new(3.8, 0.7, 0.8), crocGreen, 0, 0.6, -1.9, "SweepA"),
		piece("Block", Vector3.new(3.8, 0.7, 0.8), crocGreen, 0, 0.6, 1.9, "SweepB"),
	},
	Spider = {
		piece("Ball", Vector3.new(3.8, 3.8, 3.8), spiderBlack, 0, 3.2, 1.8),
		piece("Ball", Vector3.new(2.4, 2.4, 2.4), spiderBlack, 0, 2.7, -1),
		piece(
			"Block",
			Vector3.new(1.4, 0.35, 0.3),
			Color3.fromRGB(255, 50, 60),
			0,
			3.1,
			-2.25,
			nil,
			nil,
			Enum.Material.Neon
		),
		piece("Block", Vector3.new(8, 0.35, 0.35), spiderBlack, 0, 2.3, -1.8, "SweepA"),
		piece("Block", Vector3.new(8.6, 0.35, 0.35), spiderBlack, 0, 2.3, -0.8, "SweepB"),
		piece("Block", Vector3.new(8.6, 0.35, 0.35), spiderBlack, 0, 2.3, 0.2, "SweepA"),
		piece("Block", Vector3.new(8, 0.35, 0.35), spiderBlack, 0, 2.3, 1.2, "SweepB"),
	},
	Shark = {
		piece("Cylinder", Vector3.new(7.4, 2.8, 2.8), sharkGrey, 0, 0, 0.3, "Long"),
		piece("Ball", Vector3.new(2.8, 2.8, 2.8), sharkGrey, 0, 0, -3.4),
		piece("Cylinder", Vector3.new(6, 1.4, 1.4), Color3.fromRGB(226, 228, 232), 0, -0.85, -0.3, "Long"),
		piece("Wedge", Vector3.new(0.4, 2.2, 2.4), sharkGrey, 0, 2.1, 0.6),
		piece("Block", Vector3.new(0.4, 3.4, 1.4), sharkGrey, 0, 0.3, 4.1, "Tail", 0.8),
		piece("Block", Vector3.new(4.8, 0.25, 1.3), sharkGrey, 0, -0.6, -1),
	},
	Trex = {
		piece("Block", Vector3.new(7, 8, 14), rexGreen, 0, 17, 0, "Body"),
		piece("Block", Vector3.new(5.6, 5.4, 9), rexGreen, 0, 23.4, -10, "Head"),
		piece("Block", Vector3.new(4.8, 1.6, 8), Color3.fromRGB(120, 130, 90), 0, 19.6, -10.6, "Jaw"),
		piece("Block", Vector3.new(4, 4, 18), rexGreen, 0, 17.5, 7, "Tail", 9),
		piece("Block", Vector3.new(3.2, 14, 4.2), rexGreen, -3.6, 14, 1.2, "LegA", 7),
		piece("Block", Vector3.new(3.2, 14, 4.2), rexGreen, 3.6, 14, 1.2, "LegB", 7),
		piece("Block", Vector3.new(0.9, 3.2, 0.9), rexGreen, -2.6, 16, -6.4, "ArmA", 1.6),
		piece("Block", Vector3.new(0.9, 3.2, 0.9), rexGreen, 2.6, 16, -6.4, "ArmB", 1.6),
		piece("Block", Vector3.new(0.6, 1.8, 10), Color3.fromRGB(62, 76, 46), 0, 21.6, 0, "Body"),
	},
	Jet = {
		piece("Block", Vector3.new(3, 3, 22), steel, 0, 0, 0, nil, nil, Enum.Material.Metal),
		piece("Wedge", Vector3.new(24, 0.6, 7), steel, 0, 0, 2, nil, nil, Enum.Material.Metal),
		piece("Block", Vector3.new(0.5, 4.2, 3), steel, 0, 2.6, 9, nil, nil, Enum.Material.Metal),
		piece(
			"Block",
			Vector3.new(1.6, 1.2, 4.2),
			Color3.fromRGB(30, 36, 46),
			0,
			1.6,
			-6,
			nil,
			nil,
			Enum.Material.SmoothPlastic
		),
	},
}

for index = 1, 4 do
	specs.Trex[index].Shadow = true
end

local animals: { [string]: { Kind: string, Scale: number } } = {
	Bull = { Kind = "Bull", Scale = 0.6 },
	Dog = { Kind = "Hound", Scale = 0.75 },
	Bear = { Kind = "Bear", Scale = 0.55 },
	Gorilla = { Kind = "Gorilla", Scale = 1.25 },
	Croc = { Kind = "Croc", Scale = 0.65 },
	Spider = { Kind = "Spider", Scale = 0.65 },
	Shark = { Kind = "Shark", Scale = 0.45 },
	Trex = { Kind = "Rex", Scale = 1.5 },
	Snake = { Kind = "Snake", Scale = 1 },
	Bees = { Kind = "Bees", Scale = 1 },
}

function Figures.Build(name: string, scale: number?): Figure
	local size = scale or 1
	local animal = animals[name]
	local controller = animal and Kit.Service("AnimalController")
	local puppet = if animal and controller then controller:Puppet(animal.Kind, animal.Scale * size) else nil
	if puppet then
		return { Parts = {}, Pieces = {}, Scale = size, Puppet = puppet }
	end
	local pieces: { Piece } = specs[name] or {}
	local parts = table.create(#pieces)
	for index, item in pieces do
		local part = Kit.Part(item.Shape, item.Size * size, item.Color, item.Material)
		part.CastShadow = item.Shadow == true
		parts[index] = part
	end
	return { Parts = parts, Pieces = pieces, Scale = size }
end

local function swing(item: Piece, scale: number, stride: number, action: number): CFrame
	local at = item.At
	local joint = CFrame.new(at.Position * scale)
	local hang = (item.Hang or 0) * scale
	local kind = item.Swing
	if kind == "LegA" or kind == "LegB" then
		local phase = if kind == "LegA" then stride else stride + math.pi
		local pivot = joint * CFrame.new(0, hang, 0)
		return pivot * CFrame.Angles(math.sin(phase) * 0.55, 0, 0) * CFrame.new(0, -hang, 0)
	elseif kind == "SweepA" or kind == "SweepB" then
		local phase = if kind == "SweepA" then stride else stride + math.pi
		return joint * CFrame.Angles(0, math.sin(phase) * 0.3, math.cos(phase) * 0.08)
	elseif kind == "Tail" then
		local pivot = joint * CFrame.new(0, 0, -hang)
		return pivot * CFrame.Angles(0, math.sin(stride * 0.5) * 0.35, 0) * CFrame.new(0, 0, hang)
	elseif kind == "Head" then
		return joint
			* CFrame.new(0, -action * 0.4 * scale, -action * 1.6 * scale)
			* CFrame.Angles(-action * 0.25, 0, 0)
	elseif kind == "Jaw" then
		return joint
			* CFrame.new(0, -action * 0.5 * scale, -action * 1.6 * scale)
			* CFrame.Angles(action * 0.5, 0, 0)
	elseif kind == "Long" then
		return joint * CFrame.Angles(0, math.pi / 2, 0)
	elseif kind == "ArmA" or kind == "ArmB" then
		local lift = action
			* (if kind == "ArmA" then 1 + math.sin(stride * 3) * 0.3 else 1 - math.sin(stride * 3) * 0.3)
		local pivot = joint * CFrame.new(0, hang, 0)
		return pivot * CFrame.Angles(-lift * 2 + math.sin(stride) * 0.35, 0, 0) * CFrame.new(0, -hang, 0)
	end
	return joint
end

function Figures.Pose(figure: Figure, root: CFrame, stride: number, action: number, rear: number?)
	local puppet = figure.Puppet
	if puppet then
		puppet:Pose(root, stride, action, rear)
		return
	end
	local scale = figure.Scale
	local lean = rear or 0
	local bob = math.abs(math.sin(stride)) * 0.12 * scale
	local body = root * CFrame.new(0, bob, 0) * CFrame.Angles(lean * 0.75, 0, 0)
	for index, item in figure.Pieces do
		local offset = swing(item, scale, stride, action)
		local legs = item.Swing == "LegA" or item.Swing == "LegB"
		Kit.Move(figure.Parts[index], if legs then root * offset else body * offset)
	end
end

function Figures.Hide(figure: Figure)
	if figure.Puppet then
		figure.Puppet:Hide()
		return
	end
	for _, part in figure.Parts do
		Kit.Move(part, CFrame.new(0, -20000, 0))
	end
end

function Figures.Free(figure: Figure)
	if figure.Puppet then
		figure.Puppet:Free()
		return
	end
	Kit.FreeAll(figure.Parts)
end

return Figures
