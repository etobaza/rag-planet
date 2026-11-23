--!strict

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mesh = require("../src/client/Controllers/FlightController/Kit/Mesh")
local Catalog = require("../src/client/Controllers/FlightController/Kit/Catalog")
local Dress = require("../src/client/Controllers/FlightController/Kit/Dress")
local Recipes = require("../src/client/Controllers/FlightController/Kit/Recipes")
local Swatch = require("../src/client/Controllers/FlightController/Kit/Swatch")

local panel = 384
local tints: { [string]: { number } } = {
	Wall = { 158, 84, 66 },
	Trim = { 218, 208, 188 },
	Glass = { 52, 78, 100 },
	Metal = { 58, 62, 66 },
	Dark = { 30, 30, 34 },
}
local light = { -0.42, 0.74, 0.52 }

type Image = { Width: number, Height: number, Pixels: buffer, Depth: buffer }

local function image(width: number, height: number): Image
	local pixels = buffer.create(width * height * 3)
	buffer.fill(pixels, 0, 238)
	local depth = buffer.create(width * height * 4)
	for at = 0, width * height - 1 do
		buffer.writef32(depth, at * 4, -math.huge)
	end
	return { Width = width, Height = height, Pixels = pixels, Depth = depth }
end

local function rotation(yaw: number, pitch: number): { number }
	local cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
	return { cy, 0, -sy, -sy * sp, cp, -cy * sp, sy * cp, sp, cy * cp }
end

local function apply(m: { number }, x: number, y: number, z: number): (number, number, number)
	return m[1] * x + m[2] * y + m[3] * z, m[4] * x + m[5] * y + m[6] * z, m[7] * x + m[8] * y + m[9] * z
end

local function triangle(
	target: Image,
	ox: number,
	oy: number,
	size: number,
	points: { number },
	color: { number }
)
	local ax, ay, az, bx, by, bz, cx, cy, cz =
		points[1], points[2], points[3], points[4], points[5], points[6], points[7], points[8], points[9]
	local span = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
	if span <= 1e-9 then
		return
	end
	local x0 = math.max(0, math.floor(math.min(ax, bx, cx)))
	local x1 = math.min(size - 1, math.ceil(math.max(ax, bx, cx)))
	local y0 = math.max(0, math.floor(math.min(ay, by, cy)))
	local y1 = math.min(size - 1, math.ceil(math.max(ay, by, cy)))
	for py = y0, y1 do
		for px = x0, x1 do
			local sx, sy = px + 0.5, py + 0.5
			local wa = ((bx - sx) * (cy - sy) - (by - sy) * (cx - sx)) / span
			local wb = ((cx - sx) * (ay - sy) - (cy - sy) * (ax - sx)) / span
			local wc = 1 - wa - wb
			if wa < 0 or wb < 0 or wc < 0 then
				continue
			end
			local depth = wa * az + wb * bz + wc * cz
			local at = (oy + size - 1 - py) * target.Width + ox + px
			if depth > buffer.readf32(target.Depth, at * 4) then
				buffer.writef32(target.Depth, at * 4, depth)
				buffer.writeu8(target.Pixels, at * 3, color[1])
				buffer.writeu8(target.Pixels, at * 3 + 1, color[2])
				buffer.writeu8(target.Pixels, at * 3 + 2, color[3])
			end
		end
	end
end

local function draw(
	target: Image,
	ox: number,
	oy: number,
	size: number,
	result: Mesh.Result,
	view: { number },
	place: ((x: number, y: number, z: number) -> (number, number, number))?,
	fit: { number }?,
	tint: { [string]: { number } }?
)
	local low, high = fit or { math.huge, math.huge }, { -math.huge, -math.huge }
	local colors = tint or tints
	if not fit then
		for _, surface in result.Surfaces do
			for at = 1, #surface.Quads, 3 do
				local x, y = apply(view, surface.Quads[at], surface.Quads[at + 1], surface.Quads[at + 2])
				low[1], low[2] = math.min(low[1], x), math.min(low[2], y)
				high[1], high[2] = math.max(high[1], x), math.max(high[2], y)
			end
		end
	end
	local scale = if fit then fit[3] else (size - 24) / math.max(high[1] - low[1], high[2] - low[2])
	for slot, surface in result.Surfaces do
		local tint = colors[slot]
		for index = 0, #surface.Shades - 1 do
			local at = index * 12
			local corners: { number } = {}
			local quad: { number } = {}
			for corner = 0, 3 do
				local px, py, pz =
					surface.Quads[at + corner * 3 + 1],
					surface.Quads[at + corner * 3 + 2],
					surface.Quads[at + corner * 3 + 3]
				if place then
					px, py, pz = place(px, py, pz)
				end
				table.insert(quad, px)
				table.insert(quad, py)
				table.insert(quad, pz)
				local x, y, z = apply(view, px, py, pz)
				table.insert(corners, (x - low[1]) * scale + 12)
				table.insert(corners, (y - low[2]) * scale + 12)
				table.insert(corners, z)
			end
			local nx, ny, nz = Mesh.Normal(quad)
			local lit = 0.42 + 0.58 * math.max(0, nx * light[1] + ny * light[2] + nz * light[3])
			local level = lit * surface.Shades[index + 1]
			local color = {
				math.clamp(math.round(tint[1] * level), 0, 255),
				math.clamp(math.round(tint[2] * level), 0, 255),
				math.clamp(math.round(tint[3] * level), 0, 255),
			}
			triangle(target, ox, oy, size, table.move(corners, 1, 9, 1, {}), color)
			triangle(target, ox, oy, size, {
				corners[1],
				corners[2],
				corners[3],
				corners[7],
				corners[8],
				corners[9],
				corners[10],
				corners[11],
				corners[12],
			}, color)
		end
	end
end

local crcTable = table.create(256, 0)
for index = 0, 255 do
	local value = index
	for _ = 1, 8 do
		value = if bit32.band(value, 1) == 1
			then bit32.bxor(0xEDB88320, bit32.rshift(value, 1))
			else bit32.rshift(value, 1)
	end
	crcTable[index + 1] = value
end

local function chunk(kind: string, data: string): string
	local body = kind .. data
	local crc = 0xFFFFFFFF
	for at = 1, #body do
		crc = bit32.bxor(
			crcTable[bit32.band(bit32.bxor(crc, string.byte(body, at)), 255) + 1],
			bit32.rshift(crc, 8)
		)
	end
	return string.pack(">I4", #data) .. body .. string.pack(">I4", bit32.bxor(crc, 0xFFFFFFFF))
end

local function save(target: Image, path: string)
	local stride = target.Width * 3 + 1
	local raw = buffer.create(stride * target.Height)
	for row = 0, target.Height - 1 do
		buffer.copy(raw, row * stride + 1, target.Pixels, row * target.Width * 3, target.Width * 3)
	end
	local header = string.pack(">I4I4BBBBB", target.Width, target.Height, 8, 2, 0, 0, 0)
	local packed = serde.compress("zlib", buffer.tostring(raw))
	fs.writeFile(
		path,
		"\137PNG\r\n\26\n" .. chunk("IHDR", header) .. chunk("IDAT", packed) .. chunk("IEND", "")
	)
end

local function shade(color: { number }, level: number): { number }
	return { color[1] * level, color[2] * level, color[3] * level }
end

local function building(seed: number)
	local w, h, d, shoulder = 36.4, 48, 29.2, 36
	local plan = Recipes.Plan(seed, seed * 3 + 1, 11)
	local size = 1100
	local sheet = image(size * 2, size)
	local built: { [string]: Mesh.Result } = {}
	for _, module in Catalog do
		built[module.Name] = Mesh.Build(module)
	end
	local palette: { [string]: { number } } = {
		Wall = plan.Palette.Wall,
		Trim = plan.Palette.Trim,
		Glass = plan.Palette.Glass,
		Metal = plan.Palette.Metal,
		Dark = plan.Palette.Dark,
	}
	local triangles, placements = 0, 0
	for panelIndex, yaw in { math.rad(-34), math.rad(146) } do
		local view = rotation(yaw, math.rad(16))
		local low, high = { math.huge, math.huge }, { -math.huge, -math.huge }
		for corner = 0, 7 do
			local x, y = apply(
				view,
				(if corner % 2 == 0 then -1 else 1) * (w / 2 + 2),
				if corner // 2 % 2 == 0 then 0 else h + 4,
				(if corner // 4 == 0 then -1 else 1) * (d / 2 + 2)
			)
			low[1], low[2] = math.min(low[1], x), math.min(low[2], y)
			high[1], high[2] = math.max(high[1], x), math.max(high[2], y)
		end
		local fit = { low[1], low[2], (size - 24) / math.max(high[1] - low[1], high[2] - low[2]) }
		local ox = (panelIndex - 1) * size
		local shell: Mesh.Result = { Surfaces = {}, Low = {}, High = {}, Quads = 0 }
		for _, volume in Dress.Volumes(w, h, d, shoulder, 0.84) do
			local box: Mesh.Module = {
				Name = "Shell",
				Socket = "Roof",
				Size = { volume.W, 0, volume.D },
				Build = function(base)
					base:Paint("Dark"):Extrude(volume.High - volume.Low)
				end,
			}
			local result = Mesh.Build(box)
			draw(sheet, ox, 0, size, result, view, function(x, y, z)
				return x - volume.W / 2, y + volume.Low, z - volume.D / 2
			end, fit, { Dark = shade(plan.Palette.Wall, 0.5) })
			shell = result
		end
		local seen: { [number]: boolean } = {}
		for _, eye in { { 0, 1e5 }, { 1e5, 0 }, { 0, -1e5 }, { -1e5, 0 } } do
			Dress.Visit({
				Plan = plan,
				Volumes = Dress.Volumes(w, h, d, shoulder, 0.84),
				EyeX = eye[1],
				EyeY = h / 2,
				EyeZ = eye[2],
				Radius = 1e6,
				Alive = function()
					return true
				end,
				Visit = function(key, name, x, y, z, turn, stretch)
					if seen[key] then
						return
					end
					seen[key] = true
					local result = built[name]
					placements += 1
					triangles += result.Quads * 2
					draw(sheet, ox, 0, size, result, view, function(px, py, pz)
						local rx, rz = Dress.Turn(turn, px * stretch, pz)
						return x + rx, y + py, z + rz
					end, fit, palette)
				end,
			})
		end
		assert(shell)
	end
	save(sheet, ".cache/kit-building.png")
	print(`Wrote .cache/kit-building.png: {placements // 2} placements, {triangles // 2} triangles`)
end

local function atlas()
	local tones = table.clone(Recipes.Palettes)
	table.insert(tones, Recipes.Dust)
	local sheet = image(Swatch.Sheet, Swatch.Height * #tones)
	local row = buffer.create(Swatch.Sheet * Swatch.Height * 4)
	local started = os.clock()
	local function rasters(names: { string }): { Swatch.Raster }
		local list: { Swatch.Raster } = {}
		for _, name in names do
			for _, module in Catalog do
				if module.Name == name then
					table.insert(list, Swatch.Raster(module, Swatch.Width, Swatch.Height))
				end
			end
		end
		return list
	end
	local facades, ruins = rasters(Swatch.Tiles), rasters(Swatch.RuinTiles)
	for index, palette in tones do
		buffer.fill(row, 0, 255)
		local tint: Swatch.Tint = {
			Wall = palette.Wall,
			Trim = palette.Trim,
			Glass = palette.Glass,
			Metal = palette.Metal,
			Dark = palette.Dark,
		}
		for column, raster in if palette == Recipes.Dust then ruins else facades do
			Swatch.Paint(
				raster,
				tint,
				if palette.Masonry == "Brick" then 3 else 0,
				row,
				Swatch.Sheet,
				(column - 1) * Swatch.Width
			)
		end
		for at = 0, Swatch.Sheet * Swatch.Height - 1 do
			local to = ((index - 1) * Swatch.Sheet * Swatch.Height + at) * 3
			buffer.writeu8(sheet.Pixels, to, buffer.readu8(row, at * 4))
			buffer.writeu8(sheet.Pixels, to + 1, buffer.readu8(row, at * 4 + 1))
			buffer.writeu8(sheet.Pixels, to + 2, buffer.readu8(row, at * 4 + 2))
		end
	end
	save(sheet, ".cache/kit-atlas.png")
	print(`Wrote .cache/kit-atlas.png in {math.round((os.clock() - started) * 1000)} ms`)
end

local wanted = process.args[1]
if wanted == "atlas" then
	if not fs.isDir(".cache") then
		fs.writeDir(".cache")
	end
	atlas()
	return
end
if wanted == "building" then
	if not fs.isDir(".cache") then
		fs.writeDir(".cache")
	end
	building(tonumber(process.args[2]) or 3)
	return
end
local modules: { Mesh.Module } = {}
for _, module in Catalog do
	if not wanted or string.find(string.lower(module.Name), string.lower(wanted), 1, true) then
		table.insert(modules, module)
	end
end
assert(#modules > 0, "No kit module matches " .. tostring(wanted))
local columns = math.min(#modules, 4)
local rows = math.ceil(#modules / columns)
local sheet = image(columns * panel * 2, rows * panel)
local started = os.clock()
for index, module in modules do
	local result = Mesh.Build(module)
	local ox, oy = ((index - 1) % columns) * panel * 2, ((index - 1) // columns) * panel
	draw(sheet, ox, oy, panel, result, rotation(math.rad(-38), math.rad(24)))
	draw(sheet, ox + panel, oy, panel, result, rotation(math.rad(28), math.rad(-14)))
	print(`{index}. {module.Name}: {result.Quads * 2} triangles`)
end
if not fs.isDir(".cache") then
	fs.writeDir(".cache")
end
local name = if wanted then `.cache/kit-{wanted}.png` else ".cache/kit-sheet.png"
save(sheet, name)
print(`Wrote {name} in {math.round((os.clock() - started) * 1000)} ms`)
