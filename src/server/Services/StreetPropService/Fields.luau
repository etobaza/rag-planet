--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.StreetProps)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Knock = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Kit.Knock)

export type Field = Knock.Field
export type Visit = (field: Field, index: number) -> ()
export type Accept = (field: Field, index: number) -> boolean

local Fields = { Stored = 0 }
local s, cell, limit = Planet.SurfaceScale, Planet.Cell, Planet.CityRadius
local seed = Planet.Cities[1].Seed
local cache: { [number]: Field } = {}
local keep = 128
local fixed = Config.Classes.Fixed

function Fields.Get(x: number, z: number): Field?
	if math.abs(x) > limit or math.abs(z) > limit then
		return nil
	end
	local id = (x + limit) * (2 * limit + 1) + z + limit
	local field = cache[id]
	if not field then
		if Fields.Stored >= keep then
			table.clear(cache)
			Fields.Stored = 0
		end
		field = Knock.Field(Layout.Describe(x, z, seed, limit, cell))
		cache[id] = field
		Fields.Stored += 1
	end
	return field
end

function Fields.Class(field: Field, index: number): Config.Class
	local prop = Config.Props[field.Names[index]]
	return if prop then Config.Classes[prop.Class] else fixed
end

function Fields.World(field: Field, index: number): Vector3
	local x, z = Knock.Centre(field, index)
	return Vector3.new(
		(field.X * cell + x) * s,
		Planet.RenderHeight + field.Spots[index * 5 - 3] * s,
		(field.Z * cell + z) * s
	)
end

function Fields.Top(field: Field, index: number): number
	return Planet.RenderHeight + field.Tall[index] * s
end

local function span(low: number, high: number): (number, number)
	return math.floor(low / cell + 0.5), math.floor(high / cell + 0.5)
end

function Fields.Circle(point: Vector3, radius: number, visit: Visit)
	local east, south, reach = point.X / s, point.Z / s, radius / s
	local x0, x1 = span(east - reach, east + reach)
	local z0, z1 = span(south - reach, south + reach)
	for x = x0, x1 do
		for z = z0, z1 do
			local field = Fields.Get(x, z)
			if field then
				Knock.Circle(field, east - x * cell, south - z * cell, reach, function(index)
					visit(field, index)
				end)
			end
		end
	end
end

function Fields.Sweep(from: Vector3, to: Vector3, half: number, visit: Visit)
	local ax, az, bx, bz, reach = from.X / s, from.Z / s, to.X / s, to.Z / s, half / s
	local x0, x1 = span(math.min(ax, bx) - reach, math.max(ax, bx) + reach)
	local z0, z1 = span(math.min(az, bz) - reach, math.max(az, bz) + reach)
	for x = x0, x1 do
		for z = z0, z1 do
			local field = Fields.Get(x, z)
			if field then
				local ox, oz = x * cell, z * cell
				Knock.Sweep(field, ax - ox, az - oz, bx - ox, bz - oz, reach, function(index)
					visit(field, index)
				end)
			end
		end
	end
end

function Fields.Ray(
	origin: Vector3,
	direction: Vector3,
	range: number,
	accept: Accept
): (Field?, number, number)
	local base = Planet.RenderHeight
	local ox, oy, oz = origin.X / s, (origin.Y - base) / s, origin.Z / s
	local dx, dy, dz = direction.X * range / s, direction.Y * range / s, direction.Z * range / s
	local x0, x1 = span(math.min(ox, ox + dx), math.max(ox, ox + dx))
	local z0, z1 = span(math.min(oz, oz + dz), math.max(oz, oz + dz))
	local best: Field?, found, nearest = nil, 0, 1
	for x = x0, x1 do
		for z = z0, z1 do
			local field = Fields.Get(x, z)
			if field then
				local index, enter = Knock.Ray(field, ox - x * cell, oy, oz - z * cell, dx, dy, dz, accept)
				if index and enter < nearest then
					best, found, nearest = field, index, enter
				end
			end
		end
	end
	return best, found, nearest * range
end

function Fields.Warm()
	for _, name in Knock.Names() do
		Knock.Warm(name)
		task.wait()
	end
end

function Fields.Clear()
	table.clear(cache)
	Fields.Stored = 0
end

return Fields
