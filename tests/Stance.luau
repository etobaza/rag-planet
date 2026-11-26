--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.CFrame = roblox.CFrame
env.Vector2 = roblox.Vector2

local Stance = require("../src/shared/Sandbox/Stance")

local function near(a: Vector3, b: Vector3, epsilon: number?): boolean
	return (a - b).Magnitude <= (epsilon or 1e-3)
end

local shoulder = Vector3.new(1, 0.7, 0)
local target = Vector3.new(0.4, 0.2, -1.3)
local elbow, wrist = Stance.Solve(shoulder, 0.92, 0.81, target, Vector3.new(0.6, -1, 0.35))
assert(math.abs((elbow - shoulder).Magnitude - 0.92) < 1e-3, "upper bone keeps its length")
assert(math.abs((wrist - elbow).Magnitude - 0.81) < 1e-3, "lower bone keeps its length")
assert(near(wrist, target), "a reachable target is reached")
assert(elbow.Y < (shoulder.Y + target.Y) / 2, "the elbow drops toward the pole")

local _, far = Stance.Solve(shoulder, 0.92, 0.81, shoulder + Vector3.new(0, 0, -5), Vector3.new(0, -1, 0))
assert(math.abs((far - shoulder).Magnitude - 1.73) < 0.01, "an unreachable target straightens the arm")

local bone = Vector3.new(0.5, -0.77, 0)
local basis = Stance.Basis(bone, Vector3.xAxis)
assert(near(basis:VectorToWorldSpace(-Vector3.yAxis), bone.Unit), "basis maps -Y onto the bone")
local turn = Stance.Basis(Vector3.new(0, 0, -1), Vector3.xAxis) * basis:Inverse()
assert(
	near(turn:VectorToWorldSpace(bone.Unit), Vector3.new(0, 0, -1)),
	"basis pairs rotate one bone onto another"
)

local frame = Stance.Grip(Vector3.new(1, 2, 3), Vector3.new(0, 0, -1), Vector3.yAxis)
assert(
	near(frame.LookVector, Vector3.new(0, 0, -1)) and near(frame.UpVector, Vector3.yAxis),
	"grip frame axes"
)
local mirrored = Stance.Mirror(frame)
assert(near(mirrored.Position, Vector3.new(-1, 2, 3)), "mirror flips across the body")

local bat = { Key = "Bat", Family = "Melee", Grip = "Pole", Windup = 0.2, Active = 0.1, Recovery = 0.35 }
local pistol = { Key = "Pistol", Family = "Gun", Grip = "Pistol", Windup = 0, Active = 0, Recovery = 0 }
assert(
	Stance.Class(nil) == "Grab" and Stance.Class(bat) == "Pole" and Stance.Class(pistol) == "Pistol",
	"classes"
)
assert(Stance.Kind(bat) == "Swing" and Stance.Kind(pistol) == "Shot", "kinds")
assert(Stance.TwoHanded("Pole") and not Stance.TwoHanded("Blade"), "two-handed classes pin the left hand")

local hold = Stance.Hold("Pole", 0)
local windup, active, recovery = Stance.Timing(bat, "Swing")
assert(windup == 0.2 and active == 0.1 and recovery == 0.35, "swing timing comes from the tool")
local first = Stance.Act("Swing", "Sweep", 1, "Windup", 0, hold)
assert(
	first.Right and hold.Right and near(first.Right.Position, hold.Right.Position),
	"a swing starts at the hold"
)
local last = Stance.Act("Swing", "Sweep", 1, "Recovery", 1, hold)
assert(last.Right and near(last.Right.Position, hold.Right.Position), "a swing ends at the hold")
local cocked = Stance.Act("Swing", "Sweep", 1, "Windup", 1, hold)
local started = Stance.Act("Swing", "Sweep", 1, "Active", 0, hold)
assert(
	cocked.Right and started.Right and near(cocked.Right.Position, started.Right.Position),
	"wind-up meets the arc"
)

local phase, t = Stance.Phase(0.2, 0.1, 0.35, 0.25)
assert(phase == "Active" and math.abs(t - 0.5) < 1e-6, "phase lookup")
assert(Stance.Phase(0.2, 0.1, 0.35, 1) == "Done", "actions finish")

local kick = Stance.Act("Swing", "Kick", 1, "Active", 1, Stance.Hold("Grab", 0))
assert(kick.Foot and kick.Foot.Z < -1.5, "a kick extends the foot forward")

local leftKick = Stance.Act("Swing", "Kick", -1, "Active", 1, Stance.Hold("Grab", 0))
assert(
	leftKick.LeftFoot and not leftKick.Foot and leftKick.LeftFoot.Z < -1.5,
	"kicks alternate between the legs"
)
local jab = Stance.Act("Swing", "Jab", 1, "Active", 1, Stance.Hold("Fists", 0))
assert(jab.Right and jab.Right.Position.Z < -1.8, "a punch thrusts straight forward")
assert(Stance.Hold("Grab", 0).Right == nil, "bare hands leave the arms to the walk animation")
local chainsaw =
	{ Key = "Chainsaw", Family = "Melee", Grip = "Heavy", Windup = 0, Active = 0.1, Recovery = 0 }
assert(Stance.Class(chainsaw) == "Saw" and Stance.Aimed("Saw"), "the chainsaw is carried like a gun")
local slid = Stance.Slide(Vector3.new(-1, 0, 0), CFrame.new(0.5, 0, -1), CFrame.new(0, 0, -3), 1.8)
assert(slid.Position.Z > -3 and slid.Position.Z < -1, "an unreachable support slides back along the tool")

local axe =
	{ Key = "FireAxe", Family = "Melee", Grip = "Heavy", Windup = 0.38, Active = 0.12, Recovery = 0.5 }
local chop = Stance.Act("Swing", Stance.Style(axe), 1, "Active", 0.5, Stance.Hold("Heavy", 0))
assert(chop.Edge == 1 and chop.Right, "a swing firms the grip so the edge can lead")
local _, loose = Stance.Wrist("Heavy", 0)
local _, firm = Stance.Wrist("Heavy", 1)
assert(firm > loose, "a firm grip lets the wrist bend further for the strike")
local javelin = { Key = "Spear", Family = "Throw", Grip = "Throw", Windup = 0, Active = 0, Recovery = 0 }
local staff = { Key = "Lightning", Family = "Beam", Grip = "Pole", Windup = 0, Active = 0, Recovery = 0 }
assert(
	Stance.Class(javelin) == "Spear" and Stance.Style(javelin) == "Javelin",
	"the javelin has its own carry"
)
local carried = Stance.Hold("Spear", 0).Right
assert(carried and carried.UpVector.Z < -0.9, "the javelin is carried level with its point forward")
local planted = Stance.Hold(Stance.Class(staff), 0).Right
assert(planted and planted.UpVector.Y > 0.9, "the staff is held upright")
