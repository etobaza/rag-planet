--!strict

local Planet = require("../Config/Planet")
local CityLayout = require("../World/CityLayout")

export type Standing = (x: number, z: number) -> boolean

local Towers = {}
local scale, cell, limit = Planet.SurfaceScale, Planet.Cell, Planet.CityRadius
local seed = Planet.Cities[1].Seed
local floor = Planet.RenderHeight
local pitch = cell * scale
local cache: { [number]: { number } } = {}
local bare: { [number]: boolean } = {}
local cached = 0

local function key(x: number, z: number): number
	return (x + limit + 1) * 1024 + z + limit + 1
end

function Towers.Cell(position: Vector3): (number, number)
	return math.round(position.X / pitch), math.round(position.Z / pitch)
end

function Towers.Box(x: number, z: number): { number }?
	if math.abs(x) > limit or math.abs(z) > limit then
		return nil
	end
	local id = key(x, z)
	local known = cache[id]
	if known or bare[id] then
		return known
	end
	if cached >= 512 then
		table.clear(cache)
		table.clear(bare)
		cached = 0
	end
	cached += 1
	local plot = CityLayout.Describe(x, z, seed, limit, cell).Tower
	if not plot then
		bare[id] = true
		return nil
	end
	local _, height = CityLayout.Tower(x, z, seed, limit, cell)
	local box = {
		x * pitch + plot[1] * scale,
		x * pitch + plot[2] * scale,
		z * pitch + plot[3] * scale,
		z * pitch + plot[4] * scale,
		floor + height * scale,
	}
	cache[id] = box
	return box
end

function Towers.Cross(from: Vector3, to: Vector3, box: { number }): number?
	local enter, leave = 0, 1
	local starts = { from.X, from.Y, from.Z }
	local spans = { to.X - from.X, to.Y - from.Y, to.Z - from.Z }
	local lows = { box[1], floor, box[3] }
	local highs = { box[2], box[5], box[4] }
	for axis = 1, 3 do
		local start, span = starts[axis], spans[axis]
		if math.abs(span) < 1e-6 then
			if start < lows[axis] or start > highs[axis] then
				return nil
			end
		else
			local a, b = (lows[axis] - start) / span, (highs[axis] - start) / span
			if a > b then
				a, b = b, a
			end
			enter, leave = math.max(enter, a), math.min(leave, b)
			if enter > leave then
				return nil
			end
		end
	end
	if enter <= 0 or leave >= 1 then
		return nil
	end
	return enter
end

function Towers.Hit(from: Vector3, to: Vector3, standing: Standing?): number?
	local x0, z0 = Towers.Cell(from)
	local x1, z1 = Towers.Cell(to)
	if math.abs(x1 - x0) > 3 or math.abs(z1 - z0) > 3 then
		return nil
	end
	local best: number? = nil
	for x = math.min(x0, x1), math.max(x0, x1) do
		for z = math.min(z0, z1), math.max(z0, z1) do
			local box = Towers.Box(x, z)
			if box and (not standing or standing(x, z)) then
				local at = Towers.Cross(from, to, box)
				if at and (not best or at < best) then
					best = at
				end
			end
		end
	end
	return best
end

function Towers.Inside(position: Vector3, standing: Standing?): boolean
	local x, z = Towers.Cell(position)
	local box = Towers.Box(x, z)
	return box ~= nil
		and (not standing or standing(x, z))
		and position.X > box[1]
		and position.X < box[2]
		and position.Z > box[3]
		and position.Z < box[4]
		and position.Y > floor
		and position.Y < box[5]
end

function Towers.Near(position: Vector3, reach: number, standing: Standing?, into: { { number } })
	local x0, z0 = Towers.Cell(position - Vector3.new(reach, 0, reach))
	local x1, z1 = Towers.Cell(position + Vector3.new(reach, 0, reach))
	for x = x0, x1 do
		for z = z0, z1 do
			local box = Towers.Box(x, z)
			if
				box
				and (not standing or standing(x, z))
				and position.X > box[1] - reach
				and position.X < box[2] + reach
				and position.Z > box[3] - reach
				and position.Z < box[4] + reach
			then
				table.insert(into, box)
			end
		end
	end
end

return table.freeze(Towers)
