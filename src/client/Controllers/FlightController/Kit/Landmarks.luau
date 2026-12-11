--!strict

local Hospital = require("./Hospital")
local Hull = require("./Hull")

local Landmarks = { Stride = 17, Vehicle = 1, Walkway = 2 }

export type Prop = { Name: string, X: number, Z: number, Facing: number }
export type Shape = {
	Flats: { number },
	Holes: { number },
	Quads: { number },
	Solids: { number },
	Drives: { number },
	Rests: { number },
	Props: { Prop },
	Cells: { [number]: { number } },
}
type Arc = {
	A: number,
	B: number,
	Stand: number,
	Upper: number,
	Block: number,
	Tunnel: boolean,
	Aisle: boolean,
}

local asphalt, paint, walk, stone, lawn, smooth, glass = 1, 2, 3, 4, 5, 6, 7
local sea, bed = -12, -49
local tau = 2 * math.pi
local teal, steelBlue, rust, navy, moss, orange, grey, offWhite, red, black, yellow =
	1, 3, 7, 8, 9, 10, 11, 12, 13, 14, 15
local galvanised, concrete, darkBrick, redBrick, seat, white, charcoal, midGrey, slate, lamp =
	16, 17, 18, 19, 21, 22, 23, 24, 25, 26
local maroon, sky, forest, cream, rubber, verdigris = 27, 29, 30, 31, 32, 6

local function blank(): Shape
	return { Flats = {}, Holes = {}, Quads = {}, Solids = {}, Drives = {}, Rests = {}, Props = {}, Cells = {} }
end

local current: Shape = blank()
local level = 0
local piece = 0
local cache: { [number]: Shape } = {}
local tints: { [number]: { [number]: number } } = {}

local record: Hull.Sink = function(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
	table.move(
		{ ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, normal, layer, tone, level, piece },
		1,
		17,
		#current.Quads + 1,
		current.Quads
	)
end

local function roll(a: number, b: number, c: number): number
	local value = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
	return value - math.floor(value)
end

local function part(rest: number): number
	table.insert(current.Rests, rest)
	piece = #current.Rests
	return piece
end

local function free()
	piece = 0
end

local function coat(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	layer: number,
	tone: number,
	detail: number?
)
	table.move({ x0, z0, x1, z1, layer, tone, detail or 0 }, 1, 7, #current.Flats + 1, current.Flats)
end

local function frame(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	width: number,
	layer: number,
	tone: number,
	detail: number?
)
	coat(x0, z0, x1, z0 + width, layer, tone, detail)
	coat(x0, z1 - width, x1, z1, layer, tone, detail)
	coat(x0, z0 + width, x0 + width, z1 - width, layer, tone, detail)
	coat(x1 - width, z0 + width, x1, z1 - width, layer, tone, detail)
end

local function block(
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	width: number,
	thick: number
)
	table.move({ ax, ay, az, bx, by, bz, width, thick, piece }, 1, 9, #current.Solids + 1, current.Solids)
end

local function solid(x0: number, z0: number, x1: number, z1: number, low: number, high: number)
	local x = (x0 + x1) / 2
	block(x, high, z0, x, high, z1, x1 - x0, high - low)
end

local function drive(x0: number, z0: number, x1: number, z1: number, kind: number)
	table.move({ x0, z0, x1, z1, kind }, 1, 5, #current.Drives + 1, current.Drives)
end

local function prop(name: string, x: number, z: number, facing: number)
	table.insert(current.Props, { Name = name, X = x, Z = z, Facing = facing })
end

local function cube(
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
)
	level = detail or 0
	local points =
		{ x0, y0, z0, x1, y0, z0, x1, y0, z1, x0, y0, z1, x0, y1, z0, x1, y1, z0, x1, y1, z1, x0, y1, z1 }
	local faces = { { 1, 2, 6, 5 }, { 2, 3, 7, 6 }, { 3, 4, 8, 7 }, { 4, 1, 5, 8 } }
	if not open then
		table.insert(faces, { 5, 6, 7, 8 })
	end
	Hull.Solid(record, points, faces, layer, tone)
	if under then
		Hull.Polygon(
			record,
			points,
			{ 1, 2, 3, 4 },
			(x0 + x1) / 2,
			(y0 + y1) / 2,
			(z0 + z1) / 2,
			layer,
			under
		)
	end
end

local function sheet(
	face: number,
	plane: number,
	a0: number,
	a1: number,
	y0: number,
	y1: number,
	layer: number,
	tone: number,
	detail: number?
)
	level = detail or 0
	local y = (y0 + y1) / 2
	if face % 2 == 0 then
		local inside = plane + (if face == 0 then -1 else 1)
		local points = { a0, y0, plane, a1, y0, plane, a1, y1, plane, a0, y1, plane }
		Hull.Polygon(record, points, { 1, 2, 3, 4 }, (a0 + a1) / 2, y, inside, layer, tone)
	else
		local inside = plane + (if face == 1 then -1 else 1)
		local points = { plane, y0, a0, plane, y0, a1, plane, y1, a1, plane, y1, a0 }
		Hull.Polygon(record, points, { 1, 2, 3, 4 }, inside, y, (a0 + a1) / 2, layer, tone)
	end
end

local function slab(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y: number,
	layer: number,
	tone: number,
	detail: number?,
	down: boolean?
)
	level = detail or 0
	local points = { x0, y, z0, x1, y, z0, x1, y, z1, x0, y, z1 }
	local inside = if down then y + 1 else y - 1
	Hull.Polygon(record, points, { 1, 2, 3, 4 }, (x0 + x1) / 2, inside, (z0 + z1) / 2, layer, tone)
end

local function stub(x0: number, z0: number, x1: number, z1: number, high: number, layer: number, tone: number)
	table.move({ x0, z0, x1, z1 }, 1, 4, #current.Holes + 1, current.Holes)
	cube(x0, z0, x1, z1, 0, high, layer, tone, 1)
end

local function wedge(
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	low: number,
	y0: number,
	y1: number,
	layer: number,
	tone: number,
	detail: number?
)
	level = detail or 0
	local points =
		{ x0, low, z0, x1, low, z0, x1, low, z1, x0, low, z1, x0, y0, z0, x1, y0, z0, x1, y1, z1, x0, y1, z1 }
	Hull.Solid(
		record,
		points,
		{ { 1, 2, 6, 5 }, { 2, 3, 7, 6 }, { 3, 4, 8, 7 }, { 4, 1, 5, 8 }, { 5, 6, 7, 8 } },
		layer,
		tone
	)
end

local function drum(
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
)
	level = detail or 0
	local scale, start = taper or 1, phase or 0
	local points: { number } = {}
	for ring = 0, 1 do
		local size = if ring == 0 then 1 else scale
		for step = 0, sides - 1 do
			local angle = start + step * tau / sides
			table.move({
				cx + rx * size * math.cos(angle),
				if ring == 0 then y0 else y1,
				cz + rz * size * math.sin(angle),
			}, 1, 3, #points + 1, points)
		end
	end
	local faces: { { number } } = {}
	local top: { number } = {}
	for step = 1, sides do
		table.insert(faces, { step, step % sides + 1, sides + step % sides + 1, sides + step })
		top[step] = sides + step
	end
	table.insert(faces, top)
	Hull.Solid(record, points, faces, layer, tone)
	if under then
		local bottom: { number } = {}
		for step = 1, sides do
			bottom[step] = step
		end
		Hull.Polygon(record, points, bottom, cx, (y0 + y1) / 2, cz, layer, under)
	end
end

local function extrude(
	along: string,
	profile: { number },
	from: number,
	to: number,
	layer: number,
	tone: number,
	detail: number?
)
	level = detail or 0
	local count = #profile // 2
	local points: { number } = {}
	for _, at in { from, to } do
		for k = 1, count do
			local u, y = profile[2 * k - 1], profile[2 * k]
			table.move(if along == "x" then { at, y, u } else { u, y, at }, 1, 3, #points + 1, points)
		end
	end
	local faces: { { number } } = {}
	local near, far = {}, {}
	for k = 1, count do
		table.insert(faces, { k, k % count + 1, count + k % count + 1, count + k })
		near[k], far[k] = k, count + k
	end
	table.insert(faces, near)
	table.insert(faces, far)
	Hull.Solid(record, points, faces, layer, tone)
end

local function beam(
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
)
	level = detail or 0
	Hull.Beam(record, x0, y0, z0, x1, y1, z1, wide, deep, layer, tone, true)
end

local function fence(x0: number, z0: number, x1: number, z1: number, pitch: number)
	local saved = piece
	piece = 0
	local length = math.max(x1 - x0, z1 - z0)
	local along = x1 - x0 > z1 - z0
	local posts = math.max(1, math.round(length / pitch))
	for k = 0, posts do
		local t = k / posts
		local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
		cube(x - 0.06, z - 0.06, x + 0.06, z + 0.06, 0, 2.4, smooth, galvanised, 1)
	end
	for _, y in { 1.1, 2.25 } do
		if along then
			cube(x0, z0 - 0.03, x1, z0 + 0.03, y, y + 0.1, smooth, galvanised, 1, galvanised)
		else
			cube(x0 - 0.03, z0, x0 + 0.03, z1, y, y + 0.1, smooth, galvanised, 1, galvanised)
		end
	end
	piece = saved
end

local function booth(x0: number, z0: number, x1: number, z1: number, facing: number, tone: number)
	cube(x0, z0, x1, z1, 0, 2.6, smooth, tone)
	cube(x0 - 0.3, z0 - 0.3, x1 + 0.3, z1 + 0.3, 2.6, 2.9, smooth, charcoal, 0, charcoal)
	local sx, sz = math.round(math.cos(facing * math.pi / 2)), math.round(math.sin(facing * math.pi / 2))
	if sx ~= 0 then
		local x = if sx > 0 then x1 else x0 - 0.06
		cube(x, z0 + 0.25, x + 0.06, z1 - 0.25, 1, 2.1, glass, 2, 1)
	else
		local z = if sz > 0 then z1 else z0 - 0.06
		cube(x0 + 0.25, z, x1 - 0.25, z + 0.06, 1, 2.1, glass, 2, 1)
	end
	solid(x0, z0, x1, z1, 0, 2.9)
end

local builders: { () -> () } = {}

local function bowl(cx: number, cz: number, rx: number, rz: number)
	local roof = 4.5
	local share = tau / 24
	local function curve(value: number): number
		return math.sign(value) * math.sqrt(math.abs(value))
	end
	local function spot(angle: number, d: number): (number, number)
		return cx + (rx + d) * curve(math.cos(angle)), cz + (rz + d) * curve(math.sin(angle))
	end
	local function chord(arc: Arc, d: number): (number, number, number)
		local ax, az = spot(arc.A, d)
		local bx, bz = spot(arc.B, d)
		return (ax + bx) / 2, (az + bz) / 2, math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
	end
	local seats = (share - 0.035) / 2
	local fine: { Arc } = {}
	local coarse: { Arc } = {}
	local function add(list: { Arc }, a: number, b: number, stand: number, bay: number, kind: number)
		table.insert(list, {
			A = a,
			B = b,
			Stand = stand,
			Upper = stand + 1,
			Block = bay,
			Tunnel = kind == 1,
			Aisle = kind == 2,
		})
	end
	local function tier(): number
		local lower = part(0)
		part(lower)
		return lower
	end
	for bay = 0, 23 do
		local start = (bay - 0.5) * share
		if bay % 6 == 0 then
			local theta = bay * share
			local delta = math.asin((4 / (if bay % 12 == 0 then rz else rx)) ^ 2)
			local first, middle, last = tier(), tier(), tier()
			add(coarse, start, theta - delta, first, bay, 0)
			add(coarse, theta - delta, theta + delta, middle, bay, 1)
			add(coarse, theta + delta, start + share, last, bay, 0)
			add(fine, start, theta - delta, first, bay, 0)
			add(fine, theta - delta, theta + delta, middle, bay, 1)
			add(fine, theta + delta, start + 2 * seats, last, bay, 0)
			add(fine, start + 2 * seats, start + share, last, bay, 2)
		else
			local lower = tier()
			add(coarse, start, start + share, lower, bay, 0)
			add(fine, start, start + seats, lower, bay, 0)
			add(fine, start + seats, start + 2 * seats, lower, bay, 0)
			add(fine, start + 2 * seats, start + share, lower, bay, 2)
		end
	end
	local roofs: { [number]: number } = {}
	for _, arc in coarse do
		if roofs[arc.Block] == nil then
			roofs[arc.Block] = part(arc.Upper)
		end
	end
	local function ring(
		list: { Arc },
		d0: number,
		d1: number,
		y0: number,
		y1: number,
		rise: number?,
		tread: number?,
		aisle: number?,
		detail: number,
		open: boolean?
	)
		level = detail
		for _, arc in list do
			if open and arc.Tunnel then
				continue
			end
			piece = if d0 >= 14.5 then arc.Upper else arc.Stand
			local a, b = arc.A, arc.B
			local ax0, az0 = spot(a, d0)
			local bx0, bz0 = spot(b, d0)
			local ax1, az1 = spot(a, d1)
			local bx1, bz1 = spot(b, d1)
			local points =
				{ ax0, y0, az0, bx0, y0, bz0, bx0, y1, bz0, ax0, y1, az0, ax1, y1, az1, bx1, y1, bz1 }
			if rise then
				local ix, iz = spot((a + b) / 2, d0 + 1)
				Hull.Polygon(record, points, { 1, 2, 3, 4 }, ix, (y0 + y1) / 2, iz, smooth, rise)
			end
			if tread then
				local ix, iz = spot((a + b) / 2, (d0 + d1) / 2)
				local tone = if aisle and arc.Aisle then aisle else tread
				Hull.Polygon(record, points, { 4, 3, 6, 5 }, ix, y1 - 1, iz, smooth, tone)
			end
		end
	end
	local function slope(d0: number, d1: number, y0: number, y1: number, tone: number, open: boolean)
		level = 2
		for _, arc in coarse do
			if open and arc.Tunnel then
				continue
			end
			piece = if d0 >= 14.5 then arc.Upper else arc.Stand
			local a, b = arc.A, arc.B
			local ax0, az0 = spot(a, d0)
			local bx0, bz0 = spot(b, d0)
			local ax1, az1 = spot(a, d1)
			local bx1, bz1 = spot(b, d1)
			local ix, iz = spot((a + b) / 2, (d0 + d1) / 2)
			local points = { ax0, y0, az0, bx0, y0, bz0, bx1, y1, bz1, ax1, y1, az1 }
			Hull.Polygon(record, points, { 1, 2, 3, 4 }, ix, (y0 + y1) / 2 - 1, iz, smooth, tone)
		end
	end
	local function facade(list: { Arc }, d: number, bands: { { number } }, detail: number)
		level = detail
		for _, arc in list do
			piece = arc.Upper
			local ax, az = spot(arc.A, d)
			local bx, bz = spot(arc.B, d)
			local ix, iz = spot((arc.A + arc.B) / 2, d - 2)
			for _, band in bands do
				local low = if arc.Tunnel then math.max(band[1], roof) else band[1]
				if band[2] > low then
					local points = { ax, low, az, bx, low, bz, bx, band[2], bz, ax, band[2], az }
					Hull.Polygon(
						record,
						points,
						{ 1, 2, 3, 4 },
						ix,
						(low + band[2]) / 2,
						iz,
						band[3],
						band[4]
					)
				end
			end
		end
	end
	local function canopy(list: { Arc }, d0: number, d1: number, y0: number, y1: number, detail: number)
		level = detail
		for _, arc in list do
			piece = roofs[arc.Block]
			local ax0, az0 = spot(arc.A, d0)
			local bx0, bz0 = spot(arc.B, d0)
			local ax1, az1 = spot(arc.A, d1)
			local bx1, bz1 = spot(arc.B, d1)
			local points = {
				ax0,
				y0,
				az0,
				bx0,
				y0,
				bz0,
				bx1,
				y0,
				bz1,
				ax1,
				y0,
				az1,
				ax0,
				y1,
				az0,
				bx0,
				y1,
				bz0,
				bx1,
				y1,
				bz1,
				ax1,
				y1,
				az1,
			}
			local ix, iz = spot((arc.A + arc.B) / 2, (d0 + d1) / 2)
			local iy = (y0 + y1) / 2
			Hull.Polygon(record, points, { 5, 6, 7, 8 }, ix, iy, iz, smooth, white)
			Hull.Polygon(record, points, { 1, 2, 3, 4 }, ix, iy, iz, smooth, midGrey)
			Hull.Polygon(
				record,
				points,
				{ 1, 2, 6, 5 },
				ix,
				iy,
				iz,
				smooth,
				if detail == 1 then lamp else white
			)
			Hull.Polygon(record, points, { 4, 3, 7, 8 }, ix, iy, iz, smooth, white)
		end
	end
	local function side(angle: number, inside: number, d0: number, d1: number, low: number, high: number)
		local ax, az = spot(angle, d0)
		local bx, bz = spot(angle, d1)
		local ix, iz = spot(inside, (d0 + d1) / 2)
		local points = { ax, low, az, bx, low, bz, bx, high, bz, ax, high, az }
		Hull.Polygon(record, points, { 1, 2, 3, 4 }, ix, (low + high) / 2, iz, smooth, concrete)
	end
	local function cross(arc: Arc, d: number, low: number, high: number, toward: number, tone: number)
		local ax, az = spot(arc.A, d)
		local bx, bz = spot(arc.B, d)
		local ix, iz = spot((arc.A + arc.B) / 2, d + toward)
		local points = { ax, low, az, bx, low, bz, bx, high, bz, ax, high, az }
		Hull.Polygon(record, points, { 1, 2, 3, 4 }, ix, (low + high) / 2, iz, smooth, tone)
	end
	local function lid(arc: Arc, d0: number, d1: number, y: number)
		local ax0, az0 = spot(arc.A, d0)
		local bx0, bz0 = spot(arc.B, d0)
		local ax1, az1 = spot(arc.A, d1)
		local bx1, bz1 = spot(arc.B, d1)
		local ix, iz = spot((arc.A + arc.B) / 2, (d0 + d1) / 2)
		local points = { ax0, y, az0, bx0, y, bz0, bx1, y, bz1, ax1, y, az1 }
		Hull.Polygon(record, points, { 1, 2, 3, 4 }, ix, y + 1, iz, smooth, midGrey)
	end
	local function tunnel(arc: Arc)
		piece = arc.Upper
		local a, b = arc.A, arc.B
		level = 1
		local steps = { { 0, 0.5, 1.6 } }
		for k = 0, 4 do
			table.insert(steps, { 0.5 + k * 1.45, 1.95 + k * 1.45, 2.28 + k * 0.68 })
		end
		table.insert(steps, { 7.75, 26.8, roof })
		for _, step in steps do
			side(a, a - 0.03, step[1], step[2], 0, step[3])
			side(b, b + 0.03, step[1], step[2], 0, step[3])
		end
		cross(arc, 7.75, roof, 5, -1, concrete)
		lid(arc, 7.75, 26.8, roof)
		level = 2
		for _, angle in { a, b } do
			local inside = angle + (if angle == a then -0.03 else 0.03)
			side(angle, inside, 1.2, 1.7, 0, 1.6)
			local ax, az = spot(angle, 1.7)
			local bx, bz = spot(angle, 12.1)
			local ix, iz = spot(inside, 7)
			Hull.Polygon(
				record,
				{ ax, 0, az, bx, 0, bz, bx, 6.5, bz, ax, 1.6, az },
				{ 1, 2, 3, 4 },
				ix,
				2,
				iz,
				smooth,
				concrete
			)
			side(angle, inside, 12.1, 26.8, 0, roof)
		end
		cross(arc, 12.1, roof, 7.04, -1, concrete)
		lid(arc, 12.1, 26.8, roof)
	end

	ring(fine, 0, 0.5, 0, 1.6, white, white, nil, 1, true)
	for k = 0, 7 do
		ring(
			fine,
			0.5 + k * 1.45,
			1.95 + k * 1.45,
			1.6 + k * 0.68,
			2.28 + k * 0.68,
			charcoal,
			seat,
			grey,
			1,
			k <= 4
		)
	end
	ring(fine, 12.1, 14.6, 7.04, 7.04, nil, midGrey, nil, 1)
	ring(fine, 14.6, 16, 7.04, 9.46, charcoal, seat, grey, 1)
	for k = 1, 7 do
		ring(fine, 14.6 + k * 1.4, 16 + k * 1.4, 8.6 + k * 0.86, 9.46 + k * 0.86, charcoal, seat, grey, 1)
	end
	ring(fine, 25.8, 26.8, 15.48, 16.6, charcoal, concrete, nil, 1)
	facade(
		fine,
		26.8,
		{ { 0, 4.5, glass, 2 }, { 4.5, 12, smooth, concrete }, { 12, 16.6, smooth, slate } },
		1
	)
	canopy(fine, 7, 28.6, 21.6, 22.6, 1)

	ring(coarse, 1.2, 1.7, 0, 1.6, white, white, nil, 2, true)
	slope(1.7, 12.1, 1.6, 6.5, seat, true)
	ring(coarse, 12.1, 12.1, 6.5, 7.04, charcoal, nil, nil, 2, true)
	ring(coarse, 12.1, 15.2, 7.04, 7.04, nil, midGrey, nil, 2)
	ring(coarse, 15.2, 15.2, 7.04, 8.6, charcoal, nil, nil, 2)
	slope(15.2, 26.4, 8.6, 15.48, seat, false)
	ring(coarse, 26.4, 26.8, 15.48, 16.6, charcoal, concrete, nil, 2)
	facade(coarse, 26.8, { { 0, 16.6, smooth, concrete } }, 2)
	canopy(coarse, 7.8, 28.6, 21.6, 22.6, 2)

	for _, arc in coarse do
		if arc.Tunnel then
			tunnel(arc)
		end
		piece = arc.Stand
		local mx, mz, wide = chord(arc, 12.1)
		if arc.Tunnel then
			local lx, lz = chord(arc, 7.75)
			block(lx, 5, lz, mx, 7.04, mz, wide + 1, 0.5)
		else
			local lx, lz = chord(arc, 0)
			block(lx, 1.7, lz, mx, 7.04, mz, wide + 1, 4)
		end
		local cx2, cz2, room = chord(arc, 14.6)
		block(mx, 7.04, mz, cx2, 7.04, cz2, room + 1, 2)
		piece = arc.Upper
		if arc.Tunnel then
			for _, angle in { arc.A, arc.B } do
				local ax, az = spot(angle, 0)
				local bx, bz = spot(angle, 26.8)
				block(ax, 5, az, bx, 5, bz, 0.4, 5)
			end
		end
		local ux, uz, span = chord(arc, 26.3)
		block(cx2, 9.3, cz2, ux, 16.6, uz, span + 1, 3)
		local ax, az = spot(arc.A, 26.55)
		local bx, bz = spot(arc.B, 26.55)
		block(ax, 16.6, az, bx, 16.6, bz, 0.5, if arc.Tunnel then 16.6 - roof else 16.6)
		piece = roofs[arc.Block]
		local px, pz = chord(arc, 7)
		local qx, qz, reach = chord(arc, 28.6)
		block(px, 22.6, pz, qx, 22.6, qz, reach + 1, 1)
	end

	for _, arc in fine do
		if arc.Aisle or arc.A ~= (arc.Block - 0.5) * share then
			continue
		end
		piece = roofs[arc.Block]
		local px, pz = spot(arc.A, 26.3)
		cube(px - 0.45, pz - 0.45, px + 0.45, pz + 0.45, 16.6, 21.6, smooth, white, 1)
		local qx, qz = spot(arc.A, 8.5)
		beam(px, 21, pz, qx, 21, qz, 0.5, 1, smooth, white, 1)
	end
	for _, sign in { -1, 1 } do
		part(roofs[if sign > 0 then 0 else 12])
		local x0 = cx + sign * 50.4
		local lo, hi = math.min(x0, x0 + sign * 1.2), math.max(x0, x0 + sign * 1.2)
		cube(lo, cz - 8, hi, cz + 8, 14.4, 21.2, smooth, charcoal, 0, charcoal)
		local face = if sign > 0 then lo else hi
		cube(
			math.min(face, face - sign * 0.08),
			cz - 7.4,
			math.max(face, face - sign * 0.08),
			cz + 7.4,
			15,
			20.6,
			smooth,
			black,
			1
		)
		for _, z in { cz - 6, cz + 6 } do
			cube(lo + 0.4, z - 0.2, hi - 0.4, z + 0.2, 21.2, 21.6, smooth, charcoal, 1)
		end
	end
	for _, arc in coarse do
		if not arc.Tunnel then
			continue
		end
		piece = arc.Upper
		local theta = arc.Block * share
		local ox, oz = math.round(math.cos(theta)), math.round(math.sin(theta))
		local gx, gz = spot(theta, 26.8)
		local px, pz = gx + ox * 2, gz + oz * 2
		local wx, wz = if ox ~= 0 then 4 else 18, if ox ~= 0 then 18 else 4
		cube(px - wx / 2, pz - wz / 2, px + wx / 2, pz + wz / 2, 4.6, 5.3, smooth, white, 0, midGrey)
		cube(px - wx / 2, pz - wz / 2, px + wx / 2, pz + wz / 2, 5.3, 6.1, smooth, navy, 1)
		if arc.Block ~= 6 then
			local tx, tz = spot(theta, 24)
			local lx, lz = spot(arc.A, 24)
			local rx2, rz2 = spot(arc.B, 24)
			local span = math.max(math.abs(lx - rx2), math.abs(lz - rz2))
			for k = 1, math.floor(span / 1.3) - 1 do
				local t = k / math.floor(span / 1.3) - 0.5
				local sx, sz = tx + math.abs(oz) * t * span, tz + math.abs(ox) * t * span
				cube(sx - 0.18, sz - 0.18, sx + 0.18, sz + 0.18, 0, 1.05, smooth, galvanised, 1)
			end
		end
	end
end

local function arena()
	local cx, cz = 101.5, 92.5
	free()
	coat(0, 0, 192, 192, walk, 6)
	coat(cx - 74, cz - 61, cx + 74, cz + 61, walk, 4)
	for k = 0, 10 do
		coat(31 + k * 14, 18, 31.8 + k * 14, 34, stone, 2, 1)
		coat(31 + k * 14, 151, 31.8 + k * 14, 167, stone, 2, 1)
	end
	coat(cx - 42, cz - 29, cx + 42, cz + 29, lawn, 2)
	for k = 0, 9 do
		coat(cx - 40 + k * 8, cz - 26, cx - 32 + k * 8, cz + 26, lawn, if k % 2 == 0 then 7 else 8)
	end
	frame(cx - 40, cz - 26, cx + 40, cz + 26, 0.2, paint, 1)
	coat(cx - 0.1, cz - 25.8, cx + 0.1, cz + 25.8, paint, 1)
	coat(cx - 4.5, cz + 29, cx + 4.5, 168, asphalt, 7)
	coat(cx - 0.1, cz + 31, cx + 0.1, 166, paint, 2, 1)
	for _, sign in { -1, 1 } do
		local goal = cx + sign * 40
		local box, area = goal - sign * 13, goal - sign * 4.5
		frame(math.min(goal, box), cz - 16, math.max(goal, box), cz + 16, 0.2, paint, 1, 1)
		frame(math.min(goal, area), cz - 7, math.max(goal, area), cz + 7, 0.2, paint, 1, 1)
		local mark = goal - sign * 9
		coat(mark - 0.2, cz - 0.2, mark + 0.2, cz + 0.2, paint, 1, 1)
		local lo, hi = math.min(goal, goal + sign * 0.12), math.max(goal, goal + sign * 0.12)
		cube(lo, cz - 3.78, hi, cz - 3.66, 0, 2.44, smooth, white, 1)
		cube(lo, cz + 3.66, hi, cz + 3.78, 0, 2.44, smooth, white, 1)
		cube(lo, cz - 3.66, hi, cz + 3.66, 2.32, 2.44, smooth, white, 1, white)
		local back = goal + sign * 1.9
		for _, z in { cz - 3.72, cz + 3.72 } do
			beam(goal + sign * 0.06, 2.4, z, back, 1.62, z, 0.06, 0.06, smooth, white, 1)
			cube(back - 0.04, z - 0.04, back + 0.04, z + 0.04, 0, 1.62, smooth, white, 1)
		end
		cube(back - 0.04, cz - 3.68, back + 0.04, cz + 3.68, 1.54, 1.62, smooth, white, 1, white)
	end
	for step = 0, 23 do
		local angle = step * tau / 24
		local px, pz = cx + 7.5 * math.cos(angle), cz + 7.5 * math.sin(angle)
		coat(px - 0.2, pz - 0.2, px + 0.2, pz + 0.2, paint, 1, 1)
	end
	coat(cx - 0.3, cz - 0.3, cx + 0.3, cz + 0.3, paint, 1, 1)
	for _, x in { cx - 13, cx + 10 } do
		booth(x, 24.5, x + 3, 28, 3, cream)
	end
	for _, z in { 66, 72.5 } do
		booth(176, z, 179.5, z + 3, 2, cream)
	end
	free()
	for _, x in { cx - 3.5, cx + 3.5 } do
		cube(x - 0.05, 29.5, x + 0.05, 35.4, 1.02, 1.1, smooth, galvanised, 1, galvanised)
		for _, z in { 29.5, 32.5, 35.4 } do
			cube(x - 0.05, z - 0.05, x + 0.05, z + 0.05, 0, 1.02, smooth, galvanised, 1)
		end
	end
	cube(cx + 7, 152, cx + 9.5, 154.5, 0, 2.6, smooth, offWhite)
	cube(cx + 6.8, 151.8, cx + 9.7, 154.7, 2.6, 2.85, smooth, charcoal, 1, charcoal)
	cube(cx + 6.4, 152.9, cx + 6.7, 153.6, 0, 1.1, smooth, yellow, 1)
	beam(cx + 6.55, 1.05, 153.25, cx - 4.3, 1.05, 153.25, 0.12, 0.12, smooth, white, 1)
	solid(cx + 7, 152, cx + 9.5, 154.5, 0, 2.85)
	drive(cx - 4.5, 160, cx + 4.5, 180, Landmarks.Vehicle)
	for k = 0, 8 do
		local x = 36 + k * 16
		if k ~= 4 then
			prop("TreePlane", x, 25, 0)
			prop("TreePlane", x, 160, 0)
		end
		if k < 8 then
			prop("Lamp", x + 8, 21, 0)
			if math.abs(x + 8 - cx) > 9 then
				prop("Lamp", x + 8, 164, 2)
				prop(if k % 2 == 0 then "Bench" else "Bin", x + 8, 155, 0)
			end
			if math.abs(x + 8 - cx) > 6 then
				prop(if k % 2 == 0 then "Bench" else "Bin", x + 8, 30, 2)
			end
		end
	end
	for k = 0, 14 do
		prop("Bollard", 70 + k * 4, 18.6, 0)
	end
	for k = 0, 4 do
		prop("Bollard", cx - 6.5, 156 + k * 2.6, 0)
		prop("Bollard", cx + 6.5, 156 + k * 2.6, 0)
	end
	prop("SubwayStair", 44, 26, 2)
	prop("FoodCart", 62, 31, 0)
	prop("FoodCart", 140, 153, 2)
	prop("BikeDock", 128, 31, 0)
	prop("NewsBox", 132, 20, 0)
	prop("BikeDock", 184, 40, 1)
	prop("Bench", 186, 60, 1)
end

builders[1] = function()
	bowl(101.5, 92.5, 43, 30)
	arena()
end

local function crane(zc: number)
	local body = part(0)
	for _, x in { 51.75, 73.75 } do
		cube(x - 1.15, zc - 10.5, x + 1.15, zc + 10.5, 1.2, 2.8, smooth, red, 0, red)
		for _, z in { zc - 8.5, zc + 8.5 } do
			cube(x - 0.95, z - 1.9, x + 0.95, z + 1.9, 0, 1.2, smooth, rubber, 1)
			cube(x - 0.75, z - 0.75, x + 0.75, z + 0.75, 2.8, 36, smooth, red)
		end
		cube(x - 0.6, zc - 7.75, x + 0.6, zc + 7.75, 18.6, 20, smooth, red, 1, red)
		cube(x - 0.85, zc - 7.6, x + 0.85, zc + 7.6, 36.4, 37.8, smooth, red, 1, red)
		solid(x - 1.15, zc - 10.5, x + 1.15, zc - 6.5, 0, 36)
		solid(x - 1.15, zc + 6.5, x + 1.15, zc + 10.5, 0, 36)
	end
	beam(73.69, 4, zc - 7.6, 73.69, 32, zc + 7.6, 0.5, 0.7, smooth, red, 1)
	beam(73.81, 4, zc + 7.6, 73.81, 32, zc - 7.6, 0.5, 0.7, smooth, red, 1)
	for _, z in { zc - 8.5, zc + 8.5 } do
		cube(50.4, z - 0.9, 75.1, z + 0.9, 36, 38.2, smooth, red, 0, red)
	end
	part(body)
	for _, side in { -1, 1 } do
		local z0, z1 = zc + side * 8.5, zc + side * 3.6
		beam(51.75, 38.2, z0, 58, 63.4, z1, 1, 1, smooth, red)
		beam(73.75, 38.2, z0, 58.6, 63.4, z1, 1, 1, smooth, red)
		local z = zc + side * 3.5
		cube(4, z - 0.7, 79, z + 0.7, 40, 43, smooth, red, 0, red)
		beam(58.3, 64, z, 6, 43, z, 0.4, 0.4, smooth, red, 1)
		beam(58.3, 64, z, 28, 43, z, 0.4, 0.4, smooth, red, 1)
		beam(58.3, 64, z, 77, 43, z, 0.5, 0.5, smooth, red, 1)
	end
	cube(57.2, zc - 4.6, 59.4, zc + 4.6, 63, 65, smooth, red, 0, red)
	for k = 0, 7 do
		local x = 8 + k * 9.5
		cube(x - 0.3, zc - 2.8, x + 0.3, zc + 2.8, 42.2, 43, smooth, red, 1, red)
	end
	cube(63.5, zc - 5, 78.5, zc + 5, 43, 48.4, smooth, white, 0, charcoal)
	cube(63.2, zc - 5.3, 78.8, zc + 5.3, 48.4, 48.9, smooth, grey, 0, grey)
	cube(21, zc - 3.4, 28, zc + 3.4, 38.4, 40, smooth, white, 0, charcoal)
	cube(23, zc - 3.2, 26.5, zc - 0.6, 35.6, 38.4, glass, 2, 1, 2)
	cube(18.4, zc - 1.25, 30.6, zc + 1.25, 21, 22.2, smooth, yellow, 1, yellow)
	for _, x in { 19.6, 29.4 } do
		for _, z in { zc - 0.9, zc + 0.9 } do
			cube(x - 0.06, z - 0.06, x + 0.06, z + 0.06, 22.2, 38.4, smooth, black, 1)
		end
	end
end

local function quayside()
	part(-1)
	level = 0
	local platform =
		{ 46, bed, 0, 79, bed, 0, 79, bed, 288, 46, bed, 288, 46, 0, 0, 79, 0, 0, 79, 0, 288, 46, 0, 288 }
	Hull.Solid(record, platform, { { 1, 2, 6, 5 }, { 3, 4, 8, 7 }, { 4, 1, 5, 8 } }, stone, 3)
	coat(46, 0, 79, 288, asphalt, 12)
	coat(51.6, 0, 51.9, 288, paint, 3, 1)
	coat(73.6, 0, 73.9, 288, paint, 3, 1)
	coat(47.9, 0, 48.1, 288, paint, 2, 1)
	for k = 0, 33 do
		coat(62.65, 4 + k * 8.4, 62.85, 8 + k * 8.4, paint, 1, 1)
	end
	for _, z in { 30, 244 } do
		coat(76, z, 79, z + 14, asphalt, 7)
		coat(78.5, z, 78.7, z + 14, paint, 1, 1)
		drive(78, z, 88, z + 14, Landmarks.Vehicle)
	end
	free()
	stub(46, 0, 46.8, 288, 0.35, stone, 8)
	for k = 0, 18 do
		local z = 8 + k * 15
		stub(47, z - 0.3, 47.6, z + 0.3, 0.75, smooth, charcoal)
		cube(45.3, z - 1.2, 46, z + 1.2, -5, -0.8, smooth, rubber, 1)
	end
	for _, z in { 100, 188 } do
		part(0)
		cube(77.4, z - 0.35, 78.1, z + 0.35, 0, 24, smooth, galvanised)
		cube(76.6, z - 1.2, 78.9, z + 1.2, 24, 25, smooth, galvanised, 0, lamp)
		solid(77.4, z - 0.35, 78.1, z + 0.35, 0, 25)
	end
	for _, zc in { 56, 144, 232 } do
		crane(zc)
	end
	local hull = part(-1)
	cube(14, 64, 44, 236, sea - 2, sea + 9, smooth, black)
	cube(13.95, 64, 44.05, 236, sea + 6.6, sea + 7.4, smooth, red, 1)
	part(hull)
	cube(15, 66, 43, 100, sea + 9, sea + 22, smooth, offWhite)
	cube(14.95, 65.95, 43.05, 100.05, sea + 19.2, sea + 20.8, glass, 2, 1, nil, true)
	cube(24, 74, 34, 84, sea + 22, sea + 30, smooth, red, 1)
	cube(28.8, 86, 29.2, 86.4, sea + 22, sea + 33, smooth, white, 1)
	part(hull)
	for stack = 0, 7 do
		local z = 106 + stack * 15
		local tall = 2.6 * (2 + (stack * 5) % 3)
		cube(17, z, 29, z + 12.2, sea + 9, sea + 9 + tall, smooth, 7 + (stack * 3) % 6)
		cube(30, z, 42, z + 12.2, sea + 9, sea + 9 + tall * 0.7, smooth, 7 + (stack * 5 + 2) % 6)
	end
end

local function stacks()
	local palette =
		{ rust, navy, moss, orange, grey, offWhite, red, steelBlue, teal, yellow, maroon, sky, white, forest }
	for lane, x0 in { 115, 133 } do
		for bay = 0, 14 do
			if bay % 5 == 0 then
				part(0)
			end
			local z0 = 47 + bay * 12.6
			if roll(lane, bay, 9) < 0.06 then
				continue
			end
			local base = 2 + math.floor(roll(lane, bay, 4) * 3)
			local top = grey
			for row = 0, 5 do
				local tiers = base - (if roll(lane * 31 + row, bay, 2) < 0.35 then 1 else 0)
				local x = x0 + row * 2.5
				for tier = 1, tiers do
					local tone = palette[math.floor(roll(x, z0, tier) * #palette) + 1]
					cube(
						x,
						z0,
						x + 2.44,
						z0 + 12.2,
						(tier - 1) * 2.6,
						tier * 2.6,
						smooth,
						tone,
						1,
						nil,
						tier < tiers
					)
					if row == 2 and tier == tiers then
						top = tone
					end
				end
			end
			cube(x0 + 0.2, z0 + 0.2, x0 + 14.7, z0 + 12, 0, (base - 1) * 2.6 - 0.3, smooth, top, 2)
			solid(x0, z0, x0 + 14.94, z0 + 12.2, 0, (base - 1) * 2.6)
		end
	end
	for _, spot in { { 115, 2 }, { 115, 11 }, { 133, 3 }, { 133, 7 } } do
		part(0)
		local x0 = spot[1]
		local z = 47 + spot[2] * 12.6 + 6.1
		for _, x in { x0 - 1.4, x0 + 16.2 } do
			for _, dz in { -6, 6 } do
				cube(x - 0.5, z + dz - 0.5, x + 0.5, z + dz + 0.5, 1.1, 17, smooth, yellow)
				cube(x - 0.6, z + dz - 1.2, x + 0.6, z + dz + 1.2, 0, 1.1, smooth, rubber, 1)
				solid(x - 0.6, z + dz - 1.2, x + 0.6, z + dz + 1.2, 0, 17)
			end
			cube(x - 0.55, z - 5.5, x + 0.55, z + 5.5, 1.3, 2.5, smooth, yellow, 1, yellow)
		end
		for _, dz in { -6, 6 } do
			cube(x0 - 2, z + dz - 0.7, x0 + 16.8, z + dz + 0.7, 17, 18.6, smooth, yellow, 0, yellow)
		end
		cube(x0 + 4, z - 5.3, x0 + 8.4, z + 5.3, 18.6, 20.2, smooth, yellow, 1)
		cube(x0 + 4.4, z - 5.2, x0 + 6.6, z - 3, 15.6, 18.6, glass, 2, 1, 2)
	end
	for _, z in { 60, 160, 228 } do
		part(0)
		cube(131.1, z - 0.4, 131.9, z + 0.4, 0, 32, smooth, galvanised)
		cube(129.8, z - 1.7, 133.2, z + 1.7, 32, 33.2, smooth, galvanised, 0, lamp)
		solid(131.1, z - 0.4, 131.9, z + 0.4, 0, 33.2)
	end
	part(0)
	for k = 0, 5 do
		local z = 173 + k * 12.6
		cube(148.45, z - 0.15, 148.75, z + 0.15, 0, 6, smooth, galvanised)
		cube(148.15, z - 0.5, 149.05, z + 0.5, 0.9, 1.9, smooth, slate, 1)
	end
	for _, y in { 2.6, 5.2 } do
		cube(148.1, 172.6, 149.1, 236.6, y, y + 0.12, smooth, galvanised, 1, galvanised)
	end
	cube(148.35, 172.6, 148.85, 236.6, 6, 6.25, smooth, galvanised, 0, galvanised)
	solid(148.1, 172.6, 149.1, 236.6, 0, 6.25)
end

local function yard()
	free()
	coat(96, 0, 192, 288, asphalt, 12)
	coat(114, 45, 149, 237, stone, 3)
	coat(149.2, 25, 163.6, 259, asphalt, 7)
	coat(156.3, 25, 156.5, 259, paint, 1, 1)
	for _, z in { 30, 244 } do
		coat(113.4, z, 149.2, z + 14, asphalt, 7)
		coat(113.4, z + 6.9, 149.2, z + 7.1, paint, 1, 1)
		drive(104, z, 114, z + 14, Landmarks.Vehicle)
	end
	drive(163, 134, 174, 154, Landmarks.Vehicle)
	fence(113.36, 25, 113.36, 30, 4)
	fence(113.36, 44, 113.36, 244, 4.5)
	fence(113.36, 258, 113.36, 259, 1)
	fence(113.4, 25, 163.8, 25, 4.5)
	fence(113.4, 259, 163.8, 259, 4.5)
	fence(163.8, 25, 163.8, 134, 4.5)
	fence(163.8, 154, 163.8, 259, 4.5)
	part(0)
	for _, z in { 139, 144, 149 } do
		stub(152, z - 0.5, 162, z + 0.5, 0.2, stone, 5)
		cube(155.6, z - 0.45, 158.4, z + 0.45, 0.2, 2.8, smooth, cream)
		cube(155.6, z - 0.5, 158.4, z + 0.5, 1.1, 2.1, glass, 2, 1)
		solid(155.6, z - 0.45, 158.4, z + 0.45, 0, 2.8)
		for _, x in { 151, 163 } do
			cube(x - 0.25, z - 0.25, x + 0.25, z + 0.25, 0.2, 6.2, smooth, galvanised)
			solid(x - 0.25, z - 0.25, x + 0.25, z + 0.25, 0, 6.2)
		end
		cube(152.9, z + 0.5, 153.05, z + 4.4, 1, 1.1, smooth, red, 1)
	end
	cube(150, 132.5, 164, 155.5, 6.2, 7, smooth, white, 0, midGrey)
	cube(149.9, 132.4, 164.1, 155.6, 7, 7.4, smooth, navy, 1)
	part(0)
	cube(150, 261, 163, 270, 0, 10, smooth, offWhite)
	for _, y in { 1.2, 5.4 } do
		cube(149.9, 260.9, 163.1, 270.1, y, y + 2.6, glass, 1, 1, nil, true)
	end
	cube(149.7, 260.7, 163.3, 270.3, 10, 10.6, smooth, grey, 0, grey)
	cube(152, 262.5, 156, 265.5, 10.6, 12, smooth, grey, 1)
	cube(155, 270, 158, 270.3, 0, 2.6, glass, 2, 1)
	cube(154.5, 270, 158.5, 270.9, 2.8, 3.1, smooth, charcoal, 1, charcoal)
	solid(150, 261, 163, 270, 0, 10.6)
end

builders[2] = function()
	quayside()
	yard()
	stacks()
end

local function runways()
	free()
	coat(0, 0, 288, 1248, lawn, 2)
	coat(0, 0, 140, 1248, lawn, 1)
	coat(140, 30, 206, 1218, stone, 1)
	coat(205.6, 30, 205.9, 1218, paint, 2, 1)
	coat(206, 40, 226, 1208, asphalt, 7)
	coat(215.85, 40, 216.15, 1208, paint, 2)
	for _, z in { 46, 330, 640, 930, 1186 } do
		coat(226, z - 10, 236, z + 10, asphalt, 7)
		coat(216.15, z - 0.15, 236, z + 0.15, paint, 2, 1)
	end
	coat(236, 40, 266, 1208, asphalt, 4)
	coat(236.6, 40, 237.2, 1208, paint, 1)
	coat(264.8, 40, 265.4, 1208, paint, 1)
	for k = 0, 37 do
		coat(250.75, 96 + k * 28, 251.25, 114 + k * 28, paint, 1)
	end
	for bar = 0, 3 do
		for _, x in { 238.4 + bar * 3, 252.8 + bar * 3 } do
			coat(x, 46, x + 1.8, 76, paint, 1)
			coat(x, 1172, x + 1.8, 1202, paint, 1)
		end
	end
	for _, z in { 200, 1012 } do
		coat(241, z, 245, z + 36, paint, 1, 1)
		coat(257, z, 261, z + 36, paint, 1, 1)
	end
	for k = 0, 2 do
		for _, z in { 290 + k * 60, 900 - k * 60 } do
			for _, x in { 240, 243, 257, 260 } do
				coat(x, z, x + 1.4, z + 18, paint, 1, 1)
			end
		end
	end
	for k = 0, 4 do
		coat(244 + k * 3, 26, 245 + k * 3, 30, paint, 1, 1)
		coat(244 + k * 3, 1218, 245 + k * 3, 1222, paint, 1, 1)
	end
	coat(141, 18.4, 147, 425, asphalt, 3)
	coat(141, 919, 147, 1229.6, asphalt, 3)
	coat(147, 18.4, 270, 24.4, asphalt, 3)
	coat(147, 1223.6, 270, 1229.6, asphalt, 3)
	coat(186, 370, 206, 408, stone, 3)
	for k = 0, 6 do
		local x = 251 + (k - 3) * 1.6
		for _, z in { 33, 1215 } do
			stub(x - 0.5, z - 0.3, x + 0.5, z + 0.3, 0.4, smooth, lamp)
		end
	end
	fence(269.6, 18, 269.6, 1230, 9)
	fence(140, 18.4, 269.6, 18.4, 9)
	fence(140, 1229.6, 269.6, 1229.6, 9)
	fence(140.4, 18.4, 140.4, 425, 9)
	fence(140.4, 919, 140.4, 990, 9)
	fence(140.4, 1004, 140.4, 1229.6, 9)
end

local function landside()
	free()
	coat(0, 660, 92, 684, asphalt, 1)
	coat(0, 671.85, 60, 672.15, paint, 2)
	for k = 0, 7 do
		coat(4 + k * 7, 665.9, 8 + k * 7, 666.1, paint, 1, 1)
		coat(4 + k * 7, 677.9, 8 + k * 7, 678.1, paint, 1, 1)
	end
	drive(8, 660, 18, 684, Landmarks.Vehicle)
	coat(60, 410, 84, 1004, asphalt, 1)
	coat(78, 420, 84, 924, asphalt, 8)
	coat(77.85, 420, 78, 924, paint, 1, 1)
	coat(71.9, 420, 72.1, 924, paint, 2, 1)
	for k = 0, 61 do
		coat(65.9, 424 + k * 8, 66.1, 428 + k * 8, paint, 1, 1)
	end
	coat(84, 420, 92, 924, walk, 6)
	coat(84, 990, 146, 1004, asphalt, 1)
	coat(84, 996.9, 140, 997.1, paint, 2, 1)
	coat(20, 430, 60, 640, asphalt, 3)
	for k = 0, 79 do
		local z = 432 + k * 2.6
		for _, span in { { 20, 25 }, { 31.5, 41.5 }, { 48, 53 } } do
			coat(span[1], z, span[2], z + 0.12, paint, 1, 1)
		end
	end
	coat(20, 696, 60, 864, asphalt, 3)
	coat(20, 410, 60, 430, asphalt, 1)
	coat(58, 764, 60, 796, asphalt, 1)
	part(0)
	for _, z in { 414, 424 } do
		cube(56.5, z - 1, 58.5, z + 1, 0, 2.6, smooth, cream)
		cube(56.3, z - 1.2, 58.7, z + 1.2, 2.6, 2.8, smooth, charcoal, 1, charcoal)
		beam(
			56.5,
			1.05,
			z + (if z == 414 then 1.3 else -1.3),
			50,
			1.05,
			z + (if z == 414 then 1.3 else -1.3),
			0.12,
			0.12,
			smooth,
			white,
			1
		)
		solid(56.5, z - 1, 58.5, z + 1, 0, 2.8)
	end
	local garage = part(0)
	for deck = 1, 4 do
		local y = deck * 3.2
		cube(22, 700, 58, 860, y - 0.4, y, smooth, concrete, 0, concrete)
		cube(22, 700, 58, 700.3, y, y + 1.1, smooth, white, 1)
		cube(22, 859.7, 58, 860, y, y + 1.1, smooth, white, 1)
		cube(22, 700.3, 22.3, 859.7, y, y + 1.1, smooth, white, 1)
		if deck == 2 then
			cube(57.7, 700.3, 58, 776, y, y + 1.1, smooth, white, 1)
			cube(57.7, 784, 58, 859.7, y, y + 1.1, smooth, white, 1)
		else
			cube(57.7, 700.3, 58, 859.7, y, y + 1.1, smooth, white, 1)
		end
		solid(22, 700, 58, 860, y - 0.4, y)
	end
	for i = 0, 3 do
		for j = 0, 10 do
			local x, z = 23.2 + i * 11.2, 701.4 + j * 15.7
			cube(x - 0.3, z - 0.3, x + 0.3, z + 0.3, 0, 12.4, smooth, concrete, 1)
		end
	end
	cube(21.4, 699.4, 26.4, 705.4, 0, 15.4, smooth, charcoal)
	cube(53.6, 854.6, 58.6, 860.6, 0, 15.4, smooth, charcoal)
	solid(21.4, 699.4, 26.4, 705.4, 0, 15.4)
	solid(53.6, 854.6, 58.6, 860.6, 0, 15.4)
	for _, z in { 772, 788 } do
		local arm = z + (if z == 772 then 1.6 else -1.6)
		cube(56.4, z - 1, 58.2, z + 1, 0, 2.5, smooth, cream, 1)
		beam(56.3, 1.05, arm, 50, 1.05, arm, 0.12, 0.12, smooth, white, 1)
	end
	part(garage)
	cube(58, 776, 92, 784, 6.4, 6.8, smooth, white, 0, midGrey)
	cube(58, 776, 92, 776.15, 6.8, 9.2, glass, 1, 0)
	cube(58, 783.85, 92, 784, 6.8, 9.2, glass, 1, 0)
	cube(58, 776, 92, 784, 9.2, 9.6, smooth, white, 0, white)
	for k = 0, 5 do
		local x = 60.5 + k * 6
		beam(x, 7.9, 776.08, x + 3, 9.1, 776.08, 0.1, 0.12, smooth, white, 1)
		beam(x, 7.9, 783.92, x + 3, 9.1, 783.92, 0.1, 0.12, smooth, white, 1)
	end
	solid(58, 776, 92, 784, 6.4, 6.8)
	free()
	prop("BusShelter", 86.5, 595, 3)
	prop("BusShelter", 86.5, 716, 3)
	for k = 0, 3 do
		prop("TreePlane", 24 + k * 12, 654, 0)
		prop("TreePlane", 24 + k * 12, 690, 0)
		prop("Lamp", 30 + k * 12, 657.6, 0)
		prop("Lamp", 30 + k * 12, 686.4, 2)
	end
	for k = 0, 4 do
		prop("TreeYoung", 88, 434 + k * 22, 0)
		prop("TreeYoung", 88, 818 + k * 22, 0)
		prop("Lamp", 85, 445 + k * 22, 1)
		prop("Lamp", 85, 829 + k * 22, 1)
	end
	for k = 0, 21 do
		local z = 552 + k * 12
		local clear = true
		for _, door in { 573, 639, 705, 771 } do
			clear = clear and math.abs(z - door) > 6
		end
		if clear then
			prop(if k % 3 == 0 then "Bench" else "Bin", 90.4, z, 3)
		end
	end
	for k = 0, 64 do
		prop("Bollard", 84.5, 542 + k * 4, 0)
	end
	prop("BikeDock", 88, 530, 1)
	prop("NewsBox", 88, 812, 1)
end

local function terminal()
	for index, z0 in { 540, 606, 672, 738 } do
		part(0)
		local z1 = z0 + 66
		cube(92, z0, 138, z1, 0, 20, glass, 1, 0, nil, true)
		cube(
			90,
			if index == 1 then 536 else z0,
			140,
			if index == 4 then 808 else z1,
			20,
			21.8,
			smooth,
			white,
			0,
			midGrey
		)
		for k = 0, if index == 4 then 16 else 15 do
			local z = z0 + k * 4.125
			cube(91.75, z - 0.15, 92, z + 0.15, 0, 20, smooth, white, 1)
			cube(138, z - 0.15, 138.25, z + 0.15, 0, 20, smooth, white, 1)
		end
		for _, y in { 5, 10, 15 } do
			cube(91.8, z0, 92, z1, y, y + 0.3, smooth, white, 1, white)
			cube(138, z0, 138.2, z1, y, y + 0.3, smooth, white, 1, white)
		end
		local z = z0 + 33
		cube(88.6, z - 4, 92, z + 4, 0, 3.6, glass, 2, 1)
		cube(88.4, z - 4.2, 92, z + 4.2, 3.6, 4, smooth, white, 1, white)
		solid(88.6, z - 4, 92, z + 4, 0, 4)
		cube(80, z0, 92, z1, 13, 14, smooth, white, 0, midGrey)
		for k = 0, 5 do
			local post = z0 + 5.5 + k * 11
			if math.abs(post - 780) > 5 then
				cube(85, post - 0.3, 85.6, post + 0.3, 0, 13, smooth, white, 1)
				solid(85, post - 0.3, 85.6, post + 0.3, 0, 13)
			end
		end
		for _, spot in { 560, 650, 744 } do
			if spot >= z0 and spot < z1 then
				cube(100, spot, 130, spot + 40, 21.8, 23.2, glass, 3, 1)
			end
		end
		if index == 2 then
			for k = 0, 3 do
				cube(104 + k * 7, 615, 108 + k * 7, 625, 21.8, 23.6, smooth, grey, 1)
			end
		end
		solid(92, z0, 138, z1, 0, 21.8)
	end
	for _, span in { { 430, 540 }, { 804, 914 } } do
		part(0)
		cube(96, span[1], 134, span[2], 0, 12, smooth, concrete)
		cube(95.9, span[1] - 0.1, 134.1, span[2] + 0.1, 0.2, 4.2, glass, 2, 0, nil, true)
		cube(95.9, span[1] - 0.1, 134.1, span[2] + 0.1, 6.4, 10, glass, 1, 0, nil, true)
		cube(95.4, span[1] - 0.6, 134.6, span[2] + 0.6, 12, 13, smooth, white, 0, midGrey)
		solid(96, span[1], 134, span[2], 0, 13)
	end
	for index, gate in
		{
			{ 455, 134 },
			{ 505, 134 },
			{ 580, 138 },
			{ 640, 138 },
			{ 700, 138 },
			{ 760, 138 },
			{ 840, 134 },
			{ 890, 134 },
		}
	do
		local z, face = gate[1], gate[2]
		part(0)
		cube(face, z - 1.6, face + 20, z + 1.6, 4.6, 7.6, smooth, grey, 0, midGrey)
		cube(face + 19, z - 2.3, face + 24, z + 2.3, 4.2, 8, smooth, grey, 0, midGrey)
		cube(face + 8.6, z - 0.9, face + 10.4, z + 0.9, 0, 4.6, smooth, midGrey, 1)
		cube(face + 16.5, z - 1.4, face + 18.5, z + 1.4, 1.1, 4.2, smooth, charcoal, 1)
		cube(face + 16.2, z - 1.7, face + 18.8, z + 1.7, 0, 1.1, smooth, rubber, 1)
		solid(face, z - 2.3, face + 24, z + 2.3, 4.2, 8)
		solid(face + 8.6, z - 0.9, face + 10.4, z + 0.9, 0, 4.6)
		free()
		coat(face + 24, z - 0.15, 204, z + 0.15, paint, 2, 1)
		coat(face + 27, z - 2, face + 27.4, z + 2, paint, 2, 1)
		if index % 4 ~= 2 then
			part(0)
			local n = face + 25
			cube(n, z - 2, n + 32, z + 2, 2.4, 6.2, smooth, offWhite)
			cube(n + 11, z - 15, n + 17, z + 15, 3, 3.9, smooth, offWhite)
			cube(n + 27, z - 6, n + 31, z + 6, 5, 5.7, smooth, offWhite, 1)
			cube(n + 28, z - 0.5, n + 31.5, z + 0.5, 6.2, 11, smooth, navy, 1)
			cube(n + 3, z - 0.25, n + 3.5, z + 0.25, 0, 2.4, smooth, charcoal, 1)
			cube(n + 13.5, z - 2.6, n + 14.3, z - 1.8, 0, 3, smooth, charcoal, 1)
			cube(n + 13.5, z + 1.8, n + 14.3, z + 2.6, 0, 3, smooth, charcoal, 1)
			solid(n, z - 2, n + 32, z + 2, 0, 6.2)
		end
	end
end

local function airside()
	local phase = math.pi / 12
	local base = part(0)
	cube(160, 316, 184, 344, 0, 8, smooth, concrete)
	cube(159.9, 315.9, 184.1, 344.1, 2.6, 5.6, glass, 2, 1, nil, true)
	cube(170, 315.7, 174, 316, 0, 2.6, glass, 2, 1)
	solid(160, 316, 184, 344, 0, 8)
	local shaft = part(base)
	drum(172, 330, 4, 4, 12, 8, 46, smooth, concrete, 0, 1, phase)
	cube(175.8, 329.3, 176, 330.7, 10, 44, glass, 2, 1)
	solid(169, 327, 175, 333, 8, 46)
	part(shaft)
	drum(172, 330, 6.6, 6.6, 12, 46, 47.2, smooth, charcoal, 0, 1, phase, charcoal)
	drum(172, 330, 6.2, 6.2, 12, 47.2, 52, glass, 1, 0, 1.12, phase)
	drum(172, 330, 7.4, 7.4, 12, 52, 53, smooth, white, 0, 1, phase, midGrey)
	drum(172, 330, 3, 3, 8, 53, 55, smooth, grey, 1)
	cube(171.85, 329.85, 172.15, 330.15, 55, 63, smooth, red, 1)
	solid(165.4, 323.4, 178.6, 336.6, 46, 53)

	part(0)
	cube(150, 370, 186, 408, 0, 8, smooth, redBrick)
	cube(149.7, 369.7, 186.3, 408.3, 8, 8.6, smooth, grey, 0, grey)
	cube(150, 370, 155, 375, 8.6, 16, smooth, redBrick)
	for k = 0, 2 do
		local z = 374 + k * 11.5
		cube(186, z, 186.2, z + 9, 0, 6, smooth, red, 1)
	end
	cube(149.8, 386, 150, 390, 0, 2.4, glass, 2, 1)
	solid(150, 370, 186, 408, 0, 8.6)

	for _, z0 in { 60, 140 } do
		part(0)
		local z1 = z0 + 60
		local profile = { z0, 0, z1, 0, z1, 10 }
		for k = 1, 7 do
			local angle = k * math.pi / 8
			table.insert(profile, (z0 + z1) / 2 + 30 * math.cos(angle))
			table.insert(profile, 10 + 8 * math.sin(angle))
		end
		table.insert(profile, z0)
		table.insert(profile, 10)
		extrude("x", profile, 150, 195, smooth, grey)
		for p = 0, 5 do
			local a = z0 + 3 + p * 9
			cube(195, a, 195.3, a + 9, 0, 12, smooth, if p % 2 == 0 then slate else midGrey, 1)
		end
		solid(150, z0, 195, z1, 0, 14)
	end
	part(0)
	cube(146, 960, 200, 1030, 0, 14, smooth, grey)
	cube(145.6, 959.6, 200.4, 1030.4, 14, 14.8, smooth, midGrey, 0, midGrey)
	for p = 0, 4 do
		local a = 964 + p * 13
		cube(200, a, 200.3, a + 10, 0, 8, smooth, if p % 2 == 0 then slate else steelBlue, 1)
	end
	for k = 0, 3 do
		cube(145.7, 966 + k * 15, 146, 976 + k * 15, 0, 4.5, smooth, charcoal, 1)
	end
	solid(146, 960, 200, 1030, 0, 14.8)
	free()
	cube(139.9, 989.3, 140.9, 990.3, 0, 1.2, smooth, yellow, 1)
	beam(140.4, 1.1, 990.3, 140.4, 1.1, 1003.5, 0.12, 0.12, smooth, white, 1)
	booth(135.5, 1005, 139.5, 1009, 0, cream)
	for k = 0, 2 do
		part(0)
		local z = 1060 + k * 30
		drum(172, z, 9, 9, 16, 0, 12, smooth, white)
		drum(172, z, 7, 7, 16, 12, 12.7, smooth, grey, 1)
		drum(172, z, 3.5, 3.5, 16, 12.7, 13.2, smooth, grey, 1)
		solid(165.6, z - 6.4, 178.4, z + 6.4, 0, 12)
	end
	free()
	cube(158, 1044, 186, 1044.5, 0, 1.4, stone, 5)
	cube(158, 1135.5, 186, 1136, 0, 1.4, stone, 5)
	cube(158, 1044.5, 158.5, 1135.5, 0, 1.4, stone, 5)
	cube(185.5, 1044.5, 186, 1135.5, 0, 1.4, stone, 5)
	part(0)
	cube(38.5, 1148.5, 41.5, 1151.5, 0, 18, smooth, galvanised)
	drum(40, 1150, 3.6, 3.6, 12, 18, 19.6, smooth, white)
	drum(40, 1150, 5, 5, 12, 19.6, 23.4, smooth, white)
	drum(40, 1150, 3.6, 3.6, 12, 23.4, 24.8, smooth, white)
	drum(40, 1150, 1.8, 1.8, 8, 24.8, 25.5, smooth, white)
	solid(38.5, 1148.5, 41.5, 1151.5, 0, 25.5)
	free()
	beam(228, 6, 640, 228, 5.3, 644, 0.9, 0.9, smooth, orange, 1)
	cube(227.9, 639.4, 228.1, 639.6, 0, 6.2, smooth, white, 1)
end

builders[3] = function()
	runways()
	landside()
	terminal()
	airside()
end

local function hall()
	free()
	coat(0, 0, 96, 192, asphalt, 12)
	coat(20, 27, 76, 134, stone, 5)
	coat(50, 138, 78, 167, stone, 10)
	coat(18, 24, 24, 175, asphalt, 7)
	coat(56, 167.5, 66, 175, asphalt, 7)
	drive(18, 14, 26, 26, Landmarks.Vehicle)
	drive(56, 172, 66, 184, Landmarks.Vehicle)
	for index, z0 in { 30, 64 } do
		part(0)
		local z1 = z0 + 34
		cube(24, z0, 72, z1, 0, 26.2, smooth, redBrick)
		cube(23.6, z0, 72.4, z1, 0, 1.6, stone, 7)
		cube(24.4, z0 + 0.4, 71.6, z1 - 0.4, 26.2, 26.4, smooth, charcoal)
		cube(23.2, z0, 24.4, z1, 25, 27, stone, 6, 0, stone)
		cube(71.6, z0, 72.8, z1, 25, 27, stone, 6, 0, stone)
		if index == 1 then
			cube(23.2, 29.2, 72.8, 30.4, 25, 27, stone, 6, 0, stone)
		else
			cube(23.2, 97.6, 72.8, 98.8, 25, 27, stone, 6, 0, stone)
		end
		for k = 0, 4 do
			local z = z0 + k * 8.5
			if k > 0 or index == 1 then
				cube(23.4, z - 0.8, 24, z + 0.8, 1.6, 25, smooth, darkBrick)
				cube(72, z - 0.8, 72.6, z + 0.8, 1.6, 25, smooth, darkBrick)
			end
			if k == 4 then
				continue
			end
			local a, b = z + 1.3, z + 7.2
			for _, west in { true, false } do
				local x0 = if west then 23.7 else 72
				local x1 = x0 + 0.3
				cube(x0, a, x1, b, 4, 20.5, glass, 2)
				cube(x0, a + 0.8, x1, b - 0.8, 20.5, 21.6, glass, 2)
				cube(x0, a + 1.8, x1, b - 1.8, 21.6, 22.2, glass, 2)
				local m0 = if west then x0 - 0.12 else x1
				local m1 = m0 + 0.12
				cube(m0, a, m1, b, 9.5, 9.8, smooth, darkBrick, 1, darkBrick)
				cube(m0, a, m1, b, 15, 15.3, smooth, darkBrick, 1, darkBrick)
				cube(m0, (a + b) / 2 - 0.12, m1, (a + b) / 2 + 0.12, 4, 20.5, smooth, darkBrick, 1)
				cube(
					if west then x0 - 0.3 else x1,
					a - 0.2,
					if west then x0 else x1 + 0.3,
					b + 0.2,
					3.6,
					4,
					stone,
					8,
					1
				)
			end
		end
		if index == 1 then
			cube(30, 29.7, 66, 30, 4, 21, glass, 2)
			for k = 1, 7 do
				cube(30 + k * 4.5 - 0.12, 29.58, 30 + k * 4.5 + 0.12, 29.7, 4, 21, smooth, darkBrick, 1)
			end
			cube(44, 29.5, 52, 30, 0, 4.4, glass, 2, 1)
			cube(43.5, 27.8, 52.5, 29.6, 4.4, 4.8, smooth, charcoal, 1, charcoal)
		end
		cube(40, z0 + 4, 56, z1 - 4, 26.4, 30.4, glass, 3, 0, nil, true)
		cube(39.4, z0 + 3.4, 56.6, z1 - 3.4, 30.4, 31, smooth, charcoal, 0, charcoal)
		cube(30.5, z0 + 13, 33, z1 - 13, 26.4, 28.6, smooth, grey, 1)
		solid(23.2, z0, 72.8, z1, 0, 27)
	end
end

local function boilers()
	local house = part(0)
	cube(26, 98, 70, 130, 0, 40, smooth, darkBrick)
	cube(25.4, 97.4, 70.6, 98.6, 38.5, 41, stone, 6, 0, stone)
	cube(25.4, 129.4, 70.6, 130.6, 38.5, 41, stone, 6, 0, stone)
	cube(25.4, 98.6, 26.6, 129.4, 38.5, 41, stone, 6, 0, stone)
	cube(69.4, 98.6, 70.6, 129.4, 38.5, 41, stone, 6, 0, stone)
	cube(26.6, 98.6, 69.4, 129.4, 40, 40.2, smooth, charcoal)
	for k = 0, 4 do
		local z = 101 + k * 6.5
		cube(25.6, z, 26, z + 4, 6, 34, smooth, charcoal, 1)
		cube(70, z, 70.4, z + 4, 6, 34, smooth, charcoal, 1)
	end
	for k = 0, 5 do
		local x = 29 + k * 7
		cube(x, 130, x + 4, 130.3, 4, 32, glass, 2, 1)
	end
	cube(25.6, 120, 26, 125, 0, 4.2, smooth, charcoal, 1)
	solid(25.4, 97.4, 70.6, 130.6, 0, 41)
	for _, x in { 37, 48, 59 } do
		local z = 114
		local low = part(house)
		drum(x, z, 4.4, 4.4, 16, 40, 42.4, smooth, concrete, 1)
		drum(x, z, 3.6, 3.6, 16, 40, 80, smooth, redBrick, 1, 0.92)
		drum(x, z, 3, 3, 8, 40, 80, smooth, redBrick, 2)
		solid(x - 3.6, z - 3.6, x + 3.6, z + 3.6, 40, 80)
		part(low)
		drum(x, z, 3.31, 3.31, 16, 80, 98, smooth, redBrick, 1, 0.967)
		for k = 0, 4 do
			drum(x, z, 3.2, 3.2, 16, 98 + k * 5, 103 + k * 5, smooth, if k % 2 == 0 then red else white, 1)
		end
		drum(x, z, 3.35, 3.35, 16, 123, 124.2, smooth, black, 1)
		drum(x, z, 3.9, 3.9, 16, 95.6, 96, smooth, charcoal, 1, 1, 0, charcoal)
		drum(x, z, 3, 3, 8, 80, 98, smooth, redBrick, 2)
		drum(x, z, 3, 3, 8, 98, 124, smooth, red, 2)
		solid(x - 3.4, z - 3.4, x + 3.4, z + 3.4, 80, 124.2)
	end
end

local function works()
	part(0)
	drum(62, 152, 10.5, 10.5, 16, 0, 13, smooth, white)
	drum(62, 152, 8, 8, 16, 13, 13.7, smooth, grey, 1)
	drum(62, 152, 4.5, 4.5, 16, 13.7, 14.2, smooth, grey, 1)
	cube(72.3, 151.4, 73.1, 152.6, 0, 13.6, smooth, galvanised, 1)
	solid(54.6, 144.6, 69.4, 159.4, 0, 13)
	free()
	cube(50, 138, 78, 138.5, 0, 1.5, stone, 5)
	cube(50, 166.5, 78, 167, 0, 1.5, stone, 5)
	cube(50, 138.5, 50.5, 166.5, 0, 1.5, stone, 5)
	cube(77.5, 138.5, 78, 166.5, 0, 1.5, stone, 5)
	for _, wall in
		{
			{ 50, 138, 78, 138.5 },
			{ 50, 166.5, 78, 167 },
			{ 50, 138.5, 50.5, 166.5 },
			{ 77.5, 138.5, 78, 166.5 },
		}
	do
		solid(wall[1], wall[2], wall[3], wall[4], 0, 1.5)
	end
	part(0)
	cube(56.5, 168, 65.5, 174, 4.6, 5.1, smooth, galvanised, 0, galvanised)
	for _, x in { 57, 65 } do
		for _, z in { 168.5, 173.5 } do
			cube(x - 0.15, z - 0.15, x + 0.15, z + 0.15, 0, 4.6, smooth, galvanised, 1)
		end
	end
	cube(59.5, 166.6, 62.5, 167.4, 0, 3.2, smooth, galvanised, 1)
	beam(61, 3, 167, 61, 3, 160.5, 0.3, 0.3, smooth, galvanised, 1)
	solid(56.5, 168, 65.5, 174, 4.6, 5.1)
	free()
	coat(23, 138, 48, 170, stone, 3)
	for _, z in { 141, 167 } do
		for k = 0, 5 do
			coat(23 + k * 5, z, 24 + k * 5, z + 0.2, paint, 2, 1)
		end
	end
	for row, z in { 145, 157 } do
		part(0)
		for _, x in { 25, 35.5, 46 } do
			cube(x - 0.3, z - 0.3, x + 0.3, z + 0.3, 0, 12, smooth, galvanised)
		end
		cube(24.7, z - 0.35, 46.3, z + 0.35, 11.2, 12, smooth, galvanised, 0, galvanised)
		for k = 0, 4 do
			local x = 27 + k * 4.4
			cube(x - 0.08, z - 0.08, x + 0.08, z + 0.08, 9, 11.2, smooth, white, 1)
			cube(x - 0.4, z - 0.4, x + 0.4, z + 0.4, 0, 3.2, smooth, midGrey, 1)
			cube(x - 0.12, z - 0.12, x + 0.12, z + 0.12, 3.2, 5.4, smooth, cream, 1)
		end
		solid(24.7, z - 0.35, 46.3, z + 0.35, 0, 12)
		if row == 2 then
			for _, x in { 28, 40 } do
				cube(x - 2.2, z + 3, x + 2.2, z + 7.6, 0, 4.2, smooth, forest)
				for f = 0, 3 do
					cube(
						x - 2.2 + 0.6 + f * 1,
						z + 7.6,
						x - 2.2 + 1.1 + f * 1,
						z + 8,
						0.4,
						3.8,
						smooth,
						forest,
						1
					)
				end
				for b = 0, 2 do
					drum(x - 1.2 + b * 1.2, z + 5.3, 0.2, 0.2, 6, 4.2, 6.2, smooth, white, 1)
				end
				solid(x - 2.2, z + 3, x + 2.2, z + 7.6, 0, 4.2)
			end
		end
	end
	for k = 0, 2 do
		part(0)
		local z = 40 + k * 16
		cube(74, z, 78, z + 6, 0, 4.2, smooth, forest)
		for f = 0, 3 do
			cube(78, z + 0.6 + f * 1.4, 78.4, z + 1.2 + f * 1.4, 0.4, 3.8, smooth, forest, 1)
		end
		for b = 0, 2 do
			drum(75.2 + b * 0.9, z + 3, 0.2, 0.2, 6, 4.2, 5.6, smooth, white, 1)
		end
		solid(74, z, 78, z + 6, 0, 4.2)
		free()
		if k < 2 then
			cube(73.8, z + 9.7, 78.4, z + 10.3, 0, 6, stone, 5)
			solid(73.8, z + 9.7, 78.4, z + 10.3, 0, 6)
		end
	end
	part(0)
	cube(72.5, 102, 78.5, 112, 0, 6, smooth, redBrick)
	cube(72.2, 101.7, 78.8, 112.3, 6, 6.5, smooth, charcoal, 0, charcoal)
	cube(78.5, 105, 78.8, 108, 0, 2.6, smooth, charcoal, 1)
	solid(72.5, 102, 78.5, 112, 0, 6.5)
	free()
	cube(61.2, 130, 62.8, 141.5, 5.4, 6.4, smooth, galvanised, 1, galvanised)
	for _, z in { 133, 136.5 } do
		cube(61.8, z - 0.2, 62.2, z + 0.2, 0, 5.4, smooth, galvanised, 1)
	end
	part(0)
	cube(27, 25, 33, 28.6, 0, 3.4, smooth, cream)
	cube(26.7, 24.7, 33.3, 28.9, 3.4, 3.8, smooth, charcoal, 0, charcoal)
	cube(26.94, 25.5, 27, 28, 1.1, 2.4, glass, 2, 1)
	solid(27, 25, 33, 28.6, 0, 3.8)
	free()
	cube(25.4, 25.2, 25.7, 25.5, 0, 1.1, smooth, yellow, 1)
	beam(25.55, 1.05, 25.35, 18.6, 1.05, 25.35, 0.12, 0.12, smooth, white, 1)
	fence(17.6, 28, 17.6, 174.4, 5)
	fence(17.6, 174.4, 56, 174.4, 5)
	fence(66, 174.4, 78.6, 174.4, 5)
	prop("Lamp", 40, 26.5, 0)
	prop("Lamp", 58, 26.5, 0)
	prop("Hydrant", 64, 26, 0)
end

builders[4] = function()
	hall()
	boilers()
	works()
end

builders[5] = function()
	local cx, cz = 48, 48
	local phase = math.pi / 16
	local rock = part(-1)
	drum(cx, cz, 26, 22, 11, bed, sea - 1, stone, 12, 0, 1, 0.3)
	drum(cx + 1, cz - 1, 21, 18, 9, sea - 1, sea + 1.4, stone, 11, 0, 0.86, 0.7)
	for k = 0, 8 do
		local angle = k * tau / 9 + 0.2
		local r = 18 + roll(k, 5, 1) * 3
		local size = 2 + roll(k, 5, 2) * 1.6
		drum(
			cx + r * math.cos(angle) * 1.1,
			cz + r * math.sin(angle) * 0.95,
			size * 1.2,
			size,
			6,
			sea - 1.5,
			sea + 0.6 + roll(k, 5, 3) * 1.4,
			stone,
			if k % 2 == 0 then 11 else 12,
			1,
			0.6,
			roll(k, 5, 4) * 3
		)
	end
	drum(cx, cz, 18, 15, 14, sea + 1.4, sea + 4, stone, 5, 0, 1)
	solid(cx - 18, cz - 15, cx + 18, cz + 15, sea - 1, sea + 4)
	local mole = part(-1)
	wedge(46, 50, 64, 92, bed, sea + 4, sea + 4, stone, 11)
	wedge(46, 50, 92, 166, bed, sea + 4, -0.7, stone, 11)
	wedge(45.2, 50.8, 64, 166, bed, sea + 2.6, sea + 2.6, stone, 12, 0)
	block(48, sea + 4, 64, 48, sea + 4, 92, 4, 6)
	block(48, sea + 4, 92, 48, -0.7, 166, 4, 6)
	free()
	for z = 70, 160, 6 do
		local t = math.clamp((z - 92) / 74, 0, 1)
		local y = sea + 4 + (-0.7 - (sea + 4)) * t
		for _, x in { 46.15, 49.85 } do
			cube(x - 0.05, z - 0.05, x + 0.05, z + 0.05, y, y + 1.1, smooth, white, 1)
		end
	end
	level = 1
	for _, x in { 46.15, 49.85 } do
		for _, run in { { 64, sea + 5.1, 92, sea + 5.1 }, { 92, sea + 5.1, 166, 0.4 } } do
			local points =
				{ x, run[2], run[1], x, run[4], run[3], x, run[4] + 0.06, run[3], x, run[2] + 0.06, run[1] }
			Hull.Polygon(record, points, { 1, 2, 3, 4 }, x + 0.03, run[2], run[1] + 1, smooth, white)
			Hull.Polygon(record, points, { 1, 2, 3, 4 }, x - 0.03, run[2], run[1] + 1, smooth, white)
		end
	end
	piece = mole
	for k = 0, 1 do
		cube(46, 166 + k * 2, 50, 168 + k * 2, bed, -0.35 * (2 - k), stone, 11)
		solid(46, 166 + k * 2, 50, 168 + k * 2, sea, -0.35 * (2 - k))
	end
	cube(46, 170, 50, 175, bed, 0, stone, 6)
	solid(46, 170, 50, 175, sea, 0)
	drive(46, 172, 50, 177, Landmarks.Walkway)
	piece = rock
	drum(cx, cz, 6.6, 6.6, 16, sea + 4, sea + 6, stone, 3, 0, 1, phase)
	cube(cx - 0.9, cz + 6.3, cx + 0.9, cz + 7.5, sea + 4, sea + 5, stone, 3, 1)
	cube(cx - 0.9, cz + 6.3, cx + 0.9, cz + 6.9, sea + 5, sea + 6, stone, 3, 1)
	local tower = part(0)
	local sections = {
		{ -6, 4, 6, 0.95, white },
		{ 4, 12, 5.7, 0.96, white },
		{ 12, 16, 5.47, 0.98, red },
		{ 16, 28, 5.36, 0.93, white },
	}
	for _, section in sections do
		drum(
			cx,
			cz,
			section[3],
			section[3],
			16,
			section[1],
			section[2],
			smooth,
			section[5],
			0,
			section[4],
			phase
		)
	end
	solid(cx - 5.5, cz - 5.5, cx + 5.5, cz + 5.5, sea + 6, 28)
	for index, window in { { -2, 0 }, { 7, 1 }, { 19, 2 }, { 24, 3 } } do
		local y, facing = window[1], window[2]
		local radius = if y < 4 then 6 - (y + 6) * 0.03 elseif y < 12 then 5.6 else 5.2
		local d = radius * math.cos(phase) - 0.05
		local ox, oz = math.round(math.cos(facing * math.pi / 2)), math.round(math.sin(facing * math.pi / 2))
		local px, pz = cx + ox * d, cz + oz * d
		local wx, wz = if ox ~= 0 then 0.17 else 0.55, if ox ~= 0 then 0.55 else 0.17
		cube(px - wx, pz - wz, px + wx, pz + wz, y, y + if index == 1 then 2.2 else 1.5, glass, 2, 1)
	end
	cube(cx - 0.8, cz + 5.7, cx + 0.8, cz + 5.98, sea + 6, sea + 8.6, smooth, maroon, 1)
	cube(cx - 1.1, cz + 5.7, cx + 1.1, cz + 6.6, sea + 8.6, sea + 8.9, smooth, charcoal, 1, charcoal)
	part(tower)
	drum(cx, cz, 6, 6, 16, 28, 28.6, smooth, charcoal, 0, 1, phase, charcoal)
	drum(cx, cz, 3.5, 3.5, 16, 28.6, 29.6, smooth, charcoal, 0, 1, phase)
	drum(cx, cz, 3.3, 3.3, 16, 29.6, 33.2, glass, 5, 0, 1, phase)
	drum(cx, cz, 3.8, 3.8, 16, 33.2, 33.6, smooth, red, 0, 1, phase, red)
	drum(cx, cz, 3.1, 3.1, 16, 33.6, 34.5, smooth, red, 0, 0.62, phase)
	drum(cx, cz, 1, 1, 8, 34.5, 35.2, smooth, red)
	drum(cx, cz, 0.55, 0.55, 8, 35.2, 36.1, smooth, black)
	cube(cx - 0.05, cz - 0.05, cx + 0.05, cz + 0.05, 36.1, 38, smooth, black, 1)
	for k = 0, 15 do
		local a, b = k * tau / 16, (k + 1) * tau / 16
		local px, pz = cx + 5.7 * math.cos(a), cz + 5.7 * math.sin(a)
		local qx, qz = cx + 5.7 * math.cos(b), cz + 5.7 * math.sin(b)
		cube(px - 0.05, pz - 0.05, px + 0.05, pz + 0.05, 28.6, 29.7, smooth, black, 1)
		beam(px, 29.66, pz, qx, 29.66, qz, 0.08, 0.1, smooth, black, 1)
		if k % 2 == 0 then
			local gx, gz = cx + 3.36 * math.cos(a + phase), cz + 3.36 * math.sin(a + phase)
			cube(gx - 0.06, gz - 0.06, gx + 0.06, gz + 0.06, 29.6, 33.2, smooth, black, 1)
		end
	end
	solid(cx - 6, cz - 6, cx + 6, cz + 6, 28, 36.1)
	part(0)
	cube(55, 47, 63, 55, sea + 4, sea + 7.6, smooth, cream)
	extrude("x", { 46.6, -4.4, 55.4, -4.4, 51, -2 }, 54.6, 63.4, smooth, red, 1)
	cube(55, 48.5, 63, 53.5, -4.4, -3.6, smooth, red, 2)
	cube(60, 49, 61, 50, -4.4, -1.2, smooth, redBrick, 1)
	cube(54.8, 50, 55, 51.4, -8, -5.8, glass, 2, 1)
	for _, x in { 57, 60.5 } do
		cube(x, 46.8, x + 1.2, 47, -6.6, -5.2, glass, 2, 1)
		cube(x, 55, x + 1.2, 55.2, -6.6, -5.2, glass, 2, 1)
	end
	cube(57.4, 55, 58.8, 55.2, sea + 4, sea + 6.2, smooth, maroon, 1)
	solid(55, 47, 63, 55, sea + 4, -2)
	free()
	for _, path in { { 47.4, 58, 48.6, 64 }, { 48.6, 56, 58.4, 57.2 }, { 47.4, 54, 48.6, 58 } } do
		cube(path[1], path[2], path[3], path[4], sea + 4, sea + 4.06, stone, 6, 1)
	end
	piece = rock
	cube(18, 46, 30.5, 50, sea + 2.8, sea + 3.7, stone, 5, 0, 5)
	solid(18, 46, 30.5, 50, sea + 2.8, sea + 3.7)
	free()
	for _, x in { 19, 24, 29 } do
		for _, z in { 46.4, 49.6 } do
			cube(x - 0.25, z - 0.25, x + 0.25, z + 0.25, bed, sea + 2.8, smooth, charcoal, 1)
		end
	end
	cube(19, 47.6, 19.6, 48.4, sea + 3.7, sea + 4.3, smooth, charcoal, 1)
	cube(38, 56, 41, 59, sea + 4, sea + 6.2, smooth, white, 1)
	prop("Lantern", 46.5, 173, 0)
	prop("Lantern", 49.5, 173, 0)
end

local function concourse()
	free()
	coat(0, 0, 96, 96, walk, 6)
	for k = 0, 11 do
		coat(k * 8 + 3.7, 24, k * 8 + 4.3, 34, stone, 2, 1)
	end
	for _, x in { 0.5, 88.5 } do
		coat(x, 0, x + 7, 96, asphalt, 7)
		coat(x + 3.4, 26, x + 3.6, 76, paint, 1, 1)
		drive(x, 12, x + 7, 30, Landmarks.Vehicle)
		drive(x, 72, x + 7, 90, Landmarks.Vehicle)
	end
	coat(1, 40, 7.5, 70, asphalt, 8)
	for _, x in { 8, 88 } do
		for k = 0, 8 do
			stub(x - 0.25, 30 + k * 5.5, x + 0.25, 30.5 + k * 5.5, 0.9, smooth, galvanised)
		end
		part(0)
		local x0, x1 = if x < 48 then 0.3 else 87.8, if x < 48 then 8.2 else 95.7
		cube(x0, 36, x1, 77, 4.6, 5, smooth, white, 0, midGrey)
		local post = if x < 48 then 0.5 else 95.5
		for k = 0, 3 do
			local z = 37 + k * 13
			cube(post - 0.2, z - 0.2, post + 0.2, z + 0.2, 0, 4.6, smooth, white, 1)
			solid(post - 0.2, z - 0.2, post + 0.2, z + 0.2, 0, 4.6)
		end
		solid(x0, 36, x1, 77, 4.6, 5)
		free()
	end
	local first = 0
	for index, x0 in { 9, 48 } do
		local section = part(0)
		first = if index == 1 then section else first
		local x1 = x0 + 39
		cube(x0, 35, x1, 78, 0, 20, glass, 1, 0, nil, true)
		cube(
			if index == 1 then 3 else x0,
			26,
			if index == 2 then 93 else x1,
			80,
			20,
			21.6,
			smooth,
			white,
			0,
			midGrey
		)
		for k = if index == 1 then 0 else 1, 13 do
			local x = x0 + k * 3
			cube(x - 0.15, 34.7, x + 0.15, 35, 0, 20, smooth, white, 1)
			cube(x - 0.15, 78, x + 0.15, 78.3, 0, 20, smooth, white, 1)
		end
		local face = if index == 1 then 8.7 else 87
		for k = 0, 14 do
			local z = 35 + k * 3
			cube(face, z - 0.15, face + 0.3, z + 0.15, 0, 20, smooth, white, 1)
		end
		for _, y in { 6.6, 13.4 } do
			cube(
				x0 - (if index == 1 then 0.35 else 0),
				34.65,
				x1 + (if index == 2 then 0.35 else 0),
				78.35,
				y,
				y + 0.8,
				smooth,
				white,
				1,
				white
			)
		end
		for k = 0, if index == 1 then 2 else 3 do
			drum((if index == 1 then 12 else 48) + k * 12, 28, 0.45, 0.45, 8, 0, 20, smooth, white)
		end
		solid(x0, 35, x1, 78, 0, 21.6)
		solid(if index == 1 then 3 else x0, 26, if index == 2 then 93 else x1, 80, 20, 21.6)
	end
	free()
	cube(40, 34.4, 56, 34.7, 0, 3.2, glass, 2, 1)
	cube(39, 31, 57, 34.6, 3.6, 4, smooth, white, 1, white)
	part(first)
	cube(22, 44, 74, 70, 21.6, 24.4, glass, 3, 0, nil, true)
	cube(21.4, 43.4, 74.6, 70.6, 24.4, 25, smooth, white, 0, midGrey)
	cube(10, 71, 16, 77, 21.6, 23.4, smooth, grey, 1)
	cube(80, 71, 86, 77, 21.6, 23.4, smooth, grey, 1)
	solid(21.4, 43.4, 74.6, 70.6, 21.6, 25)
end

local function slips()
	for _, x in { 26, 70 } do
		local house = part(0)
		cube(x - 6, 113, x + 6, 124, bed, 12, smooth, slate)
		cube(x - 6.1, 112.9, x + 6.1, 124.1, 6.6, 11, glass, 3, 0, nil, true)
		cube(x - 6.4, 112.6, x + 6.4, 124.4, 12, 12.6, smooth, verdigris, 0, verdigris)
		solid(x - 6, 113, x + 6, 124, sea - 1, 12.6)
		part(house)
		cube(x - 4, 78, x + 4, 113, 6.6, 7, smooth, midGrey, 0, midGrey)
		cube(x - 3.9, 78, x + 3.9, 113, 7, 11, glass, 3, 0, nil, true)
		cube(x - 4.2, 78, x + 4.2, 113, 11, 11.5, smooth, white, 0, white)
		solid(x - 4.2, 78, x + 4.2, 113, 6.6, 11.5)
		part(house)
		cube(x - 5, 124, x + 5, 135, -6.4, -5.6, smooth, forest, 0, forest)
		for _, dx in { -6.6, 5.4 } do
			cube(x + dx, 131.4, x + dx + 1.2, 132.6, bed, 4, smooth, forest)
		end
		cube(x - 6.8, 131.2, x + 6.8, 132.8, 3, 4.6, smooth, forest, 0, forest)
		cube(x - 2, 131.4, x + 2, 132.6, 4.6, 6.2, smooth, charcoal, 1)
		solid(x - 6.8, 131.2, x + 6.8, 132.8, sea - 1, 4.6)
		solid(x - 5, 124, x + 5, 135, -7, -5.6)
		for _, side in { -1, 1 } do
			part(-1)
			local r0 = x + side * 9 - 0.4
			cube(r0, 135, r0 + 0.8, 186, bed, sea + 4.4, smooth, charcoal)
			solid(r0, 135, r0 + 0.8, 186, sea - 3, sea + 4.4)
			free()
			local face = if side < 0 then r0 + 0.8 else r0 - 0.3
			cube(face, 135, face + 0.3, 186, sea + 1, sea + 1.6, smooth, rubber, 1, rubber)
			cube(face, 135, face + 0.3, 186, sea + 3.2, sea + 3.8, smooth, rubber, 1, rubber)
			for k = 0, 12 do
				local z = 136 + k * 4
				local px = if side < 0 then r0 - 0.35 else r0 + 1.15
				cube(px - 0.3, z - 0.3, px + 0.3, z + 0.3, bed, sea + 5, smooth, rubber, 1)
			end
			part(-1)
			drum(x + side * 10.5, 189, 1.8, 1.8, 8, bed, sea + 4.6, smooth, charcoal)
			drum(x + side * 10.5, 189, 1.9, 1.9, 8, sea + 4.6, sea + 5, smooth, white, 1, 1, 0, white)
			solid(x + side * 10.5 - 1.9, 187.1, x + side * 10.5 + 1.9, 190.9, sea - 3, sea + 5)
		end
	end
	free()
	for k = 0, 5 do
		prop("Bench", 14 + k * 14, 30, 2)
		prop("Lantern", 13 + k * 14, 26, 0)
	end
	prop("BikeDock", 66, 30.5, 0)
	prop("NewsBox", 60, 25, 0)
	prop("FoodCart", 32, 26.5, 0)
end

builders[6] = function()
	concourse()
	slips()
end

local draw: Hospital.Draw = {
	Coat = coat,
	Frame = frame,
	Cube = cube,
	Sheet = sheet,
	Slab = slab,
	Stub = stub,
	Drum = drum,
	Beam = beam,
	Block = block,
	Solid = solid,
	Fence = fence,
	Drive = drive,
	Prop = prop,
	Part = part,
	Free = free,
	Vehicle = Landmarks.Vehicle,
}

builders[7] = function()
	Hospital.Build(draw)
end

local function stamp(id: number): Shape
	local made = blank()
	current = made
	level, piece = 0, 0
	builders[id]()
	level, piece = 0, 0
	return made
end

function Landmarks.Shape(id: number): Shape
	local known = cache[id]
	if known then
		return known
	end
	local made = stamp(id)
	cache[id] = made
	return made
end

function Landmarks.Tint(id: number, which: number): (number, number)
	local known = tints[id]
	if known then
		return smooth, known[which] or concrete
	end
	local made: { [number]: number } = {}
	tints[id] = made
	local areas: { [number]: number } = {}
	local quads = Landmarks.Shape(id).Quads
	for at = 1, #quads, Landmarks.Stride do
		local index, tone = quads[at + 16], quads[at + 14]
		if index == 0 or quads[at + 13] ~= smooth or quads[at + 12] > 4 and quads[at + 12] < 7 then
			continue
		end
		local ux, uy, uz =
			quads[at + 3] - quads[at], quads[at + 4] - quads[at + 1], quads[at + 5] - quads[at + 2]
		local vx, vy, vz =
			quads[at + 9] - quads[at], quads[at + 10] - quads[at + 1], quads[at + 11] - quads[at + 2]
		local area = math.sqrt((ux * ux + uy * uy + uz * uz) * (vx * vx + vy * vy + vz * vz))
		local key = index * 64 + tone
		local sum = (areas[key] or 0) + area
		areas[key] = sum
		if sum > (areas[-index] or 0) then
			areas[-index], made[index] = sum, tone
		end
	end
	return smooth, made[which] or concrete
end

function Landmarks.Pieces(id: number): { number }
	local shape = Landmarks.Shape(id)
	local huge = math.huge
	local boxes: { number } = {}
	for index, rest in shape.Rests do
		table.move({ huge, huge, -huge, -huge, huge, -huge, rest }, 1, 7, index * 7 - 6, boxes)
	end
	local function grow(index: number, x: number, y: number, z: number)
		local at = index * 7 - 6
		boxes[at], boxes[at + 1] = math.min(boxes[at], x), math.min(boxes[at + 1], z)
		boxes[at + 2], boxes[at + 3] = math.max(boxes[at + 2], x), math.max(boxes[at + 3], z)
		boxes[at + 4], boxes[at + 5] = math.min(boxes[at + 4], y), math.max(boxes[at + 5], y)
	end
	local quads, stride = shape.Quads, Landmarks.Stride
	for at = 1, #quads, stride do
		local index = quads[at + 16]
		if index > 0 then
			for k = 0, 3 do
				grow(index, quads[at + k * 3], quads[at + k * 3 + 1], quads[at + k * 3 + 2])
			end
		end
	end
	return boxes
end

function Landmarks.Bucket(id: number, column: number, row: number, size: number): { number }
	local shape = Landmarks.Shape(id)
	local key = column * 256 + row
	local found = shape.Cells[key]
	if found then
		return found
	end
	local list: { number } = {}
	local x0, z0 = column * size, row * size
	local x1, z1 = x0 + size, z0 + size
	local quads = shape.Quads
	for at = 1, #quads, Landmarks.Stride do
		local low = math.min(quads[at], quads[at + 3], quads[at + 6], quads[at + 9])
		local high = math.max(quads[at], quads[at + 3], quads[at + 6], quads[at + 9])
		local near = math.min(quads[at + 2], quads[at + 5], quads[at + 8], quads[at + 11])
		local far = math.max(quads[at + 2], quads[at + 5], quads[at + 8], quads[at + 11])
		if low <= x1 + 1e-3 and high >= x0 - 1e-3 and near <= z1 + 1e-3 and far >= z0 - 1e-3 then
			table.insert(list, at)
		end
	end
	shape.Cells[key] = list
	return list
end

return Landmarks
