--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Layout = require(ReplicatedStorage.Sandbox.Layout)

local Base = {}

type SiteInfo = {
	Center: Vector3,
	Size: Vector2,
	Floor: number,
}

local depth = 4

local function place(
	part: BasePart,
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	surface: Surfaces.Name
)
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
		place(
			Instance.new("Part"),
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
	local run, drop = Sandbox.Ramp.Run, Sandbox.Ramp.Drop
	local stone = Color3.fromRGB(176, 172, 162)
	local half = Vector3.new(size.X + run, -drop, size.Y + run) / 2
	for side = 0, 3 do
		local turn = CFrame.Angles(0, side * math.pi / 2, 0)
		local out, corner = turn.LookVector, turn:VectorToWorldSpace(Vector3.new(-1, 0, 1))
		place(
			Instance.new("WedgePart"),
			model,
			"Ramp",
			Vector3.new(if side % 2 == 0 then size.X else size.Y, drop, run),
			turn + site.Center + half * Vector3.new(out.X, 1, out.Z),
			stone,
			"Concrete"
		)
		place(
			Instance.new("CornerWedgePart"),
			model,
			"Ramp",
			Vector3.new(run, drop, run),
			turn + site.Center + half * Vector3.new(corner.X, 1, corner.Z),
			stone,
			"Concrete"
		)
	end
	model.Parent = parent
	return model
end

return Base
