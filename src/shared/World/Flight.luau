--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Geodesy = require(script.Parent.Geodesy)
local Universe = require(script.Parent.Universe)
local Coastline = require(script.Parent.Coastline)
local Layout = require(script.Parent.CityLayout)

export type State =
	{ Latitude: number, Longitude: number, Altitude: number, Velocity: Vector3, Tumble: number }
local bodies = Universe.Generate(Planet.UniverseSeed)
local orbitId = #Planet.Cities + 1
local diveId = orbitId + #bodies + 1
local edgeId = diveId + 1
local Flight = {
	Bodies = bodies,
	OrbitId = orbitId,
	Destinations = edgeId,
	DiveId = diveId,
	TumbleAction = 254,
	ShockAction = 255,
}

function Flight.Name(id: number): string
	if id == diveId then
		return "Atlantic shelf"
	end
	if id == edgeId then
		return "Outer limit"
	end
	if id == orbitId then
		return "Earth orbit"
	end
	return if id < orbitId then Planet.Cities[id].Name else bodies[id - orbitId].Name
end

function Flight.Spawn(id: number?): State
	local city = Planet.Cities[1]
	local lat, lon = Geodesy.Offset(
		city.Latitude,
		city.Longitude,
		Planet.Cell * 8.5 + (if id then id % 9 - 4 else 0),
		-Planet.Cell * 4.5 + (if id then id % 13 - 6 else 0),
		Planet.Radius
	)
	return {
		Latitude = lat,
		Longitude = lon,
		Altitude = Planet.SpawnAltitude,
		Velocity = Vector3.zero,
		Tumble = 0,
	}
end

function Flight.District(state: State): (number, number, number, number)
	local nearest, east, south, distance = 1, 0, 0, math.huge
	for i, city in Planet.Cities do
		local x, n, d =
			Geodesy.Relative(city.Latitude, city.Longitude, state.Latitude, state.Longitude, Planet.Radius)
		if d < distance then
			nearest, east, south, distance = i, x, -n, d
		end
	end
	return nearest, east, south, distance
end

function Flight.Floor(state: State): number
	local city, x, z, d = Flight.District(state)
	if d < (Planet.CityRadius + 7) * Planet.Cell then
		local water = Layout.Kind(
			math.round(x / Planet.Cell),
			math.round(z / Planet.Cell),
			Planet.Cities[city].Seed,
			Planet.CityRadius
		) == "Water"
		return if water then -46 else 1.4
	end
	return if Coastline.Land(math.deg(state.Latitude), math.deg(state.Longitude))
		then 1.4
		else -2700 + 470 * math.sin(state.Latitude * 150) * math.cos(state.Longitude * 240)
end

function Flight.Relative(state: State, body: Universe.Body): Vector3
	local east, north, arc =
		Geodesy.Relative(state.Latitude, state.Longitude, body.Latitude, body.Longitude, 1)
	local scale = if arc > 1e-12 then body.Distance * math.sin(arc) / arc else body.Distance
	local up = body.Distance - (state.Altitude + Planet.Radius) - 2 * body.Distance * math.sin(arc / 2) ^ 2
	return Vector3.new(east * scale, up, -north * scale)
end

function Flight.Advance(state: State, velocity: Vector3, dt: number)
	state.Latitude, state.Longitude = Geodesy.Offset(
		state.Latitude,
		state.Longitude,
		velocity.X * dt,
		-velocity.Z * dt,
		Planet.Radius + state.Altitude
	)
	local alt = math.min(state.Altitude + velocity.Y * dt, Planet.MaxAltitude)
	if alt < 2 then
		alt = math.max(alt, Flight.Floor(state))
	end
	state.Altitude = alt
end

function Flight.Speed(altitude: number, boost: boolean): number
	local base = if boost then Planet.BoostSpeed else Planet.StreetSpeed
	return base + math.max(0, altitude) * (if boost then 0.95 else 0.17)
end

function Flight.ManualSpeed(state: State, boost: boolean, held: number): number
	local charge = if boost then 1 - math.exp(-held / Planet.BoostRampSeconds) else 0
	local speed = Flight.Speed(state.Altitude, boost) * (1 + (Planet.BoostMaxMultiplier - 1) * charge ^ 1.5)
	if state.Altitude < 1e8 then
		return speed
	end
	for _, body in bodies do
		if body.Kind == "Galaxy" or math.abs(body.Distance - Planet.Radius - state.Altitude) > speed then
			continue
		end
		local clearance = math.max(0, Flight.Relative(state, body).Magnitude - body.Radius)
		speed = math.min(speed, math.max(Planet.StreetSpeed, clearance * (if boost then 0.8 else 0.15)))
	end
	return speed
end

function Flight.Thrust(state: State, direction: Vector3, boost: boolean, held: number, dt: number): Vector3
	return state.Velocity:Lerp(direction * Flight.ManualSpeed(state, boost, held), 1 - math.exp(-5 * dt))
end

function Flight.Course(state: State, id: number): (Vector3, boolean)
	if id >= orbitId and id ~= diveId then
		local body = bodies[id - orbitId]
		local r = state.Altitude + Planet.Radius
		local target = if body
			then body.Distance - body.Radius * 2.6 - Planet.Radius
			elseif id == edgeId then Planet.MaxAltitude
			else Planet.OrbitAltitude
		local delta = target - state.Altitude
		local lat, lon =
			if body then body.Latitude else state.Latitude, if body then body.Longitude else state.Longitude
		local east, north = Geodesy.Relative(state.Latitude, state.Longitude, lat, lon, r)
		local velocity = Vector3.new(east, delta, -north) * 0.95
		local limit = math.max(3100, Flight.Speed(state.Altitude, true))
		return velocity / math.max(1, velocity.Magnitude / limit),
			velocity.Magnitude < (if body then body.Radius * 0.015 else 1000)
	end
	local city = Planet.Cities[id] or Planet.Cities[1]
	local targetLat, targetLon =
		Geodesy.Offset(city.Latitude, city.Longitude, Planet.Cell * 0.5, -Planet.Cell * 4.6, Planet.Radius)
	if id == diveId then
		targetLat, targetLon = math.rad(38), math.rad(-65)
	end
	local east, north, distance =
		Geodesy.Relative(state.Latitude, state.Longitude, targetLat, targetLon, Planet.Radius)
	local level = math.clamp(distance * 0.25, 95, 1300000)
	if id == diveId and distance < 450 then
		level = math.max(Flight.Floor(state) + 6, level - 3000 * (1 - distance / 450))
	end
	local climb = level - state.Altitude
	local horizontal = math.min(distance * 1.1, Flight.Speed(state.Altitude, true))
	local k = horizontal / math.max(1, distance)
	return Vector3.new(east * k, climb * 0.83, -north * k), distance < 6 and math.abs(climb) < 4
end

return table.freeze(Flight)
