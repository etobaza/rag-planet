--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local ImpactWire = require(ReplicatedStorage.World.ImpactWire)
local Flight = require(ReplicatedStorage.World.Flight)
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
		table.insert(cities, { Plots = {}, Wrecks = {}, Members = {}, Pending = {} })
	end
	return { Cities = cities, Oldest = nil, Newest = nil, Count = 0, Players = {} }
end

local function key(x: number, z: number): number
	return (x + Planet.CityRadius) * (2 * Planet.CityRadius + 1) + z + Planet.CityRadius
end

local function plot(district: District, city: number, x: number, z: number): Structure.Grid?
	local id = key(x, z)
	local grid = district.Plots[id]
	if not grid then
		local seed = Planet.Cities[city].Seed
		grid = vacant
		if Layout.Kind(x, z, seed, Planet.CityRadius) == "Tower" then
			local w, h, d = Layout.Tower(x, z, seed)
			local nx, ny, nz = Layout.Cells(w, h, d)
			grid = Structure.Grid(w, h, d, nx, ny, nz)
		end
		district.Plots[id] = grid
	end
	return if grid == vacant then nil else grid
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

local function capsule(x: number, z: number, from: Vector3, to: Vector3, radius: number): { number }
	local cx, cz = x * Planet.Cell, z * Planet.Cell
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
	shape: { number }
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
	local removed = Structure.Carve(
		grid,
		mask,
		shape[1] / q,
		shape[2] / q,
		shape[3] / q,
		shape[4] / q,
		shape[5] / q,
		shape[6] / q,
		shape[7] / q
	)
	if removed == 0 then
		return 0
	end
	removed += Structure.Settle(grid, mask, Planet.CollapseStrength)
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

local function touches(grid: Structure.Grid, center: Vector3, x: number, z: number, radius: number): boolean
	local lx, lz = center.X - x * Planet.Cell, center.Z - z * Planet.Cell
	local dx = lx - math.clamp(lx, -grid.W / 2, grid.W / 2)
	local dy = center.Y - math.clamp(center.Y, 0, grid.H)
	local dz = lz - math.clamp(lz, -grid.D / 2, grid.D / 2)
	return dx * dx + dy * dy + dz * dz < radius * radius
end

function Impacts.Shock(state: Flight.State, damage: Damage, strength: number): boolean
	local city, east, south, distance = Flight.District(state)
	if state.Altitude > 520 or state.Altitude < 0 or distance > Planet.CityRadius * Planet.Cell then
		return false
	end
	local radius = Planet.ShockRadius * strength
	local district, cell, limit = damage.Cities[city], Planet.Cell, Planet.CityRadius
	local center = Vector3.new(east, state.Altitude, south)
	for player in district.Members do
		Packets.ShockFront:FireClient(player, city, center, radius)
	end
	local margin = radius + cell / 2
	for x = math.max(-limit, math.ceil((east - margin) / cell)), math.min(limit, math.floor((east + margin) / cell)) do
		for z = math.max(-limit, math.ceil((south - margin) / cell)), math.min(limit, math.floor((south + margin) / cell)) do
			local grid = plot(district, city, x, z)
			if grid and touches(grid, center, x, z, radius) then
				strike(damage, city, x, z, grid, capsule(x, z, center, center, radius))
			end
		end
	end
	return true
end

local function contact(
	damage: Damage,
	city: number,
	x: number,
	z: number,
	start: Vector3,
	delta: Vector3,
	now: number
): (number?, Structure.Grid?)
	local district = damage.Cities[city]
	local grid = plot(district, city, x, z)
	if not grid or math.min(start.Y, start.Y + delta.Y) > grid.H + 0.8 then
		return nil, nil
	end
	local cx, cz = x * Planet.Cell, z * Planet.Cell
	local wreck = district.Wrecks[key(x, z)]
	if wreck and wreck.Expires > now then
		if wreck.Alive == 0 then
			return nil, nil
		end
		local t =
			Structure.Trace(grid, wreck.Mask, start.X - cx, start.Y, start.Z - cz, delta.X, delta.Y, delta.Z)
		return t, grid
	end
	local t =
		Layout.Contact(start.X, start.Y, start.Z, delta.X, delta.Y, delta.Z, cx, cz, grid.W, grid.H, grid.D)
	return t, grid
end

function Impacts.Sweep(state: Flight.State, dt: number, damage: Damage): (number?, number)
	local delta = state.Velocity * dt
	if math.min(state.Altitude, state.Altitude + delta.Y) > 540 then
		return nil, 0
	end
	local city, east, south, distance = Flight.District(state)
	if distance > (Planet.CityRadius + 2) * Planet.Cell + delta.Magnitude then
		return nil, 0
	end
	local start = Vector3.new(east, state.Altitude, south)
	local first: number? = nil
	local crushed = 0
	local speed = state.Velocity.Magnitude
	local canBreak = speed >= (if state.Tumble > 0 then Planet.TumbleImpactSpeed else Planet.ImpactSpeed)
	local radius = math.min(Planet.PunchMaxRadius, Planet.PunchRadius + speed * Planet.PunchGrowth)
	local now = workspace:GetServerTimeNow()
	Layout.Trace(east, south, delta.X, delta.Z, Planet.Cell, Planet.CityRadius, function(x, z)
		local t, grid = contact(damage, city, x, z, start, delta, now)
		if not t or not grid then
			return false
		end
		first = first or t
		if not canBreak then
			return true
		end
		if strike(damage, city, x, z, grid, capsule(x, z, start, start + delta, radius)) > 0 then
			crushed += 1
		end
		return false
	end)
	if first and state.Tumble <= 0 then
		state.Tumble = if canBreak then 1.25 else 0.25
	end
	return first, crushed
end

return Impacts
