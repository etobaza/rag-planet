--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images).Playground :: { [string]: string }
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Shape = require(script.Parent.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Parent.Types)
local Pieces = require(script.Parent.Pieces)

local tileLength = 16.3
local tiles = 9
local length = tileLength * tiles
local Drive = { Start = 84, Finish = 84 - length, Height = 3.63 }

local function visualWidth(model: Model): number
	local belt = Shape.Need(model, "Belt")
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and (child == belt or child:GetAttribute("Owner") == "Belt") then
			child.CanCollide, child.CanQuery = false, false
		end
	end
	return belt.Size.X
end

local function steps(model: Model, width: number)
	local tread = 1.25
	for index = 1, 6 do
		local height = Drive.Height * (7 - index) / 6
		Shape.Part(
			model,
			"AccessStep",
			Vector3.new(width, height, tread),
			CFrame.new(0, height * 0.5, (index - 0.5) * tread),
			Shape.Colors.Dark,
			Enum.Material.DiamondPlate
		)
	end
end

function Drive.Build(context: Types.Context, base: CFrame, line: Model): (BasePart, number)
	local kit = context.Kit
	local count = if kit and kit.Has("Conveyor") then tiles else 1
	local span = length / count
	local width = math.huge
	for index = 0, count - 1 do
		local at = base * CFrame.new(0, 0, Drive.Start - span * (0.5 + index))
		local piece = Shape.Spawn(context, "Conveyor", at, line, Pieces.Conveyor(span))
		width = math.min(width, visualWidth(piece))
	end
	local surface = Shape.Part(
		line,
		"BeltSurface",
		Vector3.new(width, 0.12, length),
		CFrame.new(0, Drive.Height - 0.06, Drive.Start - length * 0.5),
		Color3.fromRGB(57, 59, 60),
		Enum.Material.Rubber
	)
	Surfaces.Apply(surface, "Rubber")
	surface.CustomPhysicalProperties = PhysicalProperties.new(1.3, 1.0, 0, 20, 1)
	surface.CastShadow = false
	if Images.ConveyorTread then
		local skin = Instance.new("Texture")
		skin.Name = "Tread"
		skin.Texture = Images.ConveyorTread
		skin.Face = Enum.NormalId.Top
		skin.StudsPerTileU = width
		skin.StudsPerTileV = 2.15
		skin.Parent = surface
	end
	Shape.Spawn(context, "ConveyorAccess", base * CFrame.new(0, 0, Drive.Start), line, function(model: Model)
		steps(model, width)
	end)
	CollectionService:AddTag(line, "FactoryBelt")
	return surface, width
end

return Drive
