--!strict
--!native

local Mesh = require("./Mesh")

local Swatch = {
	Width = 78,
	Height = 128,
	Sheet = 1024,
	Unit = 200,
	Ruin = 16,
	RuinTiles = table.freeze({ "Wound", "WoundOffice", "WoundFlat", "WoundCore", "Floor", "Rubble", "Scree" }),
	Tiles = table.freeze({
		"SashBay",
		"PierBay",
		"WideBay",
		"BalconyBay",
		"BlankBay",
		"CorniceBay",
		"Storefront",
		"Entrance",
		"ServiceBay",
		"Wound",
		"ShutterFront",
		"BodegaFront",
		"StoopBay",
	}),
}

export type Raster = { Width: number, Height: number, Slots: buffer, Shades: buffer }
export type Tint = { [string]: { number } }

local tilt = 0.27
local columns: { [string]: number } = {}
for index, name in Swatch.Tiles do
	columns[name] = index - 1
end
Swatch.Columns = table.freeze(columns)
Swatch.Blank = #Swatch.Tiles
local ruins: { [string]: number } = {}
for index, name in Swatch.RuinTiles do
	ruins[name] = Swatch.Ruin + index - 1
end
Swatch.RuinColumns = table.freeze(ruins)

local function fill(
	raster: Raster,
	depths: buffer,
	slot: number,
	level: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	cx: number,
	cy: number,
	cz: number
)
	local span = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
	if span <= 1e-9 then
		return
	end
	local width, height = raster.Width, raster.Height
	local x0 = math.max(0, math.floor(math.min(ax, bx, cx)))
	local x1 = math.min(width - 1, math.ceil(math.max(ax, bx, cx)))
	local y0 = math.max(0, math.floor(math.min(ay, by, cy)))
	local y1 = math.min(height - 1, math.ceil(math.max(ay, by, cy)))
	local slots, shades = raster.Slots, raster.Shades
	for py = y0, y1 do
		local sy = py + 0.5
		local row = (height - 1 - py) * width
		for px = x0, x1 do
			local sx = px + 0.5
			local wa = ((bx - sx) * (cy - sy) - (by - sy) * (cx - sx)) / span
			local wb = ((cx - sx) * (ay - sy) - (cy - sy) * (ax - sx)) / span
			local wc = 1 - wa - wb
			if wa < 0 or wb < 0 or wc < 0 then
				continue
			end
			local depth = wa * az + wb * bz + wc * cz
			local at = row + px
			if depth > buffer.readf32(depths, at * 4) then
				buffer.writef32(depths, at * 4, depth)
				buffer.writeu8(slots, at, slot)
				buffer.writeu8(shades, at, level)
			end
		end
	end
end

function Swatch.Raster(module: Mesh.Module, width: number, height: number): Raster
	local result = Mesh.Build(module)
	local raster: Raster = {
		Width = width,
		Height = height,
		Slots = buffer.create(width * height),
		Shades = buffer.create(width * height),
	}
	local depths = buffer.create(width * height * 4)
	for at = 0, width * height - 1 do
		buffer.writef32(depths, at * 4, -math.huge)
	end
	local flat = module.Socket == "Roof"
	local deep = module.Size[3]
	local face = if module.Socket == "Wound" then 0.06 else deep
	local sx, sy = width / module.Size[1], height / (if flat then deep else module.Size[2])
	for slot, name in Mesh.Slots do
		local surface = result.Surfaces[name]
		if not surface then
			continue
		end
		local quads = surface.Quads
		for index, shade in surface.Shades do
			local at = (index - 1) * 12
			local quad = table.move(quads, at + 1, at + 12, 1, {})
			local _, ny, nz = Mesh.Normal(quad)
			local lit = if flat
				then 0.62 + 0.38 * math.max(ny, 0) + 0.12 * nz
				else 0.7 + 0.3 * math.max(nz, 0) + 0.25 * math.max(ny, 0) - 0.2 * math.max(-ny, 0)
			local points: { number } = {}
			local deepest, highest = math.huge, 0
			for corner = 0, 3 do
				local x, y, z = quad[corner * 3 + 1], quad[corner * 3 + 2], quad[corner * 3 + 3]
				deepest, highest = math.min(deepest, z), math.max(highest, y)
				points[corner * 3 + 1] = x * sx
				points[corner * 3 + 2] = if flat
					then (deep - z + y * tilt) * sy
					else (y - (z - face) * tilt) * sy
				points[corner * 3 + 3] = if flat then y + z * tilt else z + y * tilt
			end
			local relief = if flat
				then 0.8 + 0.2 * math.clamp(highest / 1.2, 0, 1)
				else 1 - 0.3 * math.clamp((face - deepest) / 0.3, 0, 1)
			local level = math.clamp(math.round(shade * lit * relief * Swatch.Unit), 1, 255)
			fill(
				raster,
				depths,
				slot,
				level,
				points[1],
				points[2],
				points[3],
				points[4],
				points[5],
				points[6],
				points[7],
				points[8],
				points[9]
			)
			fill(
				raster,
				depths,
				slot,
				level,
				points[1],
				points[2],
				points[3],
				points[7],
				points[8],
				points[9],
				points[10],
				points[11],
				points[12]
			)
		end
	end
	return raster
end

function Swatch.Paint(
	raster: Raster,
	tint: Tint,
	courses: number,
	out: buffer,
	stride: number,
	left: number
): (number, number, number)
	local width, height = raster.Width, raster.Height
	local colors: { { number } } = {}
	for slot, name in Mesh.Slots do
		colors[slot] = tint[name]
	end
	local wall = tint.Wall
	local red, green, blue = 0, 0, 0
	for y = 0, height - 1 do
		local seam = if courses > 0 and y % courses == 0 then 0.9 else 1
		for x = 0, width - 1 do
			local at = y * width + x
			local slot = buffer.readu8(raster.Slots, at)
			local color = colors[slot] or wall
			local level = if slot == 0 then 0.6 else buffer.readu8(raster.Shades, at) / Swatch.Unit
			if slot <= 1 then
				level *= seam
			end
			local r = math.min(255, math.round(color[1] * level))
			local g = math.min(255, math.round(color[2] * level))
			local b = math.min(255, math.round(color[3] * level))
			buffer.writeu32(out, (y * stride + left + x) * 4, r + g * 256 + b * 65536 + 4278190080)
			red, green, blue = red + r, green + g, blue + b
		end
	end
	local count = width * height
	return red / count, green / count, blue / count
end

function Swatch.Calm(raster: Raster): (number, number)
	local width, height = raster.Width, raster.Height
	for y = 3, height - 4 do
		for x = 3, width - 4 do
			local calm = true
			for dy = -3, 3 do
				for dx = -3, 3 do
					local at = (y + dy) * width + x + dx
					if
						buffer.readu8(raster.Slots, at) ~= 1
						or buffer.readu8(raster.Shades, at) ~= Swatch.Unit
					then
						calm = false
						break
					end
				end
				if not calm then
					break
				end
			end
			if calm then
				return (x + 0.5) / width, (y + 0.5) / height
			end
		end
	end
	error("[defect] the far tile has no flat wall patch to sample plain colour from", 0)
end

return Swatch
