--!strict
--!native

local Structure = {}

export type Grid = {
	NX: number,
	NY: number,
	NZ: number,
	SX: number,
	SY: number,
	SZ: number,
	W: number,
	H: number,
	D: number,
	Count: number,
	Bytes: number,
	Reach: number,
}

local bitCounts = table.create(256, 0)
for value = 1, 255 do
	bitCounts[value + 1] = bitCounts[bit32.rshift(value, 1) + 1] + bit32.band(value, 1)
end

local function live(mask: buffer, index: number): boolean
	return bit32.btest(buffer.readu8(mask, bit32.rshift(index, 3)), bit32.lshift(1, bit32.band(index, 7)))
end

local function mark(mask: buffer, index: number)
	local at = bit32.rshift(index, 3)
	buffer.writeu8(mask, at, bit32.bor(buffer.readu8(mask, at), bit32.lshift(1, bit32.band(index, 7))))
end

local function clear(mask: buffer, index: number)
	local at = bit32.rshift(index, 3)
	local keep = 255 - bit32.lshift(1, bit32.band(index, 7))
	buffer.writeu8(mask, at, bit32.band(buffer.readu8(mask, at), keep))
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

function Structure.Grid(w: number, h: number, d: number, nx: number, ny: number, nz: number): Grid
	local sx, sy, sz = w / nx, h / ny, d / nz
	local count = nx * ny * nz
	return table.freeze({
		NX = nx,
		NY = ny,
		NZ = nz,
		SX = sx,
		SY = sy,
		SZ = sz,
		W = w,
		H = h,
		D = d,
		Count = count,
		Bytes = math.ceil(count / 8),
		Reach = math.sqrt(sx * sx + sy * sy + sz * sz) / 2,
	})
end

function Structure.Full(grid: Grid): buffer
	local mask = buffer.create(grid.Bytes)
	buffer.fill(mask, 0, 255)
	local tail = grid.Count % 8
	if tail > 0 then
		buffer.writeu8(mask, grid.Bytes - 1, bit32.lshift(1, tail) - 1)
	end
	return mask
end

function Structure.Count(mask: buffer): number
	local total = 0
	for at = 0, buffer.len(mask) - 1 do
		total += bitCounts[buffer.readu8(mask, at) + 1]
	end
	return total
end

function Structure.Index(grid: Grid, i: number, j: number, k: number): number
	return i + grid.NX * (k + grid.NZ * j)
end

function Structure.Live(grid: Grid, mask: buffer, i: number, j: number, k: number): boolean
	if i < 0 or j < 0 or k < 0 or i >= grid.NX or j >= grid.NY or k >= grid.NZ then
		return false
	end
	return live(mask, i + grid.NX * (k + grid.NZ * j))
end

local function engulfs(grid: Grid, x: number, y: number, z: number, radius: number): boolean
	local fx = math.max(math.abs(x + grid.W / 2), math.abs(x - grid.W / 2))
	local fy = math.max(math.abs(y), math.abs(y - grid.H))
	local fz = math.max(math.abs(z + grid.D / 2), math.abs(z - grid.D / 2))
	return fx * fx + fy * fy + fz * fz <= radius * radius
end

function Structure.Carve(
	grid: Grid,
	mask: buffer,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number,
	radius: number
): number
	local ux, uy, uz = bx - ax, by - ay, bz - az
	local span = ux * ux + uy * uy + uz * uz
	if span == 0 and engulfs(grid, ax, ay, az, radius) then
		local removed = Structure.Count(mask)
		buffer.fill(mask, 0, 0)
		return removed
	end
	local reach = math.max(radius, grid.Reach)
	local sx, sy, sz = grid.SX, grid.SY, grid.SZ
	local halfW, halfD = grid.W / 2, grid.D / 2
	local nx, nz = grid.NX, grid.NZ
	local i0 = math.max(0, math.floor((math.min(ax, bx) - reach + halfW) / sx))
	local i1 = math.min(nx - 1, math.floor((math.max(ax, bx) + reach + halfW) / sx))
	local j0 = math.max(0, math.floor((math.min(ay, by) - reach) / sy))
	local j1 = math.min(grid.NY - 1, math.floor((math.max(ay, by) + reach) / sy))
	local k0 = math.max(0, math.floor((math.min(az, bz) - reach + halfD) / sz))
	local k1 = math.min(nz - 1, math.floor((math.max(az, bz) + reach + halfD) / sz))
	local limit = reach * reach
	local removed = 0
	for j = j0, j1 do
		local cy = (j + 0.5) * sy - ay
		for k = k0, k1 do
			local cz = (k + 0.5) * sz - halfD - az
			local row = nx * (k + nz * j)
			for i = i0, i1 do
				local cx = (i + 0.5) * sx - halfW - ax
				local t = if span > 0 then math.clamp((cx * ux + cy * uy + cz * uz) / span, 0, 1) else 0
				local ex, ey, ez = cx - ux * t, cy - uy * t, cz - uz * t
				if ex * ex + ey * ey + ez * ez <= limit and live(mask, row + i) then
					clear(mask, row + i)
					removed += 1
				end
			end
		end
	end
	return removed
end

local function flood(grid: Grid, mask: buffer): buffer
	local nx, ny, nz = grid.NX, grid.NY, grid.NZ
	local layer = nx * nz
	local held = buffer.create(grid.Bytes)
	local stack = table.create(layer)
	local size = 0
	local function reach(index: number)
		if live(mask, index) and not live(held, index) then
			mark(held, index)
			size += 1
			stack[size] = index
		end
	end
	for index = 0, layer - 1 do
		reach(index)
	end
	while size > 0 do
		local index = stack[size]
		size -= 1
		local i = index % nx
		local k = (index // nx) % nz
		local j = index // layer
		if i > 0 then
			reach(index - 1)
		end
		if i < nx - 1 then
			reach(index + 1)
		end
		if k > 0 then
			reach(index - nx)
		end
		if k < nz - 1 then
			reach(index + nx)
		end
		if j > 0 then
			reach(index - layer)
		end
		if j < ny - 1 then
			reach(index + layer)
		end
	end
	return held
end

local function drop(mask: buffer, fallen: buffer?, first: number, last: number): number
	local removed = 0
	for index = first, last do
		if live(mask, index) then
			clear(mask, index)
			removed += 1
			if fallen then
				mark(fallen, index)
			end
		end
	end
	return removed
end

function Structure.Settle(grid: Grid, mask: buffer, strength: number, fallen: buffer?): number
	if fallen then
		buffer.fill(fallen, 0, 0)
	end
	local held = flood(grid, mask)
	local removed = 0
	for at = 0, grid.Bytes - 1 do
		local before, after = buffer.readu8(mask, at), buffer.readu8(held, at)
		if before ~= after then
			removed += bitCounts[before + 1] - bitCounts[after + 1]
			buffer.writeu8(mask, at, after)
			if fallen then
				buffer.writeu8(fallen, at, before - after)
			end
		end
	end
	local layer = grid.NX * grid.NZ
	local capacity = strength * grid.NY
	local load = 0
	for j = grid.NY - 1, 0, -1 do
		local standing = 0
		for index = j * layer, (j + 1) * layer - 1 do
			if live(mask, index) then
				standing += 1
			end
		end
		if load > standing * capacity then
			removed += drop(mask, fallen, (j + 1) * layer, grid.Count - 1)
			load = 0
		end
		load += standing
	end
	return removed
end

function Structure.Trace(
	grid: Grid,
	mask: buffer,
	ox: number,
	oy: number,
	oz: number,
	dx: number,
	dy: number,
	dz: number
): number?
	local nx, ny, nz = grid.NX, grid.NY, grid.NZ
	local x, y, z = (ox + grid.W / 2) / grid.SX, oy / grid.SY, (oz + grid.D / 2) / grid.SZ
	local vx, vy, vz = dx / grid.SX, dy / grid.SY, dz / grid.SZ
	local a, b = slab(x, vx, 0, nx)
	local c, d = slab(y, vy, 0, ny)
	local e, f = slab(z, vz, 0, nz)
	local enter, leave = math.max(a, c, e, 0), math.min(b, d, f, 1)
	if enter > leave then
		return nil
	end
	local i = math.clamp(math.floor(x + vx * enter), 0, nx - 1)
	local j = math.clamp(math.floor(y + vy * enter), 0, ny - 1)
	local k = math.clamp(math.floor(z + vz * enter), 0, nz - 1)
	local stepX, stepY, stepZ = math.sign(vx), math.sign(vy), math.sign(vz)
	local tx = if vx > 0 then (i + 1 - x) / vx elseif vx < 0 then (i - x) / vx else math.huge
	local ty = if vy > 0 then (j + 1 - y) / vy elseif vy < 0 then (j - y) / vy else math.huge
	local tz = if vz > 0 then (k + 1 - z) / vz elseif vz < 0 then (k - z) / vz else math.huge
	local deltaX = if vx ~= 0 then 1 / math.abs(vx) else math.huge
	local deltaY = if vy ~= 0 then 1 / math.abs(vy) else math.huge
	local deltaZ = if vz ~= 0 then 1 / math.abs(vz) else math.huge
	local t = enter
	while i >= 0 and i < nx and j >= 0 and j < ny and k >= 0 and k < nz do
		if live(mask, i + nx * (k + nz * j)) then
			return t
		end
		t = math.min(tx, ty, tz)
		if t > leave then
			return nil
		end
		if tx <= ty and tx <= tz then
			i += stepX
			tx += deltaX
		elseif ty <= tz then
			j += stepY
			ty += deltaY
		else
			k += stepZ
			tz += deltaZ
		end
	end
	return nil
end

local function profile(grid: Grid, mask: buffer, i: number, k: number, runs: { number }): string
	table.clear(runs)
	local start = -1
	for j = 0, grid.NY do
		local solid = j < grid.NY and live(mask, i + grid.NX * (k + grid.NZ * j))
		if solid and start < 0 then
			start = j
		elseif not solid and start >= 0 then
			table.insert(runs, start)
			table.insert(runs, j)
			start = -1
		end
	end
	return table.concat(runs, ",")
end

function Structure.Boxes(grid: Grid, mask: buffer, out: { number }): number
	table.clear(out)
	local nx, nz = grid.NX, grid.NZ
	local signatures: { string } = table.create(nx * nz)
	local spans: { [string]: { number } } = {}
	local scratch: { number } = {}
	for k = 0, nz - 1 do
		for i = 0, nx - 1 do
			local signature = profile(grid, mask, i, k, scratch)
			signatures[i + nx * k + 1] = signature
			if signature ~= "" and not spans[signature] then
				spans[signature] = table.clone(scratch)
			end
		end
	end
	local count = 0
	for k = 0, nz - 1 do
		for i = 0, nx - 1 do
			local signature = signatures[i + nx * k + 1]
			if signature == "" then
				continue
			end
			local i1 = i + 1
			while i1 < nx and signatures[i1 + nx * k + 1] == signature do
				i1 += 1
			end
			local k1 = k + 1
			local grows = true
			while grows and k1 < nz do
				for column = i, i1 - 1 do
					if signatures[column + nx * k1 + 1] ~= signature then
						grows = false
						break
					end
				end
				if grows then
					k1 += 1
				end
			end
			for row = k, k1 - 1 do
				for column = i, i1 - 1 do
					signatures[column + nx * row + 1] = ""
				end
			end
			local runs = spans[signature]
			for at = 1, #runs, 2 do
				local base = count * 6
				out[base + 1], out[base + 2] = i, i1
				out[base + 3], out[base + 4] = runs[at], runs[at + 1]
				out[base + 5], out[base + 6] = k, k1
				count += 1
			end
		end
	end
	return count
end

return table.freeze(Structure)
