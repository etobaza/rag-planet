--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Flight = require(ReplicatedStorage.World.Flight)
local Packets = require(ReplicatedStorage.Packets)

type Ruin = { City: number, X: number, Z: number, Expires: number }
type Footprint = { Width: number, Height: number, Depth: number }
type District = {
	Plots: { [number]: Footprint },
	Ruins: { [number]: Ruin },
	Members: { [Player]: boolean },
	Pending: { Ruin },
}
export type Damage = {
	Cities: { District },
	Ring: { Ruin? },
	Head: number,
	Count: number,
	Players: { [Player]: number },
}
local Impacts = {}

function Impacts.New(): Damage
	local cities: { District } = {}
	for _ in Planet.Cities do
		table.insert(cities, { Plots = {}, Ruins = {}, Members = {}, Pending = {} })
	end
	return { Cities = cities, Ring = table.create(Planet.MaxRuins), Head = 1, Count = 0, Players = {} }
end

local function key(x: number, z: number): number
	return (x + Planet.CityRadius) * (2 * Planet.CityRadius + 1) + z + Planet.CityRadius
end

local vacant = table.freeze({ Width = 0, Height = 0, Depth = 0 })

local function footprint(district: District, city: number, x: number, z: number): Footprint
	local id = key(x, z)
	local cached = district.Plots[id]
	if cached then
		return cached
	end
	local seed = Planet.Cities[city].Seed
	local shape = vacant
	if Layout.Kind(x, z, seed, Planet.CityRadius) == "Tower" then
		local w, h, d = Layout.Tower(x, z, seed)
		shape = { Width = w, Height = h, Depth = d }
	end
	district.Plots[id] = shape
	return shape
end

function Impacts.Leave(damage: Damage, player: Player)
	local id = damage.Players[player]
	if id and id > 0 then
		damage.Cities[id].Members[player] = nil
	end
	damage.Players[player] = nil
end

local function encode(entries: { Ruin }, first: number, last: number, now: number): buffer
	local bytes = buffer.create((last - first + 1) * 6)
	for i = first, last do
		local entry = entries[i]
		local at = (i - first) * 6
		buffer.writei8(bytes, at, entry.X)
		buffer.writei8(bytes, at + 1, entry.Z)
		buffer.writef32(bytes, at + 2, if entry.Expires > 0 then math.max(0, entry.Expires - now) else -1)
	end
	return bytes
end

local function flushCity(district: District, city: number)
	local changes = district.Pending
	if #changes == 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	for first = 1, #changes, Planet.MaxRuins do
		local bytes = encode(changes, first, math.min(first + Planet.MaxRuins - 1, #changes), now)
		for player in district.Members do
			Packets.CityImpacts:FireClient(player, city, now, bytes, true)
		end
	end
	table.clear(changes)
end

function Impacts.Flush(damage: Damage)
	for city, district in damage.Cities do
		flushCity(district, city)
	end
end

local function removeOldest(damage: Damage): Ruin
	local oldest = assert(damage.Ring[damage.Head], "Missing oldest ruin")
	damage.Ring[damage.Head] = nil
	damage.Head = damage.Head % Planet.MaxRuins + 1
	damage.Count -= 1
	damage.Cities[oldest.City].Ruins[key(oldest.X, oldest.Z)] = nil
	return oldest
end

function Impacts.Expire(damage: Damage, now: number)
	while damage.Count > 0 do
		if assert(damage.Ring[damage.Head], "Missing oldest ruin").Expires > now then
			break
		end
		removeOldest(damage)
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
	local entries: { Ruin } = {}
	local now = workspace:GetServerTimeNow()
	for _, entry in district.Ruins do
		if entry.Expires > now then
			table.insert(entries, entry)
		end
	end
	if #entries > 0 then
		Packets.CityImpacts:FireClient(player, city, now, encode(entries, 1, #entries, now), false)
	end
end

local function collapse(damage: Damage, city: number, x: number, z: number, expires: number)
	if damage.Count >= Planet.MaxRuins then
		local oldest = removeOldest(damage)
		local prior = damage.Cities[oldest.City]
		if next(prior.Members) then
			table.insert(prior.Pending, { City = oldest.City, X = oldest.X, Z = oldest.Z, Expires = 0 })
		end
	end
	local ruin = { City = city, X = x, Z = z, Expires = expires }
	local district = damage.Cities[city]
	district.Ruins[key(x, z)] = ruin
	damage.Ring[(damage.Head - 1 + damage.Count) % Planet.MaxRuins + 1] = ruin
	damage.Count += 1
	if next(district.Members) then
		table.insert(district.Pending, ruin)
	end
end

function Impacts.Shock(state: Flight.State, damage: Damage, strength: number): boolean
	local city, east, south, distance = Flight.District(state)
	if state.Altitude > 520 or state.Altitude < 0 or distance > Planet.CityRadius * Planet.Cell then
		return false
	end
	local radius = Planet.ShockRadius * strength
	local district, cell = damage.Cities[city], Planet.Cell
	local expires = workspace:GetServerTimeNow() + Planet.RebuildSeconds
	for player in damage.Cities[city].Members do
		Packets.ShockFront:FireClient(player, city, Vector3.new(east, state.Altitude, south), radius)
	end
	for x = math.max(-Planet.CityRadius, math.ceil((east - radius) / cell)), math.min(Planet.CityRadius, math.floor((east + radius) / cell)) do
		for z = math.max(-Planet.CityRadius, math.ceil((south - radius) / cell)), math.min(Planet.CityRadius, math.floor((south + radius) / cell)) do
			if district.Ruins[key(x, z)] then
				continue
			end
			local shape = footprint(district, city, x, z)
			if shape.Height == 0 then
				continue
			end
			local rise = math.max(0, state.Altitude - shape.Height)
			if (x * cell - east) ^ 2 + (z * cell - south) ^ 2 + rise ^ 2 < radius ^ 2 then
				collapse(damage, city, x, z, expires)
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
	delta: Vector3
): number?
	local district = damage.Cities[city]
	if district.Ruins[key(x, z)] then
		return nil
	end
	local shape = footprint(district, city, x, z)
	if shape.Height == 0 or math.min(start.Y, start.Y + delta.Y) > shape.Height + 0.8 then
		return nil
	end
	return Layout.Contact(
		start.X,
		start.Y,
		start.Z,
		delta.X,
		delta.Y,
		delta.Z,
		x * Planet.Cell,
		z * Planet.Cell,
		shape.Width,
		shape.Height,
		shape.Depth
	)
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
	local expires = workspace:GetServerTimeNow() + Planet.RebuildSeconds
	local canBreak = state.Velocity.Magnitude
		>= (if state.Tumble > 0 then Planet.TumbleImpactSpeed else Planet.ImpactSpeed)
	Layout.Trace(east, south, delta.X, delta.Z, Planet.Cell, Planet.CityRadius, function(x, z)
		local t = contact(damage, city, x, z, start, delta)
		if not t then
			return false
		end
		first = first or t
		if not canBreak then
			return true
		end
		collapse(damage, city, x, z, expires)
		crushed += 1
		return false
	end)
	if first and state.Tumble <= 0 then
		state.Tumble = if canBreak then 1.25 else 0.25
	end
	return first, crushed
end

return Impacts
