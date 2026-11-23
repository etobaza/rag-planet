--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Planet = require(ReplicatedStorage.Config.Planet)
local Catalog = require(script.Parent.Kit.Catalog)
local Mesh = require(script.Parent.Kit.Mesh)
local Recipes = require(script.Parent.Kit.Recipes)
local Swatch = require(script.Parent.Kit.Swatch)

export type Atlas = {
	Ready: boolean,
	Sheets: { Content },
	Ruin: Content?,
	Far: Content?,
	Tones: { { Color3 } },
	FarPlain: Vector2,
	FarLevel: number,
}
local Atlas = {}
local far = 64

local function pause(deadline: number): number
	if os.clock() < deadline then
		return deadline
	end
	task.wait()
	return os.clock() + Planet.SkylineBudget
end

local function publish(cleanup: typeof(Trove.new()), width: number, height: number, pixels: buffer): Content?
	local made, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if not made or not image then
		return nil
	end
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(width, height), pixels)
	local object = Content.fromObject(image)
	local ok, status, baked = pcall(function()
		return AssetService:CreateDataModelContentAsync(object)
	end)
	if ok and status == Enum.CreateContentResult.Success then
		image:Destroy()
		return baked
	end
	cleanup:Add(image)
	return object
end

local function tint(palette: Recipes.Palette): Swatch.Tint
	return {
		Wall = palette.Wall,
		Trim = palette.Trim,
		Glass = palette.Glass,
		Metal = palette.Metal,
		Dark = palette.Dark,
	}
end

function Atlas.Create(cleanup: typeof(Trove.new())): Atlas
	local atlas: Atlas = {
		Ready = false,
		Sheets = {},
		Ruin = nil,
		Far = nil,
		Tones = {},
		FarPlain = Vector2.zero,
		FarLevel = 1,
	}
	for index, palette in Recipes.Palettes do
		local wall = Color3.fromRGB(palette.Wall[1], palette.Wall[2], palette.Wall[3])
		atlas.Tones[index] = table.create(#Swatch.Tiles, wall)
	end
	cleanup:Add(task.defer(function()
		local modules: { [string]: Mesh.Module } = {}
		for _, module in Catalog do
			modules[module.Name] = module
		end
		local deadline = os.clock() + Planet.SkylineBudget
		local rasters: { Swatch.Raster } = {}
		for _, name in Swatch.Tiles do
			table.insert(rasters, Swatch.Raster(modules[name], Swatch.Width, Swatch.Height))
			deadline = pause(deadline)
		end
		local plain = Swatch.Raster(modules.SashBay, far, far)
		local grey = buffer.create(far * far * 4)
		local level = Swatch.Paint(plain, {
			Wall = { 255, 255, 255 },
			Trim = { 255, 255, 255 },
			Glass = { 74, 82, 92 },
			Metal = { 80, 80, 84 },
			Dark = { 48, 48, 52 },
		}, 0, grey, far, 0)
		atlas.FarLevel = level / 255
		atlas.FarPlain = Vector2.new(Swatch.Calm(plain))
		atlas.Far = publish(cleanup, far, far, grey)
		for index, palette in Recipes.Palettes do
			local pixels = buffer.create(Swatch.Sheet * Swatch.Height * 4)
			buffer.fill(pixels, 0, 255)
			for column, raster in rasters do
				local r, g, b = Swatch.Paint(
					raster,
					tint(palette),
					if palette.Masonry == "Brick" then 3 else 11,
					pixels,
					Swatch.Sheet,
					(column - 1) * Swatch.Width
				)
				atlas.Tones[index][column] = Color3.fromRGB(r, g, b)
				deadline = pause(deadline)
			end
			local sheet = publish(cleanup, Swatch.Sheet, Swatch.Height, pixels)
			if sheet then
				atlas.Sheets[index] = sheet
			end
		end
		local dusty = buffer.create(Swatch.Sheet * Swatch.Height * 4)
		buffer.fill(dusty, 0, 255)
		for column, name in Swatch.RuinTiles do
			local raster = Swatch.Raster(modules[name], Swatch.Width, Swatch.Height)
			Swatch.Paint(raster, tint(Recipes.Dust), 0, dusty, Swatch.Sheet, (column - 1) * Swatch.Width)
			deadline = pause(deadline)
		end
		atlas.Ruin = publish(cleanup, Swatch.Sheet, Swatch.Height, dusty)
		atlas.Ready = true
	end))
	return atlas
end

return Atlas
