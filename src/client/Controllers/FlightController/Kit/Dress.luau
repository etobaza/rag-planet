--!strict

local Recipes = require("./Recipes")

local Dress = { Tile = 6, Depth = 0.45 }

export type Volume = { Low: number, High: number, W: number, D: number }
export type Site = {
	Plan: Recipes.Plan,
	Volumes: { Volume },
	EyeX: number,
	EyeY: number,
	EyeZ: number,
	Radius: number,
	Alive: (x: number, y: number, z: number) -> boolean,
	Visit: (key: number, name: string, x: number, y: number, z: number, turn: number, stretch: number) -> (),
}

local cosine = { 1, 0, -1, 0 }
local sine = { 0, 1, 0, -1 }
local tile = Dress.Tile

function Dress.Volumes(w: number, h: number, d: number, shoulder: number, crown: number): { Volume }
	local volumes: { Volume } = { { Low = 0, High = shoulder, W = w, D = d } }
	if shoulder < h then
		table.insert(volumes, { Low = shoulder, High = h, W = w * crown, D = d * crown })
	end
	return volumes
end

function Dress.Turn(turn: number, x: number, z: number): (number, number)
	local c, s = cosine[turn + 1], sine[turn + 1]
	return x * c + z * s, z * c - x * s
end

local function key(kind: number, volume: number, side: number, u: number, v: number): number
	return (((kind * 2 + volume) * 4 + side) * 32 + u) * 128 + v
end

local function facade(site: Site, index: number, volume: Volume, side: number)
	local c, s = cosine[side + 1], sine[side + 1]
	local width = if side % 2 == 0 then volume.W else volume.D
	local half = (if side % 2 == 0 then volume.D else volume.W) / 2
	local out = site.EyeX * s + site.EyeZ * c - half
	if out <= 0.2 or out >= site.Radius then
		return
	end
	local along = site.EyeX * c - site.EyeZ * s + width / 2
	local reach = math.sqrt(site.Radius ^ 2 - out ^ 2)
	local across = math.max(1, math.round(width / tile))
	local span = width / across
	local layers = math.round((volume.High - volume.Low) / tile)
	local u0, u1 =
		math.max(0, math.floor((along - reach) / span)),
		math.min(across - 1, math.floor((along + reach) / span))
	local v0 = math.max(0, math.floor((site.EyeY - reach - volume.Low) / tile))
	local v1 = math.min(layers - 1, math.floor((site.EyeY + reach - volume.Low) / tile))
	for v = v0, v1 do
		local y = volume.Low + v * tile
		for u = u0, u1 do
			local middle = (u + 0.5) * span
			if (middle - along) ^ 2 + (y + tile / 2 - site.EyeY) ^ 2 > reach ^ 2 then
				continue
			end
			local ix, iz = Dress.Turn(side, middle - width / 2, half - 1)
			if not site.Alive(ix, y + tile / 2, iz) then
				continue
			end
			local x, z = Dress.Turn(side, u * span - width / 2, half)
			local stretch = span / tile
			site.Visit(
				key(0, index, side, u, v),
				Recipes.Tile(site.Plan, index, side, u, v, across, layers),
				x,
				y,
				z,
				side,
				stretch
			)
			local overlay = Recipes.Overlay(site.Plan, index, side, u, v, across, layers)
			if overlay then
				local ox, oz = Dress.Turn(side, u * span - width / 2, half + Dress.Depth)
				site.Visit(key(1, index, side, u, v), overlay, ox, y, oz, side, stretch)
			end
		end
	end
end

local function corners(site: Site, index: number, volume: Volume)
	local layers = math.round((volume.High - volume.Low) / tile)
	for turn = 0, 3 do
		local a = (if turn % 2 == 0 then volume.W else volume.D) / 2
		local b = (if turn % 2 == 0 then volume.D else volume.W) / 2
		local x, z = Dress.Turn(turn, a, b)
		local flat = (x - site.EyeX) ^ 2 + (z - site.EyeZ) ^ 2
		if flat > site.Radius ^ 2 then
			continue
		end
		local reach = math.sqrt(site.Radius ^ 2 - flat)
		local ix, iz = Dress.Turn(turn, a - 1, b - 1)
		for v = math.max(0, math.floor((site.EyeY - reach - volume.Low) / tile)), math.min(layers - 1, math.floor((site.EyeY + reach - volume.Low) / tile)) do
			local y = volume.Low + v * tile
			if site.Alive(ix, y + tile / 2, iz) then
				site.Visit(key(2, index, turn, 0, v), Recipes.Corner(site.Plan, v, layers), x, y, z, turn, 1)
			end
		end
	end
end

local function roof(site: Site, index: number, volume: Volume)
	if math.abs(site.EyeY - volume.High) > site.Radius then
		return
	end
	local columns, rows =
		math.max(1, math.floor(volume.W / tile) - 1), math.max(1, math.floor(volume.D / tile) - 1)
	local startX, startZ = -columns * tile / 2, -rows * tile / 2
	for row = 0, rows - 1 do
		for column = 0, columns - 1 do
			local x, z = startX + column * tile, startZ + row * tile
			local name = Recipes.Roof(site.Plan, column, row, columns, rows)
			local far = (x + tile / 2 - site.EyeX) ^ 2
				+ (volume.High - site.EyeY) ^ 2
				+ (z + tile / 2 - site.EyeZ) ^ 2
			if
				name
				and far <= site.Radius ^ 2
				and site.Alive(x + tile / 2, volume.High - tile / 2, z + tile / 2)
			then
				site.Visit(key(3, index, 0, column, row), name, x, volume.High, z, 0, 1)
			end
		end
	end
end

function Dress.Visit(site: Site)
	for index, volume in site.Volumes do
		for side = 0, 3 do
			facade(site, index, volume, side)
		end
		corners(site, index, volume)
		if index == #site.Volumes then
			roof(site, index, volume)
		end
	end
end

return Dress
