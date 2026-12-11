--!strict

local CityLayout = {
	Span = 6,
	Crown = 0.84,
	None = 0,
	Alley = 1,
	Street = 2,
	Wide = 3,
	Avenue = 4,
	Half = table.freeze({ 0, 5, 10, 16.5, 19 }),
	Walk = table.freeze({ 0, 0, 7, 8, 9 }),
	Strait = 5,
	Bridges = 24,
	Causeway = -10,
	Core = 1,
	Midtown = 2,
	Homes = 3,
	Worn = 4,
	Projects = 5,
	Loft = 6,
	Industrial = 7,
	Outskirts = 8,
	Clearing = table.freeze({ -6, 12, -4, 13 }),
}
export type Site = {
	Kind: string,
	X: number,
	Z: number,
	Seed: number,
	Size: number,
	Class: { number },
	Half: { number },
	Walk: { number },
	Solid: { boolean },
	Open: { boolean },
	Deck: { number },
	Beyond: { number },
	Reach: { number },
	Stride: { number },
	Tower: { number }?,
	Front: number,
	District: number,
	Landmark: number,
	Shore: number,
	Spot: { number },
	Clear: boolean?,
}
local span = CityLayout.Span
local period = 11
local avenues = { [0] = true, [4] = true, [7] = true }
local strips = { -1, 0, 0, 0, 0, 1, 1, 1, 2, 2, 2 }
local cosine = { 1, 0, -1, 0 }
local sine = { 0, 1, 0, -1 }

function CityLayout.Hash(x: number, z: number, seed: number): number
	local bits = bit32.bxor(
		bit32.band(x * 73856093, 0xffffffff),
		bit32.band(z * 19349663, 0xffffffff),
		seed * 83492791
	)
	bits = bit32.bxor(bits, bit32.rshift(bits, 16))
	bits = bit32.band(bit32.band(bits, 65535) * 40503 + bit32.lshift(bits, 9), 0xffffffff)
	return bit32.bxor(bits, bit32.rshift(bits, 13)) / 4294967296
end

function CityLayout.Turn(side: number, along: number, out: number): (number, number)
	local c, s = cosine[side + 1], sine[side + 1]
	return along * c + out * s, out * c - along * s
end

function CityLayout.Band(x: number, seed: number): number
	local shifted = x + seed * 7
	local slot = shifted % period
	return (shifted - slot) / period * 3 + strips[slot + 1]
end

local function green(band: number, z: number, seed: number): boolean
	local first = CityLayout.Band(-5 - seed % 4, seed)
	local top = seed % 9 - 14
	if (band == first or band == first + 1) and z >= top and z < top + 14 then
		return true
	end
	return CityLayout.Hash(band, z // 2, seed + 73) < 0.03 or CityLayout.Hash(band, z, seed + 71) < 0.035
end

local function banks(z: number, seed: number, radius: number): (number, number, number)
	local v = z / radius
	if math.abs(v) >= 0.96 then
		return math.huge, -math.huge, -math.huge
	end
	local taper = math.sqrt(1 - math.abs(v) ^ 2.6)
	local east = radius * 0.14 * taper + 3 * math.sin(z * 0.092 + seed) + z * 0.1
	local west = -radius * 0.5 * taper
		+ 1.6 * math.sin(z * 0.21 + seed)
		+ 2.4 * math.sin(z * 0.057 + seed * 1.7)
	local reach = 1 - (math.abs(v + 0.1) / 0.72) ^ 2.4
	local far = if reach > 0
		then radius * 0.62 * math.sqrt(reach) + 2 * math.sin(z * 0.17 + seed * 3)
		else -math.huge
	return west, east, far
end

function CityLayout.Banks(z: number, seed: number, radius: number): (number, number, number)
	return banks(z, seed, radius)
end

local function channel(x: number, z: number, seed: number, radius: number): boolean
	local _, east, far = banks(z, seed, radius)
	return x > east and x <= east + CityLayout.Strait and far > east + CityLayout.Strait
end

local landmarks = {
	{ X = 16, Z = -25, W = 2, D = 2, Land = "LLLL" },
	{ X = 10, Z = 8, W = 2, D = 3, Land = "WLWLWL" },
	{ X = 36, Z = -16, W = 3, D = 13, Land = string.rep("L", 39) },
	{ X = 3, Z = -10, W = 1, D = 2, Land = "LL" },
	{ X = -4, Z = -48, W = 1, D = 2, Land = "WW" },
	{ X = 3, Z = 46, W = 1, D = 2, Land = "LW" },
	{ X = -5, Z = 14, W = 2, D = 1, Land = "LL" },
}

local function spans(x: number, line: number, seed: number, radius: number): boolean
	if line % CityLayout.Bridges == 5 then
		return channel(x, line, seed, radius) and channel(x, line + 1, seed, radius)
	elseif line ~= CityLayout.Causeway or x >= landmarks[3].X then
		return false
	end
	local _, _, north = banks(line, seed, radius)
	local _, _, south = banks(line + 1, seed, radius)
	return x > math.max(north, south)
end

function CityLayout.Deck(x: number, line: number, seed: number, radius: number): (number, number, number)
	if not spans(x, line, seed, radius) then
		return 0, 0, 0
	end
	local west, east = 0, 0
	while spans(x - west - 1, line, seed, radius) do
		west += 1
	end
	while spans(x + east + 1, line, seed, radius) do
		east += 1
	end
	local style = if line == CityLayout.Causeway then 3 elseif line < 0 then 2 else 1
	return west + 1, west + east + 1, style
end

function CityLayout.Origin(id: number): (number, number, number, number)
	local site = landmarks[id]
	return site.X, site.Z, site.W, site.D
end

CityLayout.Landmarks = #landmarks

function CityLayout.Landmark(x: number, z: number): (number, number, number, boolean)
	for id, site in landmarks do
		local i, k = x - site.X, z - site.Z
		if i >= 0 and k >= 0 and i < site.W and k < site.D then
			local at = k * site.W + i + 1
			return id, i, k, string.sub(site.Land, at, at) == "L"
		end
	end
	return 0, 0, 0, false
end

function CityLayout.Cleared(x: number, z: number): boolean
	local clearing = CityLayout.Clearing
	return x >= clearing[1] and x <= clearing[3] and z >= clearing[2] and z <= clearing[4]
end

local function fused(x: number, z: number, dx: number, dz: number): boolean
	local id, _, _, land = CityLayout.Landmark(x, z)
	local other, _, _, solid = CityLayout.Landmark(x + dx, z + dz)
	return id > 0 and id == other and land and solid
end

function CityLayout.Kind(x: number, z: number, seed: number, radius: number): string
	if math.abs(x) > radius or math.abs(z) > radius then
		return "Wild"
	end
	local id, _, _, land = CityLayout.Landmark(x, z)
	if id > 0 and land then
		return "Plaza"
	end
	local west, east, far = banks(z, seed, radius)
	if (x < west or x > east) and (x <= east + CityLayout.Strait or x > far) then
		return "Water"
	end
	if green(CityLayout.Band(x, seed), z, seed) then
		return "Park"
	end
	return if CityLayout.Hash(x, z, seed + 61) < 0.022 then "Plaza" else "Tower"
end

local function urban(kind: string): boolean
	return kind == "Tower" or kind == "Park" or kind == "Plaza"
end

function CityLayout.Meridian(line: number, z: number, seed: number, radius: number): number
	local west, east = CityLayout.Kind(line, z, seed, radius), CityLayout.Kind(line + 1, z, seed, radius)
	if not (urban(west) or urban(east)) or (west == "Park" and east == "Park") or fused(line, z, 1, 0) then
		return CityLayout.None
	end
	if avenues[(line + seed * 7) % period] then
		return CityLayout.Avenue
	end
	if not (urban(west) and urban(east)) then
		return CityLayout.Street
	end
	local roll = CityLayout.Hash(line, z // 2, seed + 83)
	if west ~= "Tower" or east ~= "Tower" then
		return if roll < 0.5 then CityLayout.None else CityLayout.Street
	end
	return if roll < 0.4 then CityLayout.None elseif roll < 0.7 then CityLayout.Alley else CityLayout.Street
end

function CityLayout.Parallel(x: number, line: number, seed: number, radius: number): number
	local north, south = CityLayout.Kind(x, line, seed, radius), CityLayout.Kind(x, line + 1, seed, radius)
	local crossing = line % CityLayout.Bridges == 5
	if not (urban(north) or urban(south)) then
		return if spans(x, line, seed, radius) then CityLayout.Wide else CityLayout.None
	end
	if line == CityLayout.Causeway then
		local _, east = banks(line, seed, radius)
		crossing = x > east + CityLayout.Strait
	end
	if (north == "Park" and south == "Park") or fused(x, line, 0, 1) then
		return CityLayout.None
	end
	if crossing or CityLayout.Hash(line, 77, seed + 5) < 0.22 then
		return CityLayout.Wide
	end
	local band = CityLayout.Band(x, seed)
	local joined = north == "Tower"
		and south == "Tower"
		and (line + band) % 2 == 0
		and CityLayout.Hash(band, line, seed + 89) < 0.3
	return if joined then CityLayout.None else CityLayout.Street
end

function CityLayout.Edge(x: number, z: number, side: number, seed: number, radius: number): number
	if side == 0 then
		return CityLayout.Parallel(x, z, seed, radius)
	elseif side == 1 then
		return CityLayout.Meridian(x, z, seed, radius)
	elseif side == 2 then
		return CityLayout.Parallel(x, z - 1, seed, radius)
	end
	return CityLayout.Meridian(x - 1, z, seed, radius)
end

local function plot(
	x: number,
	z: number,
	seed: number,
	radius: number,
	cell: number
): (number, number, number, number, number, number, number)
	local classes, gaps = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	local shops = 0
	local start = if CityLayout.Hash(x, z, seed + 211) < 0.25
		then math.floor(CityLayout.Hash(z, x, seed + 211) * 4)
		else z % 2 * 2
	local front, best = start, -1
	for step = 0, 3 do
		local side = (start + step) % 4
		local class = CityLayout.Edge(x, z, side, seed, radius)
		classes[side + 1], gaps[side + 1] = class, CityLayout.Half[class + 1] + CityLayout.Walk[class + 1]
		if class > best then
			front, best = side, class
		end
		if class >= CityLayout.Street then
			shops += bit32.lshift(1, side)
		end
	end
	local left, right, back = (front + 3) % 4, (front + 1) % 4, (front + 2) % 4
	local room = cell - gaps[left + 1] - gaps[right + 1]
	local yard = if CityLayout.Hash(x, z, seed + 223) < 0.55
		then 0
		else (1 + math.floor(CityLayout.Hash(z, x, seed + 227) * 3)) * span
	local wide = math.clamp((room - yard) // span * span, 4 * span, 12 * span)
	local deep = math.min(
		math.round((26 + CityLayout.Hash(z, x, seed + 3) * 24) / span) * span,
		(cell - gaps[front + 1] - gaps[back + 1]) // span * span
	)
	local low, high = gaps[left + 1] + wide / 2 - cell / 2, cell / 2 - gaps[right + 1] - wide / 2
	local near, far = classes[left + 1], classes[right + 1]
	local along = if CityLayout.Hash(x, z, seed + 229) < 0.5 then low else high
	if (near == 0) ~= (far == 0) then
		along = if near == 0 then low else high
	elseif near ~= far then
		along = if near > far then low else high
	end
	local flush = 0
	if along == low and near == 0 then
		flush += bit32.lshift(1, left)
	end
	if along == high and far == 0 then
		flush += bit32.lshift(1, right)
	end
	local ox, oz = CityLayout.Turn(front, along, cell / 2 - gaps[front + 1] - deep / 2)
	if front % 2 == 0 then
		return wide, deep, ox, oz, front, flush, shops
	end
	return deep, wide, ox, oz, front, flush, shops
end

local function peaks(x: number, z: number): (number, number)
	return math.exp(-(((x + 6) / 6) ^ 2 + ((z - 30) / 7) ^ 2)),
		math.exp(-(((x + 9) / 8) ^ 2 + ((z + 2) / 10) ^ 2))
end

function CityLayout.District(x: number, z: number, seed: number, radius: number): number
	local _, east = banks(z, seed, radius)
	local patch = CityLayout.Hash(CityLayout.Band(x, seed), z // 6, seed + 97)
	if x > east then
		if x - east - CityLayout.Strait <= 2 then
			return CityLayout.Industrial
		end
		return if patch < 0.2 then CityLayout.Worn else CityLayout.Outskirts
	end
	local down, mid = peaks(x, z)
	if down > 0.4 then
		return CityLayout.Core
	elseif mid > 0.4 then
		return CityLayout.Midtown
	elseif east - x < 2 and z > -30 and z < 22 then
		return CityLayout.Industrial
	elseif z > 12 and z < 21 then
		return CityLayout.Loft
	elseif z < -34 then
		return CityLayout.Outskirts
	elseif patch < 0.1 then
		return CityLayout.Projects
	end
	return if patch < 0.24 then CityLayout.Worn else CityLayout.Homes
end

function CityLayout.Tower(
	x: number,
	z: number,
	seed: number,
	radius: number,
	cell: number
): (number, number, number, number)
	local noise = CityLayout.Hash(x, z, seed)
	local district = CityLayout.District(x, z, seed, radius)
	local down, mid = peaks(x, z)
	local tall = 10 + (0.1 + down + mid * 0.85) * (16 + noise ^ 1.7 * 243)
	local avenue = CityLayout.Meridian(x, z, seed, radius) == CityLayout.Avenue
		or CityLayout.Meridian(x - 1, z, seed, radius) == CityLayout.Avenue
	local height = (12 + noise * 20) * (if avenue then 1.5 else 1)
	if district <= CityLayout.Midtown then
		height = tall * (if avenue then 1.25 else 0.9)
	elseif district == CityLayout.Homes then
		height = math.max(tall, if avenue then 42 + noise * 54 else 14 + noise * 22)
	elseif district == CityLayout.Worn then
		height = 12 + noise * 22
	elseif district == CityLayout.Projects then
		height = 72 + math.floor(noise * 3) * span
	elseif district == CityLayout.Loft then
		height = 24 + noise * 36
	elseif district == CityLayout.Industrial then
		height = 12 + noise * 18
	end
	if (x == -6 and z == 30) or (x == -9 and z == -2) then
		height = if z > 0 then 420 else 384
	end
	local width, depth = plot(x, z, seed, radius, cell)
	return width, math.clamp(math.round(height / span), 2, 70) * span, depth, noise
end

function CityLayout.Lot(
	x: number,
	z: number,
	seed: number,
	radius: number,
	cell: number
): (number, number, number, number, number)
	local w, d, ox, oz, front, flush, shops = plot(x, z, seed, radius, cell)
	local blind = 0
	for side = 0, 3 do
		local nx, nz = x + sine[side + 1], z + cosine[side + 1]
		if
			not bit32.btest(flush, bit32.lshift(1, side))
			or CityLayout.Kind(nx, nz, seed, radius) ~= "Tower"
		then
			continue
		end
		local pw, pd, px, pz, _, other = plot(nx, nz, seed, radius, cell)
		local apart = if side % 2 == 0
			then math.abs(px - ox) - (w + pw) / 2
			else math.abs(pz - oz) - (d + pd) / 2
		if apart < -1 and bit32.btest(other, bit32.lshift(1, (side + 2) % 4)) then
			blind += bit32.lshift(1, side)
		end
	end
	return ox, oz, front, blind, shops
end

function CityLayout.Describe(x: number, z: number, seed: number, radius: number, cell: number): Site
	local kind = CityLayout.Kind(x, z, seed, radius)
	local mark, column, row = CityLayout.Landmark(x, z)
	local classes, halves, walks, reach, stride = {}, {}, {}, {}, {}
	local solid: { boolean }, open: { boolean } = {}, {}
	local near, nearCount, nearStyle = CityLayout.Deck(x, z, seed, radius)
	local far, farCount, farStyle = CityLayout.Deck(x, z - 1, seed, radius)
	for side = 0, 3 do
		local class = CityLayout.Edge(x, z, side, seed, radius)
		classes[side + 1] = class
		local beside = CityLayout.Kind(x + sine[side + 1], z + cosine[side + 1], seed, radius)
		solid[side + 1], open[side + 1] = beside == "Tower", beside == "Water"
		halves[side + 1], walks[side + 1] = CityLayout.Half[class + 1], CityLayout.Walk[class + 1]
	end
	local beyond = {
		CityLayout.Meridian(x, z + 1, seed, radius),
		CityLayout.Meridian(x - 1, z + 1, seed, radius),
		CityLayout.Parallel(x + 1, z - 1, seed, radius),
		CityLayout.Parallel(x + 1, z, seed, radius),
		CityLayout.Meridian(x - 1, z - 1, seed, radius),
		CityLayout.Meridian(x, z - 1, seed, radius),
		CityLayout.Parallel(x - 1, z, seed, radius),
		CityLayout.Parallel(x - 1, z - 1, seed, radius),
	}
	for index, class in beyond do
		reach[index], stride[index] = CityLayout.Half[class + 1], CityLayout.Walk[class + 1]
	end
	local shore = 0
	for side = 0, 3 do
		local id, _, _, land = CityLayout.Landmark(x + sine[side + 1], z + cosine[side + 1])
		if land then
			shore = id
		end
	end
	local tower: { number }? = nil
	local front = 0
	if kind == "Tower" then
		local w, d, ox, oz, facing = plot(x, z, seed, radius, cell)
		tower, front = { ox - w / 2, ox + w / 2, oz - d / 2, oz + d / 2 }, facing
	end
	return {
		Kind = kind,
		Clear = kind == "Park" and CityLayout.Cleared(x, z),
		X = x,
		Z = z,
		Seed = seed,
		Size = cell,
		Class = classes,
		Half = halves,
		Walk = walks,
		Solid = solid,
		Open = open,
		Deck = { near, nearCount, far, farCount, nearStyle, farStyle },
		Beyond = beyond,
		Reach = reach,
		Stride = stride,
		Tower = tower,
		Front = front,
		District = CityLayout.District(x, z, seed, radius),
		Landmark = mark,
		Shore = shore,
		Spot = { column, row },
	}
end

function CityLayout.Cells(w: number, h: number, d: number): (number, number, number)
	return math.max(2, math.round(w / span)), math.round(h / span), math.max(2, math.round(d / span))
end

function CityLayout.Shoulder(h: number, noise: number): number
	local layers = math.round(h / span)
	return math.clamp(math.round(layers * (if noise > 0.46 then 0.78 else 0.94)), 1, layers) * span
end

local function slab(origin: number, delta: number, low: number, high: number): (number, number)
	if math.abs(delta) < 1e-9 then
		if origin < low or origin > high then
			return 2, -1
		end
		return -math.huge, math.huge
	end
	local a, b = (low - origin) / delta, (high - origin) / delta
	return math.min(a, b), math.max(a, b)
end

function CityLayout.Contact(
	x: number,
	y: number,
	z: number,
	dx: number,
	dy: number,
	dz: number,
	centerX: number,
	centerZ: number,
	width: number,
	height: number,
	depth: number
): (number?, number)
	local a, b = slab(x - centerX, dx, -width / 2 - 0.65, width / 2 + 0.65)
	local c, d = slab(y, dy, -1, height + 0.8)
	local e, f = slab(z - centerZ, dz, -depth / 2 - 0.65, depth / 2 + 0.65)
	local enter, leave = math.max(a, c, e, 0), math.min(b, d, f)
	return if enter <= math.min(leave, 1) then enter else nil, leave
end

function CityLayout.Trace(
	x: number,
	z: number,
	dx: number,
	dz: number,
	cell: number,
	radius: number,
	visit: (number, number) -> boolean
)
	local edge = (radius + 0.5) * cell
	local ax, bx = slab(x, dx, -edge, edge)
	local az, bz = slab(z, dz, -edge, edge)
	local begin, finish = math.max(0, ax, az), math.min(1, bx, bz)
	if begin > finish then
		return
	end
	local ix = math.clamp(math.floor((x + dx * begin) / cell + 0.5), -radius, radius)
	local iz = math.clamp(math.floor((z + dz * begin) / cell + 0.5), -radius, radius)
	local sx, sz = math.sign(dx), math.sign(dz)
	local tx = if sx == 0 then math.huge else ((ix + sx * 0.5) * cell - x) / dx
	local tz = if sz == 0 then math.huge else ((iz + sz * 0.5) * cell - z) / dz
	local stepX = if sx == 0 then math.huge else cell / math.abs(dx)
	local stepZ = if sz == 0 then math.huge else cell / math.abs(dz)
	while math.abs(ix) <= radius and math.abs(iz) <= radius do
		if visit(ix, iz) or math.min(tx, tz) > finish then
			break
		end
		local moveX, moveZ = tx <= tz, tz <= tx
		if moveX then
			ix, tx = ix + sx, tx + stepX
		end
		if moveZ then
			iz, tz = iz + sz, tz + stepZ
		end
	end
end

return table.freeze(CityLayout)
