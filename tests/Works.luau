--!strict

local Layout = require("../src/shared/World/CityLayout")
local Structure = require("../src/shared/World/Structure")
local Works = require("../src/shared/World/Works")
local Ground = require("../src/client/Controllers/FlightController/Kit/Ground")
local Landmarks = require("../src/client/Controllers/FlightController/Kit/Landmarks")

local seed, radius, size = 11, 48, 96
local registry = Works.Registry(seed, radius)

local function fail(message: string)
	error(`[defect] {message}`, 0)
end

for id = 1, Layout.Landmarks do
	local x, z = Layout.Origin(id)
	local site = Works.Find(seed, radius, x, z)
	if not site or site.Kind ~= Works.Landmark or site.Id ~= id then
		fail(`World/Works.luau: landmark {id} has no site`)
		return
	end
	local kit = Landmarks.Pieces(id)
	if #kit // 7 ~= site.Count then
		fail(
			`World/Works.luau: landmark {id} lists {site.Count} pieces but Kit/Landmarks.luau draws {#kit // 7}`
		)
	end
	for piece = 1, site.Count do
		local at = piece * 7 - 6
		local x0, z0, x1, z1, y0, y1, rest = Works.Box(site, piece)
		local inner =
			{ kit[at] - 48, kit[at + 1] - 48, kit[at + 2] - 48, kit[at + 3] - 48, kit[at + 4], kit[at + 5] }
		local outer = { x0, z0, x1, z1, y0, y1 }
		for axis = 1, 6 do
			local low = axis == 1 or axis == 2 or axis == 5
			local gap = if low then inner[axis] - outer[axis] else outer[axis] - inner[axis]
			if gap < -0.01 or gap > 1 or rest ~= kit[at + 6] then
				fail(
					`World/Works.luau: landmark {id} piece {piece} does not match Kit/Landmarks.luau; run lune run scripts/works-table.luau`
				)
			end
		end
	end
end

local seen: { [number]: boolean } = {}
for _, site in registry.Sites do
	local id = (site.X + 128) * 256 + site.Z
	if seen[id] then
		fail(`World/Works.luau: two sites share anchor {site.X}/{site.Z}`)
	end
	seen[id] = true
	if Layout.Kind(site.X, site.Z, seed, radius) == "Tower" then
		fail(`World/Works.luau: site anchor {site.X}/{site.Z} is a tower cell`)
	end
	if site.Kind ~= Works.Bridge then
		continue
	end
	for row = 0, 1 do
		local cell = Layout.Describe(site.X, site.Z + row, seed, radius, size)
		for _, near in { true, false } do
			Ground.Works(
				cell,
				function(_layer, _tone, _normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, piece, owner)
					if owner ~= row + 1 or piece == 0 then
						return
					end
					if piece > site.Count then
						fail(
							`Kit/Ground.luau: bridge piece {piece} at {site.X}/{site.Z} is not in World/Works.luau`
						)
					end
					local x0, z0, x1, z1, y0, y1 = Works.Box(site, piece)
					for _, point in { { ax, ay, az }, { bx, by, bz }, { cx, cy, cz }, { dx, dy, dz } } do
						local px, py, pz = point[1], point[2], point[3] + row * size
						if
							px < x0 - 0.05
							or px > x1 + 0.05
							or pz < z0 - 0.05
							or pz > z1 + 0.05
							or py < y0 - 0.05
							or py > y1 + 0.05
						then
							fail(
								`Kit/Ground.luau: bridge piece {piece} at {site.X}/{site.Z} leaves its box in World/Works.luau`
							)
						end
					end
				end,
				near
			)
		end
		local blocks = Ground.Blocks(cell)
		for at = 1, #blocks, 10 do
			if blocks[at + 9] == row + 1 and blocks[at + 8] > site.Count then
				fail(`Kit/Ground.luau: a bridge walking block names a missing piece at {site.X}/{site.Z}`)
			end
		end
	end
end

for z = -radius, radius do
	for x = -radius, radius do
		local id, i, k = Layout.Landmark(x, z)
		if id == 0 then
			continue
		end
		local cell = Layout.Describe(x, z, seed, radius, size)
		local site = Works.Find(seed, radius, x - i, z - k)
		local count = if site then site.Count else 0
		Ground.Works(
			cell,
			function(
				_layer,
				_tone,
				_normal,
				_ax,
				_ay,
				_az,
				_bx,
				_by,
				_bz,
				_cx,
				_cy,
				_cz,
				_dx,
				_dy,
				_dz,
				piece,
				owner
			)
				if owner == 0 and piece > count then
					fail(`Kit/Landmarks.luau: piece {piece} of landmark {id} is not in World/Works.luau`)
				end
			end,
			true
		)
	end
end

local stadium = Works.Find(seed, radius, Layout.Origin(1)) :: Works.Site
local mask = Structure.Full(stadium.Grid)
local fallen = buffer.create(stadium.Grid.Bytes)
local first = Works.Carve(stadium, mask, 0, 10, 0, 0, 10, 0, 1000, fallen)
assert(
	first > 0 and Structure.Count(mask) == 0,
	"[defect] World/Works.luau: a huge blast left stadium pieces standing"
)
mask = Structure.Full(stadium.Grid)
buffer.fill(fallen, 0, 0)
local x0, z0, x1, z1, y0, y1 = Works.Box(stadium, 1)
local removed = Works.Carve(
	stadium,
	mask,
	(x0 + x1) / 2,
	(y0 + y1) / 2,
	(z0 + z1) / 2,
	(x0 + x1) / 2,
	(y0 + y1) / 2,
	(z0 + z1) / 2,
	0.5,
	fallen
)
local dropped = Works.Settle(stadium, mask, fallen)
assert(
	removed >= 1 and dropped >= 1,
	"[defect] World/Works.luau: a broken stand did not take its upper tier down"
)
assert(
	Works.Trace(stadium, mask, -200, 8, -10, 400, 0, 0) ~= nil,
	"[defect] World/Works.luau: a flight through the stadium touched nothing"
)
print(`works: {#registry.Sites} sites`)
