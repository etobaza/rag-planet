--!strict
--!native

local Dress = require("./Dress")
local Recipes = require("./Recipes")
local Swatch = require("./Swatch")

local Sheath = { Roof = 1, Under = 2 }

export type Tower = {
	Plan: Recipes.Plan,
	W: number,
	H: number,
	D: number,
	Shoulder: number,
	Crown: number,
	NX: number,
	NY: number,
	NZ: number,
	Alive: ((i: number, j: number, k: number) -> boolean)?,
	Room: { number }?,
}
export type Pile = (
	i: number,
	k: number,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	a: number,
	b: number,
	c: number,
	d: number
) -> ()
export type Emit = (
	column: number,
	tone: number,
	normal: number,
	rows: number,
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
type Alive = (i: number, j: number, k: number) -> boolean

local tile = Dress.Tile
local columns = Swatch.Columns
local ruins = Swatch.RuinColumns
local blank = Swatch.Blank
local outward = { 2, 3, 4, 1 }
local stepI = { 0, 1, 0, -1 }
local stepK = { 1, 0, -1, 0 }
local noise = Recipes.Noise

local function facade(tower: Tower, index: number, volume: Dress.Volume, side: number, emit: Emit)
	local alive = tower.Alive
	local width = if side % 2 == 0 then volume.W else volume.D
	local half = (if side % 2 == 0 then volume.D else volume.W) / 2
	local across = math.max(1, math.round(width / tile))
	local span = width / across
	local layers = math.round((volume.High - volume.Low) / tile)
	local scale = if index == 1 then 1 else tower.Crown
	local sx, sz = tower.W / tower.NX, tower.D / tower.NZ
	for u = 0, across - 1 do
		local ix, iz = Dress.Turn(side, (u + 0.5) * span - width / 2, half - 1)
		local i = math.clamp(math.floor((ix / scale + tower.W / 2) / sx), 0, tower.NX - 1)
		local k = math.clamp(math.floor((iz / scale + tower.D / 2) / sz), 0, tower.NZ - 1)
		local ax, az = Dress.Turn(side, u * span - width / 2, half)
		local bx, bz = Dress.Turn(side, (u + 1) * span - width / 2, half)
		local start, kind = 0, -1
		for v = 0, layers do
			local column = -1
			if v < layers and (not alive or alive(i, (volume.Low + v * tile) // tile, k)) then
				column = columns[Recipes.Tile(tower.Plan, index, side, u, v, across, layers)]
			end
			if column == kind then
				continue
			end
			if kind >= 0 then
				local low, high = volume.Low + start * tile, volume.Low + v * tile
				emit(
					kind,
					0,
					outward[side + 1],
					v - start,
					ax,
					low,
					az,
					bx,
					low,
					bz,
					bx,
					high,
					bz,
					ax,
					high,
					az
				)
			end
			start, kind = v, column
		end
	end
end

local function cuts(tower: Tower, alive: Alive, emit: Emit)
	local sx, sz = tower.W / tower.NX, tower.D / tower.NZ
	local split = tower.Shoulder // tile
	for k = 0, tower.NZ - 1 do
		for i = 0, tower.NX - 1 do
			local wound = ruins[Recipes.Wound(tower.Plan, i, k)]
			for side = 0, 3 do
				local ni, nk = i + stepI[side + 1], k + stepK[side + 1]
				if ni < 0 or nk < 0 or ni >= tower.NX or nk >= tower.NZ then
					continue
				end
				local start = -1
				for j = 0, tower.NY do
					local open = j < tower.NY and alive(i, j, k) and not alive(ni, j, nk)
					if open and start >= 0 and j ~= split then
						continue
					end
					if start >= 0 then
						local scale = if start >= split then tower.Crown else 1
						local x0, x1 = (i * sx - tower.W / 2) * scale, ((i + 1) * sx - tower.W / 2) * scale
						local z0, z1 = (k * sz - tower.D / 2) * scale, ((k + 1) * sz - tower.D / 2) * scale
						local ax = if side == 0 or side == 3 then x0 else x1
						local az = if side < 2 then z1 else z0
						local bx = if side == 0 or side == 1 then x1 else x0
						local bz = if side == 0 or side == 3 then z1 else z0
						local low, high = start * tile, j * tile
						emit(
							wound,
							0,
							outward[side + 1],
							j - start,
							ax,
							low,
							az,
							bx,
							low,
							bz,
							bx,
							high,
							bz,
							ax,
							high,
							az
						)
					end
					start = if open then j else -1
				end
			end
		end
	end
end

local function slab(
	tower: Tower,
	emit: Emit,
	column: number,
	tone: number,
	level: number,
	scale: number,
	up: boolean,
	i0: number,
	i1: number,
	k: number,
	deep: number
)
	local sx, sz = tower.W / tower.NX, tower.D / tower.NZ
	local x0, x1 = (i0 * sx - tower.W / 2) * scale, (i1 * sx - tower.W / 2) * scale
	local z0, z1 = (k * sz - tower.D / 2) * scale, ((k + deep) * sz - tower.D / 2) * scale
	if up then
		emit(column, tone, 5, i1 - i0, x0, level, z0, x0, level, z1, x1, level, z1, x1, level, z0)
	else
		emit(column, tone, 6, i1 - i0, x1, level, z0, x1, level, z1, x0, level, z1, x0, level, z0)
	end
end

local function lid(
	tower: Tower,
	emit: Emit,
	kind: number,
	level: number,
	scale: number,
	i0: number,
	i1: number,
	k: number
)
	if kind == 1 then
		slab(tower, emit, blank, Sheath.Roof, level, scale, true, i0, i1, k, 1)
	elseif kind == 2 then
		slab(tower, emit, ruins.Floor, 0, level, scale, true, i0, i1, k, 1)
	end
end

local function storey(
	tower: Tower,
	alive: Alive,
	emit: Emit,
	j: number,
	k: number,
	crest: boolean,
	scale: number
)
	local top, from, bottom = 0, 0, -1
	for i = 0, tower.NX do
		local here = i < tower.NX and alive(i, j, k)
		local kind = if not here then 0 elseif crest then 1 elseif alive(i, j + 1, k) then 0 else 2
		if kind ~= top then
			lid(tower, emit, top, (j + 1) * tile, scale, from, i, k)
			top, from = kind, i
		end
		local under = here and j > 0 and not alive(i, j - 1, k)
		if not under and bottom >= 0 then
			slab(tower, emit, ruins.Scree, 3, j * tile, scale, false, bottom, i, k, 1)
			bottom = -1
		elseif under and bottom < 0 then
			bottom = i
		end
	end
end

local function caps(tower: Tower, emit: Emit)
	local alive = tower.Alive
	local split = tower.Shoulder // tile
	if not alive then
		if split < tower.NY then
			slab(tower, emit, blank, Sheath.Roof, tower.Shoulder, 1, true, 0, tower.NX, 0, tower.NZ)
		end
		local scale = if split < tower.NY then tower.Crown else 1
		slab(tower, emit, blank, Sheath.Roof, tower.H, scale, true, 0, tower.NX, 0, tower.NZ)
		return
	end
	for j = 0, tower.NY - 1 do
		local scale = if j >= split then tower.Crown else 1
		local crest = j == tower.NY - 1 or j + 1 == split
		for k = 0, tower.NZ - 1 do
			storey(tower, alive, emit, j, k, crest, scale)
		end
	end
end

function Sheath.Peak(dead: number): number
	return if dead > 0 then math.clamp(math.sqrt(dead) * 0.45, 1.2, 10) else 0
end

local function spills(tower: Tower): { boolean }
	local room = tower.Room
	local sx, sz = tower.W / tower.NX, tower.D / tower.NZ
	return {
		not room or room[1] >= sz - 0.01,
		not room or room[2] >= sx - 0.01,
		not room or room[3] >= sz - 0.01,
		not room or room[4] >= sx - 0.01,
	}
end

local function buried(spill: { boolean }, a: number, b: number, nx: number, nz: number): boolean
	if a < 0 or b < 0 or a > nx or b > nz then
		return true
	end
	return (b == nz and not spill[1])
		or (a == nx and not spill[2])
		or (b == 0 and not spill[3])
		or (a == 0 and not spill[4])
end

function Sheath.Mound(tower: Tower): ((a: number, b: number) -> number)?
	local alive = tower.Alive
	if not alive then
		return nil
	end
	local dead = 0
	for j = 0, tower.NY - 1 do
		for k = 0, tower.NZ - 1 do
			for i = 0, tower.NX - 1 do
				if not alive(i, j, k) then
					dead += 1
				end
			end
		end
	end
	if dead == 0 then
		return nil
	end
	local peak = Sheath.Peak(dead)
	local nx, nz, seed = tower.NX, tower.NZ, tower.Plan.Seed
	local spill = spills(tower)
	return function(a, b)
		local rough = noise(a, b, seed + 29)
		if buried(spill, a, b, nx, nz) then
			return -math.min(peak, 2) * (0.3 + 0.5 * rough)
		elseif a == 0 or b == 0 or a == nx or b == nz then
			return peak * (0.3 + 0.3 * rough)
		end
		local middle = 1 - math.max(math.abs(a / nx - 0.5), math.abs(b / nz - 0.5)) * 2
		return peak * (0.55 + 0.35 * middle + 0.3 * rough)
	end
end

function Sheath.Heap(tower: Tower, visit: Pile)
	local alive, mound = tower.Alive, Sheath.Mound(tower)
	if not alive or not mound then
		return
	end
	local nx, nz = tower.NX, tower.NZ
	local sx, sz = tower.W / nx, tower.D / nz
	local spill = spills(tower)
	for k = if spill[3] then -1 else 0, if spill[1] then nz else nz - 1 do
		for i = if spill[4] then -1 else 0, if spill[2] then nx else nx - 1 do
			if i >= 0 and k >= 0 and i < nx and k < nz and alive(i, 0, k) then
				continue
			end
			local x0, z0 = i * sx - tower.W / 2, k * sz - tower.D / 2
			local a, b, c, d = mound(i, k), mound(i, k + 1), mound(i + 1, k + 1), mound(i + 1, k)
			visit(i, k, x0, z0, x0 + sx, z0 + sz, a, b, c, d)
		end
	end
end

local function heap(tower: Tower, emit: Emit)
	local nx, nz, seed = tower.NX, tower.NZ, tower.Plan.Seed
	Sheath.Heap(tower, function(i, k, x0, z0, x1, z1, a, b, c, d)
		local inner = i >= 0 and k >= 0 and i < nx and k < nz
		local east, south = (c + d - a - b) / (2 * (x1 - x0)), (b + c - a - d) / (2 * (z1 - z0))
		local lit = (0.42 * east + 0.74 - 0.52 * south) / math.sqrt(1 + east * east + south * south)
		local tone = math.clamp(math.floor((1 - lit) * 6), 0, 3)
		local column = if inner then ruins.Rubble else ruins.Scree
		if noise(i, k, seed + 3) < 0.5 then
			emit(column, tone, 5, 1, x0, a, z0, x0, b, z1, x1, c, z1, x1, d, z0)
		else
			emit(column, tone, 5, 1, x1, c, z1, x1, d, z0, x0, a, z0, x0, b, z1)
		end
		if inner and noise(i, k, seed + 5) < 0.3 then
			local base = math.min(a, b, c, d) + 0.4
			local rise = 1.2 + 2 * noise(k, i, seed + 9)
			emit(
				ruins.Floor,
				0,
				5,
				1,
				x0 + 0.7,
				base,
				z0 + 0.5,
				x0 + 0.7,
				base + 0.3,
				z1 - 0.6,
				x1 - 0.5,
				base + rise,
				z1 - 0.9,
				x1 - 0.8,
				base + rise * 0.8,
				z0 + 0.4
			)
		end
	end)
end

export type Wall = (
	ax: number,
	az: number,
	bx: number,
	bz: number,
	top: number,
	tx: number,
	tz: number
) -> ()

local function levelled(tower: Tower, alive: Alive, i: number, k: number): boolean
	for j = 0, tower.NY - 1 do
		if alive(i, j, k) then
			return false
		end
	end
	return true
end

local function stubs(tower: Tower, alive: Alive, emit: Emit, walls: Wall?)
	local plan, seed = tower.Plan, tower.Plan.Seed
	local sx, sz = tower.W / tower.NX, tower.D / tower.NZ
	local layers = math.round(tower.Shoulder / tile)
	for side = 0, 3 do
		local width = if side % 2 == 0 then tower.W else tower.D
		local half = (if side % 2 == 0 then tower.D else tower.W) / 2
		local across = math.max(1, math.round(width / tile))
		local span = width / across
		local ox, oz = Dress.Turn(side, 0, 1)
		for u = 0, across - 1 do
			local roll = noise(u * 4 + side, 91, seed)
			local ix, iz = Dress.Turn(side, (u + 0.5) * span - width / 2, half - 1)
			local i = math.clamp(math.floor((ix + tower.W / 2) / sx), 0, tower.NX - 1)
			local k = math.clamp(math.floor((iz + tower.D / 2) / sz), 0, tower.NZ - 1)
			if roll >= 0.5 or not levelled(tower, alive, i, k) then
				continue
			end
			local height = math.min(layers, 1 + math.floor(roll * 6))
			local lean = (noise(u, side + 7, seed) - 0.5) * 0.36
			local ax, az = Dress.Turn(side, u * span - width / 2, half)
			local bx, bz = Dress.Turn(side, (u + 1) * span - width / 2, half)
			if walls then
				walls(ax, az, bx, bz, height * tile, ox * lean * height * tile, oz * lean * height * tile)
				continue
			end
			for v = 0, height - 1 do
				local low, high = v * tile, (v + 1) * tile
				local lx, lz, hx, hz = ox * lean * low, oz * lean * low, ox * lean * high, oz * lean * high
				emit(
					columns[Recipes.Tile(plan, 1, side, u, v, across, layers)],
					0,
					outward[side + 1],
					1,
					ax + lx,
					low,
					az + lz,
					bx + lx,
					low,
					bz + lz,
					bx + hx,
					high,
					bz + hz,
					ax + hx,
					high,
					az + hz
				)
			end
			local top = height * tile
			local tx, tz = ox * lean * top, oz * lean * top
			emit(
				ruins[Recipes.Wound(plan, i, k)],
				1,
				(outward[side + 1] + 1) % 4 + 1,
				height,
				bx,
				0,
				bz,
				ax,
				0,
				az,
				ax + tx,
				top,
				az + tz,
				bx + tx,
				top,
				bz + tz
			)
		end
	end
end

function Sheath.Remnants(tower: Tower, walls: Wall)
	local alive = tower.Alive
	if alive then
		stubs(tower, alive, function() end, walls)
	end
end

function Sheath.Rubble(tower: Tower, emit: Emit)
	local alive = tower.Alive
	if alive then
		heap(tower, emit)
		stubs(tower, alive, emit)
	end
end

function Sheath.Build(tower: Tower, emit: Emit)
	for index, volume in Dress.Volumes(tower.W, tower.H, tower.D, tower.Shoulder, tower.Crown) do
		for side = 0, 3 do
			facade(tower, index, volume, side, emit)
		end
	end
	if tower.Alive then
		cuts(tower, tower.Alive, emit)
	end
	caps(tower, emit)
end

return Sheath
