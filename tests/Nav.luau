--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.Vector2 = roblox.Vector2
env.CFrame = roblox.CFrame
env.Color3 = roblox.Color3
env.Enum = roblox.Enum

local Layout = require("../src/shared/Sandbox/Layout")
local Nav = require("../src/shared/Sandbox/Nav")
local Npc = require("../src/shared/Config/Npc")
local Sandbox = require("../src/shared/Config/Sandbox")
local kit = require("../src/shared/Sandbox/PlaygroundKit")

local seed = 7
local function random(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

local function zone(name: string): Layout.Zone
	for _, item in Layout.Zones do
		if item.Name == name then
			return item
		end
	end
	error("No zone " .. name)
end

assert(Nav.Free(0, -221), "The spawn plaza must be walkable")
local lava = zone("Lava1")
assert(not Nav.Free(lava.X, lava.Z), "Lava must be blocked")
assert(not Nav.Free(lava.X - lava.W / 2 - 3, lava.Z), "The lava margin must be blocked")
assert(Nav.Zone(lava.X, lava.Z) == lava, "Zone lookup failed")
assert(not Nav.Free(Layout.Width / 2 - 2, 0), "The rim must be blocked")

local open = Nav.Open()
assert(#open >= 200, `Only {#open} open points`)
for _, point in open do
	assert(Nav.Free(point.X, point.Z), "Open point is blocked")
	assert(
		Layout.Free(Layout.Zones, point.X, point.Z, 0) or Nav.Zone(point.X, point.Z) ~= nil,
		"Open point check"
	)
end

local function walk(fromX: number, fromZ: number, points: { Nav.Point }, allow: string?)
	local x, z = fromX, fromZ
	for _, point in points do
		assert(Nav.Clear(x, z, point.X, point.Z, allow), "Path leg crosses a blocked cell")
		x, z = point.X, point.Z
	end
end

local west, east = lava.X - lava.W / 2 - 10, lava.X + lava.W / 2 + 10
local plaza = zone("SpawnPlaza1")
local approach = plaza.Z + 31
assert(not Nav.Free(plaza.X + 24.5, plaza.Z + 16.5), "A plaza corner stand must be blocked")
local plazaPath = Nav.Path(plaza.X, approach, plaza.X, plaza.Z, plaza.Name)
assert(plazaPath and #plazaPath >= 1, "The plaza approach must reach the centre")
walk(plaza.X, approach, plazaPath, plaza.Name)

for _, item in Layout.Zones do
	if item.Model == "Bench" or item.Model == "LogBench" then
		local frame = CFrame.new(item.X, 0, item.Z) * CFrame.Angles(0, item.Turn * math.pi / 2, 0)
		for name, marker in kit[item.Model].Markers do
			local point = Nav.SeatApproach(frame * marker, Npc.BenchStand)
			assert(point, `No clear approach for {item.Name}/{name}`)
			local route = Nav.Path(plaza.X, plaza.Z, point.X, point.Z)
			local last = route and route[#route]
			assert(
				last and math.abs(last.X - point.X) + math.abs(last.Z - point.Z) < 0.01,
				"Seat unreachable"
			)
		end
	end
end

local across = Nav.Path(west, lava.Z, east, lava.Z)
assert(across and #across >= 2, "No detour around the lava")
walk(west, lava.Z, across :: { Nav.Point })

local started = os.clock()
local planned = 0
for index = 1, 300 do
	local from = open[(index * 37) % #open + 1]
	local to = open[(index * 101 + 13) % #open + 1]
	local path = Nav.Path(from.X, from.Z, to.X, to.Z)
	assert(path, `No path from {from.X},{from.Z} to {to.X},{to.Z}`)
	local points = path :: { Nav.Point }
	walk(from.X, from.Z, points)
	local last = points[#points]
	assert(math.abs(last.X - to.X) < 0.01 and math.abs(last.Z - to.Z) < 0.01, "Path misses its goal")
	planned += 1
end
local each = (os.clock() - started) / planned * 1000
assert(each < 4, `Paths take {each} ms each`)

local inLava = Nav.Path(west, lava.Z, lava.X, lava.Z)
assert(inLava, "A blocked goal should end at the nearest free cell")
local stop = (inLava :: { Nav.Point })[#(inLava :: { Nav.Point })]
assert(Nav.Free(stop.X, stop.Z), "A blocked goal must end on free ground")

local out = Nav.Path(lava.X, lava.Z, west, lava.Z)
assert(out and Nav.Free(out[1].X, out[1].Z), "A blocked start must first leave the zone")

local ring = zone("FightRing1")
assert(not Nav.Free(ring.X, ring.Z) and Nav.Free(ring.X, ring.Z, ring.Name), "Allowed zones must open")
local inRing = Nav.Path(ring.X, ring.Z - 60, ring.X, ring.Z, ring.Name)
assert(inRing, "No path into an allowed zone")

for _ = 1, 100 do
	local from = open[math.floor(random() * #open) + 1]
	local x, z = Nav.Around(from.X, from.Z, 28, random)
	assert(Nav.Free(x, z), "Wander target is blocked")
	local ax, az = Nav.Away(from.X, from.Z, from.X + 5, from.Z, 34, random)
	assert(Nav.Free(ax, az), "Flee target is blocked")
end

local yard = zone("Graveyard1")
assert(Nav.Free(yard.X, yard.Z), "The graveyard must be walkable")
assert(not Nav.Free(yard.X - yard.W / 2, yard.Z), "The graveyard fence must be blocked")
local mourners = Nav.Path(plaza.X, approach, yard.X, yard.Z)
assert(mourners and math.abs(mourners[#mourners].Z - yard.Z) < 0.01, "The graveyard gate must be open")

local function apart(a: Nav.Point, b: Nav.Point): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

local posts = Nav.Posts(Sandbox.NpcCount)
assert(#posts == Sandbox.NpcCount, `Only {#posts} posts`)
for index, post in posts do
	assert(Nav.Free(post.X, post.Z), "Post is blocked")
	for other = index + 1, #posts do
		assert(apart(post, posts[other]) > 40, "Posts too close")
	end
end
local farthest = 0
for _, point in open do
	local least = math.huge
	for _, post in posts do
		least = math.min(least, apart(point, post))
	end
	farthest = math.max(farthest, least)
end
assert(farthest < 100, `A spot is {farthest} studs from every post`)

local views = Nav.Views()
assert(#views >= 80, `Only {#views} viewpoints`)
for index, view in views do
	assert(Nav.Free(view.X, view.Z), "Viewpoint is blocked")
	for other = index + 1, #views do
		assert(apart(view, views[other]) >= 8, "Viewpoints too close")
	end
end
