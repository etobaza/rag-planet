--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.CFrame = roblox.CFrame

local Planet = require("../src/shared/Config/Planet")
local Layout = require("../src/shared/World/CityLayout")
local Roads = require("../src/shared/World/Roads")
local Hospital = require("../src/shared/World/Hospital")
local Landmarks = require("../src/client/Controllers/FlightController/Kit/Landmarks")

local scale, cell, floor = Planet.SurfaceScale, Planet.Cell, Planet.RenderHeight
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, cell)
local asphalt, paint = 1, 2
local person, head = 0.35, 1.8
local vanLength, vanWidth, vanHeight = 7.4, 3.6, 3.4
local step = 0.5

local function fail(name: string, message: string)
	error(`[defect] World/Hospital.luau: {name} {message}`, 0)
end

local function hits(
	solids: { number },
	x: number,
	z: number,
	radius: number,
	low: number,
	high: number
): boolean
	for at = 1, #solids, 9 do
		local ax, ay, az = solids[at], solids[at + 1], solids[at + 2]
		local dx, dz = solids[at + 3] - ax, solids[at + 5] - az
		local length = math.sqrt(dx * dx + dz * dz)
		local ux, uz = dx / length, dz / length
		local along = (x - ax) * ux + (z - az) * uz
		local side = math.abs((z - az) * ux - (x - ax) * uz)
		if along < -radius or along > length + radius or side > solids[at + 6] / 2 + radius then
			continue
		end
		local top = ay + (solids[at + 4] - ay) * math.clamp(along / length, 0, 1)
		if top > low and top - solids[at + 7] < high then
			return true
		end
	end
	return false
end

local function surface(flats: { number }, x: number, z: number): number
	local layer = 0
	for at = 1, #flats, 7 do
		local inside = x >= flats[at] and x <= flats[at + 2] and z >= flats[at + 1] and z <= flats[at + 3]
		if inside and flats[at + 4] ~= paint and flats[at + 6] ~= 2 then
			layer = flats[at + 4]
		end
	end
	return layer
end

local function driven(drives: { number }, x: number, z: number): boolean
	for at = 1, #drives, 5 do
		local inside = x >= drives[at] and x <= drives[at + 2] and z >= drives[at + 1] and z <= drives[at + 3]
		if inside and drives[at + 4] == Landmarks.Vehicle then
			return true
		end
	end
	return false
end

local function crowded(props: { Landmarks.Prop }, x: number, z: number, radius: number): string?
	for _, prop in props do
		if math.sqrt((prop.X - x) ^ 2 + (prop.Z - z) ^ 2) < radius then
			return prop.Name
		end
	end
	return nil
end

for _, site in Hospital.Sites do
	local shape = Landmarks.Shape(site.Landmark)
	local lx, lz, w, d = Layout.Origin(site.Landmark)
	local ox, oz = lx * cell - cell / 2, lz * cell - cell / 2
	local function flat(position: Vector3): (number, number, number)
		return position.X / scale - ox, (position.Y - floor) / scale, position.Z / scale - oz
	end
	local function within(label: string, x: number, z: number)
		if x < 0 or z < 0 or x > w * cell or z > d * cell then
			fail(site.Name, `{label} at {x}, {z} lies outside landmark {site.Landmark}`)
		end
	end
	local function stand(label: string, position: Vector3)
		local x, y, z = flat(position)
		within(label, x, z)
		if math.abs(y) > 0.01 then
			fail(site.Name, `{label} floats {y} m above the landmark ground`)
		end
		local layer = surface(shape.Flats, x, z)
		if layer == 0 or layer == asphalt then
			fail(site.Name, `{label} at {x}, {z} stands on layer {layer}, not on a footway`)
		end
		if hits(shape.Solids, x, z, person, 0.05, head) then
			fail(site.Name, `{label} at {x}, {z} stands inside a wall`)
		end
		local prop = crowded(shape.Props, x, z, 1.2)
		if prop then
			fail(site.Name, `{label} at {x}, {z} stands on a {prop}`)
		end
	end
	local function lane(label: string, from: Vector3, to: Vector3)
		local ax, _, az = flat(from)
		local bx, _, bz = flat(to)
		local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		for k = 0, math.ceil(length / step) do
			local t = math.min(1, k * step / length)
			local x, z = ax + (bx - ax) * t, az + (bz - az) * t
			within(label, x, z)
			if hits(shape.Solids, x, z, vanWidth / 2, 0.05, vanHeight) then
				fail(site.Name, `{label} drives into a wall at {x}, {z}`)
			end
			local prop = crowded(shape.Props, x, z, vanWidth / 2 + 0.6)
			if prop then
				fail(site.Name, `{label} drives into a {prop} at {x}, {z}`)
			end
		end
	end
	local function road(label: string, frame: CFrame)
		local x, y, z = frame.Position.X / scale, (frame.Position.Y - floor) / scale, frame.Position.Z / scale
		if math.abs(y + 0.15) > 0.01 then
			fail(site.Name, `{label} is {y} m high, off the road surface`)
		end
		local leg, s = Roads.Nearest(map, x, z, Roads.Drive)
		if not leg then
			fail(site.Name, `{label} has no drive lane near it`)
			return
		end
		local px, pz, hx, hz = Roads.Point(leg, s)
		if math.sqrt((px - x) ^ 2 + (pz - z) ^ 2) > 0.05 then
			fail(site.Name, `{label} is {px - x}, {pz - z} m off the nearest lane`)
		end
		if hx * frame.LookVector.X + hz * frame.LookVector.Z < 0.99 then
			fail(site.Name, `{label} faces against the lane's flow`)
		end
	end

	local door = site.Door
	stand("Door", door.Position)
	local bx, _, bz = flat(door.Position - door.LookVector * 1.5 * scale)
	if not hits(shape.Solids, bx, bz, 0, 0.05, head) then
		fail(site.Name, "Door has no building behind it")
	end
	for index = 1, 3 do
		stand(`staff spot {index}`, door.Position + door.LookVector * 3 + door.RightVector * (index - 2) * 4)
		stand(`unload spot {index}`, door.Position + door.LookVector * 3 + door.RightVector * (index * 2 - 3))
	end
	if #site.Wait < 2 then
		fail(site.Name, "needs at least two Wait spots")
	end
	for index, spot in site.Wait do
		stand(`Wait {index}`, spot.Position)
	end

	if #site.Bays < 3 then
		fail(site.Name, "needs at least three Bays")
	end
	for index, bay in site.Bays do
		local x, y, z = flat(bay.Position)
		if math.abs(y) > 0.01 then
			fail(site.Name, `Bay {index} floats {y} m above the landmark ground`)
		end
		if not hits(shape.Solids, x, z, 0, vanHeight, 12) then
			fail(site.Name, `Bay {index} is not under a canopy`)
		end
		local fx, fz = bay.LookVector.X, bay.LookVector.Z
		for u = -vanLength / 2, vanLength / 2, step do
			for v = -vanWidth / 2, vanWidth / 2, vanWidth / 6 do
				local px, pz = x + fx * u - fz * v, z + fz * u + fx * v
				if surface(shape.Flats, px, pz) ~= asphalt then
					fail(site.Name, `Bay {index} leaves the asphalt at {px}, {pz}`)
				end
				if hits(shape.Solids, px, pz, 0, 0.05, vanHeight) then
					fail(site.Name, `Bay {index} parks into a wall at {px}, {pz}`)
				end
			end
		end
		local prop = crowded(shape.Props, x, z, vanLength / 2 + 0.6)
		if prop then
			fail(site.Name, `Bay {index} parks on a {prop}`)
		end
	end

	for label, curb in { Curb = site.Curb, Exit = site.Exit } do
		road(`{label}.Road`, curb.Road)
		local path = curb.Path
		local inside = if label == "Curb" then path[1] else path[#path]
		local ix, _, iz = flat(inside)
		if not driven(shape.Drives, ix, iz) then
			fail(site.Name, `{label} crosses the footway outside a vehicle drive at {ix}, {iz}`)
		end
		for index, point in path do
			local x, y, z = flat(point)
			if math.abs(y) > 0.01 then
				fail(site.Name, `{label}.Path {index} floats {y} m above the landmark ground`)
			end
			if surface(shape.Flats, x, z) ~= asphalt and not driven(shape.Drives, x, z) then
				fail(site.Name, `{label}.Path {index} at {x}, {z} is off the drive`)
			end
		end
		local route: { Vector3 } = if label == "Curb" then { curb.Road.Position } else {}
		table.move(path, 1, #path, #route + 1, route)
		if label == "Exit" then
			table.insert(route, curb.Road.Position)
		end
		for index = 1, #route - 1 do
			lane(`{label} leg {index}`, route[index], route[index + 1])
		end
		for index, bay in site.Bays do
			if label == "Curb" then
				lane(`Curb to Bay {index}`, path[#path], bay.Position)
			else
				lane(`Bay {index} to Exit`, bay.Position, path[1])
			end
		end
	end

	local pad = site.Pad
	if pad then
		local x, y, z = flat(pad.Position)
		if
			not hits(shape.Solids, x, z, 0, y - 0.05, y + 0.05)
			or hits(shape.Solids, x, z, 0, y + 0.05, y + head)
		then
			fail(site.Name, `Pad at {x}, {y}, {z} is not on an open deck`)
		end
	end

	local found, gap = Hospital.Nearest(site.Center + Vector3.new(5, 0, 5))
	if found ~= site or gap > 8 then
		fail(site.Name, "is not the nearest site to its own centre")
	end
	if site.Reach <= 0 then
		fail(site.Name, "has no Reach")
	end
end

print(`hospital: {#Hospital.Sites} sites checked`)
