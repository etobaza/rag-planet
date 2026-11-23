--!strict

local CityLayout = { Span = 6, Crown = 0.84 }
local span = CityLayout.Span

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

function CityLayout.Kind(x: number, z: number, seed: number, radius: number): string
	local shoreline = 14 + 3 * math.sin(z * 0.092 + seed) + z * 0.14
	if x > shoreline and x < shoreline + 5 then
		return "Water"
	end
	if (x / radius) ^ 2 + (z / radius) ^ 2 > 1 then
		return "Wild"
	end
	if (x + seed) % 13 == 0 and (z + seed) % 9 < 3 then
		return "Park"
	end
	return "Tower"
end

function CityLayout.Tower(x: number, z: number, seed: number): (number, number, number, number)
	local noise = CityLayout.Hash(x, z, seed)
	local core = math.exp(-((x / 14) ^ 2 + (z / 19) ^ 2))
	local height = 10 + (0.14 + core) * (16 + noise ^ 1.7 * 243)
	if x % 12 == 0 and z % 11 == 0 then
		height *= 1.65
	end
	height = math.max(2, math.round(height / span)) * span
	local width = math.round((24 + noise * 25) / span) * span
	local depth = math.round((26 + CityLayout.Hash(z, x, seed + 3) * 24) / span) * span
	return width, height, depth, noise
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
): number?
	local a, b = slab(x - centerX, dx, -width / 2 - 0.65, width / 2 + 0.65)
	local c, d = slab(y, dy, -1, height + 0.8)
	local e, f = slab(z - centerZ, dz, -depth / 2 - 0.65, depth / 2 + 0.65)
	local enter = math.max(a, c, e, 0)
	return if enter <= math.min(b, d, f, 1) then enter else nil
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
