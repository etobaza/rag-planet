--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Geodesy = require(script.Parent.Geodesy)
local Universe = require(script.Parent.Universe)
local Layout = require(script.Parent.CityLayout)

export type State =
	{ Latitude: number, Longitude: number, Altitude: number, Velocity: Vector3, Tumble: number }
local home = Planet.Cities[1]
local orbitId = #Planet.Cities + 1
local Flight = {
	Bodies = Universe.Generate(Planet.UniverseSeed),
	OrbitId = orbitId,
	Destinations = orbitId,
	WalkCourse = 255,
	FlyAction = 252,
	WalkAction = 253,
	TumbleAction = 254,
	ShockAction = 255,
}

function Flight.Name(id: number): string
	return if id == orbitId then "Earth orbit" else Planet.Cities[id].Name
end

function Flight.Spawn(id: number?): State
	local lat, lon = Geodesy.Offset(
		home.Latitude,
		home.Longitude,
		Site.SpawnEast + (if id then id % 9 - 4 else 0),
		-Site.SpawnSouth - (if id then id % 7 - 3 else 0),
		Planet.Radius
	)
	return {
		Latitude = lat,
		Longitude = lon,
		Altitude = Sandbox.SpawnAltitude,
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
	if d >= (Planet.CityRadius + 2) * Planet.Cell then
		return Planet.SeaFloor
	end
	local kind = Layout.Kind(
		math.round(x / Planet.Cell),
		math.round(z / Planet.Cell),
		Planet.Cities[city].Seed,
		Planet.CityRadius
	)
	return if kind == "Water" or kind == "Wild" then Planet.SeaFloor else 1.4
end

function Flight.Reach(altitude: number): number
	return Planet.WrapRadius + math.max(0, altitude) * Planet.ReachSlope
end

local function contain(state: State, sinking: boolean)
	local reach = Flight.Reach(state.Altitude)
	local east, north, distance =
		Geodesy.Relative(home.Latitude, home.Longitude, state.Latitude, state.Longitude, Planet.Radius)
	if distance <= reach then
		return
	end
	local keep = if sinking or state.Altitude > Planet.WrapCeiling
		then reach
		else -math.max(reach / 2, 2 * reach - distance)
	state.Latitude, state.Longitude = Geodesy.Offset(
		home.Latitude,
		home.Longitude,
		east * keep / distance,
		north * keep / distance,
		Planet.Radius
	)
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
	local sinking = alt < state.Altitude
	state.Altitude = alt
	contain(state, sinking)
end

function Flight.Speed(altitude: number, boost: boolean): number
	local base = if boost then Planet.BoostSpeed else Planet.StreetSpeed
	return base + math.max(0, altitude) * (if boost then 0.95 else 0.17)
end

function Flight.ManualSpeed(state: State, boost: boolean, held: number): number
	local charge = if boost then 1 - math.exp(-held / Planet.BoostRampSeconds) else 0
	return Flight.Speed(state.Altitude, boost) * (1 + (Planet.BoostMaxMultiplier - 1) * charge ^ 1.5)
end

function Flight.Thrust(state: State, direction: Vector3, boost: boolean, held: number, dt: number): Vector3
	return state.Velocity:Lerp(direction * Flight.ManualSpeed(state, boost, held), 1 - math.exp(-5 * dt))
end

local landLat, landLon =
	Geodesy.Offset(home.Latitude, home.Longitude, Planet.Cell * 0.5, -Planet.Cell * 4.6, Planet.Radius)

function Flight.Course(state: State, id: number): (Vector3, boolean)
	if id == orbitId then
		local climb = (Planet.OrbitAltitude - state.Altitude) * 0.95
		local limit = math.max(3100, Flight.Speed(state.Altitude, true))
		return Vector3.yAxis * math.clamp(climb, -limit, limit), math.abs(climb) < 1000
	end
	local east, north, distance =
		Geodesy.Relative(state.Latitude, state.Longitude, landLat, landLon, Planet.Radius)
	local far = distance > Planet.CourseApproach
	local level = if far then math.clamp(distance * 0.25, Planet.CourseLevel, 1300000) else 95
	local climb = level - state.Altitude
	local horizontal = math.min(distance * 1.1, Flight.Speed(state.Altitude, true))
	if far and state.Altitude < Planet.CourseLevel - 40 then
		horizontal *= 0.05
	end
	local k = horizontal / math.max(1, distance)
	return Vector3.new(east * k, climb * 0.83, -north * k), distance < 6 and math.abs(climb) < 4
end

function Flight.Here(state: State, id: number): boolean
	if id == orbitId then
		return state.Altitude > Planet.OrbitAltitude - 50000
	end
	local _, _, distance = Geodesy.Relative(state.Latitude, state.Longitude, landLat, landLon, Planet.Radius)
	return distance < Planet.Cell * 2.5 and state.Altitude < 1300
end

return table.freeze(Flight)
