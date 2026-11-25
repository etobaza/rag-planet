--!strict

local process = require("@lune/process")
local Png = require("./Png")
local Layout = require("../src/shared/World/CityLayout")
local Ground = require("../src/client/Controllers/FlightController/Kit/Ground")
local Recipes = require("../src/client/Controllers/FlightController/Kit/Recipes")
local Street = require("../src/client/Controllers/FlightController/Kit/Street")
local Catalog = require("../src/client/Controllers/FlightController/Kit/Catalog")

local sizes: { [string]: { number } } = {}
for _, module in Catalog do
	sizes[module.Name] = module.Size
end
local dots: { [string]: { number } } = {
	Tree = { 30, 90, 40 },
	Bench = { 150, 90, 40 },
	Lamp = { 255, 240, 120 },
	Lantern = { 255, 240, 120 },
	CafeSet = { 220, 50, 40 },
	Dumpster = { 20, 70, 50 },
	Pallets = { 190, 150, 90 },
	Planter = { 120, 200, 110 },
}

local seed, radius, size = 11, 48, 96
local centerX = tonumber(process.args[1]) or 0
local centerZ = tonumber(process.args[2]) or 0
local cells = tonumber(process.args[3]) or 3
local density = tonumber(process.args[4]) or 6
local far = process.args[5] == "far"

local side = math.floor(cells * size * density)
local pixels = buffer.create(side * side * 3)
buffer.fill(pixels, 0, 60)
local heights = buffer.create(side * side * 4)
for at = 0, side * side - 1 do
	buffer.writef32(heights, at * 4, -math.huge)
end
local origin = -cells * size / 2
local quads, walls = 0, 0
local layers: { number } = { 0, 0, 0, 0, 0, 0, 0 }

local function fill(x0: number, z0: number, x1: number, z1: number, y: number, tone: { number })
	local px0 = math.max(0, math.floor((x0 - origin) * density + 0.5))
	local px1 = math.min(side - 1, math.floor((x1 - origin) * density + 0.5) - 1)
	local pz0 = math.max(0, math.floor((z0 - origin) * density + 0.5))
	local pz1 = math.min(side - 1, math.floor((z1 - origin) * density + 0.5) - 1)
	for pz = pz0, pz1 do
		for px = px0, px1 do
			local at = pz * side + px
			if y >= buffer.readf32(heights, at * 4) then
				buffer.writef32(heights, at * 4, y)
				buffer.writeu8(pixels, at * 3, tone[1])
				buffer.writeu8(pixels, at * 3 + 1, tone[2])
				buffer.writeu8(pixels, at * 3 + 2, tone[3])
			end
		end
	end
end

local started = os.clock()
local low = -(cells // 2)
for dz = low, low + cells - 1 do
	for dx = low, low + cells - 1 do
		local x, z = centerX + dx, centerZ + dz
		local cell = Layout.Describe(x, z, seed, radius, size)
		local ox, oz = (dx + (if cells % 2 == 0 then 0.5 else 0)) * size, (dz + (if cells % 2 == 0 then 0.5 else 0)) * size
		local function emit(layer, tone, normal, ax, ay, az, _bx, _by, _bz, cx, _cy, cz)
			quads += 1
			layers[layer] += 1
			if normal ~= 5 then
				walls += 1
				return
			end
			fill(
				ox + math.min(ax, cx),
				oz + math.min(az, cz),
				ox + math.max(ax, cx),
				oz + math.max(az, cz),
				ay,
				Ground.Tones[layer][tone]
			)
		end
		if far then
			Ground.Far(cell, emit)
		else
			Ground.Near(cell, emit)
		end
		if not far then
			Street.Visit(cell, function(name, px, _py, pz, facing)
				local size = sizes[name]
				local cx, cz = Layout.Turn(facing, size[1] / 2, size[3] / 2)
				local fx, fz = Layout.Turn(facing, 0, 0.9)
				local tone = dots[name] or dots[string.sub(name, 1, 4)] or { 240, 60, 220 }
				local mx, mz = ox + px + cx, oz + pz + cz
				fill(mx - 0.7, mz - 0.7, mx + 0.7, mz + 0.7, 60, tone)
				fill(mx + fx - 0.3, mz + fz - 0.3, mx + fx + 0.3, mz + fz + 0.3, 61, { 255, 255, 255 })
			end)
		end
		local tower = cell.Tower
		if tower then
			local _, _, front, blind = Layout.Lot(x, z, seed, radius, size)
			local wall = Recipes.Plan(x, z, seed, front, blind).Palette.Wall
			local roof = { wall[1] * 0.3 + 70, wall[2] * 0.3 + 70, wall[3] * 0.3 + 70 }
			fill(ox + tower[1], oz + tower[3], ox + tower[2], oz + tower[4], 50, roof)
			local fx, fz = Layout.Turn(front, 0, 1)
			local mx, mz = ox + (tower[1] + tower[2]) / 2, oz + (tower[3] + tower[4]) / 2
			local hx, hz = (tower[2] - tower[1]) / 2 - 1.5, (tower[4] - tower[3]) / 2 - 1.5
			fill(
				mx + fx * hx - 1.5 - math.abs(fz) * 3,
				mz + fz * hz - 1.5 - math.abs(fx) * 3,
				mx + fx * hx + 1.5 + math.abs(fz) * 3,
				mz + fz * hz + 1.5 + math.abs(fx) * 3,
				51,
				{ 240, 220, 120 }
			)
		end
	end
end
Png.Save(side, side, pixels, ".cache/city-sheet.png")
print(
	`Wrote .cache/city-sheet.png: {quads} quads ({walls} walls) for {cells * cells} cells in {math.round(
		(os.clock() - started) * 1000
	)} ms; layers {table.concat(layers, " ")}`
)
