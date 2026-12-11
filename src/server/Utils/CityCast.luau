--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Site = require(ReplicatedStorage.Sandbox.Site)

local CityCast = {}
local floor = Site.Floor - 1
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

function CityCast.Step(services: { [string]: any }, from: Vector3, step: Vector3): Vector3?
	local best: number? = services.StreetPropService:Cast(from, step)
	local to = from + step
	if not services.CityFolkService:Floored(to) then
		local wall: number? = services.FlightService:Cast(from, step)
		if wall then
			best = math.min(best or wall, wall)
		end
		if to.Y < floor and step.Y < 0 then
			local land = math.clamp((floor - from.Y) / step.Y, 0, 1)
			best = math.min(best or land, land)
		end
	end
	return if best then from + step * best else nil
end

function CityCast.Clear(services: { [string]: any }, from: Vector3, step: Vector3): boolean
	local ignored: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	local sandbox = workspace:FindFirstChild("Sandbox")
	local npcs = sandbox and sandbox:FindFirstChild("Npcs")
	if npcs then
		table.insert(ignored, npcs)
	end
	params.FilterDescendantsInstances = ignored
	return workspace:Raycast(from, step, params) == nil and services.FlightService:Cast(from, step) == nil
end

function CityCast.Near(point: Vector3, at: Vector3, velocity: Vector3, seconds: number, wide: number): boolean
	local speed = velocity.Magnitude
	if speed < 1 then
		return false
	end
	local offset = point - at
	local along = offset:Dot(velocity / speed)
	return math.abs(along) <= speed * seconds and (offset - velocity / speed * along).Magnitude <= wide
end

return CityCast
