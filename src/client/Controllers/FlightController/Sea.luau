--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Images = require(ReplicatedStorage.Assets.Images)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Geometry = require(script.Parent.Geometry)
local Pace = require(script.Parent.Pace)

type Layer = { Image: string, Tile: number, U: number, V: number, Clear: number, Tier: number }
local Sea = {}
local span = 2048
local deep = Color3.fromRGB(24, 66, 94)
local layers: { Layer } = {
	{ Image = Images.Water.Ripples, Tile = 128, U = 5.5, V = 2.2, Clear = 0.5, Tier = 1 },
	{ Image = Images.Water.Swell, Tile = 1024, U = 2.4, V = -1.6, Clear = 0.72, Tier = 1 },
	{ Image = Images.Water.Ripples, Tile = 512, U = -3.1, V = 4.3, Clear = 0.66, Tier = 2 },
	{ Image = Images.Water.Foam, Tile = 256, U = 1.7, V = 1.1, Clear = 0.62, Tier = 3 },
}

function Sea.Create(parent: Instance, cleanup: typeof(Trove.new()), ocean: Part)
	local level = Planet.RenderHeight + Planet.SeaLevel * Planet.SurfaceScale
	local tier = Pace.Tier()
	local ring = if tier == 1 then 0 else 1
	local folder = Instance.new("Folder")
	folder.Name = "Sea"
	cleanup:Add(folder)
	ocean.Color, ocean.Reflectance = deep, 0.3
	local tiles: { Part } = {}
	local frames: { CFrame } = {}
	local sheets: { { Texture } } = {}
	for i = -ring, ring do
		for k = -ring, ring do
			local part = Geometry.Part(folder, "Swell", Vector3.new(span, 2, span), deep, CFrame.identity)
			part.Reflectance = 0.3
			table.insert(tiles, part)
			table.insert(frames, CFrame.new(i * span, level - 1, k * span))
			for index, layer in layers do
				if layer.Tier > tier then
					continue
				end
				local sheet = Instance.new("Texture")
				sheet.Face = Enum.NormalId.Top
				sheet.Texture = layer.Image
				sheet.StudsPerTileU, sheet.StudsPerTileV = layer.Tile, layer.Tile
				sheet.Transparency = if i == 0 and k == 0 then layer.Clear else 1 - (1 - layer.Clear) * 0.7
				sheet.Parent = part
				sheets[index] = sheets[index] or {}
				table.insert(sheets[index], sheet)
			end
		end
	end
	local clock, x, z = 0, math.huge, math.huge
	local moved: { CFrame } = table.create(#tiles)
	return function(eye: Vector3, alt: number, dt: number)
		local shown = alt < 9000
		if (folder.Parent ~= nil) ~= shown then
			folder.Parent = if shown then parent else nil
		end
		if not shown then
			return
		end
		local cx, cz = math.round(eye.X / span) * span, math.round(eye.Z / span) * span
		if cx ~= x or cz ~= z then
			x, z = cx, cz
			for index, frame in frames do
				moved[index] = frame + Vector3.new(cx, 0, cz)
			end
			workspace:BulkMoveTo(tiles, moved, Enum.BulkMoveMode.FireCFrameChanged)
		end
		clock += dt
		for index, group in sheets do
			local layer = layers[index]
			local u, v = clock * layer.U % layer.Tile, clock * layer.V % layer.Tile
			for _, sheet in group do
				sheet.OffsetStudsU, sheet.OffsetStudsV = u, v
			end
		end
	end
end

return Sea
