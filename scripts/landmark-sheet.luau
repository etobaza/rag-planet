--!strict

local process = require("@lune/process")
local Png = require("./Png")
local Ground = require("../src/client/Controllers/FlightController/Kit/Ground")
local Landmarks = require("../src/client/Controllers/FlightController/Kit/Landmarks")

local id = tonumber(process.args[1]) or 7
local yaw = math.rad(tonumber(process.args[2]) or 205)
local pitch = math.rad(tonumber(process.args[3]) or 28)
local scale = tonumber(process.args[4]) or 8
local cx = tonumber(process.args[5]) or 96
local cz = tonumber(process.args[6]) or 48
local mode = process.args[7] or "near"
local cy = tonumber(process.args[8]) or 12
local gone: { [number]: boolean } = {}
for index = 9, #process.args do
	gone[tonumber(process.args[index]) or 0] = true
end

local width, height = 1600, 900
local pixels = buffer.create(width * height * 3)
local depth = buffer.create(width * height * 4)
for row = 0, height - 1 do
	local t = row / height
	for column = 0, width - 1 do
		local at = row * width + column
		buffer.writeu8(pixels, at * 3, math.round(120 + 70 * t))
		buffer.writeu8(pixels, at * 3 + 1, math.round(168 + 50 * t))
		buffer.writeu8(pixels, at * 3 + 2, math.round(222 + 20 * t))
		buffer.writef32(depth, at * 4, -math.huge)
	end
end

local cosY, sinY, cosP, sinP = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
local view = { cosY, 0, -sinY, -sinY * sinP, cosP, -cosY * sinP, sinY * cosP, sinP, cosY * cosP }
local sun = { -0.45, 0.72, -0.53 }
local hues: { { number } } = {}
for index = 1, 64 do
	local a = index * 2.399
	hues[index] = {
		math.round(140 + 100 * math.sin(a)),
		math.round(140 + 100 * math.sin(a + 2.1)),
		math.round(140 + 100 * math.sin(a + 4.2)),
	}
end

local function project(x: number, y: number, z: number): (number, number, number)
	local px, py, pz = x - cx, y - cy, z - cz
	return width / 2 + (view[1] * px + view[2] * py + view[3] * pz) * scale,
		height / 2 + (view[4] * px + view[5] * py + view[6] * pz) * scale,
		view[7] * px + view[8] * py + view[9] * pz
end

local function triangle(
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	px: number,
	py: number,
	pz: number,
	r: number,
	g: number,
	b: number
)
	local span = (bx - ax) * (py - ay) - (by - ay) * (px - ax)
	if math.abs(span) <= 1e-9 then
		return
	end
	local x0 = math.max(0, math.floor(math.min(ax, bx, px)))
	local x1 = math.min(width - 1, math.ceil(math.max(ax, bx, px)))
	local y0 = math.max(0, math.floor(math.min(ay, by, py)))
	local y1 = math.min(height - 1, math.ceil(math.max(ay, by, py)))
	for y = y0, y1 do
		for x = x0, x1 do
			local sx, sy = x + 0.5, y + 0.5
			local wa = ((bx - sx) * (py - sy) - (by - sy) * (px - sx)) / span
			local wb = ((px - sx) * (ay - sy) - (py - sy) * (ax - sx)) / span
			local wc = 1 - wa - wb
			if wa < 0 or wb < 0 or wc < 0 then
				continue
			end
			local deep = wa * az + wb * bz + wc * pz
			local at = (height - 1 - y) * width + x
			if deep > buffer.readf32(depth, at * 4) then
				buffer.writef32(depth, at * 4, deep)
				buffer.writeu8(pixels, at * 3, r)
				buffer.writeu8(pixels, at * 3 + 1, g)
				buffer.writeu8(pixels, at * 3 + 2, b)
			end
		end
	end
end

local function quad(points: { number }, from: number, color: { number }, glass: boolean)
	local ax, ay, az = points[from], points[from + 1], points[from + 2]
	local bx, by, bz = points[from + 3], points[from + 4], points[from + 5]
	local qx, qy, qz = points[from + 6], points[from + 7], points[from + 8]
	local dx, dy, dz = points[from + 9], points[from + 10], points[from + 11]
	local ux, uy, uz = qx - ax, qy - ay, qz - az
	local vx, vy, vz = dx - bx, dy - by, dz - bz
	local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
	local length = math.sqrt(nx * nx + ny * ny + nz * nz)
	if length < 1e-9 then
		return
	end
	nx, ny, nz = nx / length, ny / length, nz / length
	if view[7] * nx + view[8] * ny + view[9] * nz <= 0 then
		return
	end
	local lit = 0.5 + 0.5 * math.max(0, nx * sun[1] + ny * sun[2] + nz * sun[3])
	if glass then
		lit = 0.8 + 0.5 * math.max(0, ny * 0.3 + 0.5)
	end
	local r = math.clamp(math.round(color[1] * lit), 0, 255)
	local g = math.clamp(math.round(color[2] * lit), 0, 255)
	local b = math.clamp(math.round(color[3] * lit), 0, 255)
	local sax, say, saz = project(ax, ay, az)
	local sbx, sby, sbz = project(bx, by, bz)
	local scx, scy, scz = project(qx, qy, qz)
	local sdx, sdy, sdz = project(dx, dy, dz)
	triangle(sax, say, saz, sbx, sby, sbz, scx, scy, scz, r, g, b)
	triangle(sax, say, saz, scx, scy, scz, sdx, sdy, sdz, r, g, b)
end

local shape = Landmarks.Shape(id)
local flats = shape.Flats
for at = 1, #flats, 7 do
	local level = flats[at + 6]
	if (mode == "far" and level == 1) or (mode ~= "far" and level == 2) then
		continue
	end
	local x0, z0, x1, z1 = flats[at], flats[at + 1], flats[at + 2], flats[at + 3]
	local y = at * 1e-5
	quad({ x0, y, z0, x0, y, z1, x1, y, z1, x1, y, z0 }, 1, Ground.Tones[flats[at + 4]][flats[at + 5]], false)
end
local quads = shape.Quads
local drawn = 0
for at = 1, #quads, Landmarks.Stride do
	local layer, tone, level, piece = quads[at + 13], quads[at + 14], quads[at + 15], quads[at + 16]
	if (mode == "far" and level == 1) or (mode ~= "far" and level == 2) or gone[piece] then
		continue
	end
	drawn += 1
	local color = Ground.Tones[layer][tone]
	if mode == "pieces" then
		color = if piece == 0 then { 90, 90, 90 } else hues[(piece - 1) % 64 + 1]
	end
	quad(quads, at, color, layer == 7 and mode ~= "pieces")
end

local path = `.cache/landmark-{id}.png`
Png.Save(width, height, pixels, path)
print(`{path}: {drawn} quads drawn of {#quads // Landmarks.Stride}, {#shape.Rests} pieces`)
