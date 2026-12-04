--!strict

local Ambience = require("../src/shared/Config/Ambience")
local Planet = require("../src/shared/Config/Planet")
local Layout = require("../src/shared/World/CityLayout")
local Soundscape = require("../src/shared/World/Soundscape")
local Catalog = require("../src/client/Controllers/FlightController/Kit/Catalog")

local seed, radius, size = Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell
local fields = { "Urban", "Busy", "Industrial", "Shore", "Nature" }

local function fail(message: string)
	error(`[defect] World/Soundscape.luau: {message}`, 0)
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

local function blank(): Soundscape.Place
	return { Urban = 0, Busy = 0, Industrial = 0, Shore = 0, Nature = 0 }
end

local function at(x: number, z: number): Soundscape.Place
	return Soundscape.Place(x * size, z * size, blank())
end

local function climate(values: { [string]: number }?): Soundscape.Climate
	local made = { Rain = 0, Storm = 0, Fog = 0, Wind = 0, Snow = 0, Morning = 0, Day = 0, Night = 0 }
	for name, value in values or {} do
		(made :: { [string]: number })[name] = value
	end
	return made
end

local function levels(
	values: { [string]: number }?,
	place: Soundscape.Place,
	height: number
): Soundscape.Levels
	return Soundscape.Levels(climate(values), place, height, {})
end

local cellX, cellZ = Soundscape.Cell(-5.4 * size, 12.6 * size)
if cellX ~= -5 or cellZ ~= 13 then
	fail(`cell of -5.4/12.6 is {cellX}/{cellZ}`)
end

for district = 1, Layout.Outskirts do
	if not (Ambience.Urban[district] and Ambience.Busy[district] and Ambience.Nature[district]) then
		fail(`district {district} has no place weights`)
	end
end

local clearing = Layout.Clearing
local green = at((clearing[1] + clearing[3]) / 2, (clearing[2] + clearing[4]) / 2)
if green.Urban ~= 0 or green.Busy ~= 0 or green.Industrial ~= 0 or not near(green.Nature, 1) then
	fail("the middle of the park clearing is not pure nature")
end
if at(clearing[1] - 0.4, clearing[2]).Urban <= 0 then
	fail("the edge of the park clearing has no city in it")
end

local tower = at(-6, 30)
if tower.Urban < 0.9 or tower.Busy < 0.9 or not near(tower.Nature, Ambience.Nature[Layout.Core]) then
	fail("the downtown landmark tower is not a busy core cell")
end

local open = at(-40, 0)
if Layout.Kind(-40, 0, seed, radius) ~= "Water" or open.Urban ~= 0 or not near(open.Shore, 1) then
	fail("open water is not all shore")
end
local off = at(radius + 20, 0)
for _, field in fields do
	if (off :: any)[field] ~= 0 then
		fail(`{field} is heard outside the city`)
	end
end

local wide: { [string]: { number } } =
	{ Stadium = { 2, 2 }, Port = { 2, 3 }, Airport = { 3, 13 }, Ferry = { 1, 2 } }
for id, site in Ambience.Landmarks do
	local x, z, w, d = Layout.Origin(id)
	local shape = wide[site.Key]
	if shape and (shape[1] ~= w or shape[2] ~= d) then
		fail(`landmark {id} is not the footprint of {site.Key}`)
	end
	if not Ambience.Emitters[site.Key] then
		fail(`landmark {site.Key} has no emitter`)
	end
	local east, south = Soundscape.Site(id)
	if Layout.Landmark(Soundscape.Cell(east, south)) ~= id then
		fail(`the centre of {site.Key} is off its footprint`)
	end
	for i = x, x + w - 1 do
		for k = z, z + d - 1 do
			local land = Layout.Kind(i, k, seed, radius) == "Plaza"
			if land and site.Industrial == 1 and not near(at(i, k).Industrial, 1) then
				fail(`{site.Key} cell {i}/{k} is not industrial`)
			end
		end
	end
end
local street: { [string]: boolean } = {}
for _, module in Catalog do
	street[module.Name] = module.Socket == "Street"
end
for name, key in Ambience.Props do
	if not Ambience.Emitters[key] then
		fail(`prop emitter {key} has no entry`)
	end
	if not street[name] then
		fail(`{name} is not a street module`)
	end
end
if not Ambience.Emitters[Ambience.Pond] then
	fail("the pond emitter has no entry")
end

local shore, inland = 0, 0
for x = -radius, radius do
	for z = -radius, radius do
		local kind = Layout.Kind(x, z, seed, radius)
		local place = at(x, z)
		for _, field in fields do
			local value = (place :: any)[field]
			if value < 0 or value > 1 then
				fail(`{field} is {value} at cell {x}/{z}`)
			end
		end
		if kind == "Park" and not Layout.Cleared(x, z) and not near(place.Nature, 1) then
			fail(`park {x}/{z} is not full nature`)
		end
		if kind ~= "Water" and kind ~= "Wild" then
			local wet = Layout.Kind(x + 1, z, seed, radius) == "Water"
				or Layout.Kind(x - 1, z, seed, radius) == "Water"
				or Layout.Kind(x, z + 1, seed, radius) == "Water"
				or Layout.Kind(x, z - 1, seed, radius) == "Water"
			if wet ~= near(place.Shore, Ambience.Coast[1]) then
				fail(`land cell {x}/{z} has shore {place.Shore}`)
			end
			shore += if wet then 1 else 0
			inland += if place.Shore == 0 then 1 else 0
		end
	end
end
if shore < 50 or inland < 200 then
	fail(`only {shore} waterfront and {inland} inland cells`)
end

local previous = Soundscape.Place(-30 * size, -20 * size, blank())
local current = blank()
local pace = 2
for step = 1, 60 * size / pace do
	Soundscape.Place(-30 * size + step * pace, -20 * size + step * pace * 0.83, current)
	for _, field in fields do
		local jump = math.abs((current :: any)[field] - (previous :: any)[field])
		if jump > 0.08 then
			fail(`{field} jumps {jump} within {pace} m at step {step}`)
		end
	end
	previous, current = current, previous
end

local park: Soundscape.Place = { Urban = 0, Busy = 0, Industrial = 0, Shore = 0, Nature = 1 }
local core: Soundscape.Place = { Urban = 1, Busy = 1, Industrial = 1, Shore = 1, Nature = 0.35 }
local mix = Ambience.Mix

local dusk = levels(nil, park, 0)
if not near(dusk.Birds, mix.DuskBirds) or not near(dusk.Crickets, mix.DuskCrickets) or dusk.Dawn ~= 0 then
	fail("dusk is not a share of birds and crickets")
end
if dusk.Breeze <= 0 or dusk.RainLight ~= 0 or dusk.Gale ~= 0 or dusk.CityHum ~= 0 then
	fail("calm dusk in the park is not breeze alone")
end
for name, key in { Morning = "Dawn", Day = "Birds", Night = "Crickets" } do
	local found = levels({ [name] = 1 }, park, 0)
	for _, other in { "Dawn", "Birds", "Crickets" } do
		if not near(found[other], if other == key then 1 else 0) then
			fail(`{name} plays {other} at {found[other]}`)
		end
	end
end
for _, kind in { "Rain", "Storm", "Snow" } do
	local found = levels({ [kind] = 1, Day = 1 }, park, 0)
	if found.Birds ~= 0 then
		fail(`birds sing through {kind}`)
	end
end
for _, kind in { "Wind", "Fog" } do
	if not near(levels({ [kind] = 1, Day = 1 }, park, 0).Birds, mix.HalfDuck) then
		fail(`{kind} does not half duck the birds`)
	end
end

local storm = levels({ Storm = 1 }, park, 0)
if not near(storm.RainHeavy, 1) or not near(storm.RainLight, mix.StormDrizzle) then
	fail("a storm is not a downpour over a little drizzle")
end
if not near(storm.Gale, mix.StormGale) or storm.Breeze ~= 0 then
	fail("a storm does not swap the breeze for a gale")
end
local rain = levels({ Rain = 1 }, park, 0)
if not near(rain.RainLight, 1) or rain.RainHeavy ~= 0 or rain.Breeze <= dusk.Breeze then
	fail("rain is not drizzle with more breeze")
end
local gale = levels({ Wind = 1 }, park, 0)
if not near(gale.Gale, 1) or gale.Breeze ~= 0 then
	fail("wind does not swap the breeze for a gale")
end
if not near(levels({ Snow = 1 }, park, 0).Snow, 1) then
	fail("snow has no hush")
end

local noon = levels({ Day = 1 }, core, 0)
local midnight = levels({ Night = 1 }, core, 0)
if not near(noon.CityHum, 1) or not near(noon.CityStreet, 1) or not near(noon.Industrial, 1) then
	fail("the core at noon is not a full city")
end
if not near(midnight.CityHum, mix.NightCity) or not near(midnight.CityStreet, mix.NightStreet) then
	fail("the city is not quieter at night")
end
if not near(noon.Birds, 0.35) then
	fail("core birds are not reduced")
end

local fades = Ambience.Fades
local wet: { [string]: number } = { Rain = 1, Day = 1 }
if
	levels({ Day = 1 }, park, fades.Nature[2]).Birds ~= 0
	or levels({ Day = 1 }, park, fades.Nature[1]).Birds < 1
then
	fail("nature does not fade over its range")
end
if
	levels(wet, core, fades.Weather[2]).RainLight ~= 0
	or not near(levels(wet, core, fades.Weather[1]).RainLight, 1)
then
	fail("weather does not fade over its range")
end
if levels(wet, core, fades.Street[2]).CityStreet ~= 0 or levels(wet, core, fades.City[2]).CityHum ~= 0 then
	fail("the city does not fade out")
end
local aloft = levels(wet, core, 400)
if aloft.CityHum < 0.3 or aloft.Shore < 0.3 or aloft.Industrial < 0.3 or aloft.CityStreet ~= 0 then
	fail("the far city beds are not faint a few hundred studs up")
end

local kinds = { "Rain", "Storm", "Fog", "Wind", "Snow" }
local hours = { "Morning", "Day", "Night" }
for mixing = 0, 10 do
	for _, from in kinds do
		for _, hour in hours do
			local share = mixing / 10
			local blend: { [string]: number } = { Storm = (1 - share) * 0.999, [hour] = share }
			blend[from] = (blend[from] or 0) + share
			for height = -40, 2000, 170 do
				local found = levels(blend, core, height)
				for _, key in Ambience.Beds do
					local level = found[key]
					if type(level) ~= "number" or level < 0 or level > 1 then
						fail(`{key} is {level} in {from} at {hour} and {height} studs`)
					end
				end
			end
		end
	end
end

print("ambience: zones and levels hold")
