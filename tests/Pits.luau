--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3, env.Vector2, env.Color3 = roblox.Vector3, roblox.Vector2, roblox.Color3

local Layout = require("../src/shared/World/CityLayout")
local Config = require("../src/shared/Config/Sandbox")
local Sandbox = require("../src/shared/Sandbox/Layout")
local Site = require("../src/shared/Sandbox/Site")
local Ground = require("../src/client/Controllers/FlightController/Kit/Ground")
local Footing = require("../src/client/Controllers/FlightController/Kit/Footing")
local Hull = require("../src/client/Controllers/FlightController/Kit/Hull")

local seed, radius, size = 11, 48, 96
local reach = size / 2
local scale = Site.Scale
local clearing = Layout.Clearing

local function fail(where: string, message: string)
	error(`[defect] {where}: {message}`, 0)
end

local function inside(rects: { number }, stride: number, x: number, z: number): boolean
	for at = 1, #rects, stride do
		if x > rects[at] and x < rects[at + 2] and z > rects[at + 1] and z < rects[at + 3] then
			return true
		end
	end
	return false
end

local expected = 0
for _, hole in Sandbox.Sunken() do
	expected += (hole.X1 - hole.X0) * (hole.Z1 - hole.Z0) / scale ^ 2
end
assert(#Site.Pits(0, 0) == 0, "[defect] Sandbox/Site.luau: a cell outside the park has pits")

local found, cells = 0, 0
for x = clearing[1], clearing[3] do
	for z = clearing[2], clearing[4] do
		local cell = Layout.Describe(x, z, seed, radius, size)
		local pits = Site.Pits(x, z)
		local where = `cell {x}/{z}`
		if #pits == 0 then
			continue
		end
		cells += 1
		local slabs, whole = Footing.Slabs(cell, pits), Footing.Slabs(cell)
		local area = 0
		for at = 1, #pits, 5 do
			local x0, z0, x1, z1 = pits[at], pits[at + 1], pits[at + 2], pits[at + 3]
			area += (x1 - x0) * (z1 - z0)
			local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
			if not inside(whole, 6, mx, mz) or inside(slabs, 6, mx, mz) then
				fail("Kit/Footing.luau", `the middle of a pit still has a walking slab in {where}`)
			end
			local top, bottom = Footing.Floor(whole, mx, mz, scale)
			if Footing.Floor(slabs, mx, mz, scale) ~= nil then
				fail("Kit/Footing.luau", `a pit still has a floor to be put back on in {where}`)
			elseif not top or not bottom or top - bottom < 3 or top < Ground.Road * scale then
				fail("Kit/Footing.luau", `the uncut ground has no floor at {mx}/{mz} of {where}`)
			end
			for _, probe in { { x0, mz, -1, 0 }, { x1, mz, 1, 0 }, { mx, z0, 0, -1 }, { mx, z1, 0, 1 } } do
				local px, pz, ux, uz = probe[1], probe[2], probe[3], probe[4]
				if inside(slabs, 6, px - ux * 0.05, pz - uz * 0.05) then
					fail("Kit/Footing.luau", `a walking slab reaches into a pit at {px}/{pz} of {where}`)
				end
				local ox, oz = px + ux * 0.2, pz + uz * 0.2
				local open = inside(pits, 5, ox, oz)
				if
					math.abs(ox) < reach
					and math.abs(oz) < reach
					and not open
					and not inside(slabs, 6, ox, oz)
				then
					fail(
						"Kit/Footing.luau",
						`the lawn beside a pit has no walking slab at {ox}/{oz} of {where}`
					)
				end
			end
		end
		found += area

		local function flats(near: boolean, cut: { number }?): (number, number, number)
			local ground, lining, walls = 0, 0, 0
			local function emit(_layer, _tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
				if normal ~= 5 then
					if ay >= Ground.Under - 0.5 then
						return
					end
					walls += 1
					local ux, uy, uz = cx - ax, cy - ay, cz - az
					local vx, vy, vz = dx - bx, dy - by, dz - bz
					local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
					local direction = Hull.Directions[normal]
					local length = math.sqrt(nx * nx + ny * ny + nz * nz)
					local facing = nx * direction[1] + ny * direction[2] + nz * direction[3]
					local mx, mz = (ax + cx) / 2 + direction[1] * 0.1, (az + cz) / 2 + direction[3] * 0.1
					if length < 1e-9 or facing < 0.9 * length or not inside(pits, 5, mx, mz) then
						fail("Kit/Ground.luau", `a pit wall faces out of its pit in {where}`)
					end
					return
				end
				local x0, z0, x1, z1 = math.min(ax, cx), math.min(az, cz), math.max(ax, cx), math.max(az, cz)
				if ay < Ground.Under - 0.5 then
					lining += (x1 - x0) * (z1 - z0)
					return
				end
				ground += (x1 - x0) * (z1 - z0)
				if not cut then
					return
				end
				for at = 1, #cut, 5 do
					if
						x0 < cut[at + 2] - 1e-6
						and cut[at] + 1e-6 < x1
						and z0 < cut[at + 3] - 1e-6
						and cut[at + 1] + 1e-6 < z1
					then
						fail(
							"Kit/Ground.luau",
							`{if near then "near" else "far"} ground covers a pit in {where}`
						)
					end
				end
			end
			if near then
				Ground.Near(cell, emit, cut)
			else
				Ground.Far(cell, emit, pits, cut)
			end
			return ground, lining, walls
		end

		local cut = flats(true, nil) - flats(true, pits)
		if math.abs(cut - area) > 1e-3 then
			fail("Kit/Ground.luau", `near ground cut {cut} m² around {area} m² of pits in {where}`)
		end
		local lawn = Site.Lawn(x, z)
		assert(#lawn == 5, `[defect] Site.luau: nearby terrain has no lawn cut in {where}`)
		flats(true, lawn)
		local _, lining, walls = flats(false, lawn)
		if lining < area or walls < #pits / 5 then
			fail("Kit/Ground.luau", `the far ground leaves a pit unlined in {where}`)
		end
	end
end

assert(cells >= 3, `[defect] Sandbox/Site.luau: only {cells} park cells have pits`)
assert(
	math.abs(found - expected) < 1e-3,
	`[defect] Sandbox/Site.luau: pits cover {found} m² of {expected} m² of sunken holes`
)

assert(
	Config.Ramp.Drop >= Config.Lift - Ground.Road * scale,
	"[defect] Config/Sandbox.luau: the playground ramps stop above the road"
)

local apron = 44
local opened = 0
for x = clearing[1], clearing[3] do
	for z = clearing[2], clearing[4] do
		local cell = Layout.Describe(x, z, seed, radius, size)
		local slabs = Footing.Slabs(cell)
		for side = 0, 3 do
			local drives = Ground.Drives(cell, side)
			local from, to = Ground.Span(cell, side)
			local edge = reach - cell.Half[side + 1] - cell.Walk[side + 1]
			for at = 1, #drives, 2 do
				opened += 1
				local a0, a1 = drives[at], drives[at + 1]
				if a0 < from or a1 > to then
					fail("Kit/Ground.luau", `a playground gate runs into the corner of cell {x}/{z}`)
				end
				local px, pz = Ground.Turn(side, a0, edge)
				local qx, qz = Ground.Turn(side, a1, edge - apron / scale)
				local x0 = (math.min(px, qx) + x * size) * scale - Site.Center.X
				local x1 = (math.max(px, qx) + x * size) * scale - Site.Center.X
				local z0 = (math.min(pz, qz) + z * size) * scale - Site.Center.Z
				local z1 = (math.max(pz, qz) + z * size) * scale - Site.Center.Z
				for _, zone in Sandbox.Zones do
					local u0, u1, v0, v1 = Sandbox.Footprint(zone)
					if u0 < x1 and x0 < u1 and v0 < z1 and z0 < v1 then
						fail("Kit/Ground.luau", `{zone.Name} blocks a playground gate in cell {x}/{z}`)
					end
				end
				local mx, mz = Ground.Turn(side, (a0 + a1) / 2, edge + cell.Walk[side + 1] / 2)
				for slab = 1, #slabs, 6 do
					if
						slabs[slab + 4] > Ground.Road
						and inside({ table.unpack(slabs, slab, slab + 3) }, 4, mx, mz)
					then
						fail("Kit/Footing.luau", `the sidewalk blocks a playground gate in cell {x}/{z}`)
					end
				end
			end
		end
	end
end
local gates = 0
for _, side in Ground.Gates do
	gates += #side
end
assert(opened == gates, `[defect] Kit/Ground.luau: {opened} of {gates} playground gates are open`)
print(`pits: {cells} cells, {math.floor(found)} m² sunken`)
