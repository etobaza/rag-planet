--!strict

local Planet = require("../Config/Planet")
local CityLayout = require("../World/CityLayout")
local Site = require("./Site")

export type Lane = { Half: number, Behind: number, Ahead: number }

local Street = {}
local scale, radius = Planet.SurfaceScale, Planet.CityRadius
local seed = Planet.Cities[1].Seed
local pitch = Planet.Cell * scale
local curb = Planet.RenderHeight
local road = curb - 0.15 * scale
local square: Lane = table.freeze({ Half = 90, Behind = 120, Ahead = 120 })
local search, stretch, trim, margin = 2, 2, 0.02, 6
local leash, cramped, lean = pitch * 1.25, 150, 10
local classes: { [number]: number } = {}
local stored = 0

local function land(x: number, z: number): boolean
	local kind = CityLayout.Kind(x, z, seed, radius)
	return kind ~= "Water" and kind ~= "Wild"
end

local function class(x: number, z: number, side: number): number
	local key = ((x + 512) * 1024 + z + 512) * 2 + side
	local known = classes[key]
	if known then
		return known
	end
	if stored >= 2048 then
		table.clear(classes)
		stored = 0
	end
	local found = CityLayout.Edge(x, z, side, seed, radius)
	if side == 0 and found > 0 and not land(x, z) and not land(x, z + 1) then
		found = CityLayout.None
	end
	classes[key] = found
	stored += 1
	return found
end

local function width(kind: number): number
	return (CityLayout.Half[kind + 1] + CityLayout.Walk[kind + 1]) * scale
end

function Street.Height(point: Vector3): number
	if Site.Inside(point, 0) then
		return Site.Floor
	end
	local u, v = point.X / pitch, point.Z / pitch
	local m, p = math.floor(u), math.floor(v)
	local across = CityLayout.Half[class(m, math.round(v), 1) + 1] * scale
	local along = CityLayout.Half[class(math.round(u), p, 0) + 1] * scale
	if math.abs(u - m - 0.5) * pitch < across or math.abs(v - p - 0.5) * pitch < along then
		return road
	end
	return curb
end

function Street.Lane(center: Vector3, heading: number): Lane?
	if Site.Inside(center, 0) then
		return nil
	end
	local x, z = math.sin(heading), math.cos(heading)
	local eastward = math.abs(x) > math.abs(z)
	local sign = math.sign(if eastward then x else z)
	local side = if eastward then 0 else 1
	local u, v = center.X / pitch, center.Z / pitch
	local along, across = if eastward then u else v, if eastward then v else u
	local at, line = math.round(along), math.round(across - 0.5)
	local function kind(cell: number): number
		return if eastward then class(cell, line, side) else class(line, cell, side)
	end
	local narrow = kind(at)
	if
		math.min(math.abs(x), math.abs(z)) > 0.01
		or math.abs(across - line - 0.5) * pitch > 1
		or narrow < CityLayout.Street
	then
		return square
	end
	local function extent(way: number): number
		local far = (0.5 - (along - at) * way) * pitch
		for step = 1, stretch do
			local found = kind(at + way * step)
			if found < CityLayout.Street then
				break
			end
			narrow = math.min(narrow, found)
			far += pitch
		end
		return far
	end
	local ahead, behind = extent(sign), extent(-sign)
	return { Half = width(narrow) - margin, Behind = behind, Ahead = ahead }
end

local function nearest(u: number, v: number, look: Vector3): (Vector3?, boolean, number, number)
	local x, z = math.round(u), math.round(v)
	local best: Vector3?, eastward, gap, kind = nil, false, math.huge, 0
	for cx = x - search, x + search do
		for cz = z - search, z + search do
			for side = 0, 1 do
				local found = class(cx, cz, side)
				if found < CityLayout.Street then
					continue
				end
				local keep = 0.5 - trim
				local pu = if side == 0 then math.clamp(u, cx - keep, cx + keep) else cx + 0.5
				local pv = if side == 0 then cz + 0.5 else math.clamp(v, cz - keep, cz + keep)
				local far = math.sqrt((pu - u) ^ 2 + (pv - v) ^ 2) * pitch
					- lean * math.abs(if side == 0 then look.X else look.Z)
				local point = Vector3.new(pu * pitch, road, pv * pitch)
				if far < gap and not Site.Inside(point, 0) then
					best, eastward, gap, kind = point, side == 0, far, found
				end
			end
		end
	end
	return best, eastward, gap, kind
end

function Street.Snap(position: Vector3, look: Vector3): (Vector3?, number)
	local u, v = position.X / pitch, position.Z / pitch
	local best, eastward, gap, kind = nearest(u, v, look)
	local x, z = math.round(u), math.round(v)
	local home = CityLayout.Kind(x, z, seed, radius)
	local spacious = home == "Park" or home == "Plaza"
	if spacious and (not best or gap > width(kind)) then
		return Vector3.new(position.X, Street.Height(position), position.Z), math.atan2(look.X, look.Z)
	end
	if not best or gap > leash then
		return nil, 0
	end
	local heading = if eastward
		then (if look.X < 0 then -math.pi / 2 else math.pi / 2)
		else (if look.Z < 0 then math.pi else 0)
	local lane = Street.Lane(best, heading)
	if lane and lane.Ahead < cramped and lane.Behind > lane.Ahead then
		heading += math.pi
	end
	return best, heading
end

return table.freeze(Street)
