--!strict

local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Layout = require(ReplicatedStorage.World.CityLayout)
local SurfaceArt = require(script.Parent.Parent.UIController.Widgets.SurfaceArt)
local Facades = {}
local size = 128
local panes: { [number]: Texture } = {}

local function pixel(x: number, y: number, style: number): (number, number, number, number)
	local col, row = math.floor(x / 16), math.floor(y / 16)
	local u, v = x % 16, y % 16
	local window = Layout.Hash(col, row, 17 + style * 22)
	local grain = math.noise(x * 0.34, y * 0.28, style) * 8
	local frame = if style == 2 then 3 else 1
	if u < frame or u > 14 or v < 2 or v > (if style == 1 then 12 else 14) then
		local band = if v == 1 or u == 1 then 43 else 24
		return band + grain, band + grain, band + 5 + grain, 0
	end
	local reflection = 11 * math.sin((x + y * 0.65) * 0.043) + grain
	local lit = window > (if style == 1 then 0.64 else 0.77)
	if lit then
		local shadow = if (v + row) % 9 == 0 or u == 7 then 0.54 else 1
		local level = (0.65 + window * 0.32) * shadow
		return 235 * level, (168 + row * 4) * level, (102 + col * 6) * level, math.floor(85 * shadow)
	end
	local blue = 18 + window * 48 + reflection
	return blue * 0.81 + style * 4, blue + 8, blue + 16, 0
end

local function map(cleanup: typeof(Trove.new()), pixels: buffer): Content
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
	assert(image, "Facade image budget exhausted")
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), pixels)
	local object = Content.fromObject(image)
	local ok, result, baked = pcall(function()
		return AssetService:CreateDataModelContentAsync(object)
	end)
	if ok and result == Enum.CreateContentResult.Success then
		image:Destroy()
		return baked
	end
	cleanup:Add(function()
		image:Destroy()
	end)
	return object
end

function Facades.Create(cleanup: typeof(Trove.new()))
	cleanup:Add(function()
		table.clear(panes)
	end)
	for style = 1, 3 do
		local colors, mask = buffer.create(size * size * 4), buffer.create(size * size * 4)
		local overlay = buffer.create(size * size * 4)
		local deadline = os.clock() + 0.001
		for y = 0, size - 1 do
			if y % 8 == 0 and os.clock() >= deadline then
				task.wait()
				deadline = os.clock() + 0.001
			end
			for x = 0, size - 1 do
				local r, g, b, glow = pixel(x, y, style)
				local p = (y * size + x) * 4
				buffer.writeu32(
					colors,
					p,
					math.round(r) + math.round(g) * 256 + math.round(b) * 65536 + 4278190080
				)
				buffer.writeu32(mask, p, glow * 65793 + 4278190080)
				buffer.writeu32(overlay, p, buffer.readu32(colors, p))
				buffer.writeu8(overlay, p + 3, if glow > 0 then 214 else 62)
			end
		end
		local ok = pcall(function()
			local mat = Instance.new("MaterialVariant")
			cleanup:Add(mat)
			mat.Name = `PerigeeFacade{style}`
			mat.BaseMaterial = Enum.Material.SmoothPlastic
			mat.MaterialPattern = Enum.MaterialPattern.Regular
			mat.StudsPerTile = 96 + style * 14
			mat.ColorMapContent = map(cleanup, colors)
			mat.EmissiveMaskContent = map(cleanup, mask)
			mat.EmissiveStrength = 0.72
			mat.Parent = MaterialService
		end)
		if not ok then
			local ready = pcall(function()
				local texture = Instance.new("Texture")
				cleanup:Add(texture)
				texture.Name = "OfficePanes"
				texture.StudsPerTileU, texture.StudsPerTileV = 96 + style * 14, 96 + style * 14
				texture.ColorMapContent = map(cleanup, overlay)
				panes[style] = texture
			end)
			if not ready then
				return
			end
		end
	end
end

function Facades.Apply(part: Part, noise: number, windows: boolean?)
	local style = math.clamp(math.floor(noise * 3) + 1, 1, 3)
	local name = `PerigeeFacade{style}`
	if MaterialService:FindFirstChild(name) then
		part.MaterialVariant = name
		part.Color = Color3.fromRGB(222 + style * 7, 222 + style * 4, 225)
	elseif windows or (panes[style] and part.Name == "Crown") then
		if part:FindFirstChild("OfficePanes") then
			return
		end
		local texture = panes[style]
		if texture then
			for _, side in
				{ Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }
			do
				local panel = texture:Clone()
				panel.Face, panel.Parent = side, part
			end
		else
			SurfaceArt.Windows(part, noise)
		end
	end
end

return Facades
