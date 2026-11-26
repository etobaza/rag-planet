--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Vector3 = roblox.Vector3
env.CFrame = roblox.CFrame
env.Vector2 = roblox.Vector2

local Stance = require("../src/shared/Sandbox/Stance")

local body: { Stance.Box } = {
	{ Center = Vector3.new(0, 0, 0), Half = Vector3.new(1, 0.8, 0.5) },
	{ Center = Vector3.new(0, -1, 0), Half = Vector3.new(1, 0.2, 0.5) },
	{ Center = Vector3.new(0, 1.39, 0), Half = Vector3.new(0.6, 0.6, 0.6) },
}
local depth = 0.22

local function limb(side: number): Stance.Limb
	local a = { C0 = CFrame.new(side, 0.563, 0), C1 = CFrame.new(-0.5 * side, 0.394, 0) }
	local b = { C0 = CFrame.new(0, -0.334, 0), C1 = CFrame.new(0, 0.259, 0) }
	local c = { C0 = CFrame.new(0, -0.501, 0), C1 = CFrame.new(0, 0.125, 0) }
	local boneA = b.C0.Position - a.C1.Position
	local boneB = c.C0.Position - b.C1.Position
	return {
		A = a,
		B = b,
		C = c,
		Upper = boneA.Magnitude,
		Lower = boneB.Magnitude,
		BoneA = boneA,
		BoneB = boneB,
		Hinge = Vector3.xAxis,
		Pole = Stance.Pole * Vector3.new(side, 1, 1),
		End = CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0),
		Radius = 0.45,
		Wrist = true,
	}
end

local right, left = limb(1), limb(-1)
local center = (right.A.C0.Position + left.A.C0.Position) / 2
local scale = (right.Upper + right.Lower) / 1.73
local reach = (left.Upper + left.Lower) * 0.85 + 0.19

local function scaled(frame: CFrame): CFrame
	return frame - frame.Position + frame.Position * scale
end

local function inside(point: Vector3): boolean
	for _, box in body do
		local offset = point - box.Center
		local gap = box.Half - Vector3.new(math.abs(offset.X), math.abs(offset.Y), math.abs(offset.Z))
		if math.min(gap.X, gap.Y, gap.Z) > depth then
			return true
		end
	end
	return false
end

local function angle(a: CFrame, b: CFrame): number
	local _, turned = (a:Inverse() * b):ToAxisAngle()
	return turned
end

local function between(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
end

type Solved = { Joints: { CFrame }, Elbow: Vector3, Wrist: Vector3, Grip: CFrame }

local function solve(chain: Stance.Limb, target: CFrame, class: Stance.Class, assist: boolean): Solved
	local pull, limit, roll = Stance.Wrist(class)
	if assist then
		pull, limit, roll = Stance.Assist(class)
	end
	local ta, tb, tc = Stance.Transforms(chain, target, pull, limit, body, roll)
	local upper = chain.A.C0 * ta * chain.A.C1:Inverse()
	local lower = upper * chain.B.C0 * tb * chain.B.C1:Inverse()
	return {
		Joints = { ta, tb, tc },
		Elbow = upper * chain.B.C0.Position,
		Wrist = lower * chain.C.C0.Position,
		Grip = Stance.Reached(chain, ta, tb, tc),
	}
end

local function aimed(pose: Stance.Pose, class: Stance.Class, yaw: number, pitch: number): CFrame
	local lift = if Stance.Aimed(class) then pitch else Stance.Lift(pitch)
	local base = CFrame.new(center) * CFrame.Angles(0, yaw - (pose.Turn or 0), 0)
	local hold = scaled(pose.Right :: CFrame)
	return CFrame.new(base * CFrame.Angles(Stance.Lift(pitch), 0, 0) * hold.Position)
		* (base * CFrame.Angles(lift, 0, 0)).Rotation
		* hold.Rotation
end

local function support(pose: Stance.Pose, class: Stance.Class, grip: CFrame): CFrame?
	if pose.LeftOnTool then
		return Stance.Slide(left.A.C0.Position, grip, scaled(Stance.Support(class)), reach)
	end
	return nil
end

local classes: { Stance.Class } = {
	"Fists",
	"Pistol",
	"Rifle",
	"Bow",
	"Cannon",
	"Saw",
	"Shoulder",
	"Heavy",
	"Pole",
	"Low",
	"Blade",
	"Staff",
	"Spear",
	"Throw",
	"Item",
}

local failures = {}
local function fail(text: string)
	if #failures < 40 then
		table.insert(failures, text)
	end
end

for _, class in classes do
	for _, raised in { 0, 1 } do
		local pose = Stance.Hold(class, raised)
		local target = aimed(pose, class, 0, 0)
		local arm = solve(right, target, class, false)
		if inside(arm.Elbow) or inside(arm.Wrist) then
			fail(`{class} raised {raised}: right arm inside the body`)
		end
		if (arm.Grip.Position - target.Position).Magnitude > 0.35 then
			fail(`{class} raised {raised}: right hand misses its hold`)
		end
		if Stance.Aimed(class) and between(arm.Grip.LookVector, target.LookVector) > 1 then
			fail(`{class} raised {raised}: tool does not point along the aim`)
		end
		if not Stance.Aimed(class) and between(arm.Grip.UpVector, target.UpVector) > 25 then
			fail(`{class} raised {raised}: tool axis is bent away from the pose`)
		end
		local other = support(pose, class, arm.Grip)
		if other then
			local second = solve(left, other, class, true)
			if inside(second.Elbow) or inside(second.Wrist) then
				fail(`{class} raised {raised}: left arm inside the body`)
			end
			if (second.Grip.Position - other.Position).Magnitude > 0.45 then
				fail(`{class} raised {raised}: left hand is off the tool`)
			end
		end
	end
end

local steps = 1500
for _, class in classes do
	local before: Solved? = nil
	local last: CFrame? = nil
	for step = 0, steps do
		local s = step / steps
		local pitch = math.sin(s * math.pi * 2) * 0.95
		local yaw = math.sin(s * math.pi * 6) * 0.55
		local pose = Stance.Hold(class, 0.5 + 0.5 * math.sin(s * 20))
		local target = aimed(pose, class, yaw, pitch)
		local arm = solve(right, target, class, false)
		if before and last then
			local moved = (target.Position - last.Position).Magnitude / 0.8 + angle(last, target)
			local turned = 0
			for index = 1, 3 do
				turned = math.max(turned, angle(before.Joints[index], arm.Joints[index]))
			end
			if turned > 25 * (moved + 0.002) then
				fail(`{class}: right arm jumps {math.round(math.deg(turned))} degrees at step {step}`)
			end
		end
		before, last = arm, target
	end
end

if #failures > 0 then
	error(`{#failures} arm pose problems:\n` .. table.concat(failures, "\n"))
end
