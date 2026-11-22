--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Flight = require(ReplicatedStorage.World.Flight)
local Geodesy = require(ReplicatedStorage.World.Geodesy)
local Planet = require(ReplicatedStorage.Config.Planet)
local Waypoints = {}

type Target = { Name: string, Id: number, Ray: Vector3, Distance: number }
export type Pin = { Text: string, X: number, Y: number, Angle: number, Edge: boolean }
local landmarks = {
	{ Name = "City center", X = 0, Z = 0 },
	{ Name = "Riverfront", X = 14, Z = 8 },
	{ Name = "North district", X = -6, Z = -23 },
	{ Name = "West district", X = -25, Z = 11 },
}

local function surface(
	state: Flight.State,
	lat: number,
	lon: number,
	altitude: number,
	name: string,
	id: number
): Target
	local east, north, ground = Geodesy.Relative(state.Latitude, state.Longitude, lat, lon, Planet.Radius)
	local ray = Vector3.new(east, altitude - state.Altitude, -north)
	return { Name = name, Id = id, Ray = ray, Distance = math.sqrt(ground ^ 2 + ray.Y ^ 2) }
end

local function destination(state: Flight.State, id: number): Target
	local name = Flight.Name(id)
	local city = Planet.Cities[id]
	if city then
		return surface(state, city.Latitude, city.Longitude, Planet.SpawnAltitude, name, id)
	elseif id == Flight.DiveId then
		return surface(state, math.rad(38), math.rad(-65), -2450, name, id)
	end
	local body = Flight.Bodies[id - Flight.OrbitId]
	local ray = if body
		then Flight.Relative(state, body)
		else Vector3.yAxis
			* ((if id == Flight.OrbitId then Planet.OrbitAltitude else Planet.MaxAltitude) - state.Altitude)
	return { Name = name, Id = id, Ray = ray, Distance = ray.Magnitude }
end

function Waypoints.Nearest(
	state: Flight.State,
	cityId: number,
	distance: number,
	selected: number
): { Target }
	local targets: { Target } = {}
	local localAreas = distance < Planet.ApproachDistance and state.Altitude < 9500
	if localAreas then
		local city = Planet.Cities[cityId]
		for _, point in landmarks do
			local lat, lon = Geodesy.Offset(
				city.Latitude,
				city.Longitude,
				point.X * Planet.Cell,
				-point.Z * Planet.Cell,
				Planet.Radius
			)
			local target = surface(state, lat, lon, Planet.SpawnAltitude, point.Name, 0)
			if target.Distance > Planet.Cell * 2 then
				table.insert(targets, target)
			end
		end
	end
	for id = 1, Flight.Destinations do
		local isSurface = id < Flight.OrbitId or id == Flight.DiveId
		if
			id == selected
			or (isSurface and state.Altitude < Planet.OrbitAltitude * 2 and not (localAreas and id == cityId))
			or (not isSurface and state.Altitude > 95000)
		then
			local target = destination(state, id)
			local body = Flight.Bodies[id - Flight.OrbitId]
			local arrival = if body
				then body.Radius * 2.8
				elseif id == Flight.OrbitId then 1000
				else Planet.Cell * 2
			if target.Distance > arrival then
				table.insert(targets, target)
			end
		end
	end
	table.sort(targets, function(a, b)
		local ap, bp = selected > 0 and a.Id == selected, selected > 0 and b.Id == selected
		if ap ~= bp then
			return ap
		end
		return a.Distance < b.Distance
	end)
	return targets
end

local function range(distance: number): string
	if distance >= 1e12 then
		return string.format("%.1f AU", distance / 1.496e11)
	elseif distance >= 1e8 then
		return string.format("%.1f M km", distance / 1e9)
	elseif distance >= 100000 then
		return string.format("%.0f km", distance / 1000)
	elseif distance >= 1000 then
		return string.format("%.1f km", distance / 1000)
	end
	return string.format("%.0f m", distance)
end

function Waypoints.Project(target: Target, camera: Camera, inset: Vector2): Pin
	local view = camera.CFrame:VectorToObjectSpace(target.Ray.Unit)
	local viewport = camera.ViewportSize
	local width, height = math.max(1, viewport.X - inset.X), math.max(1, viewport.Y - inset.Y)
	local focal = viewport.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
	local center = Vector2.new(viewport.X * 0.5 - inset.X, viewport.Y * 0.5 - inset.Y)
	local dir = Vector2.new(view.X, -view.Y)
	if view.Z > 0 and math.abs(target.Ray.Unit.Y) < 0.75 then
		dir = Vector2.new(
			if view.X < 0 then -math.max(math.abs(view.X), view.Z) else math.max(view.X, view.Z),
			-view.Y * 0.5
		)
	elseif dir.Magnitude < 0.001 and view.Z >= 0 then
		dir = Vector2.yAxis
	end
	local offset = dir * (focal / math.max(0.001, -view.Z))
	local halfX, halfY = math.max(1, width * 0.5 - math.min(100, width * 0.20)), height * 0.26
	local scale =
		math.max(math.abs(offset.X) / halfX, math.abs(offset.Y) / halfY, if view.Z >= 0 then 1.001 else 1)
	local pos = center + offset / scale
	return {
		Text = target.Name .. "  " .. range(target.Distance),
		X = pos.X / width,
		Y = pos.Y / height,
		Angle = math.deg(math.atan2(dir.X, -dir.Y)),
		Edge = scale > 1,
	}
end

return Waypoints
