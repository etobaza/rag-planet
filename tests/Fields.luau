--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.CFrame = roblox.CFrame

local Fields = require("../src/shared/Sandbox/Fields")

local Vector3 = roblox.Vector3
local Vector2 = roblox.Vector2
local CFrame = roblox.CFrame

local function near(a: number, b: number, message: string)
	assert(math.abs(a - b) < 1e-3, `{message}: {a} vs {b}`)
end

local origin = Vector3.new(0, 0, 0)
local ahead = Vector3.new(0, 0, -1)
assert(
	Fields.Cone(origin, ahead, Vector3.new(0, 0, -10), 30, math.rad(21)) == 10,
	"A point dead ahead is in the cone"
)
assert(
	Fields.Cone(origin, ahead, Vector3.new(10, 0, -10), 30, math.rad(21)) == nil,
	"45 degrees off is outside"
)
assert(Fields.Cone(origin, ahead, Vector3.new(0, 0, -40), 30, math.rad(21)) == nil, "Beyond range is outside")

near(Fields.Falloff(0, 80, 1.3), 1, "Push is full at the muzzle")
near(Fields.Falloff(80, 80, 1.3), 0, "Push fades to nothing at range")
assert(Fields.Falloff(40, 80, 1.3) > 0.5, "Push falls off gently with exponent 1.3")

local still = Vector3.new(0, 0, 0)
local pulled = Fields.Pull(Vector3.new(10, 0, 0), still, 30, 160, 95, 0.1)
assert(pulled.X > 0 and math.abs(pulled.Y) < 1e-6, "A void pulls toward its centre")
local far = Fields.Pull(Vector3.new(40, 0, 0), still, 30, 160, 95, 0.1)
assert(far.Magnitude == 0, "Nothing outside the radius is pulled")
local capped = Fields.Pull(Vector3.new(2, 0, 0), Vector3.new(500, 0, 0), 30, 160, 95, 0.1)
near(capped.Magnitude, 95, "Pull speed is capped")
local nearPull = Fields.Pull(Vector3.new(5, 0, 0), still, 30, 160, 95, 0.1).Magnitude
local farPull = Fields.Pull(Vector3.new(25, 0, 0), still, 30, 160, 95, 0.1).Magnitude
assert(nearPull > farPull, "Pull is strongest near the centre")

local points = { Vector3.new(5, 0, 0), Vector3.new(50, 0, 0), Vector3.new(15, 0, 0), Vector3.new(30, 0, 0) }
local hops = Fields.Chain(points, origin, 20, 3)
assert(
	#hops == 3 and hops[1] == 1 and hops[2] == 3 and hops[3] == 4,
	"Lightning chains to the nearest in turn"
)
local skipped = Fields.Chain(points, origin, 20, 3, 1)
assert(skipped[1] == 3 and table.find(skipped, 1) == nil, "The struck body is never chained to again")

near(Fields.Scale(1, true, 1.25, 0.25, 4), 1.25, "Growth steps by 1.25")
near(Fields.Scale(3.5, true, 1.25, 0.25, 4), 4, "Growth clamps at 4x")
near(Fields.Scale(0.3, false, 1.25, 0.25, 4), 0.25, "Shrink clamps at 0.25x")
near(Fields.Snap(0.27, 0.1, 0.75, 0.05), 0.25, "Slow motion snaps to 5% steps")
near(Fields.Snap(2, 0.1, 0.75, 0.05), 0.75, "Slow motion caps at 75%")

local enter = CFrame.lookAlong(Vector3.new(0, 5, 0), Vector3.new(0, 0, 1))
local exit = CFrame.lookAlong(Vector3.new(100, 5, 0), Vector3.new(1, 0, 0))
local arriving = CFrame.new(Vector3.new(1, 5, 0.5))
local out = Fields.Through(enter, exit, arriving, 4)
near(out.Position.X, 104, "Exit lands in front of the exit portal")
near(out.Position.Y, 5, "Height above the portal centre is kept")
local carried = Fields.Carry(enter, exit, Vector3.new(0, 0, -30), 8)
near(carried.X, 30, "Momentum leaves along the exit normal")
local slow = Fields.Carry(enter, exit, Vector3.new(0, 0, -1), 8)
near(slow:Dot(exit.LookVector), 8, "Slow bodies are pushed clear of the exit")

assert(
	Fields.Entering(enter, Vector2.new(5.4, 7.8), 2.5, Vector3.new(0, 5, 1.5), Vector3.new(0, 0, -10)),
	"A body diving in is entering"
)
assert(
	not Fields.Entering(enter, Vector2.new(5.4, 7.8), 2.5, Vector3.new(0, 5, 2), Vector3.new(0, 0, 10)),
	"A body leaving is not entering"
)
assert(
	not Fields.Entering(enter, Vector2.new(5.4, 7.8), 2.5, Vector3.new(6, 5, 1), Vector3.new(0, 0, -10)),
	"Beside the oval is not entering"
)

local face = Fields.Face(Vector3.new(0, 0, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1))
near(face.LookVector.X, 1, "Portals face out of the wall")
near(face.UpVector.Y, 1, "Wall portals stand upright")

local bolt = Fields.Bolt(Vector3.new(0, 100, 0), Vector3.new(0, 0, 0), 7, 10, 0.4)
assert(#bolt == 11, "A bolt has count + 1 points")
assert(bolt[1].Y == 100 and bolt[11].Y == 0, "A bolt runs from sky to strike")
local again = Fields.Bolt(Vector3.new(0, 100, 0), Vector3.new(0, 0, 0), 7, 10, 0.4)
assert(again[5] == bolt[5], "Bolts are deterministic per seed")

local ring = Fields.Ring(origin, 3, 4.5, 0)
assert(#ring == 3, "Lab spawns a ring of three")
for _, point in ring do
	near((point - origin).Magnitude, 4.5, "Ring points sit on the radius")
end

print("Fields ok")
