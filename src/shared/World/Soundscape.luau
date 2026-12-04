--!strict

local Ambience = require("../Config/Ambience")
local Planet = require("../Config/Planet")
local Layout = require("./CityLayout")

export type Place = { Urban: number, Busy: number, Industrial: number, Shore: number, Nature: number }
export type Climate = {
	Rain: number,
	Storm: number,
	Fog: number,
	Wind: number,
	Snow: number,
	Morning: number,
	Day: number,
	Night: number,
}
export type Levels = { [string]: number }

local Soundscape = {}

local seed, radius, size = Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell
local mix, fades = Ambience.Mix, Ambience.Fades
local limit = 600
local stored = 0
local cells: { [number]: { number } } = {}
local wild: { number } = table.freeze({ 0, 0, 0, 0, 0 })
local sea: { number } = table.freeze({ 0, 0, 0, 1, Ambience.WaterNature })

local function coast(x: number, z: number): number
	local shore = 0
	for dx = -1, 1 do
		for dz = -1, 1 do
			local steps = math.abs(dx) + math.abs(dz)
			if steps > 0 and Layout.Kind(x + dx, z + dz, seed, radius) == "Water" then
				shore = math.max(shore, Ambience.Coast[steps])
			end
		end
	end
	return shore
end

local function weigh(x: number, z: number): { number }
	local kind = Layout.Kind(x, z, seed, radius)
	if kind == "Wild" then
		return wild
	elseif kind == "Water" then
		return sea
	end
	local district = Layout.District(x, z, seed, radius)
	local urban, busy, nature = Ambience.Urban[district], Ambience.Busy[district], Ambience.Nature[district]
	local industrial = if district == Layout.Industrial then 1 else 0
	if kind == "Park" then
		urban, busy, nature = urban * Ambience.ParkUrban, busy * Ambience.ParkBusy, 1
	end
	local site = Ambience.Landmarks[(Layout.Landmark(x, z))]
	if site then
		industrial = math.max(industrial, site.Industrial)
	end
	return table.freeze({ urban, busy, industrial, coast(x, z), nature })
end

local function cellOf(x: number, z: number): { number }
	local key = (x + 4096) * 8192 + z + 4096
	local found = cells[key]
	if not found then
		if stored >= limit then
			table.clear(cells)
			stored = 0
		end
		found = weigh(x, z)
		cells[key] = found
		stored += 1
	end
	return found
end

local function cleared(east: number, south: number): number
	local clearing = Layout.Clearing
	local depth = math.min(
		east - (clearing[1] - 0.5) * size,
		(clearing[3] + 0.5) * size - east,
		south - (clearing[2] - 0.5) * size,
		(clearing[4] + 0.5) * size - south
	)
	return math.clamp(depth / Ambience.ClearingDepth, 0, 1)
end

local function fade(height: number, range: { number }): number
	return math.clamp((range[2] - height) / (range[2] - range[1]), 0, 1)
end

function Soundscape.Cell(east: number, south: number): (number, number)
	return math.round(east / size), math.round(south / size)
end

function Soundscape.Site(id: number): (number, number)
	local x, z, wide, deep = Layout.Origin(id)
	return (x - 0.5 + wide / 2) * size, (z - 0.5 + deep / 2) * size
end

function Soundscape.Place(east: number, south: number, into: Place): Place
	local u, v = east / size, south / size
	local x, z = math.floor(u), math.floor(v)
	local fx, fz = u - x, v - z
	local a, b, c, d = cellOf(x, z), cellOf(x + 1, z), cellOf(x, z + 1), cellOf(x + 1, z + 1)
	local wa, wb, wc, wd = (1 - fx) * (1 - fz), fx * (1 - fz), (1 - fx) * fz, fx * fz
	local built = 1 - cleared(east, south)
	into.Urban = (a[1] * wa + b[1] * wb + c[1] * wc + d[1] * wd) * built
	into.Busy = (a[2] * wa + b[2] * wb + c[2] * wc + d[2] * wd) * built
	into.Industrial = (a[3] * wa + b[3] * wb + c[3] * wc + d[3] * wd) * built
	into.Shore = a[4] * wa + b[4] * wb + c[4] * wc + d[4] * wd
	into.Nature = a[5] * wa + b[5] * wb + c[5] * wc + d[5] * wd
	return into
end

function Soundscape.Levels(climate: Climate, place: Place, height: number, into: Levels): Levels
	local rain, storm, snow, wind = climate.Rain, climate.Storm, climate.Snow, climate.Wind
	local morning, day, night = climate.Morning, climate.Day, climate.Night
	local dusk = math.max(0, 1 - morning - day - night)
	local reach = fade(height, fades.Weather)
	local calm = 1 - math.min(1, rain + storm + snow + (wind + climate.Fog) * mix.HalfDuck)
	local nature = place.Nature * calm * fade(height, fades.Nature)
	local far = fade(height, fades.City) ^ 2
	local muffled = 1 - snow * (1 - mix.SnowCity)
	local still = 1 - math.min(1, wind + storm)
	local leaves = mix.BreezeBare + (1 - mix.BreezeBare) * place.Nature
	into.Dawn = nature * morning
	into.Birds = nature * math.min(1, day + dusk * mix.DuskBirds)
	into.Crickets = nature * math.min(1, night + dusk * mix.DuskCrickets)
	into.RainLight = math.min(1, rain + storm * mix.StormDrizzle) * reach
	into.RainHeavy = storm * reach
	into.Breeze = (mix.Breeze + rain * mix.BreezeRain) * still * (1 - snow * mix.BreezeSnow) * leaves * reach
	into.Gale = math.min(1, wind + storm * mix.StormGale) * reach
	into.Snow = snow * reach
	into.CityHum = place.Urban * far * muffled * (1 - night * (1 - mix.NightCity))
	into.CityStreet = place.Busy * fade(height, fades.Street) * muffled * (1 - night * (1 - mix.NightStreet))
	into.Industrial = place.Industrial * far * (1 - night * (1 - mix.NightCity))
	into.Shore = place.Shore * far * (1 - night * (1 - mix.NightShore))
	return into
end

return table.freeze(Soundscape)
