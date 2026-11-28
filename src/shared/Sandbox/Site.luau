--!strict

local Planet = require("../Config/Planet")
local Sandbox = require("../Config/Sandbox")
local CityLayout = require("../World/CityLayout")
local Layout = require("./Layout")

local seed = Planet.Cities[1].Seed
local cell, radius, scale = Planet.Cell, Planet.CityRadius, Planet.SurfaceScale
local clearing = CityLayout.Clearing

local function inset(side: number): number
	local widest = 0
	local fromX, toX, fromZ, toZ = clearing[1], clearing[3], clearing[2], clearing[4]
	if side == 0 then
		fromZ = toZ
	elseif side == 2 then
		toZ = fromZ
	elseif side == 1 then
		fromX = toX
	else
		toX = fromX
	end
	for x = fromX, toX do
		for z = fromZ, toZ do
			local class = CityLayout.Edge(x, z, side, seed, radius)
			widest = math.max(widest, CityLayout.Half[class + 1] + CityLayout.Walk[class + 1])
		end
	end
	return widest
end

local west = (clearing[1] - 0.5) * cell + inset(3)
local east = (clearing[3] + 0.5) * cell - inset(1)
local north = (clearing[2] - 0.5) * cell + inset(2)
local south = (clearing[4] + 0.5) * cell - inset(0)
local floor = Planet.RenderHeight + Sandbox.Lift
local center = Vector3.new((west + east) / 2 * scale, floor, (north + south) / 2 * scale)
local size = Vector2.new((east - west) * scale, (south - north) * scale)

local Site = {
	West = west,
	East = east,
	North = north,
	South = south,
	Floor = floor,
	Center = center,
	Size = size,
	Scale = scale,
	SpawnEast = (west + east) / 2,
	SpawnSouth = north + 14,
}

function Site.World(x: number, z: number, y: number?): Vector3
	return Vector3.new(center.X + x, floor + (y or 0), center.Z + z)
end

function Site.Local(position: Vector3): Vector3
	return position - center
end

function Site.Inside(position: Vector3, margin: number?): boolean
	local offset = position - center
	local pad = margin or 0
	return math.abs(offset.X) <= size.X / 2 + pad and math.abs(offset.Z) <= size.Y / 2 + pad
end

local none: { number } = table.freeze({})
local pits: { [number]: { number } } = {}
local lawn: { [number]: { number } } = {}

local function key(x: number, z: number): number
	return (x + 512) * 1024 + z + 512
end

for x = clearing[1], clearing[3] do
	for z = clearing[2], clearing[4] do
		local list: { number } = {}
		local ox, oz, reach = (west + east) / 2 - x * cell, (north + south) / 2 - z * cell, cell / 2
		local left, front = math.max(-reach, west - x * cell), math.max(-reach, north - z * cell)
		local right, back = math.min(reach, east - x * cell), math.min(reach, south - z * cell)
		if right > left and back > front then
			lawn[key(x, z)] = table.freeze({ left, front, right, back, 0 })
		end
		for _, hole in Layout.Sunken() do
			local x0, x1 = math.max(ox + hole.X0 / scale, -reach), math.min(ox + hole.X1 / scale, reach)
			local z0, z1 = math.max(oz + hole.Z0 / scale, -reach), math.min(oz + hole.Z1 / scale, reach)
			if x1 > x0 and z1 > z0 then
				table.move({ x0, z0, x1, z1, (Sandbox.Lift - hole.Depth) / scale }, 1, 5, #list + 1, list)
			end
		end
		pits[key(x, z)] = table.freeze(list)
	end
end

function Site.Pits(x: number, z: number): { number }
	return pits[key(x, z)] or none
end

function Site.Lawn(x: number, z: number): { number }
	return lawn[key(x, z)] or none
end

function Site.Spawn(): CFrame
	return CFrame.lookAlong(
		Vector3.new(Site.SpawnEast * scale, floor + Sandbox.SpawnAltitude * scale, Site.SpawnSouth * scale),
		Vector3.zAxis
	)
end

return table.freeze(Site)
