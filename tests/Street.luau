--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.Vector2 = roblox.Vector2
env.CFrame = roblox.CFrame
env.Color3 = roblox.Color3
env.Enum = roblox.Enum

local Planet = require("../src/shared/Config/Planet")
local CityLayout = require("../src/shared/World/CityLayout")
local Towers = require("../src/shared/Law/Towers")
local Site = require("../src/shared/Sandbox/Site")
local Street = require("../src/shared/Sandbox/Street")

local function fail(message: string)
	error(`[defect] Sandbox/Street.luau: {message}`, 0)
end

local pitch, curb = Planet.Cell * Planet.SurfaceScale, Planet.RenderHeight
local seed, radius = Planet.Cities[1].Seed, Planet.CityRadius
local looks = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis, Vector3.new(0.6, 0, -0.8) }
local streets, squares = 0, 0

local function wire(value: number): number
	return string.unpack("f", string.pack("f", value))
end

local function check(position: Vector3, look: Vector3)
	if Site.Inside(position, 0) then
		return
	end
	local x, z = math.round(position.X / pitch), math.round(position.Z / pitch)
	local center, heading = Street.Snap(position, look)
	if not center then
		return fail(`cell ({x}, {z}) has no place for an event`)
	end
	local lane = Street.Lane(center, heading)
	if not lane then
		return fail(`an event at {position} snapped into the park`)
	end
	local sent = Vector3.new(wire(center.X), wire(center.Y), wire(center.Z))
	local read = Street.Lane(sent, wire(heading))
	if
		not read
		or read.Half ~= lane.Half
		or math.abs(read.Ahead - lane.Ahead) > 0.1
		or math.abs(read.Behind - lane.Behind) > 0.1
	then
		return fail(`the client reads a different lane at {position}`)
	end
	if lane.Half == 90 then
		squares += 1
		return
	end
	streets += 1
	if lane.Half < 40 or math.max(lane.Ahead, lane.Behind) < 150 then
		fail(`the lane at {position} is too small`)
	end
	local forward = Vector3.new(math.sin(heading), 0, math.cos(heading))
	local right = forward:Cross(Vector3.yAxis)
	for _, ahead in { -lane.Behind, -lane.Behind / 2, 0, lane.Ahead / 2, lane.Ahead } do
		for _, side in { -lane.Half, 0, lane.Half } do
			local point = center + forward * ahead + right * side
			if Towers.Inside(Vector3.new(point.X, curb + 3, point.Z), nil) then
				fail(`the lane at {position} runs through a tower`)
			end
			local height = Street.Height(point) - curb
			if height > Site.Floor - curb or height < -0.6 then
				fail(`the ground at {point} is {height} studs off the sidewalk`)
			end
		end
	end
end

local tries = 0
for x = -40, 40, 5 do
	for z = -44, 44, 5 do
		local kind = CityLayout.Kind(x, z, seed, radius)
		if kind == "Water" or kind == "Wild" then
			continue
		end
		tries += 1
		local look = looks[tries % #looks + 1]
		check(Vector3.new((x + 0.48) * pitch, curb + 3, (z + 0.2) * pitch), look)
		check(Vector3.new((x - 0.3) * pitch, curb + 3, (z - 0.49) * pitch), look)
		check(Vector3.new(x * pitch, curb + 3, z * pitch), look)
	end
end
if streets < 100 or squares < 10 then
	fail(`only {streets} streets and {squares} squares were tried`)
end

if Street.Lane(Site.Center, 0) or Street.Height(Site.Center) ~= Site.Floor then
	fail("an event in the park is laid out along a street")
end
local edge = Site.Center - Vector3.new(0, 0, Site.Size.Y / 2 + 14)
local beside = Street.Snap(edge, Vector3.zAxis)
if not beside or math.abs(beside.Z - edge.Z) > 80 or Site.Inside(beside, 0) then
	fail("a player beside the park does not get the street they stand on")
end
