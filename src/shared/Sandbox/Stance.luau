--!strict

export type Tool = {
	Key: string,
	Family: "Hand" | "Melee" | "Gun" | "Throw" | "Launcher" | "Explosive" | "Beam" | "Gadget" | "Medic",
	Grip: "Hand" | "Pistol" | "Rifle" | "Heavy" | "Pole" | "Throw",
	Windup: number,
	Active: number,
	Recovery: number,
}

export type Link = { C0: CFrame, C1: CFrame }

export type Box = { Center: Vector3, Half: Vector3 }

export type Limb = {
	A: Link,
	B: Link,
	C: Link,
	Upper: number,
	Lower: number,
	BoneA: Vector3,
	BoneB: Vector3,
	Hinge: Vector3,
	Pole: Vector3,
	End: CFrame,
	Radius: number,
	Wrist: boolean,
}

export type Class =
	"Grab"
	| "Fists"
	| "Pistol"
	| "Rifle"
	| "Bow"
	| "Cannon"
	| "Saw"
	| "Shoulder"
	| "Heavy"
	| "Pole"
	| "Low"
	| "Blade"
	| "Staff"
	| "Spear"
	| "Throw"
	| "Item"

export type Kind = "Swing" | "Shot" | "Throw" | "Use" | "Slam" | "Shove"

export type Phase = "Windup" | "Active" | "Recovery" | "Done"

export type Pose = {
	Right: CFrame?,
	Left: CFrame?,
	LeftOnTool: boolean,
	Foot: Vector3?,
	LeftFoot: Vector3?,
	Turn: number?,
	Lean: number?,
	Edge: number?,
}

type Track = { From: Vector2, To: Vector2, Mid: Vector2? }

type Arc = { Pivot: Vector3, Radius: number, Hand: Track, Axis: Track, Turn: number, Lean: number? }

type Grasp = { Pull: number, Limit: number, Roll: number? }

local Stance = {
	Rest = Vector3.new(0, -1.93, 0),
	Pole = Vector3.new(0.8, -1, 0.15),
	Eye = Vector3.new(0, 1.2, 0.6),
	ViewShoulder = Vector3.new(-0.13, -0.32, -0.6),
	ViewTool = 0.62,
	ViewSpacing = 0.66,
}

local rad = math.rad
local bare: { [string]: boolean } = { Hand = true, Kick = true, Slam = true, CPR = true, Talk = true }
local twoHanded: { [string]: boolean } = { Bat = true, Sword = true }
local special: { [string]: Class } = {
	Fists = "Fists",
	Rocket = "Shoulder",
	Chainsaw = "Saw",
	Bow = "Bow",
	Lightning = "Staff",
	Spear = "Spear",
	GolfClub = "Low",
	Shovel = "Low",
	Mop = "Low",
}
local styles: { [string]: string } = {
	Fists = "Jab",
	Kick = "Kick",
	GolfClub = "Golf",
	Mop = "Low",
	Shovel = "Low",
	Chainsaw = "Saw",
}
local classStyles: { [string]: string } =
	{ Heavy = "Chop", Pole = "Sweep", Throw = "Throw", Spear = "Javelin" }
local timings: { [Kind]: { number } } = {
	Swing = { 0.2, 0.1, 0.35 },
	Shot = { 0, 0, 0 },
	Throw = { 0.16, 0.1, 0.34 },
	Use = { 0.14, 0.34, 0.26 },
	Slam = { 0.8, 0.25, 0.35 },
	Shove = { 0.08, 0.08, 0.2 },
}

local function grip(at: Vector3, look: Vector3, up: Vector3): CFrame
	local z = -look.Unit
	local y = up - z * up:Dot(z)
	y = if y.Magnitude > 1e-4 then y.Unit else z:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

local function blade(at: Vector3, edge: Vector3, along: Vector3): CFrame
	local y = along.Unit
	local z = edge - y * edge:Dot(y)
	z = if z.Magnitude > 1e-4 then -z.Unit else y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

local function mirror(frame: CFrame): CFrame
	local at, look, up = frame.Position, frame.LookVector, frame.UpVector
	return grip(
		Vector3.new(-at.X, at.Y, at.Z),
		Vector3.new(-look.X, look.Y, look.Z),
		Vector3.new(-up.X, up.Y, up.Z)
	)
end

Stance.Grip = grip
Stance.Blade = blade
Stance.Mirror = mirror

local forward = -Vector3.zAxis
local ready = grip(Vector3.new(0.85, -0.55, -1.1), Vector3.new(0.05, 0.25, -1), Vector3.new(-0.4, 1, 0))
local guard =
	grip(Vector3.new(0.55, 0.22, -0.98), Vector3.new(-0.7, 0.55, -0.45), Vector3.new(0.3, 0.7, -0.6))
local lead = mirror(guard) + Vector3.new(0, 0.04, -0.2)
local punch = grip(Vector3.new(0.22, 0.06, -1.98), Vector3.new(-0.08, 0, -1), Vector3.new(-0.35, 1, 0))
local punchLift = Vector3.new(0, 0.5, -0.05)

local holds: { [string]: { CFrame } } = {
	Pistol = {
		grip(Vector3.new(0.9, -0.12, -1.85), Vector3.new(0, -0.02, -1), Vector3.yAxis),
		grip(Vector3.new(0.45, 0.15, -1.8), forward, Vector3.yAxis),
	},
	Rifle = {
		grip(Vector3.new(0.5, -0.45, -1.05), forward, Vector3.yAxis),
		grip(Vector3.new(0.36, -0.1, -1.05), forward, Vector3.yAxis),
	},
	Bow = {
		grip(Vector3.new(0.65, -0.05, -1.42), forward, Vector3.yAxis),
	},
	Cannon = {
		grip(Vector3.new(0.75, -0.72, -0.95), forward, Vector3.yAxis),
	},
	Saw = {
		grip(Vector3.new(0.6, -0.95, -1), forward, Vector3.yAxis),
	},
	Shoulder = {
		grip(Vector3.new(1.15, 0.05, -1), forward, Vector3.yAxis),
	},
	Heavy = {
		blade(Vector3.new(0.35, -0.45, -0.95), Vector3.new(-0.2, 0, -1), Vector3.new(0.45, 0.8, -0.35)),
	},
	Pole = {
		blade(Vector3.new(0.38, -0.42, -0.92), Vector3.new(-0.3, 0, -1), Vector3.new(0.5, 0.8, -0.33)),
	},
	Low = {
		blade(Vector3.new(0.45, -0.75, -1), Vector3.new(0, 1, -0.4), Vector3.new(-0.05, -0.57, -0.82)),
	},
	Blade = {
		blade(Vector3.new(1.1, -1.2, -1.32), Vector3.new(0, -0.66, -0.75), Vector3.new(0, 0.74, -0.67)),
	},
	Staff = {
		blade(Vector3.new(1.15, -0.8, -0.8), Vector3.new(0, 0, -1), Vector3.new(0, 1, -0.06)),
		blade(Vector3.new(1, -0.45, -1.2), Vector3.new(0, -0.4, -0.92), Vector3.new(0, 0.92, -0.4)),
	},
	Spear = {
		blade(Vector3.new(1.25, 0.5, -0.2), Vector3.new(0, -1, 0), Vector3.new(0, 0.1, -1)),
	},
	Throw = {
		grip(Vector3.new(1.05, -0.92, -1.42), Vector3.new(0, -0.35, -1), Vector3.new(-0.25, 1, 0)),
	},
	Item = {
		grip(Vector3.new(1, -0.8, -1.5), Vector3.new(0, -0.25, -1), Vector3.new(-0.1, 1, 0)),
	},
}

local views: { [string]: { CFrame } } = {
	Pistol = {
		grip(Vector3.new(0.62, 0.7, -1.45), Vector3.new(-0.03, 0.015, -1), Vector3.yAxis),
		grip(Vector3.new(0, 0.78, -1.3), forward, Vector3.yAxis),
	},
	Rifle = {
		grip(Vector3.new(0.5, 0.5, -1.25), Vector3.new(-0.025, 0.03, -1), Vector3.yAxis),
		grip(Vector3.new(0, 0.62, -1.15), forward, Vector3.yAxis),
	},
	Bow = {
		grip(Vector3.new(0.35, 0.7, -1.5), Vector3.new(-0.02, 0.02, -1), Vector3.yAxis),
	},
	Cannon = {
		grip(Vector3.new(0.55, 0.3, -1.2), Vector3.new(-0.025, 0.03, -1), Vector3.yAxis),
	},
	Saw = {
		grip(Vector3.new(0.5, 0.15, -1.15), Vector3.new(-0.025, 0.03, -1), Vector3.yAxis),
	},
	Shoulder = {
		grip(Vector3.new(0.62, 0.5, -1.05), Vector3.new(-0.025, 0.03, -1), Vector3.yAxis),
	},
	Heavy = {
		blade(Vector3.new(0.7, 0.6, -1.3), forward, Vector3.new(0.18, 0.72, -0.67)),
	},
	Pole = {
		blade(Vector3.new(0.7, 0.6, -1.3), forward, Vector3.new(0.18, 0.72, -0.67)),
	},
	Low = {
		blade(Vector3.new(0.45, 0.45, -1), Vector3.new(0, 1, -0.3), Vector3.new(-0.1, -0.35, -0.93)),
	},
	Blade = {
		blade(Vector3.new(0.72, 0.5, -1.4), forward, Vector3.new(-0.05, 0.75, -0.66)),
	},
	Staff = {
		blade(Vector3.new(0.8, 0.4, -1.4), forward, Vector3.new(0.05, 1, -0.15)),
		blade(Vector3.new(0.75, 0.5, -1.4), forward, Vector3.new(-0.05, 0.85, -0.5)),
	},
	Spear = {
		blade(Vector3.new(0.85, 0.95, -0.9), Vector3.new(0, -1, 0), Vector3.new(-0.03, 0.04, -1)),
	},
	Throw = {
		grip(Vector3.new(0.55, 0.5, -1.4), Vector3.new(-0.05, 0.1, -1), Vector3.new(-0.25, 1, 0)),
	},
	Item = {
		grip(Vector3.new(0.55, 0.5, -1.4), Vector3.new(-0.05, 0.1, -1), Vector3.new(-0.15, 1, 0)),
	},
}

local viewGuard =
	grip(Vector3.new(0.55, 0.42, -1.15), Vector3.new(-0.2, 0.3, -0.93), Vector3.new(-0.45, 0.85, 0.1))

local supports: { [string]: CFrame } = {
	Rifle = CFrame.new(0, 0.3, -1.4),
	Bow = CFrame.new(0, 0, 0.5),
	Cannon = CFrame.new(0, 0.1, -1),
	Saw = CFrame.new(0, 1.1, -0.8),
	Heavy = CFrame.new(0, -0.42, 0),
	Pole = CFrame.new(0, -0.32, 0),
	Low = CFrame.new(0, -0.5, 0),
}

local turns: { [string]: number } = {
	Rifle = 0.45,
	Cannon = 0.4,
	Saw = 0.4,
	Shoulder = 0.15,
	Bow = 0.5,
}

local aimed: { [string]: boolean } =
	{ Pistol = true, Rifle = true, Bow = true, Cannon = true, Saw = true, Shoulder = true }
local upright: { [string]: boolean } = { Heavy = true, Pole = true, Blade = true, Staff = true }
local viewLift = Vector3.new(0, 0.55, -0.3)
local useLift = Vector3.new(0, 0.9, -0.1)
local rolled: { [string]: boolean } =
	{ Heavy = true, Pole = true, Low = true, Blade = true, Staff = true, Spear = true }

local arcs: { [string]: { Arc } } = {
	Slash = {
		{
			Pivot = Vector3.new(0.8, 0, -0.25),
			Radius = 1.15,
			Hand = { From = Vector2.new(85, 30), To = Vector2.new(-45, -22) },
			Axis = { From = Vector2.new(140, 45), To = Vector2.new(-80, -22) },
			Turn = 0.3,
		},
		{
			Pivot = Vector3.new(0.8, 0, -0.25),
			Radius = 1.15,
			Hand = { From = Vector2.new(55, 68), To = Vector2.new(-38, -38) },
			Axis = { From = Vector2.new(95, 120), To = Vector2.new(-65, -48) },
			Turn = 0.3,
		},
	},
	Sweep = {
		{
			Pivot = Vector3.new(0.1, -0.05, -0.15),
			Radius = 1.05,
			Hand = { From = Vector2.new(75, 22), To = Vector2.new(-65, -12) },
			Axis = { From = Vector2.new(160, 40), To = Vector2.new(-100, -10) },
			Turn = 0.75,
		},
		{
			Pivot = Vector3.new(0.1, -0.05, -0.15),
			Radius = 1.05,
			Hand = { From = Vector2.new(50, 62), To = Vector2.new(-50, -32) },
			Axis = { From = Vector2.new(110, 115), To = Vector2.new(-75, -40) },
			Turn = 0.6,
		},
	},
	Chop = {
		{
			Pivot = Vector3.new(0.2, -0.1, -0.25),
			Radius = 1.4,
			Hand = { From = Vector2.new(0, 60), To = Vector2.new(0, -45) },
			Axis = { From = Vector2.new(10, 115), To = Vector2.new(0, -38) },
			Turn = 0,
			Lean = 0.3,
		},
	},
	Golf = {
		{
			Pivot = Vector3.new(0.15, -0.1, -0.2),
			Radius = 1.05,
			Hand = { From = Vector2.new(95, 40), To = Vector2.new(-85, 38), Mid = Vector2.new(5, -40) },
			Axis = { From = Vector2.new(150, 70), To = Vector2.new(-140, 60), Mid = Vector2.new(0, -47) },
			Turn = 0.5,
		},
	},
	Low = {
		{
			Pivot = Vector3.new(0.2, -0.3, -0.15),
			Radius = 1,
			Hand = { From = Vector2.new(70, -15), To = Vector2.new(-55, -25) },
			Axis = { From = Vector2.new(95, -30), To = Vector2.new(-70, -36) },
			Turn = 0.5,
		},
		{
			Pivot = Vector3.new(0.2, -0.3, -0.15),
			Radius = 1,
			Hand = { From = Vector2.new(-55, -15), To = Vector2.new(70, -25) },
			Axis = { From = Vector2.new(-80, -30), To = Vector2.new(85, -36) },
			Turn = 0.5,
		},
	},
	Throw = {
		{
			Pivot = Vector3.new(0.85, 0.05, -0.15),
			Radius = 1.3,
			Hand = { From = Vector2.new(120, 55), To = Vector2.new(-5, -10) },
			Axis = { From = Vector2.new(120, 100), To = Vector2.new(-5, 30) },
			Turn = 0.3,
		},
	},
}

function Stance.Aimed(class: Class): boolean
	return aimed[class :: string] == true
end

function Stance.Turn(class: Class): number
	return turns[class :: string] or 0
end

function Stance.Lift(pitch: number): number
	return math.clamp(pitch, -0.12, 0.5)
end

function Stance.Assist(class: Class): (number, number, number?)
	if rolled[class :: string] then
		return 0, rad(30), 0.35
	end
	return 0.5, rad(25), nil
end

function Stance.Wrist(class: Class, edge: number?): (number, number, number?)
	if aimed[class :: string] then
		return 1, rad(75), nil
	elseif rolled[class :: string] then
		local firm = edge or 0
		return 0.8 * firm, rad(30 + 55 * firm), 0.35 + 0.65 * firm
	end
	return 0.8, rad(30), nil
end

function Stance.ViewWrist(class: Class, edge: number?): (number, number, number?)
	if upright[class :: string] then
		return 1, rad(60 + 25 * (edge or 0)), nil
	end
	return Stance.Wrist(class, edge)
end

function Stance.ViewSupport(class: Class, support: CFrame): CFrame
	local offset = support.Position * Stance.ViewTool
	local length = offset.Magnitude
	if rolled[class :: string] and length > 1e-3 and length < Stance.ViewSpacing then
		offset *= Stance.ViewSpacing / length
	end
	return support.Rotation + offset
end

function Stance.Class(tool: Tool?): Class
	if not tool or bare[tool.Key] then
		return "Grab"
	end
	local named = special[tool.Key]
	if named then
		return named :: Class
	elseif tool.Family == "Melee" then
		if tool.Grip == "Heavy" then
			return "Heavy"
		end
		return if twoHanded[tool.Key] then "Pole" else "Blade"
	elseif tool.Grip == "Pistol" then
		return "Pistol"
	elseif tool.Grip == "Rifle" then
		return "Rifle"
	elseif tool.Grip == "Heavy" then
		return "Cannon"
	elseif tool.Grip == "Pole" then
		return "Blade"
	elseif tool.Grip == "Throw" then
		return "Throw"
	end
	return "Item"
end

function Stance.Kind(tool: Tool): Kind
	if tool.Key == "Hand" then
		return "Shove"
	elseif tool.Key == "Slam" then
		return "Slam"
	elseif tool.Family == "Melee" then
		return "Swing"
	elseif tool.Family == "Throw" or tool.Family == "Explosive" then
		return "Throw"
	elseif tool.Family == "Medic" or tool.Grip == "Hand" then
		return "Use"
	end
	return "Shot"
end

function Stance.Style(tool: Tool?): string
	if not tool then
		return "Throw"
	end
	return styles[tool.Key] or classStyles[Stance.Class(tool) :: string] or "Slash"
end

function Stance.Timing(tool: Tool?, kind: Kind): (number, number, number)
	if kind == "Swing" and tool and tool.Windup + tool.Active + tool.Recovery > 0 then
		return tool.Windup, tool.Active, tool.Recovery
	end
	local base = timings[kind]
	return base[1], base[2], base[3]
end

function Stance.TwoHanded(class: Class): boolean
	return if supports[class :: string] then true else false
end

function Stance.Support(class: Class): CFrame
	return supports[class :: string] or CFrame.identity
end

local function held(class: Class, frames: { CFrame }?, raised: number): Pose
	if not frames then
		return { LeftOnTool = false }
	end
	local right = if frames[2] and raised > 0 then frames[1]:Lerp(frames[2], raised) else frames[1]
	local support = supports[class :: string]
	return {
		Right = right,
		Left = support,
		LeftOnTool = if support then true else false,
		Turn = -(turns[class :: string] or 0),
	}
end

function Stance.Hold(class: Class, raised: number): Pose
	if class == "Fists" then
		return { Right = guard, Left = lead, LeftOnTool = false, Turn = -0.25 }
	end
	return held(class, holds[class :: string], raised)
end

function Stance.View(class: Class, raised: number): Pose
	if class == "Fists" then
		return { Right = viewGuard, Left = mirror(viewGuard), LeftOnTool = false }
	end
	local pose = held(class, views[class :: string], raised)
	pose.Turn = nil
	return pose
end

function Stance.Drawn(frame: CFrame, amount: number): CFrame
	if amount <= 0 then
		return frame
	end
	return CFrame.new(frame.Position + Vector3.new(0.12, -0.95, 0.4) * amount)
		* CFrame.Angles(-1.1 * amount, 0, 0)
		* frame.Rotation
end

function Stance.Ease(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

local function out(t: number): number
	local x = math.clamp(t, 0, 1)
	return 1 - (1 - x) * (1 - x) * (1 - x)
end

local function settle(t: number): number
	local x = math.clamp(t, 0, 1)
	local eased = 1 - (1 - x) * (1 - x)
	return eased + 0.06 * math.sin(x * math.pi) * (1 - x)
end

local function along(track: Track, s: number): Vector2
	local mid = track.Mid
	if not mid then
		return track.From:Lerp(track.To, s)
	end
	local control = mid * 2 - (track.From + track.To) / 2
	local inverse = 1 - s
	return track.From * (inverse * inverse) + control * (2 * s * inverse) + track.To * (s * s)
end

local function heading(angles: Vector2): Vector3
	local yaw, pitch = rad(angles.X), rad(angles.Y)
	return Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
end

local function onArc(arc: Arc, pivot: Vector3, s: number, thrown: boolean, lance: boolean?): CFrame
	local at = pivot + heading(along(arc.Hand, s)) * arc.Radius
	local travel = heading(along(arc.Hand, math.min(s + 0.03, 1.03)))
		- heading(along(arc.Hand, math.max(s - 0.03, -0.03)))
	if travel.Magnitude < 1e-4 then
		travel = forward
	end
	local axis = heading(along(arc.Axis, s))
	if lance then
		return blade(at, -Vector3.yAxis, heading(along(arc.Axis, s) * Vector2.new(1, 0.25)))
	end
	return if thrown then grip(at, travel, axis) else blade(at, travel, axis)
end

function Stance.Around(pivot: Vector3, from: CFrame, to: CFrame, t: number): CFrame
	local a, b = from.Position - pivot, to.Position - pivot
	local lengthA, lengthB = a.Magnitude, b.Magnitude
	if lengthA < 1e-3 or lengthB < 1e-3 then
		return from:Lerp(to, t)
	end
	local unitA, unitB = a / lengthA, b / lengthB
	local axis = unitA:Cross(unitB)
	local sine = axis.Magnitude
	local angle = math.atan2(sine, unitA:Dot(unitB))
	local direction = if sine < 1e-3 or angle > 3
		then unitA:Lerp(unitB, t)
		else CFrame.fromAxisAngle(axis / sine, angle * t):VectorToWorldSpace(unitA)
	if direction.Magnitude < 1e-3 then
		return from:Lerp(to, t)
	end
	local at = pivot + direction.Unit * (lengthA + (lengthB - lengthA) * t)
	return CFrame.new(at) * from.Rotation:Lerp(to.Rotation, t)
end

function Stance.Phase(windup: number, active: number, recovery: number, elapsed: number): (Phase, number)
	if elapsed < windup then
		return "Windup", elapsed / windup
	elseif elapsed < windup + active then
		return "Active", (elapsed - windup) / math.max(active, 1e-3)
	elseif elapsed < windup + active + recovery then
		return "Recovery", (elapsed - windup - active) / math.max(recovery, 1e-3)
	end
	return "Done", 1
end

local function staged(
	base: CFrame,
	start: CFrame,
	finish: CFrame,
	pivot: Vector3?,
	phase: Phase,
	t: number
): CFrame
	if phase == "Windup" then
		local eased = Stance.Ease(t)
		return if pivot then Stance.Around(pivot, base, start, eased) else base:Lerp(start, eased)
	elseif phase == "Active" then
		local eased = out(t)
		return if pivot then Stance.Around(pivot, start, finish, eased) else start:Lerp(finish, eased)
	elseif phase == "Recovery" then
		local eased = settle(t)
		return if pivot then Stance.Around(pivot, finish, base, eased) else finish:Lerp(base, eased)
	end
	return base
end

local function level(phase: Phase, t: number): number
	return if phase == "Windup"
		then Stance.Ease(t) * 0.35
		elseif phase == "Active" then 0.35 + 0.65 * out(t)
		elseif phase == "Recovery" then 1 - Stance.Ease(t)
		else 0
end

local function jab(side: number, phase: Phase, t: number, hold: Pose, view: boolean): Pose
	local right, left = hold.Right or guard, hold.Left or lead
	local base = if side > 0 then right else mirror(left)
	local cocked = base * CFrame.new(0.08, 0, 0.32)
	local hit = if view then punch + punchLift else punch
	local frame = staged(base, cocked, hit, nil, phase, t)
	local drive = level(phase, t)
	local tucked = (if side > 0 then mirror(left) else right) * CFrame.new(0, 0, 0.18 * drive)
	return {
		Right = if side > 0 then frame else tucked,
		Left = if side > 0 then mirror(tucked) else mirror(frame),
		LeftOnTool = false,
		Turn = (hold.Turn or 0) * (1 - drive) + side * 0.5 * drive,
		Lean = 0.16 * drive,
	}
end

local function kick(side: number, phase: Phase, t: number, hold: Pose): Pose
	local chamber = Vector3.new(0.12 * side, -0.62, -0.95)
	local extend = Vector3.new(-0.1 * side, -0.38, -1.78)
	local foot = if phase == "Windup"
		then Stance.Rest:Lerp(chamber, Stance.Ease(t))
		elseif phase == "Active" then chamber:Lerp(extend, out(t))
		elseif phase == "Recovery" then Stance.Rest:Lerp(
			extend:Lerp(chamber, Stance.Ease(t * 2)),
			1 - Stance.Ease(t)
		)
		else nil
	local drive = level(phase, t)
	local balance =
		grip(Vector3.new(1.25, -0.55, -0.1 + 0.5 * drive), Vector3.new(0.35, -1, 0.1), Vector3.new(0, 0, -1))
	local counter = grip(
		Vector3.new(-0.85, -0.25, -0.75 - 0.25 * drive),
		Vector3.new(-0.2, 0.2, -1),
		Vector3.new(0.5, 1, 0)
	)
	return {
		Right = if side > 0 then balance else mirror(counter),
		Left = if side > 0 then counter else mirror(balance),
		LeftOnTool = false,
		Foot = if side > 0 then foot else nil,
		LeftFoot = if side > 0 then nil else foot,
		Turn = (hold.Turn or 0) + side * 0.5 * drive,
		Lean = -0.34 * drive,
	}
end

local function swing(style: string, side: number, phase: Phase, t: number, hold: Pose, view: boolean): Pose
	if style == "Jab" then
		return jab(side, phase, t, hold, view)
	elseif style == "Kick" then
		return kick(side, phase, t, hold)
	elseif style == "Saw" then
		return hold
	end
	local lance = style == "Javelin"
	local pair = if lance then arcs.Throw else arcs[style] or arcs.Slash
	local arc = if side > 0 then pair[1] else pair[2] or pair[1]
	local thrown = style == "Throw" or lance
	local pivot = if view then arc.Pivot + viewLift else arc.Pivot
	local start, finish = onArc(arc, pivot, 0, thrown, lance), onArc(arc, pivot, 1, thrown, lance)
	local base = hold.Right or start
	local right = if phase == "Active"
		then onArc(arc, pivot, out(t), thrown, lance)
		else staged(base, start, finish, pivot, phase, t)
	local resting = hold.Turn or 0
	local reach = right.Position - pivot
	local follow = math.clamp(math.atan2(reach.X, -reach.Z) * arc.Turn, -0.9, 0.9)
	local weight = if phase == "Windup"
		then Stance.Ease(t)
		elseif phase == "Recovery" then 1 - Stance.Ease(t)
		else 1
	return {
		Right = right,
		Left = hold.Left,
		LeftOnTool = hold.LeftOnTool,
		Turn = resting + (-follow - resting) * weight,
		Lean = (arc.Lean or 0) * level(phase, t),
		Edge = if thrown then nil else weight,
	}
end

local function slam(phase: Phase, t: number, hold: Pose): Pose
	local high = grip(Vector3.new(0.75, 1.45, -0.95), Vector3.new(0, 1, -0.25), Vector3.new(-1, 0, 0))
	local low = grip(Vector3.new(0.65, -0.55, -1.55), Vector3.new(0, -1, -0.4), Vector3.new(-1, 0, 0))
	local frame = staged(hold.Right or ready, high, low, Vector3.new(0.6, 0, 0), phase, t)
	local lean = if phase == "Windup"
		then -0.15 * Stance.Ease(t)
		elseif phase == "Active" then -0.15 + 0.5 * out(t)
		else 0.35 * (1 - Stance.Ease(t))
	return { Right = frame, Left = mirror(frame), LeftOnTool = false, Lean = lean }
end

local function shove(phase: Phase, t: number, hold: Pose): Pose
	local chest = grip(Vector3.new(0.55, -0.1, -0.95), Vector3.new(0, 0.9, -0.45), Vector3.new(0, 0.45, 0.9))
	local push = grip(Vector3.new(0.5, 0.08, -1.9), Vector3.new(0, 1, -0.25), Vector3.new(0, 0.25, 1))
	local frame = staged(hold.Right or chest, chest, push, nil, phase, t)
	return { Right = frame, Left = mirror(frame), LeftOnTool = false, Lean = 0.2 * level(phase, t) }
end

local function use(phase: Phase, t: number, hold: Pose, view: boolean): Pose
	local base = hold.Right or ready
	local work = grip(Vector3.new(0.6, -0.8, -1.5), Vector3.new(0, -0.75, -0.65), Vector3.yAxis)
	if view then
		work += useLift
	end
	local pump = work * CFrame.new(0, 0.07 * math.sin(t * math.pi * 4), 0)
	local frame = if phase == "Active" then pump else staged(base, work, work, nil, phase, t)
	local other = mirror(frame * CFrame.new(-0.1, 0, 0))
	return {
		Right = frame,
		Left = if hold.LeftOnTool then hold.Left else other,
		LeftOnTool = hold.LeftOnTool,
		Turn = hold.Turn,
		Lean = 0.22 * (if phase == "Active" then 1 else level(phase, t)),
	}
end

function Stance.Act(
	kind: Kind,
	style: string,
	side: number,
	phase: Phase,
	t: number,
	hold: Pose,
	view: boolean?
): Pose
	if phase == "Done" then
		return hold
	elseif kind == "Swing" then
		return swing(style, side, phase, t, hold, view == true)
	elseif kind == "Throw" then
		return swing(if style == "Javelin" then style else "Throw", 1, phase, t, hold, view == true)
	elseif kind == "Slam" then
		return slam(phase, t, hold)
	elseif kind == "Shove" then
		return shove(phase, t, hold)
	elseif kind == "Use" then
		return use(phase, t, hold, view == true)
	end
	return hold
end

function Stance.Toward(direction: Vector3, distance: number): CFrame
	local unit = if direction.Magnitude > 1e-4 then direction.Unit else forward
	local at = Vector3.new(0.75, 0, 0) + unit * math.clamp(distance, 0.9, 1.8)
	return grip(at, unit, Vector3.new(-0.5, 1, 0))
end

function Stance.Slide(shoulder: Vector3, hand: CFrame, support: CFrame, reach: number): CFrame
	local offset = support.Position
	local from = hand.Position - shoulder
	local step = hand:VectorToWorldSpace(offset)
	local a = step:Dot(step)
	if a < 1e-6 then
		return hand * support
	end
	local b = 2 * from:Dot(step)
	local c = from:Dot(from) - reach * reach
	local root = b * b - 4 * a * c
	local far = if root > 0 then (-b + math.sqrt(root)) / (2 * a) else -b / (2 * a)
	local share = math.clamp(far, 0.15, 1)
	return hand * (support.Rotation + offset * share)
end

function Stance.Solve(
	shoulder: Vector3,
	upper: number,
	lower: number,
	target: Vector3,
	pole: Vector3
): (Vector3, Vector3)
	local offset = target - shoulder
	local distance = offset.Magnitude
	local direction = if distance > 1e-4 then offset / distance else -Vector3.yAxis
	local span = math.clamp(distance, math.abs(upper - lower) + 1e-3, (upper + lower) * 0.999)
	local reach = (upper * upper - lower * lower + span * span) / (2 * span)
	local height = math.sqrt(math.max(0, upper * upper - reach * reach))
	local side = pole - direction * pole:Dot(direction)
	if side.Magnitude < 1e-4 then
		side = direction:Cross(Vector3.xAxis)
		if side.Magnitude < 1e-4 then
			side = direction:Cross(Vector3.zAxis)
		end
	end
	return shoulder + direction * reach + side.Unit * height, shoulder + direction * span
end

function Stance.Basis(bone: Vector3, hinge: Vector3): CFrame
	local y = -bone.Unit
	local x = hinge - y * hinge:Dot(y)
	if x.Magnitude < 1e-4 then
		x = y:Cross(Vector3.zAxis)
		if x.Magnitude < 1e-4 then
			x = y:Cross(Vector3.xAxis)
		end
	end
	x = x.Unit
	return CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
end

local function push(point: Vector3, box: Box, radius: number): Vector3
	local hx, hy, hz = box.Half.X + radius, box.Half.Y + radius, box.Half.Z + radius
	local offset = point - box.Center
	local x, y, z = offset.X / hx, offset.Y / hy, offset.Z / hz
	local x2, y2, z2 = x * x, y * y, z * z
	local quartic = x2 * x2 + y2 * y2 + z2 * z2
	if quartic >= 1 then
		return Vector3.zero
	end
	local value = math.sqrt(math.sqrt(quartic))
	local slope = Vector3.new(x2 * x / hx, y2 * y / hy, z2 * z / hz)
	local steep = slope.Magnitude
	if steep < 1e-6 then
		return Vector3.new(hx, 0, 0)
	end
	return slope * ((1 - value) * value * value * value / (steep * steep))
end

function Stance.Push(point: Vector3, boxes: { Box }, radius: number): Vector3
	local total = Vector3.zero
	for _, box in boxes do
		total += push(point, box, radius)
	end
	return total
end

function Stance.Intrusion(point: Vector3, boxes: { Box }, radius: number): number
	return Stance.Push(point, boxes, radius).Magnitude
end

local function soften(distance: number, longest: number, shortest: number): number
	local knee = longest * 0.86
	if distance <= knee then
		return math.max(distance, shortest + 1e-3)
	end
	local room = longest * 0.985 - knee
	return knee + room * (1 - math.exp(-(distance - knee) / room))
end

local function lateral(pole: Vector3, direction: Vector3): Vector3
	local side = pole - direction * pole:Dot(direction)
	local spare = Vector3.zAxis - direction * direction.Z
	side += spare * 0.04
	if side.Magnitude < 1e-5 then
		side = direction:Cross(Vector3.xAxis)
	end
	return side.Unit
end

local function reachFor(limb: Limb, hand: CFrame, grasp: Grasp, boxes: { Box }?): (Vector3, Vector3, Vector3)
	local shoulder = limb.A.C0.Position
	local wrist = hand * limb.C.C1.Position
	if boxes then
		wrist += Stance.Push(wrist, boxes, limb.Radius * 0.65)
	end
	local offset = wrist - shoulder
	local distance = offset.Magnitude
	local direction = if distance > 1e-4 then offset / distance else -Vector3.yAxis
	local upper, lower = limb.Upper, limb.Lower
	local span = soften(distance, upper + lower, math.abs(upper - lower))
	local reach = (upper * upper - lower * lower + span * span) / (2 * span)
	local height = math.sqrt(math.max(0, upper * upper - reach * reach))
	local reached = shoulder + direction * span
	local pole = limb.Pole
	if limb.Wrist and grasp.Pull > 0 then
		local behind = wrist + hand:VectorToWorldSpace(Vector3.yAxis) * lower - shoulder
		local share = grasp.Pull * Stance.Ease((height / upper - 0.25) / 0.35)
		pole = pole * (1 - 0.75 * share) + behind * share
	end
	local side = lateral(pole, direction)
	local bend = Stance.Ease(height / (0.3 * upper))
	if boxes and bend > 0 then
		for _ = 1, 3 do
			local elbow = shoulder + direction * reach + side * height
			local nudge = Stance.Push(elbow, boxes, limb.Radius)
				+ Stance.Push((elbow + reached) / 2, boxes, limb.Radius)
			if nudge.Magnitude < 1e-4 then
				break
			end
			pole += nudge * (1.5 * bend)
			side = lateral(pole, direction)
		end
	end
	return shoulder + direction * reach + side * height, reached, side:Cross(direction)
end

local function rolledTo(target: CFrame, forearm: Vector3, edge: number, limit: number): CFrame
	local axis = target.UpVector
	local wanted = target.LookVector
	local across = forearm - axis * forearm:Dot(axis)
	local size = across.Magnitude
	local steady = across + wanted * 0.2
	if steady.Magnitude < 1e-3 then
		return target
	end
	local natural = steady.Unit
	local offset = math.atan2(natural:Cross(wanted):Dot(axis), natural:Dot(wanted))
	local room = if size > math.cos(limit) then math.acos(math.cos(limit) / size) else 0
	local fade = 1 - Stance.Ease((math.abs(offset) - rad(150)) / rad(30))
	local turn = math.clamp(offset, -room, room) * edge * fade
	local back = -CFrame.fromAxisAngle(axis, turn):VectorToWorldSpace(natural)
	return CFrame.fromMatrix(target.Position, axis:Cross(back), axis, back)
end

local function bent(natural: CFrame, tip: CFrame, limit: number): CFrame
	local relative = natural:Inverse() * tip
	local axis = relative.UpVector
	local bend = math.acos(math.clamp(axis.Y, -1, 1))
	if bend <= limit then
		return tip
	end
	local around = -axis:Cross(Vector3.yAxis)
	if around.Magnitude < 1e-4 then
		return tip
	end
	return natural * CFrame.fromAxisAngle(around.Unit, limit - bend) * relative
end

function Stance.Reached(limb: Limb, ta: CFrame, tb: CFrame, tc: CFrame): CFrame
	local upper = limb.A.C0 * ta * limb.A.C1:Inverse()
	local lower = upper * limb.B.C0 * tb * limb.B.C1:Inverse()
	return lower * limb.C.C0 * tc * limb.C.C1:Inverse() * limb.End
end

function Stance.Transforms(
	limb: Limb,
	target: CFrame,
	pull: number,
	limit: number,
	boxes: { Box }?,
	roll: number?
): (CFrame, CFrame, CFrame)
	local a, b, c = limb.A, limb.B, limb.C
	local shoulder = a.C0.Position
	local bias = if limb.Wrist then roll else nil
	local grasp: Grasp = { Pull = pull, Limit = limit, Roll = bias }
	local goal = target
	local elbow, reached, hinge = reachFor(limb, goal * limb.End:Inverse(), grasp, boxes)
	if bias then
		for _ = 1, 2 do
			goal = rolledTo(target, (reached - elbow).Unit, bias, limit * 0.9)
			elbow, reached, hinge = reachFor(limb, goal * limb.End:Inverse(), grasp, boxes)
		end
	end
	local rest = Stance.Basis(limb.BoneA, limb.Hinge):Inverse()
	local upper = Stance.Basis(elbow - shoulder, hinge) * rest
	local lower = Stance.Basis(reached - elbow, hinge) * Stance.Basis(limb.BoneB, limb.Hinge):Inverse()
	local tip = (goal * limb.End:Inverse()).Rotation
	if limb.Wrist then
		tip = bent(lower * c.C0.Rotation * c.C1.Rotation:Inverse(), tip, limit)
	end
	local ta = a.C0.Rotation:Inverse() * upper * a.C1.Rotation
	local tb = b.C0.Rotation:Inverse() * upper:Inverse() * lower * b.C1.Rotation
	local tc = c.C0.Rotation:Inverse() * lower:Inverse() * tip * c.C1.Rotation
	return ta, tb, tc
end

return table.freeze(Stance)
