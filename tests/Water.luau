--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3

local Boats = require("../src/shared/Config/Boats")
local Ground = require("../src/client/Controllers/FlightController/Kit/Ground")
local Layout = require("../src/shared/World/CityLayout")
local Marina = require("../src/shared/World/Marina")
local Planet = require("../src/shared/Config/Planet")
local Vehicles = require("../src/shared/Config/Vehicles")
local Water = require("../src/shared/World/Water")

local seed, radius, size, scale = Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell, Planet.SurfaceScale

local function fail(message: string)
	error(`[defect] World/Water.luau: {message}`, 0)
end

local function at(x: number, z: number): Vector3
	return Vector3.new(x * scale, Water.Level, z * scale)
end

local clearing = Layout.Clearing
local cx, cz = (clearing[1] + clearing[3]) / 2, (clearing[2] + clearing[4]) / 2
local nearest, best = nil :: { number }?, math.huge
local docks, berths, bare = 0, 0, 0
local sample: Layout.Site? = nil
local placed: { { Site: Layout.Site, Dock: Marina.Dock } } = {}
for x = -radius, radius do
	for z = -radius, radius do
		local site = Layout.Describe(x, z, seed, radius, size)
		local side, centre, wide, long = Marina.Pier(site)
		local other, centre2, wide2, long2 = Ground.Pier(site)
		if side ~= other or centre ~= centre2 or wide ~= wide2 or long ~= long2 then
			fail(`Marina.Pier and Ground.Pier disagree at cell {x}, {z}`)
		end
		local dock = Marina.Of(site)
		if dock then
			docks += 1
			berths += #dock.Berths
			if #dock.Berths < 2 then
				fail(`marina at {x}, {z} has room for {#dock.Berths} boats`)
			end
			sample = sample or site
			table.insert(placed, { Site = site, Dock = dock })
		elseif side then
			bare += 1
		end
		if site.Kind == "Water" and site.Landmark == 0 and site.Shore == 0 then
			local land, count = nil :: number?, 0
			for s = 0, 3 do
				if site.Half[s + 1] > 0 then
					count += 1
					land = if site.Open[s + 1] then nil else s
				end
			end
			local distance = math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
			if land and count == 1 and distance < best then
				nearest, best = { x, z }, distance
			end
		end
	end
end
local harbor = Boats.Marina.Harbor
if not nearest or nearest[1] ~= harbor[1] or nearest[2] ~= harbor[2] then
	fail(
		`the harbor must be the pier cell nearest the park clearing, {nearest and nearest[1]}, {nearest and nearest[2]}`
	)
end
if Ground.Harbor[1] ~= harbor[1] or Ground.Harbor[2] ~= harbor[2] then
	fail("Ground.Harbor must match Boats.Marina.Harbor")
end
local home = Layout.Describe(harbor[1], harbor[2], seed, radius, size)
local dock = Marina.Of(home)
if not dock then
	fail("the harbor cell carries no marina")
	return
end
print(
	`[water] {docks} marinas, {berths} berths, {bare} bare piers; harbor at {harbor[1]}, {harbor[2]} with {#dock.Berths} berths`
)

local function world(site: Layout.Site, side: number, along: number, out: number): Vector3
	return Marina.Place(site, side, along, out, Planet.SeaLevel)
end

local function rect(site: Layout.Site, side: number, box: { number }): { number }
	local px, pz = Layout.Turn(side, box[1], box[2])
	local qx, qz = Layout.Turn(side, box[3], box[4])
	local ox, oz = site.X * size, site.Z * size
	return { ox + math.min(px, qx), oz + math.min(pz, qz), ox + math.max(px, qx), oz + math.max(pz, qz) }
end

local function owned(own: { { number } }, rects: { number }, first: number): boolean
	for _, item in own do
		local match = true
		for index = 1, 4 do
			match = match and math.abs(item[index] - rects[first + index - 1]) < 1e-6
		end
		if match then
			return true
		end
	end
	return false
end

local function inspect(site: Layout.Site, berthing: Marina.Dock)
	local name, side = `the marina at {site.X}, {site.Z}`, berthing.Side
	local from, to = Ground.Span(site, side)
	if site.Walk[side + 1] <= 0 or berthing.Pier[1] < from or berthing.Pier[3] > to then
		fail(`{name} has no quay footway at its pier`)
	end
	if berthing.Landing[2] < berthing.Tip or berthing.Landing[4] > berthing.Inner then
		fail(`{name} has its landing off the pier deck`)
	end
	local own = { rect(site, side, berthing.Pier) }
	for _, box in { berthing.Landing, berthing.Gangway, berthing.Pontoon } do
		table.insert(own, rect(site, side, box))
	end
	for index, label in { "landing", "gangway", "pontoon" } do
		local mine = own[index + 1]
		for dx = -1, 1 do
			for dz = -1, 1 do
				local rects = Water.Land(site.X + dx, site.Z + dz)
				for first = 1, #rects, 4 do
					local ours = dx == 0 and dz == 0 and owned(own, rects, first)
					if
						not ours
						and mine[1] < rects[first + 2] + 0.5
						and mine[3] > rects[first] - 0.5
						and mine[2] < rects[first + 3] + 0.5
						and mine[4] > rects[first + 1] - 0.5
					then
						fail(`{name} has its {label} on land of cell {site.X + dx}, {site.Z + dz}`)
					end
				end
			end
		end
	end
	local solid =
		{ { "pier deck", berthing.Pier }, { "pontoon", berthing.Pontoon }, { "gangway", berthing.Gangway } }
	for _, item in solid do
		local box = item[2] :: { number }
		if Water.Over(world(site, side, (box[1] + box[3]) / 2, (box[2] + box[4]) / 2)) then
			fail(`{name} has its {item[1]} counted as open water`)
		end
	end
	if Water.Over(world(site, side, 0, berthing.Inner + 2)) then
		fail(`{name} has its quay counted as open water`)
	end
	for index, berth in berthing.Berths do
		local hull = Boats.Hulls[Vehicles.Rows[berth.Kind].Hull or "Runabout"]
		local half = hull.Length / scale / 2 - 0.3
		local beam = hull.Beam / scale / 2 - 0.1
		if Planet.SeaLevel - Ground.Bed < 4 * hull.Draft / scale then
			fail(`{name} has shallow water at berth {index}`)
		end
		for _, corner in { { -beam, -half }, { beam, -half }, { -beam, half }, { beam, half } } do
			if not Water.Over(world(site, side, berth.Along + corner[1], berth.Out + corner[2])) then
				fail(`{name} has berth {index} over the pontoon, pier or quay`)
			end
		end
		for out = berth.Out, berthing.Tip - 15, -2 do
			if not Water.Over(world(site, side, berth.Along, out), hull.Beam / 2) then
				fail(`{name} has berth {index} blocked on its way out`)
			end
		end
	end
end

for index, entry in placed do
	inspect(entry.Site, entry.Dock)
	for other = index + 1, #placed do
		local site = placed[other].Site
		if
			math.max(math.abs(site.X - entry.Site.X), math.abs(site.Z - entry.Site.Z)) <= Boats.Marina.Space
		then
			fail(`marinas at {entry.Site.X}, {entry.Site.Z} and {site.X}, {site.Z} are too close`)
		end
	end
end
if Water.Over(at(0, 0)) or Water.Over(at(cx * size, cz * size)) then
	fail("the island centre and the park count as water")
end
if not Water.Over(at(-radius * size - size, 0)) or Water.Over(at(Water.Bound / scale + 10, 0)) then
	fail("open sea must be water inside the boat bound and land beyond it")
end
local shore = Water.Shore(world(home, dock.Side, dock.Berths[1].Along, dock.Berths[1].Out))
if shore <= 0 or shore > 6 * scale then
	fail(`a berth must sit a few metres off the pontoon, found {shore} studs`)
end

local under = 0
for x = -radius, radius do
	for _, line in { 5, 29, -19, Layout.Causeway } do
		local site = Layout.Describe(x, line, seed, radius, size)
		if site.Kind == "Water" and site.Deck[2] > 0 and site.Open[1] and site.Half[1] > 0 then
			local inner = size / 2 - site.Half[1] - site.Walk[1]
			local deck = Marina.Place(site, 0, 16, (inner + size / 2) / 2, Planet.SeaLevel)
			local leg = Marina.Place(site, 0, 0, inner + 6, Planet.SeaLevel)
			if not Water.Over(deck) then
				fail(`water under the bridge deck at {x}, {line} is blocked`)
			end
			if Water.Over(leg) then
				fail(`the bridge pier at {x}, {line} is not blocked`)
			end
			under += 1
		end
	end
end
if under == 0 then
	fail("no bridge cells were checked")
end

local start = world(home, dock.Side, dock.Berths[1].Along, dock.Berths[1].Out)
local function wet(x: number, z: number): Vector3
	for ring = 0, 6 do
		for _, offset in { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local point = at(x + offset[1] * ring * 12, z + offset[2] * ring * 12)
			if Water.Over(point, 10 * scale) then
				return point
			end
		end
	end
	fail(`no open water near {x}, {z}`)
	return at(x, z)
end
local targets =
	{ wet(8 * size, -30 * size), wet(-radius * size - size, 12 * size), wet(12 * size, 20 * size) }
local clock = os.clock()
for _, target in targets do
	local route = Water.Route(start, target)
	if not route or #route < 2 then
		fail(`no route from the harbor to {target}`)
		return
	end
	local last = route[#route]
	if (Vector3.new(last.X, 0, last.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude > 1 then
		fail(`the route to {target} stops short at {last}`)
	end
	for index = 2, #route do
		local a, b = route[index - 1], route[index]
		local steps = math.ceil((b - a).Magnitude / (4 * scale))
		for k = 1, steps do
			local point = a:Lerp(b, k / steps)
			if not Water.Over(point) then
				fail(`the route to {target} crosses land near {point}`)
			end
		end
	end
	print(`[water] route to {target}: {#route} points`)
end
local spent = os.clock() - clock
print(`[water] three routes in {math.round(spent * 1000)} ms`)
if spent > 2.5 then
	fail(`routes are too slow ({spent} s)`)
end
if Water.Route(start, at(0, 0)) ~= nil then
	fail("a route into the island centre must be refused")
end
if not sample then
	fail("no marina found")
end
