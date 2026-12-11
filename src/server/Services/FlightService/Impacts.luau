--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local ImpactWire = require(ReplicatedStorage.World.ImpactWire)
local Flight = require(ReplicatedStorage.World.Flight)
local Works = require(ReplicatedStorage.World.Works)
local Packets = require(ReplicatedStorage.Packets)

type Wreck = {
	City: number,
	X: number,
	Z: number,
	Expires: number,
	Grid: Structure.Grid,
	Mask: buffer,
	Alive: number,
	Older: Wreck?,
	Newer: Wreck?,
}
type District = {
	Plots: { [number]: Structure.Grid },
	Sites: { [number]: Vector2 },
	Wrecks: { [number]: Wreck },
	Members: { [Player]: boolean },
	Pending: { ImpactWire.Change },
}
export type Damage = {
	Cities: { District },
	Oldest: Wreck?,
	Newest: Wreck?,
	Count: number,
	Players: { [Player]: number },
}
local Impacts = {}
local vacant = Structure.Grid(1, 1, 1, 1, 1, 1)

function Impacts.New(): Damage
	local cities: { District } = {}
	for _ in Planet.Cities do
		table.insert(cities, { Plots = {}, Sites = {}, Wrecks = {}, Members = {}, Pending = {} })
	end
	return { Cities = cities, Oldest = nil, Newest = nil, Count = 0, Players = {} }
end

local function key(x: number, z: number): number
	return (x + Planet.CityRadius) * (2 * Planet.CityRadius + 1) + z + Planet.CityRadius
end

local function plot(district: District, city: number, x: number, z: number): (Structure.Grid?, Vector2)
	local id = key(x, z)
	local grid = district.Plots[id]
	if not grid then
		local seed = Planet.Cities[city].Seed
		local site = Vector2.new(x * Planet.Cell, z * Planet.Cell)
		grid = vacant
		if Layout.Kind(x, z, seed, Planet.CityRadius) == "Tower" then
			local w, h, d = Layout.Tower(x, z, seed, Planet.CityRadius, Planet.Cell)
			local nx, ny, nz = Layout.Cells(w, h, d)
			local ox, oz = Layout.Lot(x, z, seed, Planet.CityRadius, Planet.Cell)
			grid = Structure.Grid(w, h, d, nx, ny, nz)
			site += Vector2.new(ox, oz)
		end
		district.Plots[id], district.Sites[id] = grid, site
	end
	return if grid == vacant then nil else grid, district.Sites[id]
end

local function unlink(damage: Damage, wreck: Wreck)
	local older, newer = wreck.Older, wreck.Newer
	if older then
		older.Newer = newer
	else
		damage.Oldest = newer
	end
	if newer then
		newer.Older = older
	else
		damage.Newest = older
	end
	wreck.Older, wreck.Newer = nil, nil
	damage.Count -= 1
end

local function append(damage: Damage, wreck: Wreck)
	local newest = damage.Newest
	wreck.Older = newest
	if newest then
		newest.Newer = wreck
	else
		damage.Oldest = wreck
	end
	damage.Newest = wreck
	damage.Count += 1
end

local function forget(damage: Damage, wreck: Wreck)
	unlink(damage, wreck)
	damage.Cities[wreck.City].Wrecks[key(wreck.X, wreck.Z)] = nil
end

local function evict(damage: Damage)
	local oldest = assert(damage.Oldest, "Missing oldest wreck")
	forget(damage, oldest)
	local district = damage.Cities[oldest.City]
	if next(district.Members) then
		table.insert(district.Pending, { Kind = ImpactWire.Clear, X = oldest.X, Z = oldest.Z })
	end
end

function Impacts.Leave(damage: Damage, player: Player)
	local id = damage.Players[player]
	if id and id > 0 then
		damage.Cities[id].Members[player] = nil
	end
	damage.Players[player] = nil
end

local function flushCity(district: District, city: number)
	local changes = district.Pending
	if #changes == 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	local bytes = ImpactWire.Encode(changes, 1, #changes)
	for player in district.Members do
		Packets.CityImpacts:FireClient(player, city, now, bytes, true)
	end
	table.clear(changes)
end

function Impacts.Flush(damage: Damage)
	for city, district in damage.Cities do
		flushCity(district, city)
	end
end

function Impacts.Expire(damage: Damage, now: number)
	local oldest = damage.Oldest
	while oldest and oldest.Expires <= now do
		forget(damage, oldest)
		oldest = damage.Oldest
	end
end

function Impacts.Subscribe(damage: Damage, player: Player, state: Flight.State)
	local city, _, _, distance = Flight.District(state)
	local nextDistrict = if distance < (Planet.CityRadius + 8) * Planet.Cell
			and state.Altitude < 10000
		then city
		else 0
	if damage.Players[player] == nextDistrict then
		return
	end
	Impacts.Leave(damage, player)
	damage.Players[player] = nextDistrict
	Packets.DistrictSync:FireClient(player, nextDistrict)
	if nextDistrict == 0 then
		return
	end
	local district = damage.Cities[nextDistrict]
	flushCity(district, nextDistrict)
	district.Members[player] = true
	local changes: { ImpactWire.Change } = {}
	local now = workspace:GetServerTimeNow()
	for _, wreck in district.Wrecks do
		if wreck.Expires > now then
			table.insert(changes, {
				Kind = ImpactWire.Snapshot,
				X = wreck.X,
				Z = wreck.Z,
				Remaining = wreck.Expires - now,
				Mask = if wreck.Alive > 0 then wreck.Mask else nil,
			})
		end
	end
	if #changes > 0 then
		Packets.CityImpacts:FireClient(player, city, now, ImpactWire.Encode(changes, 1, #changes), false)
	end
end

local function capsule(site: Vector2, from: Vector3, to: Vector3, radius: number): { number }
	local cx, cz = site.X, site.Y
	return {
		ImpactWire.Quantize(from.X - cx),
		ImpactWire.Quantize(from.Y),
		ImpactWire.Quantize(from.Z - cz),
		ImpactWire.Quantize(to.X - cx),
		ImpactWire.Quantize(to.Y),
		ImpactWire.Quantize(to.Z - cz),
		math.clamp(math.round(radius * ImpactWire.Quantum), 0, 65535),
	}
end

local function strike(
	damage: Damage,
	city: number,
	x: number,
	z: number,
	grid: Structure.Grid,
	shape: { number },
	works: Works.Site?
): number
	local district = damage.Cities[city]
	local id = key(x, z)
	local now = workspace:GetServerTimeNow()
	local standing: Wreck? = district.Wrecks[id]
	if standing and standing.Expires <= now then
		forget(damage, standing)
		standing = nil
	end
	local mask = if standing then standing.Mask else Structure.Full(grid)
	local q = ImpactWire.Quantum
	local ax, ay, az = shape[1] / q, shape[2] / q, shape[3] / q
	local bx, by, bz, radius = shape[4] / q, shape[5] / q, shape[6] / q, shape[7] / q
	local removed = if works
		then Works.Carve(works, mask, ax, ay, az, bx, by, bz, radius)
		else Structure.Carve(grid, mask, ax, ay, az, bx, by, bz, radius)
	if removed == 0 then
		return 0
	end
	removed += if works
		then Works.Settle(works, mask)
		else Structure.Settle(grid, mask, Planet.CollapseStrength)
	local kind = ImpactWire.Hit
	local wreck: Wreck
	if standing then
		wreck = standing
		unlink(damage, wreck)
	else
		kind = ImpactWire.Fresh
		if damage.Count >= Planet.MaxRuins then
			evict(damage)
		end
		wreck = { City = city, X = x, Z = z, Expires = 0, Grid = grid, Mask = mask, Alive = grid.Count }
		district.Wrecks[id] = wreck
	end
	wreck.Alive -= removed
	wreck.Expires = now + Planet.RebuildSeconds
	append(damage, wreck)
	if next(district.Members) then
		table.insert(district.Pending, { Kind = kind, X = x, Z = z, Shape = shape })
	end
	return removed
end

local function touches(grid: Structure.Grid, center: Vector3, site: Vector2, radius: number): boolean
	local lx, lz = center.X - site.X, center.Z - site.Y
	local dx = lx - math.clamp(lx, -grid.W / 2, grid.W / 2)
	local dy = center.Y - math.clamp(center.Y, 0, grid.H)
	local dz = lz - math.clamp(lz, -grid.D / 2, grid.D / 2)
	return dx * dx + dy * dy + dz * dz < radius * radius
end

local function raze(damage: Damage, city: number, center: Vector3, touch: number, carve: number): number
	local district, cell, limit = damage.Cities[city], Planet.Cell, Planet.CityRadius
	local east, south, margin = center.X, center.Z, touch + cell / 2
	local share = 0
	for x = math.max(-limit, math.ceil((east - margin) / cell)), math.min(limit, math.floor((east + margin) / cell)) do
		for z = math.max(-limit, math.ceil((south - margin) / cell)), math.min(limit, math.floor((south + margin) / cell)) do
			local grid, site = plot(district, city, x, z)
			if grid and touches(grid, center, site, touch) then
				share += strike(damage, city, x, z, grid, capsule(site, center, center, carve)) / grid.Count
			end
		end
	end
	return share
end

local function shake(damage: Damage, city: number, works: Works.Site, center: Vector3, radius: number): number
	local origin = Vector2.new(works.X * Planet.Cell, works.Z * Planet.Cell)
	if not Works.Touches(works, center.X - origin.X, center.Y, center.Z - origin.Y, radius) then
		return 0
	end
	local shape = capsule(origin, center, center, radius)
	return strike(damage, city, works.X, works.Z, works.Grid, shape, works) / works.Grid.Count
end

function Impacts.Blast(damage: Damage, city: number, center: Vector3, radius: number, power: number): number
	local tune = Planet.Demolition
	local touch = radius * tune.Touch
	local share = raze(damage, city, center, touch, radius * tune.Carve)
	if power < tune.Works then
		return share
	end
	local x, z = math.round(center.X / Planet.Cell), math.round(center.Z / Planet.Cell)
	for _, works in Works.Covering(Planet.Cities[city].Seed, Planet.CityRadius, x, z) do
		share += shake(damage, city, works, center, touch)
	end
	return share
end

function Impacts.Shock(state: Flight.State, damage: Damage, strength: number): (boolean, number)
	local city, east, south, distance = Flight.District(state)
	if state.Altitude > 520 or state.Altitude < 0 or distance > Planet.CityRadius * Planet.Cell then
		return false, 0
	end
	local radius = Planet.ShockRadius * strength
	local center = Vector3.new(east, state.Altitude, south)
	for player in damage.Cities[city].Members do
		Packets.ShockFront:FireClient(player, city, center, radius)
	end
	local share = raze(damage, city, center, radius, radius)
	for _, works in Works.Registry(Planet.Cities[city].Seed, Planet.CityRadius).Sites do
		share += shake(damage, city, works, center, radius)
	end
	return true, share
end

local function brush(
	damage: Damage,
	city: number,
	works: Works.Site,
	start: Vector3,
	delta: Vector3,
	now: number
): number?
	local wreck = damage.Cities[city].Wrecks[key(works.X, works.Z)]
	local mask = if wreck and wreck.Expires > now then wreck.Mask else nil
	local ox, oz = works.X * Planet.Cell, works.Z * Planet.Cell
	return Works.Trace(works, mask, start.X - ox, start.Y, start.Z - oz, delta.X, delta.Y, delta.Z)
end

local function contact(
	damage: Damage,
	city: number,
	x: number,
	z: number,
	start: Vector3,
	delta: Vector3,
	now: number
): (number?, Structure.Grid?, Vector2)
	local district = damage.Cities[city]
	local grid, site = plot(district, city, x, z)
	if not grid or math.min(start.Y, start.Y + delta.Y) > grid.H + 0.8 then
		return nil, nil, site
	end
	local cx, cz = site.X, site.Y
	local wreck = district.Wrecks[key(x, z)]
	if wreck and wreck.Expires > now then
		if wreck.Alive == 0 then
			return nil, nil, site
		end
		local t =
			Structure.Trace(grid, wreck.Mask, start.X - cx, start.Y, start.Z - cz, delta.X, delta.Y, delta.Z)
		return t, grid, site
	end
	local t =
		Layout.Contact(start.X, start.Y, start.Z, delta.X, delta.Y, delta.Z, cx, cz, grid.W, grid.H, grid.D)
	return t, grid, site
end

function Impacts.Cast(damage: Damage, city: number, start: Vector3, delta: Vector3): number?
	local now = workspace:GetServerTimeNow()
	local seed, limit = Planet.Cities[city].Seed, Planet.CityRadius
	local first: number? = nil
	Layout.Trace(start.X, start.Z, delta.X, delta.Z, Planet.Cell, limit, function(x, z)
		first = contact(damage, city, x, z, start, delta, now)
		for _, works in Works.Covering(seed, limit, x, z) do
			local touch = brush(damage, city, works, start, delta, now)
			if touch then
				first = math.min(first or touch, touch)
			end
		end
		return first ~= nil
	end)
	return first
end

function Impacts.Sweep(state: Flight.State, dt: number, damage: Damage): (number?, number, number)
	local delta = state.Velocity * dt
	if math.min(state.Altitude, state.Altitude + delta.Y) > 540 then
		return nil, 0, 0
	end
	local city, east, south, distance = Flight.District(state)
	if distance > (Planet.CityRadius + 2) * Planet.Cell + delta.Magnitude then
		return nil, 0, 0
	end
	local share = 0
	local start = Vector3.new(east, state.Altitude, south)
	local first: number? = nil
	local crushed = 0
	local speed = state.Velocity.Magnitude
	local canBreak = speed >= (if state.Tumble > 0 then Planet.TumbleImpactSpeed else Planet.ImpactSpeed)
	local radius = math.min(Planet.PunchMaxRadius, Planet.PunchRadius + speed * Planet.PunchGrowth)
	local now = workspace:GetServerTimeNow()
	local seed = Planet.Cities[city].Seed
	local tested: { [Works.Site]: boolean } = {}
	Layout.Trace(east, south, delta.X, delta.Z, Planet.Cell, Planet.CityRadius, function(x, z)
		local stop = false
		local t, grid, site = contact(damage, city, x, z, start, delta, now)
		if t and grid then
			first = first or t
			if not canBreak then
				stop = true
			else
				local removed = strike(damage, city, x, z, grid, capsule(site, start, start + delta, radius))
				if removed > 0 then
					crushed += 1
					share += removed / grid.Count
				end
			end
		end
		for _, works in Works.Covering(seed, Planet.CityRadius, x, z) do
			if tested[works] then
				continue
			end
			tested[works] = true
			local touch = brush(damage, city, works, start, delta, now)
			if not touch then
				continue
			end
			first = math.min(first or touch, touch)
			if not canBreak then
				stop = true
				continue
			end
			local origin = Vector2.new(works.X * Planet.Cell, works.Z * Planet.Cell)
			local shape = capsule(origin, start, start + delta, radius)
			local removed = strike(damage, city, works.X, works.Z, works.Grid, shape, works)
			if removed > 0 then
				crushed += 1
				share += removed / works.Grid.Count
			end
		end
		return stop
	end)
	if first and state.Tumble <= 0 then
		state.Tumble = if canBreak then 1.25 else 0.25
	end
	return first, crushed, share
end

return Impacts
