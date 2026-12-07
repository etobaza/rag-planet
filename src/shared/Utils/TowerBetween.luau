--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)

local s, base, cell, limit = Planet.SurfaceScale, Planet.RenderHeight, Planet.Cell, Planet.CityRadius
local seed = Planet.Cities[1].Seed

return function(from: Vector3, to: Vector3): boolean
	local ax, ay, az = from.X / s, (from.Y - base) / s, from.Z / s
	local dx, dy, dz = to.X / s - ax, (to.Y - base) / s - ay, to.Z / s - az
	local blocked = false
	Layout.Trace(ax, az, dx, dz, cell, limit, function(x, z)
		if Layout.Kind(x, z, seed, limit) ~= "Tower" then
			return false
		end
		local w, h, d = Layout.Tower(x, z, seed, limit, cell)
		local ox, oz = Layout.Lot(x, z, seed, limit, cell)
		blocked = Layout.Contact(ax, ay, az, dx, dy, dz, x * cell + ox, z * cell + oz, w, h, d) ~= nil
		return blocked
	end)
	return blocked
end
