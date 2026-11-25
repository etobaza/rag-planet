--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Layout = require(ReplicatedStorage.Sandbox.Layout)

local Base = {}

type SiteInfo = {
	Center: Vector3,
	Size: Vector2,
	Floor: number,
}

local depth = 4

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	surface: Surfaces.Name
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Surfaces.Material(surface)
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	Surfaces.Apply(part, surface)
	part.Parent = parent
	return part
end

function Base.Build(parent: Instance, site: SiteInfo, holes: { Layout.Rect }): Model
	local model = Instance.new("Model")
	model.Name = "Base"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local size = site.Size
	local center = site.Center
	local lawn = Color3.fromRGB(88, 128, 63)
	for _, tile in Layout.Tiles(size.X, size.Y, holes) do
		local width, length = tile.X1 - tile.X0, tile.Z1 - tile.Z0
		block(
			model,
			"Lawn",
			Vector3.new(width, depth, length),
			CFrame.new(
				center.X + (tile.X0 + tile.X1) / 2,
				site.Floor - depth / 2,
				center.Z + (tile.Z0 + tile.Z1) / 2
			),
			lawn,
			"Grass"
		)
	end
	local rim = 2.2
	local lip = 0.9
	for side = 0, 3 do
		local alongX = side % 2 == 0
		local length = if alongX then size.X + rim * 2 else size.Y
		local offset = if alongX then size.Y / 2 + rim / 2 else size.X / 2 + rim / 2
		local sign = if side < 2 then 1 else -1
		local at = if alongX
			then Vector3.new(center.X, site.Floor - depth / 2 + lip / 2, center.Z + offset * sign)
			else Vector3.new(center.X + offset * sign, site.Floor - depth / 2 + lip / 2, center.Z)
		block(
			model,
			"Rim",
			if alongX then Vector3.new(length, depth + lip, rim) else Vector3.new(rim, depth + lip, length),
			CFrame.new(at),
			Color3.fromRGB(176, 172, 162),
			"Concrete"
		)
	end
	model.Parent = parent
	return model
end

return Base
