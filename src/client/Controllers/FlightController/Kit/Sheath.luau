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
}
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

local tile = Dress.Tile
local columns = Swatch.Columns
local blank = Swatch.Blank
local wound = columns.Wound
local outward = { 2, 3, 4, 1 }
local stepI = { 0, 1, 0, -1 }
local stepK = { 1, 0, -1, 0 }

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

local function cuts(tower: Tower, alive: (i: number, j: number, k: number) -> boolean, emit: Emit)
	local sx, sz = tower.W / tower.NX, tower.D / tower.NZ
	local split = tower.Shoulder // tile
	for k = 0, tower.NZ - 1 do
		for i = 0, tower.NX - 1 do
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
		emit(blank, Sheath.Roof, 5, 0, x0, level, z0, x0, level, z1, x1, level, z1, x1, level, z0)
	else
		emit(blank, Sheath.Under, 6, 0, x1, level, z0, x1, level, z1, x0, level, z1, x0, level, z0)
	end
end

local function caps(tower: Tower, emit: Emit)
	local alive = tower.Alive
	local split = tower.Shoulder // tile
	if not alive then
		if split < tower.NY then
			slab(tower, emit, tower.Shoulder, 1, true, 0, tower.NX, 0, tower.NZ)
		end
		slab(
			tower,
			emit,
			tower.H,
			if split < tower.NY then tower.Crown else 1,
			true,
			0,
			tower.NX,
			0,
			tower.NZ
		)
		return
	end
	for j = 0, tower.NY - 1 do
		local scale = if j >= split then tower.Crown else 1
		for k = 0, tower.NZ - 1 do
			local top, bottom = -1, -1
			for i = 0, tower.NX do
				local here = i < tower.NX and alive(i, j, k)
				local roof = here and (j == tower.NY - 1 or j + 1 == split or not alive(i, j + 1, k))
				local floor = here and j > 0 and not alive(i, j - 1, k)
				if not roof and top >= 0 then
					slab(tower, emit, (j + 1) * tile, scale, true, top, i, k, 1)
					top = -1
				elseif roof and top < 0 then
					top = i
				end
				if not floor and bottom >= 0 then
					slab(tower, emit, j * tile, scale, false, bottom, i, k, 1)
					bottom = -1
				elseif floor and bottom < 0 then
					bottom = i
				end
			end
		end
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
