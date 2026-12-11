--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Boats = require(ReplicatedStorage.Config.Boats)
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Marina = require(ReplicatedStorage.World.Marina)
local Water = require(ReplicatedStorage.World.Water)

local Marine = {}
local check = Boats.Check
local scale, size = Planet.SurfaceScale, Planet.Cell
local seed, radius = Planet.Cities[1].Seed, Planet.CityRadius
local spec = Boats.Marina

function Marine.Legal(position: Vector3): boolean
	return position.Y <= Water.Level + check.Hop and Water.Over(position, -check.Shore * scale)
end

local function nearest(site: Layout.Site, px: number, pz: number): (Vector3?, number)
	local dock = Marina.Of(site)
	if not dock then
		return nil, math.huge
	end
	local ax, az = Layout.Turn(dock.Side, 1, 0)
	local ox, oz = Layout.Turn(dock.Side, 0, 1)
	local lx, lz = px - site.X * size, pz - site.Z * size
	local along, out = lx * ax + lz * az, lx * ox + lz * oz
	local box = dock.Pontoon
	local middle = (box[1] + box[3]) / 2
	local at = math.clamp(out, box[2] + 1, box[4] - 1)
	local gap = math.sqrt((along - middle) ^ 2 + (out - at) ^ 2)
	return Marina.Place(site, dock.Side, middle, at, spec.Top), gap * scale
end

function Marine.Tended(chassis: Vector3, skipper: Player?): boolean
	local character = skipper and skipper.Character
	local body = character and character:FindFirstChild("HumanoidRootPart")
	return body ~= nil and body:IsA("BasePart") and (body.Position - chassis).Magnitude < check.Stay
end

function Marine.Exit(position: Vector3): Vector3?
	local px, pz = position.X / scale, position.Z / scale
	local cx, cz = math.round(px / size), math.round(pz / size)
	local best: Vector3?, least = nil, check.Exit
	for dx = -1, 1 do
		for dz = -1, 1 do
			local x, z = cx + dx, cz + dz
			if Layout.Kind(x, z, seed, radius) == "Water" then
				local spot, gap = nearest(Layout.Describe(x, z, seed, radius, size), px, pz)
				if spot and gap < least then
					best, least = spot, gap
				end
			end
		end
	end
	return best
end

return Marine
