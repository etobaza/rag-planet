--!strict

local Config = require("../src/shared/Config/Law")
local Marine = require("../src/shared/Law/Marine")

local spec = Config.Marine

local function fail(message: string)
	error(`[defect] Law/Marine.luau: {message}`, 0)
end

local function sea(x: number, z: number): boolean
	return x > 0 and (x - 400) ^ 2 + z ^ 2 > 60 ^ 2
end

if not Marine.Clear(20, 0, 300, 0, sea) then
	fail("open water between two boats is clear")
end
if Marine.Clear(200, 0, 600, 0, sea) then
	fail("an island between two boats blocks the line")
end
if Marine.Clear(50, 0, -50, 0, sea) then
	fail("a line across the shore is not clear water")
end

for _, ahead in { true, false } do
	local berths = Marine.Berths(100, 300, 0, 1, ahead, sea)
	if #berths < 4 or #berths % 2 ~= 0 then
		fail("open water offers several berths")
	end
	for index = 1, #berths, 2 do
		local x, z = berths[index], berths[index + 1]
		local reach = math.sqrt((x - 100) ^ 2 + (z - 300) ^ 2)
		if not sea(x, z) or not Marine.Clear(x, z, 100, 300, sea) then
			fail("a berth sits on water with a clear run to the quarry")
		end
		if reach < spec.Ring[1] - 0.01 or reach > spec.Ring[2] + 0.01 then
			fail("a berth sits inside the ring around the quarry")
		end
		if (z - 300) * (if ahead then 1 else -1) <= 0 then
			fail("berths ahead lie on the bow and berths behind on the stern")
		end
	end
end

local function moat(x: number, _z: number): boolean
	return x > 8
end
if #Marine.Berths(3, 300, 1, 0, true, moat) == 0 then
	fail("a quarry moored against a quay still gets berths out on the water")
end

local cornered = Marine.Berths(20, 0, -1, 0, true, sea)
for index = 1, #cornered, 2 do
	if not sea(cornered[index], cornered[index + 1]) then
		fail("a quarry heading for the beach is never given a berth on land")
	end
end

if not Marine.Boxed({ spec.Box - 1, spec.Box - 5, 200 }, spec.Slow - 1) then
	fail("a slow boat with two boats alongside is boxed in")
end
if Marine.Boxed({ spec.Box - 1, spec.Box - 5 }, spec.Slow + 1) then
	fail("a boat still under way is not boxed in")
end
if Marine.Boxed({ spec.Box - 1, spec.Box + 40 }, 0) then
	fail("one boat alongside does not box a quarry in")
end

local sx, sz = Marine.Shore(200, 0, -100, 0, sea)
if not sx or not sz or sx <= 0 or sx > 4.01 or sz ~= 0 then
	fail("the shore point is the last water before land")
end
if Marine.Shore(100, 200, 300, 200, sea) then
	fail("a run that stays on water has no shore point")
end

if not Marine.Boxed({ spec.Box - 2 }, spec.Slow - 1) then
	fail("a lone boat alongside a stopped quarry boxes it in")
end
if Marine.Boxed({}, 0) then
	fail("no boats box nothing in")
end

local relay = spec.Relay
if not Marine.Behind(0, -(relay.Behind + 10), 0, 0, 0, relay.Speed + 50) then
	fail("a boat far astern of a fast quarry is behind")
end
if Marine.Behind(0, relay.Behind + 10, 0, 0, 0, relay.Speed + 50) then
	fail("a boat ahead of the quarry is not behind")
end
if Marine.Behind(0, -(relay.Behind + 10), 0, 0, 0, relay.Speed - 5) then
	fail("a slow quarry never sends its chasers home")
end

local bx, bz = Marine.Bank(-120, 30, 200, 30, sea)
if not bx or not bz or sea(bx, bz) or bx > -spec.Bank + 4.01 or bx < -spec.Bank - 4.01 or bz ~= 30 then
	fail(`an officer stands {spec.Bank} studs back from the water's edge, on land ({bx}, {bz})`)
end
if Marine.Bank(100, 0, 300, 0, sea) then
	fail("an officer on water has no bank to stand on")
end
if Marine.Bank(-300, 0, -100, 0, sea) then
	fail("a run that stays on land finds no bank")
end

local wx, wz, lx, lz = Marine.Landing(200, 0, -100, 0, sea)
if
	not wx
	or not wz
	or not lx
	or not lz
	or not sea(wx, wz)
	or sea(lx, lz)
	or lx > 0
	or wx - lx > spec.Land + 0.01
then
	fail("a boat beaching for a quarry stops on water and lands its crew on the shore")
end

local Chase = require("../src/shared/Law/Chase")
local fleeing = { X = 0, Z = 0, VelocityX = 0, VelocityZ = -90, HeadX = 0, HeadZ = -1 }
local throttle, steer, slide = Chase.Hunt(1, 0, 260, 0, -1, 70, fleeing, 92, Marine.Course, Marine.Hunt)
if throttle < 0.9 or math.abs(steer) > 0.05 or slide then
	fail("a boat far astern of a fleeing quarry runs flat out and straight")
end
local passed = { X = 0, Z = 0, VelocityX = 0, VelocityZ = 60, HeadX = 0, HeadZ = 1 }
local turnThrottle, turn = Chase.Hunt(1, 0, -60, 0, -1, 80, passed, 92, Marine.Course, Marine.Hunt)
if turnThrottle <= 0 or math.abs(turn) < 1 then
	fail("a boat the quarry passed keeps way on and turns at full rudder")
end
if Marine.Hunt.Box ~= spec.Box or Marine.Hunt.Slow ~= spec.Slow or Marine.Course.Lane ~= 0 then
	fail("boats box and slow by the marine rules and keep no traffic lane")
end
