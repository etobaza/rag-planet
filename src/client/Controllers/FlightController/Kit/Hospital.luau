--!strict

type Box = (
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y0: number,
	y1: number,
	layer: number,
	tone: number,
	detail: number?,
	under: number?,
	open: boolean?
) -> ()
type Line = (
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	wide: number,
	deep: number,
	layer: number,
	tone: number,
	detail: number?
) -> ()
type Round = (
	cx: number,
	cz: number,
	rx: number,
	rz: number,
	sides: number,
	y0: number,
	y1: number,
	layer: number,
	tone: number,
	detail: number?,
	taper: number?,
	phase: number?,
	under: number?
) -> ()

type Panel = (
	face: number,
	plane: number,
	a0: number,
	a1: number,
	y0: number,
	y1: number,
	layer: number,
	tone: number,
	detail: number?
) -> ()
type Skin = (face: number, plane: number, from: number, to: number) -> ()
type Trim = {
	Low: number,
	High: number,
	Wide: number,
	Deep: number,
	Tone: number,
	Windows: { number },
	Shade: number?,
	Sill: number?,
	Seed: number,
}

export type Draw = {
	Coat: (
		x0: number,
		z0: number,
		x1: number,
		z1: number,
		layer: number,
		tone: number,
		detail: number?
	) -> (),
	Frame: (
		x0: number,
		z0: number,
		x1: number,
		z1: number,
		width: number,
		layer: number,
		tone: number,
		detail: number?
	) -> (),
	Cube: Box,
	Sheet: Panel,
	Slab: (
		x0: number,
		z0: number,
		x1: number,
		z1: number,
		y: number,
		layer: number,
		tone: number,
		detail: number?,
		down: boolean?
	) -> (),
	Stub: (x0: number, z0: number, x1: number, z1: number, high: number, layer: number, tone: number) -> (),
	Drum: Round,
	Beam: Line,
	Block: (
		ax: number,
		ay: number,
		az: number,
		bx: number,
		by: number,
		bz: number,
		width: number,
		thick: number
	) -> (),
	Solid: (x0: number, z0: number, x1: number, z1: number, low: number, high: number) -> (),
	Fence: (x0: number, z0: number, x1: number, z1: number, pitch: number) -> (),
	Drive: (x0: number, z0: number, x1: number, z1: number, kind: number) -> (),
	Prop: (name: string, x: number, z: number, facing: number) -> (),
	Part: (rest: number) -> number,
	Free: () -> (),
	Vehicle: number,
}

local Hospital = {}

local asphalt, paint, walk, stone, lawn, smooth, glass = 1, 2, 3, 4, 5, 6, 7
local teal, terracotta, pale, orange, grey, red, yellow, galvanised, concrete =
	1, 2, 4, 10, 11, 13, 15, 16, 17
local white, charcoal, midGrey, slate, lamp, tan, sky, cream, rubber, green =
	22, 23, 24, 25, 26, 28, 29, 31, 32, 33
local tau = 2 * math.pi
local storey = 4
local towerX = { 88, 96, 96 + 46 / 3, 96 + 92 / 3, 142, 150 }
local towerY = { 10, 18, 26, 38 }
local podiumX = { 80, 95.2, 110.4, 125.6, 140.8, 156 }
local podiumZ = { 30, 36, 58, 64 }
local wingX = { 22, 36, 50, 64 }
local wingZ = { 20, 31.5, 43 }
local hall = { 106.6, 133.2 }

local glyphs: { [string]: { number } } = {
	A = { 3, 0, 0, 1, 4, 2, 0, 3, 4, 1, 4, 2, 5, 1, 2, 2, 3 },
	C = { 3, 0, 1, 1, 4, 1, 4, 3, 5, 1, 0, 3, 1 },
	E = { 3, 0, 0, 1, 5, 1, 4, 3, 5, 1, 2, 2, 3, 1, 0, 3, 1 },
	G = { 4, 0, 1, 1, 4, 1, 4, 4, 5, 1, 0, 3, 1, 3, 0, 4, 3, 2, 2, 3, 3 },
	H = { 3, 0, 0, 1, 5, 2, 0, 3, 5, 1, 2, 2, 3 },
	I = { 1, 0, 0, 1, 5 },
	L = { 3, 0, 0, 1, 5, 1, 0, 3, 1 },
	M = { 5, 0, 0, 1, 5, 4, 0, 5, 5, 1, 3, 2, 4, 3, 3, 4, 4, 2, 2, 3, 3 },
	N = { 4, 0, 0, 1, 5, 3, 0, 4, 5, 1, 3, 2, 4, 2, 1, 3, 3 },
	O = { 3, 0, 0, 1, 5, 2, 0, 3, 5, 1, 0, 2, 1, 1, 4, 2, 5 },
	P = { 3, 0, 0, 1, 5, 1, 4, 3, 5, 2, 2, 3, 4, 1, 2, 2, 3 },
	R = { 3, 0, 0, 1, 5, 1, 4, 2, 5, 2, 3, 3, 4, 1, 2, 2, 3, 2, 0, 3, 2 },
	S = { 3, 0, 4, 3, 5, 0, 2, 1, 4, 1, 2, 3, 3, 2, 0, 3, 2, 0, 0, 2, 1 },
	T = { 3, 0, 4, 3, 5, 1, 0, 2, 4 },
	Y = { 3, 0, 3, 1, 5, 2, 3, 3, 5, 1, 0, 2, 3 },
}

local function roll(a: number, b: number, c: number): number
	local value = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
	return value - math.floor(value)
end

local function lift(face: number, plane: number, by: number): number
	return if face < 2 then plane + by else plane - by
end

local function plate(
	d: Draw,
	face: number,
	plane: number,
	middle: number,
	a0: number,
	a1: number,
	y0: number,
	y1: number,
	out: number,
	thick: number,
	tone: number,
	detail: number
)
	if face == 0 then
		d.Cube(middle + a0, plane + out, middle + a1, plane + out + thick, y0, y1, smooth, tone, detail)
	elseif face == 2 then
		d.Cube(middle - a1, plane - out - thick, middle - a0, plane - out, y0, y1, smooth, tone, detail)
	elseif face == 1 then
		d.Cube(plane + out, middle - a1, plane + out + thick, middle - a0, y0, y1, smooth, tone, detail)
	else
		d.Cube(plane - out - thick, middle + a0, plane - out, middle + a1, y0, y1, smooth, tone, detail)
	end
end

local function boss(
	d: Draw,
	face: number,
	plane: number,
	a0: number,
	a1: number,
	y0: number,
	y1: number,
	out: number,
	tone: number,
	detail: number,
	under: number?
)
	if face == 0 then
		d.Cube(a0, plane, a1, plane + out, y0, y1, smooth, tone, detail, under)
	elseif face == 2 then
		d.Cube(a0, plane - out, a1, plane, y0, y1, smooth, tone, detail, under)
	elseif face == 1 then
		d.Cube(plane, a0, plane + out, a1, y0, y1, smooth, tone, detail, under)
	else
		d.Cube(plane - out, a0, plane, a1, y0, y1, smooth, tone, detail, under)
	end
end

local function word(
	d: Draw,
	text: string,
	face: number,
	plane: number,
	middle: number,
	y: number,
	height: number,
	detail: number,
	tone: number
)
	local unit = height / 5
	local width = -1
	for k = 1, #text do
		width += glyphs[string.sub(text, k, k)][1] + 1
	end
	local cursor = -width * unit / 2
	local near = math.max(detail, 1)
	if detail == 0 then
		local reach = width * unit / 2
		d.Sheet(
			face,
			lift(face, plane, 0.13),
			middle - reach,
			middle + reach,
			y + unit,
			y + unit * 4,
			smooth,
			tone,
			2
		)
	end
	for k = 1, #text do
		local glyph = glyphs[string.sub(text, k, k)]
		for at = 2, #glyph, 4 do
			plate(
				d,
				face,
				plane,
				middle,
				cursor + glyph[at] * unit,
				cursor + glyph[at + 2] * unit,
				y + glyph[at + 1] * unit,
				y + glyph[at + 3] * unit,
				0,
				0.14,
				tone,
				near
			)
		end
		cursor += (glyph[1] + 1) * unit
	end
end

local function cross(
	d: Draw,
	face: number,
	plane: number,
	middle: number,
	y: number,
	size: number,
	out: number,
	detail: number
)
	local arm = size / 3
	local near = math.max(detail, 1)
	plate(d, face, plane, middle, -arm / 2, arm / 2, y - size / 2, y + size / 2, out, 0.16, green, near)
	plate(d, face, plane, middle, -size / 2, -arm / 2, y - arm / 2, y + arm / 2, out, 0.16, green, near)
	plate(d, face, plane, middle, arm / 2, size / 2, y - arm / 2, y + arm / 2, out, 0.16, green, near)
	if detail == 0 then
		local far = lift(face, plane, out + 0.25)
		d.Sheet(face, far, middle - arm / 2, middle + arm / 2, y - size / 2, y + size / 2, smooth, green, 2)
		d.Sheet(face, far, middle - size / 2, middle - arm / 2, y - arm / 2, y + arm / 2, smooth, green, 2)
		d.Sheet(face, far, middle + arm / 2, middle + size / 2, y - arm / 2, y + arm / 2, smooth, green, 2)
	end
end

local function badge(
	d: Draw,
	face: number,
	plane: number,
	middle: number,
	y: number,
	size: number,
	thick: number,
	detail: number
)
	local half, arm = size * 0.66, size / 6
	plate(d, face, plane, middle, -half, half, y - half, y + half, 0, thick, white, math.max(detail, 1))
	cross(d, face, plane, middle, y, size, thick, 1)
	if detail > 0 then
		return
	end
	local far = lift(face, plane, thick + 0.1)
	d.Sheet(face, far, middle - arm, middle + arm, y - half, y + half, smooth, green, 2)
	for _, side in { -1, 1 } do
		local a0, a1 = middle + side * arm, middle + side * half
		d.Sheet(face, far, math.min(a0, a1), math.max(a0, a1), y - arm, y + arm, smooth, green, 2)
		d.Sheet(face, far, math.min(a0, a1), math.max(a0, a1), y + arm, y + half, smooth, white, 2)
		d.Sheet(face, far, math.min(a0, a1), math.max(a0, a1), y - half, y - arm, smooth, white, 2)
	end
end

local function wall(d: Draw, face: number, plane: number, from: number, to: number, rows: { number })
	for at = 1, #rows - 3, 3 do
		d.Sheet(face, plane, from, to, rows[at], rows[at + 3], rows[at + 1], rows[at + 2])
	end
end

local function party(d: Draw, face: number, plane: number, from: number, to: number, y0: number, y1: number)
	d.Sheet(face, plane, from, to, y0, y1, smooth, tan)
	local floors = math.max(1, math.round((y1 - y0) / 4.5))
	local high = (y1 - y0) / floors
	local rooms = math.max(1, math.round((to - from) / 5))
	local wide = (to - from) / rooms
	local tints = { pale, sky, cream, concrete }
	for floor = 0, floors - 1 do
		local y = y0 + floor * high
		d.Sheet(face, lift(face, plane, 0.09), from, to, y, y + 0.3, smooth, charcoal, 1)
		for room = 0, rooms - 1 do
			local a = from + room * wide
			local pick = math.floor(roll(a, y, plane) * 6) + 1
			if pick <= #tints then
				d.Sheet(
					face,
					lift(face, plane, 0.05),
					a + 0.2,
					a + wide - 0.2,
					y + 0.3,
					y + high,
					smooth,
					tints[pick],
					1
				)
			end
			if room > 0 then
				d.Sheet(
					face,
					lift(face, plane, 0.09),
					a - 0.15,
					a + 0.15,
					y + 0.3,
					y + high,
					smooth,
					concrete,
					1
				)
			end
		end
	end
end

local function dress(
	d: Draw,
	face: number,
	plane: number,
	from: number,
	to: number,
	trim: Trim,
	closing: boolean
)
	local count = math.max(1, math.round((to - from) / 3.7))
	local pitch, half = (to - from) / count, trim.Wide / 2
	local windows = trim.Windows
	for k = 0, count do
		local at = from + k * pitch
		if k < count or closing then
			boss(d, face, plane, at - half, at + half, trim.Low, trim.High, trim.Deep, trim.Tone, 1)
		end
		if k == count then
			break
		end
		local mid = at + pitch / 2
		for w = 1, #windows, 2 do
			local y0, y1 = windows[w], windows[w + 1]
			d.Sheet(face, lift(face, plane, 0.1), mid - 0.06, mid + 0.06, y0, y1, smooth, white, 1)
			local chance = roll(at, y0 + trim.Seed, plane)
			if chance < 0.13 then
				d.Sheet(face, lift(face, plane, 0.05), at + half, mid - 0.06, y0, y1, glass, 5, 1)
			elseif chance > 0.9 then
				d.Sheet(face, lift(face, plane, 0.05), mid + 0.06, at + pitch - half, y0, y1, glass, 5, 1)
			end
		end
	end
	for w = 1, #windows, 2 do
		local y0, y1 = windows[w], windows[w + 1]
		if trim.Shade then
			boss(d, face, plane, from, to, y1, y1 + 0.14, 0.6, trim.Shade, 1, trim.Shade)
		end
		if trim.Sill then
			boss(d, face, plane, from, to, y0 - 0.12, y0, 0.18, trim.Sill, 1, trim.Sill)
		end
	end
end

local function piece(
	d: Draw,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y0: number,
	y1: number,
	top: number,
	skins: { [number]: Skin }
)
	d.Slab(x0, z0, x1, z1, y1, smooth, top)
	if y0 > 0.5 then
		d.Slab(x0, z0, x1, z1, y0, smooth, concrete, 0, true)
	end
	for face = 0, 3 do
		local plane = if face == 0 then z1 elseif face == 1 then x1 elseif face == 2 then z0 else x0
		local from = if face % 2 == 0 then x0 else z0
		local to = if face % 2 == 0 then x1 else z1
		local skin = skins[face]
		if skin then
			skin(face, plane, from, to)
		else
			party(d, face, plane, from, to, y0, y1)
		end
	end
	d.Solid(x0, z0, x1, z1, y0, y1)
end

local function unit(d: Draw, x0: number, z0: number, x1: number, z1: number, y: number, high: number)
	d.Cube(x0, z0, x1, z1, y, y + high, smooth, grey, 1)
	d.Cube(x0 + 0.2, z0 + 0.2, x1 - 0.2, z1 - 0.2, y + high, y + high + 0.08, smooth, charcoal, 1)
end

local function doors(d: Draw, x0: number, x1: number, wall0: number, high: number, tone: number)
	local mid = (x0 + x1) / 2
	d.Cube(x0 - 0.35, wall0, x1 + 0.35, wall0 + 0.2, 0, high + 0.5, smooth, midGrey, 1)
	d.Cube(x0, wall0 + 0.2, mid - 0.05, wall0 + 0.3, 0, high, glass, tone, 1)
	d.Cube(mid + 0.05, wall0 + 0.2, x1, wall0 + 0.3, 0, high, glass, tone, 1)
	d.Cube(x0, wall0 + 0.2, x1, wall0 + 0.3, high + 0.1, high + 0.45, glass, 5, 1)
end

local function grounds(d: Draw)
	d.Free()
	d.Coat(0, 0, 192, 96, walk, 6)
	d.Coat(74, 17, 164, 30, stone, 2)
	for k = 0, 14 do
		d.Coat(76.8 + k * 6, 17.4, 77.2 + k * 6, 30, stone, 8, 1)
	end
	d.Coat(104, 17.4, 134.6, 24.2, stone, 6)
	for k = 0, 9 do
		d.Coat(105 + k * 3, 18.4, 106.6 + k * 3, 23.2, stone, 8, 1)
	end
	d.Coat(17, 43, 64, 46.2, stone, 8)
	d.Coat(8, 46.2, 73, 58.5, asphalt, 1)
	d.Coat(66, 58.5, 73, 88, asphalt, 1)
	d.Coat(17, 58.5, 64, 60.5, lawn, 2)
	d.Coat(17, 60.5, 64, 79, lawn, 1)
	d.Coat(17, 68.6, 64, 70.4, stone, 6)
	d.Coat(39.1, 60.5, 40.9, 79, stone, 6)
	d.Coat(36, 65.5, 44, 73.5, stone, 2)
	d.Coat(36.4, 65.9, 43.6, 73.1, stone, 6, 1)
	for _, bed in { { 19, 62 }, { 55, 62 }, { 19, 74.5 }, { 55, 74.5 } } do
		d.Coat(bed[1], bed[2], bed[1] + 7, bed[2] + 2.5, lawn, 5, 1)
		d.Coat(bed[1] + 0.5, bed[2] + 0.5, bed[1] + 6.5, bed[2] + 2, lawn, 6, 1)
	end
	d.Coat(17, 17, 22, 43, lawn, 1)
	d.Coat(156.5, 30, 164, 64, lawn, 1)
	d.Coat(106, 64, 164, 79, asphalt, 7)
	d.Coat(148, 66, 161.6, 77.8, stone, 3)
	d.Drive(8, 51.5, 26, 58.5, d.Vehicle)
	d.Drive(66, 72, 73, 88, d.Vehicle)
	d.Drive(139, 72, 147, 88, d.Vehicle)
end

local function markings(d: Draw)
	for index, x0 in { 25.25, 36.75, 48.25 } do
		d.Coat(x0 + 0.15, 46.6, x0 + 10.35, 50.4, paint, 4, 1)
		d.Frame(x0, 46.45, x0 + 10.5, 50.55, 0.15, paint, 1, 1)
		for k = 1, index do
			d.Coat(x0 + 0.6 + k * 0.5, 47, x0 + 0.8 + k * 0.5, 48, paint, 1, 1)
		end
	end
	for k = 0, 3 do
		d.Coat(17.6 + k * 1.9, 46.6, 18.4 + k * 1.9, 50.4, paint, 2, 1)
	end
	d.Coat(17, 51.35, 66, 51.5, paint, 1, 1)
	for _, x in { 30, 52 } do
		d.Coat(x - 3, 54.8, x + 0.8, 55.2, paint, 1, 1)
		d.Coat(x + 0.8, 54.1, x + 1.4, 55.9, paint, 1, 1)
		d.Coat(x + 1.4, 54.4, x + 2, 55.6, paint, 1, 1)
		d.Coat(x + 2, 54.7, x + 2.6, 55.3, paint, 1, 1)
	end
	d.Coat(69.3, 63, 69.7, 66.8, paint, 1, 1)
	d.Coat(68.6, 66.8, 70.4, 67.4, paint, 1, 1)
	d.Coat(68.9, 67.4, 70.1, 68, paint, 1, 1)
	d.Coat(69.2, 68, 69.8, 68.6, paint, 1, 1)
	d.Coat(66, 78.3, 73, 78.7, paint, 1, 1)
	d.Coat(108, 78.3, 138, 78.5, paint, 1, 1)
	for k = 0, 11 do
		d.Coat(108 + k * 2.72, 73.6, 108.14 + k * 2.72, 78.3, paint, 1, 1)
	end
	d.Coat(127.5, 67.4, 141, 67.6, paint, 2, 1)
	for k = 0, 8 do
		d.Coat(128 + k * 1.5, 67.6, 128.6 + k * 1.5, 71, paint, 2, 1)
	end
	d.Stub(17, 58.5, 64, 58.75, 0.15, stone, 7)
	d.Stub(73, 58.5, 73.25, 79, 0.15, stone, 7)
	for _, span in { { 82, 104 }, { 135.2, 154 } } do
		d.Stub(span[1], 28.5, span[2], 29.5, 0.9, lawn, 2)
	end
	for _, z in { 61, 77.6 } do
		d.Stub(17.4, z, 38, z + 0.9, 0.8, lawn, 2)
		d.Stub(42, z, 63.6, z + 0.9, 0.8, lawn, 2)
	end
end

local function fountain(d: Draw)
	d.Free()
	local cx, cz = 40, 69.5
	d.Drum(cx, cz, 2.2, 2.2, 12, 0, 1.05, stone, 2, 1)
	d.Drum(cx, cz, 1.9, 1.9, 12, 1.05, 1.12, glass, 3, 1)
	d.Drum(cx, cz, 0.35, 0.35, 8, 1.05, 2.3, stone, 6, 1)
	d.Drum(cx, cz, 0.5, 0.5, 8, 2.3, 2.6, stone, 2, 1, 2.2, 0, 2)
	d.Drum(cx, cz, 0.95, 0.95, 8, 2.6, 2.66, glass, 3, 1)
	d.Solid(cx - 2.2, cz - 2.2, cx + 2.2, cz + 2.2, 0, 1.05)
end

local function wingSkin(d: Draw, kind: number, closing: boolean): Skin
	return function(face, plane, from, to)
		local rows: { number }
		local windows: { number }
		local low = 1.3
		if kind == 1 then
			rows = {
				0,
				smooth,
				midGrey,
				1.3,
				glass,
				3,
				3.7,
				smooth,
				cream,
				6.2,
				glass,
				3,
				8.6,
				smooth,
				cream,
				9,
				smooth,
				red,
				9.6,
			}
			windows = { 1.3, 3.7, 6.2, 8.6 }
		elseif kind == 2 then
			rows = { 0, smooth, midGrey, 1.3, glass, 3, 3.7, smooth, cream, 9, smooth, red, 9.6 }
			windows = { 1.3, 3.7 }
		else
			rows = {
				0,
				smooth,
				midGrey,
				1.2,
				glass,
				4,
				3.8,
				smooth,
				white,
				6.2,
				glass,
				3,
				8.6,
				smooth,
				cream,
				9,
				smooth,
				red,
				9.6,
			}
			windows = { 6.2, 8.6 }
			low = 5.5
		end
		wall(d, face, plane, from, to, rows)
		dress(d, face, plane, from, to, {
			Low = low,
			High = 9,
			Wide = 0.6,
			Deep = 0.3,
			Tone = white,
			Windows = windows,
			Sill = white,
			Seed = 1,
		}, closing)
		boss(d, face, plane, from, to, 9, 9.85, 0.4, red, 1, red)
	end
end

local function emergency(d: Draw): { number }
	local fronts: { number }, backs: { number } = {}, {}
	for seg = 1, 3 do
		local x0, x1 = wingX[seg], wingX[seg + 1]
		for strip = 1, 2 do
			local id = d.Part(0)
			local skins: { [number]: Skin } = {}
			if strip == 1 then
				skins[2] = wingSkin(d, 1, seg == 3)
				backs[seg] = id
			else
				skins[0] = wingSkin(d, 3, seg == 3)
				fronts[seg] = id
			end
			if seg == 1 then
				skins[3] = wingSkin(d, 1, strip == 2)
			elseif seg == 3 then
				skins[1] = wingSkin(d, 2, strip == 2)
			end
			piece(d, x0, wingZ[strip], x1, wingZ[strip + 1], 0, 9.6, slate, skins)
			if seg == 1 and strip == 1 then
				unit(d, 26, 23, 32, 28.5, 9.6, 1.5)
			elseif seg == 3 and strip == 2 then
				unit(d, 53, 34, 59, 40, 9.6, 1.3)
			elseif seg == 2 and strip == 2 then
				d.Cube(40, 34, 46, 39, 9.6, 10.1, glass, 3, 1)
				doors(d, 40.8, 45.2, 43, 2.8, 4)
			elseif seg == 1 and strip == 2 then
				doors(d, 26, 29, 43, 2.5, 4)
				d.Cube(27.3, 43.3, 27.7, 44.8, 3.4, 4.6, smooth, white, 1)
				cross(d, 1, 27.7, 44.05, 4, 0.9, 0, 1)
				cross(d, 3, 27.3, 44.05, 4, 0.9, 0, 1)
			end
		end
	end
	d.Part(backs[2])
	d.Cube(36.4, 19.5, 49.6, 19.9, 9.4, 11.9, smooth, white)
	d.Cube(36.4, 19.48, 49.6, 19.5, 9.4, 9.7, smooth, green, 1)
	word(d, "EMERGENCY", 2, 19.5, 41.7, 10.1, 1.25, 1, red)
	cross(d, 2, 19.5, 47.9, 10.75, 1.7, 0, 0)
	for _, x in { 38, 48 } do
		d.Cube(x - 0.1, 19.9, x + 0.1, 20.6, 9.6, 11.4, smooth, galvanised, 1)
	end
	d.Solid(36.4, 19.5, 49.6, 19.9, 9.4, 11.9)
	return fronts
end

local function canopy(d: Draw, fronts: { number })
	local cuts = { 22.6, 36.2, 49.3, 64 }
	local posts = { { 24 }, { 36.5, 49 }, { 61.5 } }
	for seg = 1, 3 do
		d.Part(fronts[seg])
		local x0, x1 = cuts[seg], cuts[seg + 1]
		local inner = math.max(x0, 23)
		d.Cube(inner, 43, x1, 59.6, 4.9, 5.5, smooth, white, 0, pale)
		d.Cube(inner, 59.6, x1, 60.1, 4.5, 6.6, smooth, red, 0, red)
		d.Cube(inner, 60.1, x1, 60.15, 4.5, 4.75, smooth, white, 1)
		if seg == 1 then
			d.Cube(22.6, 43, 23, 60.1, 4.5, 6.6, smooth, red, 0, red)
			badge(d, 3, 22.6, 51.5, 5.55, 1.2, 0.08, 1)
		end
		for _, x in posts[seg] do
			d.Cube(x - 0.3, 58.9, x + 0.3, 59.5, 0, 4.9, smooth, white)
			d.Cube(x - 0.38, 58.82, x + 0.38, 59.58, 0, 1.1, smooth, yellow, 1)
			d.Sheet(0, 59.59, x - 0.38, x + 0.38, 0.4, 0.7, smooth, charcoal, 1)
			d.Sheet(2, 58.81, x - 0.38, x + 0.38, 0.4, 0.7, smooth, charcoal, 1)
			d.Sheet(1, x + 0.39, 58.82, 59.58, 0.4, 0.7, smooth, charcoal, 1)
			d.Sheet(3, x - 0.39, 58.82, 59.58, 0.4, 0.7, smooth, charcoal, 1)
			d.Solid(x - 0.3, 58.9, x + 0.3, 59.5, 0, 4.9)
		end
		for _, z in { 45.5, 50.5, 55.5 } do
			for x = 27, 61, 6.8 do
				if x > x0 and x < x1 then
					d.Cube(x - 0.45, z - 0.45, x + 0.45, z + 0.45, 4.84, 4.9, smooth, lamp, 1, lamp)
				end
			end
		end
		d.Solid(inner, 43, x1, 59.6, 4.9, 5.5)
		d.Solid(x0, 59.6, x1, 60.1, 4.5, 6.6)
		if seg == 1 then
			d.Solid(22.6, 43, 23, 59.6, 4.5, 6.6)
		end
	end
	word(d, "EMERGENCY", 0, 60.1, 42.7, 5.05, 1.1, 1, white)
	for _, x in { 31, 54.5 } do
		badge(d, 0, 60.1, x, 5.55, 1.1, 0.08, 1)
	end
end

local function podiumSkin(d: Draw, kind: number, closing: boolean): Skin
	return function(face, plane, from, to)
		local rows: { number }
		local windows: { number }
		if kind == 1 then
			rows = {
				0,
				smooth,
				midGrey,
				1.3,
				glass,
				3,
				3.9,
				smooth,
				terracotta,
				6.2,
				glass,
				3,
				8.8,
				smooth,
				cream,
				10,
			}
			windows = { 1.3, 3.9, 6.2, 8.8 }
		elseif kind == 2 then
			rows = {
				0,
				smooth,
				midGrey,
				1.3,
				smooth,
				cream,
				3.9,
				smooth,
				terracotta,
				6.2,
				glass,
				3,
				8.8,
				smooth,
				cream,
				10,
			}
			windows = { 6.2, 8.8 }
		else
			rows = { 0, smooth, midGrey, 1.3, smooth, cream, 3.9, smooth, terracotta, 6.2, smooth, cream, 10 }
			windows = {}
		end
		wall(d, face, plane, from, to, rows)
		dress(d, face, plane, from, to, {
			Low = 1.3,
			High = 9.6,
			Wide = 0.7,
			Deep = 0.3,
			Tone = cream,
			Windows = windows,
			Sill = white,
			Seed = 3,
		}, closing)
		boss(d, face, plane, from, to, 9.6, 10.35, 0.45, white, 1, white)
	end
end

local function frontSkin(d: Draw, closing: boolean): Skin
	return function(face, plane, from, to)
		local a, b = math.max(from, hall[1]), math.min(to, hall[2])
		if a >= b then
			podiumSkin(d, 1, closing)(face, plane, from, to)
			return
		end
		if from < a - 1e-3 then
			podiumSkin(d, 1, false)(face, plane, from, a)
		end
		if to > b + 1e-3 then
			podiumSkin(d, 1, closing)(face, plane, b, to)
		end
		wall(d, face, plane, a, b, { 0, smooth, midGrey, 0.45, glass, 4, 9.2, smooth, white, 10 })
		for x = a, b - 0.1, 1.9 do
			boss(d, face, plane, x - 0.07, x + 0.07, 0.45, 9.2, 0.15, white, 1)
			if roll(x, 2, 7) < 0.3 then
				d.Sheet(face, lift(face, plane, 0.05), x + 0.07, x + 1.83, 6.45, 9.2, glass, 5, 1)
			end
		end
		for _, y in { 3.5, 6.35 } do
			boss(d, face, plane, a, b, y - 0.1, y + 0.1, 0.15, white, 1, white)
		end
		boss(d, face, plane, a, b, 9.2, 10.5, 0.7, white, 1, white)
		boss(d, face, plane, a, b, 9.2, 9.45, 0.72, teal, 1, teal)
		if a == hall[1] then
			boss(d, face, plane, a - 0.7, a, 0, 10.5, 0.7, white, 1)
		end
		if b == hall[2] then
			boss(d, face, plane, b, b + 0.7, 0, 10.5, 0.7, white, 1)
		end
	end
end

local function bridgeSkin(d: Draw): Skin
	return function(face, plane, from, to)
		wall(
			d,
			face,
			plane,
			from,
			to,
			{ 0, smooth, midGrey, 1.3, smooth, cream, 3.9, smooth, terracotta, 6.2, smooth, cream, 10 }
		)
		boss(d, face, plane, from, to, 9.6, 10.35, 0.45, white, 1, white)
	end
end

local function podium(d: Draw): ({ number }, { number }, { number })
	local fronts: { number }, cores: { number }, backs: { number } = {}, {}, {}
	for seg = 1, 5 do
		local x0, x1 = podiumX[seg], podiumX[seg + 1]
		for strip = 1, 3 do
			local z0, z1 = podiumZ[strip], podiumZ[strip + 1]
			local id = d.Part(0)
			local skins: { [number]: Skin } = {}
			if strip == 1 then
				skins[2] = frontSkin(d, seg == 5)
				fronts[seg] = id
			elseif strip == 2 then
				cores[seg] = id
			else
				skins[0] = podiumSkin(d, if seg == 4 then 2 else 1, seg == 5)
				backs[seg] = id
			end
			if seg == 1 then
				skins[3] = if strip == 1 then bridgeSkin(d) else podiumSkin(d, 1, strip == 3)
			elseif seg == 5 then
				skins[1] = podiumSkin(d, 1, strip == 3)
			end
			piece(d, x0, z0, x1, z1, 0, 10, slate, skins)
			if strip == 1 and seg == 3 then
				d.Cube(116.6, 29.55, 121.4, 29.7, 0.45, 3.4, smooth, midGrey, 1)
				d.Cube(117, 29.45, 118.95, 29.55, 0.45, 3, glass, 5, 1)
				d.Cube(119.05, 29.45, 121, 29.55, 0.45, 3, glass, 5, 1)
			end
			if strip == 1 then
				d.Cube(x0 + 3, 31.6, x0 + 8.5, 34.4, 10, 10.45, glass, 3, 1)
				d.Cube(x0 + 10.5, 31.4, x0 + 13.5, 32.6, 10, 10.7, lawn, 2, 1)
				d.Cube(x0 + 10.5, 33.4, x0 + 13.5, 34.6, 10, 10.7, lawn, 7, 1)
			elseif strip == 3 and seg ~= 3 then
				unit(d, x0 + 2, 59.5, x0 + 4.4, 62, 10, 1.1)
				unit(d, x0 + 6, 59.5, x0 + 8.4, 62, 10, 1.1)
				d.Beam(x0 + 9, 10.35, 60.8, x1 - 1, 10.35, 60.8, 0.5, 0.5, smooth, galvanised, 1)
			end
		end
	end
	return fronts, cores, backs
end

local function skybridge(d: Draw, rest: number)
	d.Part(rest)
	d.Cube(64, 30, 80, 34.6, 5.6, 6.2, smooth, white, 0, pale)
	d.Cube(64, 30.05, 80, 34.55, 6.2, 8.8, glass, 4, 0, nil, true)
	d.Cube(64, 29.9, 80, 34.7, 8.8, 9.4, smooth, white, 0, white)
	d.Cube(64, 29.88, 80, 29.9, 8.8, 9.05, smooth, teal, 1)
	for x = 66, 78, 2 do
		d.Cube(x - 0.06, 29.95, x + 0.06, 30.05, 6.2, 8.8, smooth, white, 1)
		d.Cube(x - 0.06, 34.55, x + 0.06, 34.65, 6.2, 8.8, smooth, white, 1)
	end
	for _, z in { 29.97, 34.63 } do
		for k = 0, 3 do
			local x = 64 + k * 4
			local rise = if k % 2 == 0 then 1 else -1
			d.Beam(x, 7.5 - rise * 1.2, z, x + 4, 7.5 + rise * 1.2, z, 0.1, 0.1, smooth, white, 1)
		end
	end
	d.Solid(64, 30, 80, 34.6, 5.6, 9.4)
end

local function towerSkin(d: Draw, y0: number, floors: number, closing: boolean): Skin
	return function(face, plane, from, to)
		local rows: { number } = {}
		local windows: { number } = {}
		for floor = 0, floors - 1 do
			local y = y0 + floor * storey
			table.move({ y, smooth, teal, y + 1, glass, 3, y + 3.2, smooth, white }, 1, 9, #rows + 1, rows)
			table.move({ y + 1, y + 3.2 }, 1, 2, #windows + 1, windows)
		end
		table.insert(rows, y0 + floors * storey)
		wall(d, face, plane, from, to, rows)
		dress(d, face, plane, from, to, {
			Low = y0,
			High = y0 + floors * storey,
			Wide = 0.45,
			Deep = 0.42,
			Tone = white,
			Windows = windows,
			Shade = pale,
			Seed = 5,
		}, closing)
	end
end

local function bookend(d: Draw, y0: number, floors: number, stripe: number, mid: number): Skin
	return function(face, plane, from, to)
		local y1 = y0 + floors * storey
		d.Sheet(face, plane, from, stripe, y0, y1, smooth, white)
		d.Sheet(face, plane, stripe, stripe + 1, y0, y1, smooth, teal)
		d.Sheet(face, plane, stripe + 1, to, y0, y1, smooth, white)
		for floor = 0, floors - 1 do
			local y = y0 + floor * storey + 1
			local lit = roll(mid, y, plane) < 0.25
			d.Sheet(
				face,
				lift(face, plane, 0.05),
				mid - 1.4,
				mid + 1.4,
				y,
				y + 2.2,
				glass,
				if lit then 5 else 3,
				1
			)
			d.Sheet(face, lift(face, plane, 0.1), mid - 0.05, mid + 0.05, y, y + 2.2, smooth, white, 1)
			boss(d, face, plane, mid - 1.6, mid + 1.6, y + 2.2, y + 2.34, 0.4, pale, 1, pale)
			boss(d, face, plane, mid - 1.6, mid + 1.6, y - 0.12, y, 0.18, white, 1, white)
		end
	end
end

local function endwall(d: Draw, y0: number, y1: number, slot: boolean): Skin
	return function(face, plane, from, to)
		if not slot then
			d.Sheet(face, plane, from, to, y0, y1, smooth, white)
			return
		end
		d.Sheet(face, plane, from, 44.5, y0, y1, smooth, white)
		d.Sheet(face, plane, 44.5, 49.5, y0, y1, glass, 4)
		d.Sheet(face, plane, 49.5, to, y0, y1, smooth, white)
		for _, z in { 44.5, 49.5 } do
			boss(d, face, plane, z - 0.2, z + 0.2, y0, y1, 0.3, pale, 1)
		end
		for y = y0, y1 - 1, storey do
			boss(d, face, plane, 44.7, 49.3, y - 0.15, y + 0.15, 0.2, white, 1, white)
		end
	end
end

local function tower(d: Draw, cores: { number }): { number }
	local tops: { number } = {}
	for seg = 1, 5 do
		local x0, x1 = towerX[seg], towerX[seg + 1]
		local below = cores[seg]
		for tier = 1, 3 do
			local y0, y1 = towerY[tier], towerY[tier + 1]
			local floors = math.round((y1 - y0) / storey)
			below = d.Part(below)
			local skins: { [number]: Skin } = {}
			if seg == 1 then
				skins[3] = endwall(d, y0, y1, true)
				skins[0] = bookend(d, y0, floors, 89, 93)
				skins[2] = skins[0]
			elseif seg == 5 then
				skins[1] = endwall(d, y0, y1, tier < 3)
				skins[0] = bookend(d, y0, floors, 148, 145)
				skins[2] = skins[0]
			else
				local windowed = towerSkin(d, y0, floors, seg == 4)
				local blank: Skin = function(face, plane, from, to)
					d.Sheet(face, plane, from, to, y0, y1, smooth, white)
				end
				skins[2] = windowed
				skins[0] = if seg == 3 then blank else windowed
			end
			piece(d, x0, 36, x1, 58, y0, y1, if tier == 3 then slate else concrete, skins)
			if tier < 3 then
				continue
			end
			tops[seg] = below
			d.Cube(x0, 35.7, x1, 36.3, 37.5, 39.2, smooth, white, 1, white)
			d.Cube(x0, 57.7, x1, 58.3, 37.5, 39.2, smooth, white, 1, white)
			d.Cube(x0, 35.68, x1, 35.7, 38.7, 39.2, smooth, teal, 1)
			d.Cube(x0, 58.3, x1, 58.32, 38.7, 39.2, smooth, teal, 1)
			if seg == 1 then
				d.Cube(87.7, 36.3, 88.3, 57.7, 37.5, 39.2, smooth, white, 1, white)
				for k = 0, 3 do
					unit(d, 89.6, 38.5 + k * 4.6, 92, 41.3 + k * 4.6, 38, 1)
				end
			elseif seg == 5 then
				d.Cube(149.7, 36.3, 150.3, 57.7, 37.5, 39.2, smooth, white, 1, white)
				badge(d, 2, 36, 146, 32, 4.6, 0.5, 0)
				badge(d, 1, 150, 47, 32, 4.6, 0.5, 0)
				unit(d, 146.6, 37, 149, 39.6, 38, 1)
			end
		end
	end
	return tops
end

local function core(d: Draw, rest: number)
	local below = rest
	for tier, y1 in { 26, 43.4 } do
		local y0 = if tier == 1 then 10 else 26
		below = d.Part(below)
		d.Slab(113, 58, 125, 62.5, y1, smooth, charcoal)
		d.Sheet(3, 113, 58, 62.5, y0, y1, smooth, slate)
		d.Sheet(1, 125, 58, 62.5, y0, y1, smooth, slate)
		d.Sheet(0, 62.5, 113, 117.5, y0, y1, smooth, slate)
		d.Sheet(0, 62.5, 117.5, 120.5, y0, y1, glass, 4)
		d.Sheet(0, 62.5, 120.5, 125, y0, y1, smooth, slate)
		if y1 > 38 then
			d.Sheet(2, 58, 113, 125, 38, y1, smooth, slate)
		end
		for y = y0 + 2, y1 - 1, storey do
			boss(d, 0, 62.5, 117.5, 120.5, y - 0.12, y + 0.12, 0.15, white, 1, white)
			if roll(y, 3, 9) < 0.25 then
				d.Sheet(0, 62.55, 117.6, 120.4, y + 0.12, y + storey - 0.12, glass, 5, 1)
			end
		end
		d.Solid(113, 58, 125, 62.5, y0, y1)
	end
	d.Cube(112.7, 57.7, 125.3, 62.8, 43.4, 43.8, smooth, white, 0, white)
	for _, x in { 112.98, 125 } do
		for k = 0, 5 do
			d.Cube(x, 58.6, x + 0.02, 61.9, 39.6 + k * 0.5, 39.9 + k * 0.5, smooth, charcoal, 1)
		end
	end
	d.Cube(118.9, 60.1, 119.1, 60.3, 43.8, 49, smooth, galvanised, 1)
	d.Cube(118.75, 59.95, 119.25, 60.45, 49, 49.4, smooth, red, 1)
	badge(d, 0, 62.5, 115.25, 40.4, 2, 0.1, 0)
end

local function plant(d: Draw, block: number)
	d.Part(block)
	d.Cube(97, 40, 110, 54, 38, 42.6, smooth, pale)
	d.Cube(96.8, 39.8, 110.2, 54.2, 42.6, 42.9, smooth, midGrey, 0, midGrey)
	for k = 0, 4 do
		d.Cube(96.88, 42, 97, 52, 39.3 + k * 0.5, 39.6 + k * 0.5, smooth, grey, 1)
	end
	d.Cube(110, 46, 110.12, 48, 38, 40.6, smooth, charcoal, 1)
	d.Cube(103.4, 46.9, 103.6, 47.1, 42.9, 47, smooth, galvanised, 1)
	d.Cube(103.25, 46.75, 103.75, 47.25, 47, 47.4, smooth, red, 1)
	d.Drum(100, 37.6, 1.1, 1.1, 10, 38, 40.4, smooth, white, 1)
	d.Drum(103.2, 37.6, 1.1, 1.1, 10, 38, 40.4, smooth, white, 1)
	d.Beam(98, 38.25, 55.6, 109.5, 38.25, 55.6, 0.5, 0.5, smooth, galvanised, 1)
	d.Solid(96.8, 39.8, 110.2, 54.2, 38, 42.9)
end

local function sign(d: Draw, block: number)
	d.Part(block)
	d.Cube(112, 36.5, 126, 37, 39.6, 42.8, smooth, white)
	d.Cube(112, 36.48, 126, 36.5, 39.6, 39.95, smooth, teal, 1)
	for _, x in { 113.5, 119, 124.5 } do
		d.Cube(x - 0.15, 36.6, x + 0.15, 36.9, 38, 39.6, smooth, galvanised, 1)
		d.Beam(x, 42.2, 37, x, 38.1, 39.4, 0.1, 0.1, smooth, galvanised, 1)
	end
	word(d, "HOSPITAL", 2, 36.5, 119, 40.2, 2.2, 0, green)
	d.Solid(112, 36.5, 126, 37, 39.6, 42.8)
end

local function helipad(d: Draw, block: number)
	d.Part(block)
	local cx, cz, top = 134, 47, 40.2
	for k = 0, 5 do
		local angle = k * tau / 6
		local px, pz = cx + 7 * math.cos(angle), cz + 7 * math.sin(angle)
		d.Cube(px - 0.25, pz - 0.25, px + 0.25, pz + 0.25, 38, 39.6, smooth, galvanised, 1)
	end
	d.Drum(cx, cz, 11.5, 11.5, 16, 39.7, 39.8, smooth, galvanised, 0, 1, 0, galvanised)
	d.Drum(cx, cz, 10, 10, 16, 39.6, top, smooth, charcoal, 0, 1, 0, galvanised)
	for k = 0, 15 do
		local a, b = k * tau / 16, (k + 1) * tau / 16
		d.Beam(
			cx + 7.2 * math.cos(a),
			top + 0.03,
			cz + 7.2 * math.sin(a),
			cx + 7.2 * math.cos(b),
			top + 0.03,
			cz + 7.2 * math.sin(b),
			0.45,
			0.05,
			smooth,
			yellow,
			1
		)
		local px, pz = cx + 10.05 * math.cos(a), cz + 10.05 * math.sin(a)
		d.Cube(px - 0.15, pz - 0.15, px + 0.15, pz + 0.15, top - 0.2, top + 0.14, smooth, green, 1)
	end
	d.Cube(cx - 1.7, cz - 2.6, cx - 0.9, cz + 2.6, top, top + 0.05, smooth, white, 1)
	d.Cube(cx + 0.9, cz - 2.6, cx + 1.7, cz + 2.6, top, top + 0.05, smooth, white, 1)
	d.Cube(cx - 0.9, cz - 0.4, cx + 0.9, cz + 0.4, top, top + 0.05, smooth, white, 1)
	d.Beam(124.6, top - 0.15, cz, 110.5, 38.25, cz, 2.4, 0.3, smooth, concrete)
	for _, z in { cz - 1.25, cz + 1.25 } do
		d.Beam(124.4, top + 0.95, z, 110.7, 39.45, z, 0.06, 0.06, smooth, galvanised, 1)
		for k = 0, 3 do
			local x = 111 + k * 4.4
			local y = 38.4 + (x - 110.5) / 14.1 * 1.65
			d.Cube(x - 0.04, z - 0.04, x + 0.04, z + 0.04, y, y + 1.05, smooth, galvanised, 1)
		end
	end
	d.Cube(147.9, 56.5, 148.1, 56.7, 38, 44.4, smooth, galvanised, 1)
	d.Beam(148.1, 43.85, 56.6, 149, 43.8, 56.6, 0.7, 0.7, smooth, orange, 1)
	d.Beam(149, 43.8, 56.6, 149.8, 43.7, 56.6, 0.55, 0.55, smooth, white, 1)
	d.Beam(149.8, 43.7, 56.6, 150.6, 43.55, 56.6, 0.4, 0.4, smooth, orange, 1)
	for k = 0, 3 do
		local dx, dz = 10 * math.cos(k * tau / 8), 10 * math.sin(k * tau / 8)
		d.Block(cx - dx, top, cz - dz, cx + dx, top, cz + dz, 11, 0.6)
	end
	d.Block(124.6, top, cz, 110.5, 38.4, cz, 2.4, 0.4)
end

local function entrance(d: Draw, base: number)
	d.Free()
	d.Stub(104, 24.2, 132, 24.6, 0.15, stone, 2)
	d.Stub(104, 24.6, 132, 25, 0.3, stone, 2)
	d.Stub(104, 25, 134.6, 30, 0.45, stone, 2)
	for k = 0, 9 do
		local z0 = 19.6 + k * 0.54
		d.Stub(132.2, z0, 134.6, z0 + 0.54, 0.045 * (k + 1), stone, 8)
	end
	for _, x in { 132.05, 134.75 } do
		d.Beam(x, 1.05, 19.6, x, 1.5, 25, 0.06, 0.06, smooth, galvanised, 1)
		for k = 0, 3 do
			local z = 19.7 + k * 1.75
			d.Cube(
				x - 0.03,
				z - 0.03,
				x + 0.03,
				z + 0.03,
				0,
				1.08 + (z - 19.6) / 5.4 * 0.45,
				smooth,
				galvanised,
				1
			)
		end
	end
	d.Solid(104, 24.2, 132, 24.6, 0, 0.15)
	d.Solid(104, 24.6, 132, 25, 0, 0.3)
	d.Solid(104, 25, 134.6, 30, 0, 0.45)
	d.Block(133.4, 0, 19.6, 133.4, 0.45, 25, 2.4, 0.45)
	d.Part(base)
	d.Cube(108, 21.6, 130, 22, 4.7, 5.15, smooth, white, 0, white)
	d.Cube(108, 22, 108.4, 30, 4.7, 5.15, smooth, white, 0, white)
	d.Cube(129.6, 22, 130, 30, 4.7, 5.15, smooth, white, 0, white)
	d.Cube(108.4, 22, 129.6, 30, 4.85, 5, glass, 4, 0, 4)
	d.Cube(108, 21.58, 130, 21.6, 4.7, 4.85, smooth, teal, 1)
	for x = 111, 128, 2.7 do
		d.Cube(x - 0.06, 22, x + 0.06, 30, 4.78, 4.85, smooth, white, 1, white)
	end
	for _, x in { 110.5, 127.5 } do
		d.Drum(x, 21.8, 0.18, 0.18, 8, 0, 4.7, smooth, white, 1)
		d.Drum(x, 21.8, 0.28, 0.28, 8, 0, 1.05, smooth, midGrey, 1)
		d.Solid(x - 0.18, 21.62, x + 0.18, 21.98, 0, 4.7)
	end
	for _, x in { 114, 124 } do
		d.Cube(x - 0.5, 25.5, x + 0.5, 26.5, 4.78, 4.85, smooth, lamp, 1, lamp)
	end
	word(d, "REACH", 2, 21.76, 122.3, 5.15, 1, 1, teal)
	word(d, "GENERAL", 2, 21.76, 116.7, 5.15, 1, 1, teal)
	d.Solid(108, 21.6, 130, 30, 4.7, 5.15)
end

local function masts(d: Draw)
	d.Part(0)
	for index, x in { 97, 99.5, 102 } do
		d.Drum(x, 21, 0.09, 0.09, 6, 0, 11, smooth, white, 1)
		d.Drum(x, 21, 0.14, 0.14, 6, 11, 11.25, smooth, galvanised, 1)
		d.Cube(x + 0.09, 20.98, x + 2.3, 21.02, 9.3, 10.8, smooth, ({ green, white, sky })[index], 1)
		d.Solid(x - 0.1, 20.9, x + 0.1, 21.1, 0, 11)
	end
	cross(d, 2, 20.98, 100.65, 10.05, 0.9, 0, 1)
	cross(d, 0, 21.02, 100.65, 10.05, 0.9, 0, 1)
	d.Part(0)
	d.Cube(150, 19.6, 156, 20.6, 0, 6.6, smooth, white)
	d.Cube(149.9, 19.5, 156.1, 20.7, 6.6, 7, smooth, teal, 0, teal)
	d.Cube(149.95, 19.55, 156.05, 20.65, 0, 1.05, smooth, midGrey, 1)
	word(d, "HOSPITAL", 2, 19.6, 153, 1.6, 0.9, 1, teal)
	cross(d, 2, 19.6, 153, 4.4, 2.2, 0, 1)
	cross(d, 0, 20.6, 153, 4.4, 2.2, 0, 1)
	d.Solid(150, 19.6, 156, 20.6, 0, 7)
end

local function dock(d: Draw, base: number)
	d.Free()
	d.Cube(127.5, 64, 140, 67.2, 0, 1.2, smooth, concrete)
	d.Cube(127.5, 67.2, 140, 67.26, 0.9, 1.2, smooth, yellow, 1)
	for k = 0, 2 do
		local x0 = 126.3 + k * 0.4
		d.Stub(x0, 64.2, x0 + 0.4, 66.8, 0.3 * (k + 1), stone, 3)
		d.Solid(x0, 64.2, x0 + 0.4, 66.8, 0, 0.3 * (k + 1))
	end
	for _, x in { 130, 134, 138 } do
		d.Cube(x - 0.25, 67.2, x + 0.25, 67.4, 0.3, 1.1, smooth, rubber, 1)
	end
	d.Solid(127.5, 64, 140, 67.2, 0, 1.2)
	d.Part(base)
	for _, span in { { 129, 133 }, { 134.5, 138.5 } } do
		d.Cube(span[1], 64, span[2], 64.12, 1.2, 4.4, smooth, grey, 1)
		for k = 1, 5 do
			d.Cube(span[1], 64.12, span[2], 64.14, 1.2 + k * 0.53, 1.26 + k * 0.53, smooth, midGrey, 1)
		end
	end
	d.Cube(127, 64, 140.5, 69, 4.8, 5.2, smooth, midGrey, 0, midGrey)
	d.Cube(127, 69, 140.5, 69.04, 4.8, 5.2, smooth, yellow, 1)
	d.Solid(127, 64, 140.5, 69, 4.8, 5.2)
end

local function plantyard(d: Draw)
	d.Part(0)
	d.Cube(110, 69, 119, 76, 0, 3.4, smooth, grey)
	d.Cube(109.9, 68.9, 119.1, 76.1, 3.4, 3.6, smooth, midGrey, 0, midGrey)
	for x = 111, 118, 1 do
		d.Cube(x - 0.05, 68.8, x + 0.05, 68.9, 1.2, 3, smooth, midGrey, 1)
	end
	d.Drum(112, 72.5, 0.35, 0.35, 8, 3.6, 6.4, smooth, charcoal)
	d.Solid(110, 69, 119, 76, 0, 3.6)
	d.Part(0)
	d.Drum(153.2, 71.8, 2.1, 2.1, 14, 0, 1.1, smooth, concrete, 1)
	d.Drum(153.2, 71.8, 1.8, 1.8, 14, 1.1, 9.8, smooth, white)
	d.Drum(153.2, 71.8, 1.8, 1.8, 14, 9.8, 10.5, smooth, white, 1, 0.5)
	d.Drum(153.2, 71.8, 1.84, 1.84, 14, 5, 5.6, smooth, teal, 1)
	d.Drum(158.2, 71.8, 1.5, 1.5, 12, 0, 1.1, smooth, concrete, 1)
	d.Drum(158.2, 71.8, 1.2, 1.2, 12, 1.1, 7.2, smooth, white)
	d.Drum(158.2, 71.8, 1.2, 1.2, 12, 7.2, 7.7, smooth, white, 1, 0.5)
	d.Cube(149.4, 75, 157, 76.8, 0, 3.8, smooth, galvanised)
	for x = 150, 156.5, 0.9 do
		d.Cube(x - 0.05, 74.85, x + 0.05, 75, 0.4, 3.6, smooth, white, 1)
		d.Cube(x - 0.05, 76.8, x + 0.05, 76.95, 0.4, 3.6, smooth, white, 1)
	end
	d.Beam(153.2, 8.5, 70, 153.2, 8.5, 64.2, 0.25, 0.25, smooth, galvanised, 1)
	d.Solid(151.1, 69.7, 155.3, 73.9, 0, 10.5)
	d.Solid(156.7, 70.3, 159.7, 73.3, 0, 7.7)
	d.Solid(149.4, 75, 157, 76.8, 0, 3.8)
	d.Free()
	d.Fence(148.4, 66.3, 151.6, 66.3, 1.6)
	d.Fence(154.4, 66.3, 161.4, 66.3, 1.75)
	d.Fence(148.4, 77.7, 161.4, 77.7, 2.2)
	d.Fence(148.4, 66.3, 148.4, 77.7, 2.3)
	d.Fence(161.4, 66.3, 161.4, 77.7, 2.3)
	d.Cube(151.6, 66.27, 154.4, 66.33, 0.2, 2.3, smooth, galvanised, 1)
	d.Cube(152.6, 66.2, 153.4, 66.27, 1.3, 1.9, smooth, yellow, 1)
	for _, side in { { 148.35, 66.25, 161.45, 66.35 }, { 148.35, 77.65, 161.45, 77.75 } } do
		d.Solid(side[1], side[2], side[3], side[4], 0, 2.4)
	end
	d.Solid(148.35, 66.35, 148.45, 77.65, 0, 2.4)
	d.Solid(161.35, 66.35, 161.45, 77.65, 0, 2.4)
	d.Cube(147.4, 78, 147.9, 78.5, 0, 1.15, smooth, yellow, 1)
	d.Beam(147.65, 1.1, 78.25, 146.3, 7.6, 78.25, 0.12, 0.12, smooth, white, 1)
	d.Solid(147.4, 78, 147.9, 78.5, 0, 1.15)
end

local function furniture(d: Draw)
	for x = 75, 162, 3 do
		if x < 149 or x > 157 then
			d.Prop("Bollard", x, 17.9, 0)
		end
	end
	for _, x in { 76.5, 87 } do
		d.Prop("TreeYoung", x, 19.5, 0)
	end
	for _, x in { 138, 144 } do
		d.Prop("TreeYoung", x, 21, 0)
	end
	for _, x in { 82, 88.5, 138.5, 145 } do
		d.Prop("Bench", x, 27.6, 2)
	end
	d.Prop("Planter", 101.6, 25.6, 0)
	d.Prop("Planter", 135.4, 25.6, 0)
	d.Prop("Bin", 92.5, 27.8, 0)
	d.Prop("Bin", 149.5, 27.8, 0)
	d.Prop("BikeRack", 66, 19.5, 0)
	d.Prop("BikeRack", 66, 22.5, 0)
	for _, z in { 23, 32 } do
		d.Prop("TreeYoung", 18.2, z, 0)
	end
	for _, z in { 34, 44, 54 } do
		d.Prop("TreeYoung", 159.5, z, 0)
	end
	d.Prop("Bench", 30.6, 43.25, 0)
	d.Prop("Bench", 33.6, 43.25, 0)
	d.Prop("Bench", 79.2, 38, 3)
	d.Prop("Bench", 79.2, 43, 3)
	d.Prop("Lantern", 70, 38, 0)
	d.Prop("Lantern", 70, 46, 0)
	for _, x in { 20, 28, 50, 58 } do
		d.Prop("TreeYoung", x, 63.5, 0)
	end
	for _, x in { 22, 31, 46, 55 } do
		d.Prop("Bench", x, 67.6, 0)
	end
	for _, x in { 20, 28, 50, 58 } do
		d.Prop("TreeYoung", x, 73.5, 0)
	end
	d.Prop("Lantern", 36.6, 66.4, 0)
	d.Prop("Lantern", 43.4, 72.6, 0)
	d.Prop("WheelieBins", 107, 65, 1)
	d.Prop("Dumpster", 107, 69, 1)
end

function Hospital.Build(draw: Draw)
	grounds(draw)
	markings(draw)
	fountain(draw)
	local wings = emergency(draw)
	canopy(draw, wings)
	local fronts, cores, backs = podium(draw)
	skybridge(draw, fronts[1])
	local tops = tower(draw, cores)
	core(draw, backs[3])
	plant(draw, tops[2])
	sign(draw, tops[3])
	helipad(draw, tops[4])
	entrance(draw, fronts[3])
	masts(draw)
	dock(draw, backs[4])
	plantyard(draw)
	draw.Free()
	furniture(draw)
end

return table.freeze(Hospital)
