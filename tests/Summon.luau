--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.Vector2 = roblox.Vector2
env.CFrame = roblox.CFrame
env.Color3 = roblox.Color3
env.Enum = roblox.Enum

local Config = require("../src/shared/Config/Sandbox").Summon
local Layout = require("../src/shared/Sandbox/Layout")
local Nav = require("../src/shared/Sandbox/Nav")
local Summon = require("../src/shared/Sandbox/Summon")

local walking = Summon.Start(0, 0, 0)
assert(Summon.Step(walking, 0, 0, Config.Reach + 20, 0.1) == "Walk", "A fresh call must keep walking")
assert(Summon.Step(walking, 0, 0, Config.Reach, 0.2) == "Near", "Inside the reach the dummy is placed")
assert(Summon.Step(walking, 0, 0, 30, 0.2, 31) == "Near", "A machine reach overrides the default")

local seated = Summon.Start(0, 0, 0)
assert(Summon.Step(seated, 0, 0, 200, Config.Rise + Config.Stall - 0.01) == "Walk", "No time to stand up")
assert(
	Summon.Step(seated, 0, 0, 200, Config.Rise + Config.Stall) == "Stalled",
	"A dummy that never starts must stall"
)
assert(Config.Rise + Config.Stall < Config.Deadline, "The first stall must come before the deadline")

local stalled = Summon.Start(0, 0, 0)
local clock, walked = 0, 0
while clock < Config.Stall * 2 do
	clock += Config.Tick
	walked += Config.Step * 2
	assert(Summon.Step(stalled, walked, 0, 200, clock) == "Walk", "A moving dummy must not stall")
end
assert(Summon.Step(stalled, walked + 0.2, 0, 200, clock + Config.Stall - 0.01) == "Walk", "Stalled too early")
assert(
	Summon.Step(stalled, walked + 0.4, 0, 200, clock + Config.Stall) == "Stalled",
	"A blocked dummy must stall"
)

local late = Summon.Start(0, 0, 0)
clock, walked = 0, 0
local verdict: Summon.Verdict = "Walk"
while verdict == "Walk" do
	clock += Config.Tick
	walked += Config.Step * 2
	verdict = Summon.Step(late, walked, 0, 200, clock)
end
assert(verdict == "Late" and math.abs(clock - Config.Deadline) <= Config.Tick, "The deadline must end a call")
assert(Config.Stall < Config.Deadline and Config.Tick < Config.Stall, "Summon timings out of order")

local feet = Vector3.new(4, 10, -6)
local stand = Summon.Stand(feet, Vector3.new(0.6, -0.8, 0), 3)
assert((stand.Position - Vector3.new(4, 13, -6)).Magnitude < 1e-4, "Stand height")
assert((stand.LookVector - Vector3.new(1, 0, 0)).Magnitude < 1e-4, "A placed dummy must stand upright")
assert(Summon.Stand(feet, Vector3.new(0, 1, 0), 3).UpVector.Y > 0.999, "A vertical look must stay upright")

local function zone(name: string): Layout.Zone
	for _, item in Layout.Zones do
		if item.Name == name then
			return item
		end
	end
	error("No zone " .. name)
end

local function door(item: Layout.Zone, fromX: number, fromZ: number, toX: number, toZ: number): number
	local path = Nav.Path(fromX, fromZ, toX, toZ, item.Name)
	assert(path and #path >= 2, `No way into {item.Name}`)
	local points = path :: { Nav.Point }
	local x, z = fromX, fromZ
	for index = 1, #points - 1 do
		local point = points[index]
		assert(Nav.Clear(x, z, point.X, point.Z), `The way to {item.Name} crosses a machine`)
		x, z = point.X, point.Z
	end
	local last = points[#points]
	assert(math.abs(last.X - toX) + math.abs(last.Z - toZ) < 0.01, "The path must end on the spot")
	assert(Nav.Clear(x, z, toX, toZ, item.Name), "The last leg must stay inside the machine")
	return math.sqrt((x - toX) ^ 2 + (z - toZ) ^ 2)
end

local called =
	{ "Cannon1", "Rocket1", "GyroCage1", "Catapult1", "Press1", "StairTower1", "DiveTower1", "Mixer1" }
local checked = 0
for _, name in called do
	local item = zone(name)
	local x0, x1, z0, z1 = Layout.Footprint(item)
	for _, from in { { x0 - 30, item.Z }, { x1 + 30, item.Z }, { item.X, z0 - 30 }, { item.X, z1 + 30 } } do
		if Nav.Free(from[1], from[2]) then
			door(item, from[1], from[2], item.X, item.Z)
			checked += 1
		end
	end
end
assert(checked >= 16, `Only {checked} machine approaches were checked`)

local cannon = zone("Cannon1")
for _, from in { { cannon.X - 28, cannon.Z + 6 }, { cannon.X, cannon.Z + 42 }, { cannon.X + 40, cannon.Z } } do
	assert(Nav.Free(from[1], from[2]), "Cannon approach start is blocked")
	local hop = door(cannon, from[1], from[2], cannon.X + 7, cannon.Z - 8)
	assert(hop <= 12, `The cannon is entered {hop} studs from its walk spot`)
end
