--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3

local Config = require("../src/shared/Config/Law")
local Shield = require("../src/shared/Law/Shield")

local function fail(message: string)
	error(`[defect] Law/Shield.luau: {message}`, 0)
end

local facing = Vector3.new(0, 0, -1)
if not Shield.Covers(facing, Vector3.new(0, 0, 1)) then
	fail("a shot from straight ahead is not blocked")
end
if Shield.Covers(facing, Vector3.new(0, 0, -1)) then
	fail("a shot from behind is blocked")
end
if Shield.Covers(facing, Vector3.new(1, 0, 0)) or Shield.Covers(facing, Vector3.new(-1, 0, 0)) then
	fail("a shot from the side is blocked")
end
if Shield.Covers(facing, Vector3.new(0, -1, 0)) then
	fail("a shot from straight above is blocked")
end
if Shield.Covers(Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)) or Shield.Covers(facing, Vector3.zero) then
	fail("a degenerate facing or direction is blocked")
end
if Config.Block.Arc <= 0 or Config.Block.Arc >= 1 then
	fail("the arc must lie between the side and straight ahead")
end
if Config.Block.Hits < 2 or Config.Block.Hits % 1 ~= 0 then
	fail("a shield must take a whole number of hits, more than one")
end
if Config.Block.Loose <= 0 then
	fail("a dropped shield must lie for a while")
end
local shields = 0
for kind, unit in Config.Units do
	if unit.Shield then
		shields += 1
		if unit.Stance ~= "Pistol" then
			fail(`{kind} carries a shield without a one-handed weapon`)
		end
	end
end
if shields == 0 then
	fail("no unit carries a shield")
end
