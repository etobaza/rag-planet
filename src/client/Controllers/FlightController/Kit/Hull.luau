--!strict

local Hull = {}

export type Sink = (
	layer: number,
	tone: number,
	normal: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	cx: number,
	cy: number,
	cz: number,
	dx: number,
	dy: number,
	dz: number
) -> ()

local axes = { 3, 2, 1, 4 }
local directions = {
	{ -1, 0, 0 },
	{ 0, 0, 1 },
	{ 1, 0, 0 },
	{ 0, 0, -1 },
	{ 0, 1, 0 },
	{ 0, -1, 0 },
}
for step = 0, 15 do
	local angle = step * math.pi / 8
	table.insert(directions, { math.cos(angle), 0, math.sin(angle) })
end
Hull.Directions = directions

function Hull.Facing(
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	cx: number,
	cy: number,
	cz: number,
	dx: number,
	dy: number,
	dz: number
): number
	local ux, uy, uz = cx - ax, cy - ay, cz - az
	local vx, vy, vz = dx - bx, dy - by, dz - bz
	local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
	local length = math.sqrt(nx * nx + ny * ny + nz * nz)
	if length < 1e-9 then
		return 0
	elseif ny > 0.39 * length then
		return 5
	elseif ny < -0.39 * length then
		return 6
	end
	local step = math.round(math.atan2(nz, nx) * 8 / math.pi) % 16
	return if step % 4 == 0 then axes[step // 4 + 1] else 7 + step
end

function Hull.Polygon(
	sink: Sink,
	points: { number },
	indices: { number },
	ix: number,
	iy: number,
	iz: number,
	layer: number,
	tone: number
)
	local count = #indices
	local nx, ny, nz, mx, my, mz = 0, 0, 0, 0, 0, 0
	for k = 1, count do
		local i, j = indices[k] * 3, indices[k % count + 1] * 3
		local ax, ay, az = points[i - 2], points[i - 1], points[i]
		local bx, by, bz = points[j - 2], points[j - 1], points[j]
		nx += (ay - by) * (az + bz)
		ny += (az - bz) * (ax + bx)
		nz += (ax - bx) * (ay + by)
		mx, my, mz = mx + ax, my + ay, mz + az
	end
	local flip = nx * (mx / count - ix) + ny * (my / count - iy) + nz * (mz / count - iz) < 0
	local function corner(k: number): (number, number, number)
		local at = indices[if flip then count - k + 1 else k] * 3
		return points[at - 2], points[at - 1], points[at]
	end
	local ax, ay, az = corner(1)
	for k = 2, count - 1, 2 do
		local bx, by, bz = corner(k)
		local cx, cy, cz = corner(k + 1)
		local dx, dy, dz = cx, cy, cz
		if k + 2 <= count then
			dx, dy, dz = corner(k + 2)
		end
		local normal = Hull.Facing(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		if normal > 0 then
			sink(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		end
	end
end

function Hull.Solid(sink: Sink, points: { number }, faces: { { number } }, layer: number, tone: number)
	local count = #points // 3
	local ix, iy, iz = 0, 0, 0
	for at = 1, #points, 3 do
		ix, iy, iz = ix + points[at], iy + points[at + 1], iz + points[at + 2]
	end
	ix, iy, iz = ix / count, iy / count, iz / count
	for _, face in faces do
		Hull.Polygon(sink, points, face, ix, iy, iz, layer, tone)
	end
end

function Hull.Beam(
	sink: Sink,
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
	ends: boolean?
)
	local dx, dz = x1 - x0, z1 - z0
	local length = math.sqrt(dx * dx + dz * dz)
	local px, pz = 0, 0
	if length > 1e-6 then
		px, pz = -dz / length * wide / 2, dx / length * wide / 2
	else
		px = wide / 2
	end
	local h = deep / 2
	local points = {
		x0 - px,
		y0 - h,
		z0 - pz,
		x0 + px,
		y0 - h,
		z0 + pz,
		x0 + px,
		y0 + h,
		z0 + pz,
		x0 - px,
		y0 + h,
		z0 - pz,
		x1 - px,
		y1 - h,
		z1 - pz,
		x1 + px,
		y1 - h,
		z1 + pz,
		x1 + px,
		y1 + h,
		z1 + pz,
		x1 - px,
		y1 + h,
		z1 - pz,
	}
	local faces = { { 1, 2, 6, 5 }, { 2, 3, 7, 6 }, { 3, 4, 8, 7 }, { 4, 1, 5, 8 } }
	if ends then
		table.insert(faces, { 1, 2, 3, 4 })
		table.insert(faces, { 5, 6, 7, 8 })
	end
	Hull.Solid(sink, points, faces, layer, tone)
end

function Hull.Clip(
	sink: Sink,
	lift: number,
	layer: number,
	tone: number,
	normal: number,
	corners: { number },
	x0: number,
	z0: number,
	x1: number,
	z1: number
)
	local direction = directions[normal]
	local polygon = table.clone(corners)
	local low, high = math.huge, -math.huge
	local near, far = math.huge, -math.huge
	for at = 1, 12, 3 do
		polygon[at] -= direction[1] * lift
		polygon[at + 1] -= direction[2] * lift
		polygon[at + 2] -= direction[3] * lift
		low, high = math.min(low, polygon[at]), math.max(high, polygon[at])
		near, far = math.min(near, polygon[at + 2]), math.max(far, polygon[at + 2])
	end
	if low > x1 + 1e-4 or high < x0 - 1e-4 or near > z1 + 1e-4 or far < z0 - 1e-4 then
		return
	end
	if high - low < 1e-4 then
		if
			(math.abs(low - x1) < 1e-4 and direction[1] < 0.5)
			or (math.abs(low - x0) < 1e-4 and direction[1] > -0.5)
		then
			return
		end
	elseif low >= x1 - 1e-4 or high <= x0 + 1e-4 then
		return
	end
	if far - near < 1e-4 then
		if
			(math.abs(near - z1) < 1e-4 and direction[3] < 0.5)
			or (math.abs(near - z0) < 1e-4 and direction[3] > -0.5)
		then
			return
		end
	elseif near >= z1 - 1e-4 or far <= z0 + 1e-4 then
		return
	end
	if low < x0 - 1e-4 or high > x1 + 1e-4 or near < z0 - 1e-4 or far > z1 + 1e-4 then
		for plane = 1, 4 do
			local axis = if plane <= 2 then 0 else 2
			local limit = if plane == 1 then x0 elseif plane == 2 then x1 elseif plane == 3 then z0 else z1
			local keep = if plane % 2 == 1 then 1 else -1
			local out: { number } = {}
			local count = #polygon // 3
			for k = 0, count - 1 do
				local a, b = k * 3, (k + 1) % count * 3
				local sa = (polygon[a + 1 + axis] - limit) * keep + 1e-6
				local sb = (polygon[b + 1 + axis] - limit) * keep + 1e-6
				if sa >= 0 then
					table.move(polygon, a + 1, a + 3, #out + 1, out)
				end
				if (sa >= 0) ~= (sb >= 0) then
					local t = sa / (sa - sb)
					for n = 1, 3 do
						table.insert(out, polygon[a + n] + (polygon[b + n] - polygon[a + n]) * t)
					end
				end
			end
			polygon = out
			if #polygon < 9 then
				return
			end
		end
	end
	local p = polygon
	local count = #p // 3
	for k = 2, count - 1, 2 do
		local b, c = (k - 1) * 3, k * 3
		local d = if k + 2 <= count then (k + 1) * 3 else c
		local ax, ay, az = p[1], p[2], p[3]
		local bx, by, bz = p[b + 1], p[b + 2], p[b + 3]
		local cx, cy, cz = p[c + 1], p[c + 2], p[c + 3]
		local dx, dy, dz = p[d + 1], p[d + 2], p[d + 3]
		local area = Hull.Facing(ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		local spread = math.max(math.abs(cx - ax), math.abs(cz - az), math.abs(cy - ay))
		if area > 0 and spread > 0.01 then
			sink(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		end
	end
end

return Hull
