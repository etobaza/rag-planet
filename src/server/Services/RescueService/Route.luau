--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Law = require(ReplicatedStorage.Config.Law)
local Planet = require(ReplicatedStorage.Config.Planet)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Roads = require(ReplicatedStorage.World.Roads)
local Site = require(ReplicatedStorage.Sandbox.Site)

local Route = {}
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell)
local scale = Planet.SurfaceScale
local road = Planet.RenderHeight - 0.15 * scale
local flat = Vector3.new(1, 0, 1)

Route.Road = road

local function nearest(spot: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			best = math.min(best, ((root.Position - spot) * flat).Magnitude)
		end
	end
	return best
end

local function clear(x: number, z: number, near: number): boolean
	local spot = Vector3.new(x, road, z)
	return not Site.Inside(spot, 30) and nearest(spot) >= near * 0.6
end

function Route.Origin(target: Vector3, near: number, far: number, random: Random): Vector3?
	local cell = map.Cell
	local ti, tk = Pursuit.Node(map, target.X / scale, target.Z / scale)
	if not ti or not tk then
		return nil
	end
	local options: { Vector3 } = {}
	for di = -2, 2 do
		for dk = -2, 2 do
			local i, k = ti + di, tk + dk
			local ni, nk = Pursuit.Node(map, (i + 0.5) * cell, (k + 0.5) * cell, 0)
			if ni ~= i or nk ~= k then
				continue
			end
			local x, z = (i + 0.5) * cell * scale, (k + 0.5) * cell * scale
			local gap = math.sqrt((x - target.X) ^ 2 + (z - target.Z) ^ 2)
			if gap >= near and gap <= far and clear(x, z, near) then
				table.insert(options, Vector3.new(x, road, z))
			end
		end
	end
	return if #options > 0 then options[random:NextInteger(1, #options)] else nil
end

function Route.Plan(from: Vector3, target: Vector3, short: number): Pursuit.Path?
	local points =
		Pursuit.Route(map, from.X / scale, from.Z / scale, target.X / scale, target.Z / scale, Law.RouteNodes)
	if not points or #points < 4 then
		return nil
	end
	points = Pursuit.Round(Pursuit.Shorten(points, short / scale), 7)
	for index, value in points do
		points[index] = value * scale
	end
	local path = Pursuit.Path(points)
	return if path.Length >= 30 then path else nil
end

function Route.Extend(path: Pursuit.Path, extra: { Vector3 }): Pursuit.Path
	local points = table.clone(path.Points)
	for _, point in extra do
		table.insert(points, point.X)
		table.insert(points, point.Z)
	end
	return Pursuit.Path(points)
end

function Route.Within(path: Pursuit.Path, reach: number): Pursuit.Path?
	for distance = 0, path.Length, 8 do
		local x, z = Pursuit.Sample(path, distance)
		if nearest(Vector3.new(x, road, z)) <= reach then
			return if distance > 0 then Pursuit.Tail(path, distance) else path
		end
	end
	return nil
end

function Route.Lead(lead: { Vector3 }, path: Pursuit.Path?): Pursuit.Path
	local points: { number } = {}
	for _, point in lead do
		table.insert(points, point.X)
		table.insert(points, point.Z)
	end
	if path then
		table.move(path.Points, 1, #path.Points, #points + 1, points)
	end
	return Pursuit.Path(points)
end

function Route.Start(path: Pursuit.Path): CFrame
	local x, z, hx, hz = Pursuit.Sample(path, 0)
	local heading = Vector3.new(hx, 0, hz)
	if heading.Magnitude < 0.1 then
		heading = Vector3.zAxis
	end
	heading = heading.Unit
	local right = Vector3.new(-heading.Z, 0, heading.X)
	return CFrame.lookAlong(Vector3.new(x, road + 0.1, z) + right * Law.Chase.Lane, heading)
end

function Route.End(path: Pursuit.Path): Vector3
	local points = path.Points
	return Vector3.new(points[#points - 1], road, points[#points])
end

function Route.Encode(path: Pursuit.Path): string
	return Pursuit.Encode(path.Points, 1)
end

function Route.Gap(a: Vector3, b: Vector3): number
	return ((a - b) * flat).Magnitude
end

return Route
