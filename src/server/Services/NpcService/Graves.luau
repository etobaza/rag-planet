--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)

local Graves = {}
local mudColor = Color3.fromRGB(84, 62, 44)
local stoneColor = Color3.fromRGB(128, 130, 136)
local made: { Model } = {}
local next = 0

local function block(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

function Graves.Slot(yard: CFrame): CFrame
	local index = next % NpcConfig.GraveMax
	local perRow = math.ceil(NpcConfig.GraveMax / NpcConfig.GraveRows)
	local row, column = index // perRow, index % perRow
	local spacing = NpcConfig.GraveSpacing
	local x = (column - (perRow - 1) / 2) * spacing * 0.75
	local z = row * spacing
	return yard * CFrame.new(x, 0, z)
end

function Graves.Make(folder: Instance, yard: CFrame, epitaph: string, headless: boolean): Model
	local slot = Graves.Slot(yard)
	next += 1
	for index = #made, 1, -1 do
		if not made[index].Parent then
			table.remove(made, index)
		end
	end
	local old = made[1]
	if #made >= NpcConfig.GraveMax and old then
		table.remove(made, 1)
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Grave"
	local mound =
		block("Mound", Vector3.new(5.2, 0.7, 8.4), slot * CFrame.new(0, 0.35, 0), mudColor, Enum.Material.Mud)
	mound.Parent = model
	local stone = block(
		"Headstone",
		Vector3.new(3.6, 4, 0.7),
		slot * CFrame.new(0, 2, -4.6),
		stoneColor,
		Enum.Material.Slate
	)
	stone:SetAttribute("Epitaph", epitaph)
	stone.Parent = model
	model.PrimaryPart = mound
	model:SetAttribute("Epitaph", epitaph)
	model:SetAttribute("Headless", headless)
	model.Parent = folder
	table.insert(made, model)
	return model
end

function Graves.Spot(yard: CFrame): Vector3
	return Graves.Slot(yard).Position
end

function Graves.Count(): number
	return #made
end

function Graves.Clear()
	for _, model in made do
		model:Destroy()
	end
	table.clear(made)
	next = 0
end

return Graves
