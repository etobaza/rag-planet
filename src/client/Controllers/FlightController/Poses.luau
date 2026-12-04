--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Joints = require(ReplicatedStorage.Sandbox.Joints)

export type Input = {
	Local: Vector3,
	Speed: number,
	Power: number,
	Armed: boolean,
	Turn: number,
	Climb: number,
	Land: number,
	Tumble: boolean,
	Time: number,
}

export type Rig = {
	Model: Model,
	Root: BasePart,
	Joints: { Joints.Joint },
	Angle: { Vector3 },
	Spin: { Vector3 },
	Offset: Vector3,
	OffsetSpeed: Vector3,
	Scale: number,
	Seed: number,
	Velocity: Vector3,
	Pull: Vector3,
	Facing: CFrame?,
	Turning: Vector3,
}

type Pose = { Vector3 }
type Spec = { [string]: Vector3 }

local Poses = {
	Range = 320,
}

local v3 = Vector3.new
local zero = Vector3.zero
local order = Enum.RotationOrder.XZY
local tau = math.pi * 2

local skeleton = table.freeze({
	{ "LowerTorso", "Root" },
	{ "UpperTorso", "Waist" },
	{ "Head", "Neck" },
	{ "RightUpperArm", "RightShoulder" },
	{ "RightLowerArm", "RightElbow" },
	{ "RightHand", "RightWrist" },
	{ "LeftUpperArm", "LeftShoulder" },
	{ "LeftLowerArm", "LeftElbow" },
	{ "LeftHand", "LeftWrist" },
	{ "RightUpperLeg", "RightHip" },
	{ "RightLowerLeg", "RightKnee" },
	{ "RightFoot", "RightAnkle" },
	{ "LeftUpperLeg", "LeftHip" },
	{ "LeftLowerLeg", "LeftKnee" },
	{ "LeftFoot", "LeftAnkle" },
})
local count = #skeleton

local function mirror(value: Vector3): Vector3
	return v3(value.X, -value.Y, -value.Z)
end

local function pose(spec: Spec): Pose
	local out = table.create(count, zero)
	for index, entry in skeleton do
		out[index] = spec[entry[2]] or zero
	end
	return table.freeze(out)
end

local function both(spec: Spec, limbs: { [string]: Vector3 }): Spec
	local out = table.clone(spec)
	for name, value in limbs do
		out["Right" .. name] = value
		out["Left" .. name] = mirror(value)
	end
	return out
end

local function merge(base: Spec, changes: Spec): Spec
	local out = table.clone(base)
	for name, value in changes do
		out[name] = value
	end
	return out
end

local hoverSpec: Spec = {
	Waist = v3(0.08, 0, 0),
	Neck = v3(0.2, 0, 0),
	RightShoulder = v3(0.55, 1.45, -0.1),
	RightElbow = v3(1.2, 0, 0),
	LeftShoulder = v3(0.28, -1.5, 0.12),
	LeftElbow = v3(1.4, 0, 0),
	RightHip = v3(0.05, 0.05, -0.03),
	RightKnee = v3(-0.16, 0, 0),
	RightAnkle = v3(-0.6, 0, 0),
	LeftHip = v3(0, -0.05, 0.03),
	LeftKnee = v3(-0.08, 0, 0),
	LeftAnkle = v3(-0.55, 0, 0),
}

local hover = pose(hoverSpec)
local held = pose(both(hoverSpec, {
	Shoulder = v3(0.06, 0.15, 0.13),
	Elbow = v3(0.26, 0, 0),
	Wrist = v3(0.05, 0, 0),
}))

local cruise = pose({
	Waist = v3(-0.04, 0, 0),
	Neck = v3(0.24, 0, 0),
	RightShoulder = v3(-0.12, -0.25, 0.34),
	RightElbow = v3(0.32, 0, 0),
	RightWrist = v3(0.12, 0, 0.08),
	LeftShoulder = v3(-0.08, 0.25, -0.3),
	LeftElbow = v3(0.26, 0, 0),
	LeftWrist = v3(0.12, 0, -0.08),
	RightHip = v3(0.24, 0.04, 0.06),
	RightKnee = v3(-0.62, 0, 0),
	RightAnkle = v3(-0.42, 0, 0),
	LeftHip = v3(-0.06, -0.04, -0.05),
	LeftKnee = v3(-0.2, 0, 0),
	LeftAnkle = v3(-0.5, 0, 0),
})

local dashSpec: Spec = {
	Waist = v3(0.22, 0, 0),
	Neck = v3(1.15, 0, 0),
	RightShoulder = v3(3.02, 0, -0.45),
	RightElbow = v3(0.04, 0, 0),
	LeftShoulder = v3(-0.05, 0.3, -0.08),
	LeftElbow = v3(0.32, 0, 0),
	LeftWrist = v3(0.15, 0, 0),
	RightHip = v3(-0.04, 0, -0.04),
	RightKnee = v3(-0.05, 0, 0),
	RightAnkle = v3(-0.75, 0, 0),
	LeftHip = v3(0.04, 0, 0.04),
	LeftKnee = v3(-0.4, 0, 0),
	LeftAnkle = v3(-0.68, 0, 0),
}

local dash = pose(dashSpec)
local stream = pose(merge(dashSpec, {
	Waist = v3(0.14, 0, 0),
	Neck = v3(0.85, 0, 0),
	RightShoulder = v3(3.06, 0, -0.5),
	RightElbow = v3(0.02, 0, 0),
	LeftShoulder = v3(3.06, 0, 0.5),
	LeftElbow = v3(0.02, 0, 0),
	LeftWrist = zero,
	RightHip = v3(0, 0, -0.05),
	RightKnee = zero,
	RightAnkle = v3(-0.85, 0, 0),
	LeftHip = v3(0, 0, 0.05),
	LeftKnee = v3(-0.05, 0, 0),
	LeftAnkle = v3(-0.85, 0, 0),
}))

local land = pose({
	Waist = v3(-0.62, -0.15, -0.12),
	Neck = v3(-0.3, 0, 0),
	RightShoulder = v3(0.3, 0, 0.1),
	RightElbow = v3(0.12, 0, 0),
	RightWrist = v3(0.2, 0, 0),
	LeftShoulder = v3(-0.75, -0.2, -0.75),
	LeftElbow = v3(0.2, 0, 0),
	RightHip = v3(-0.1, 0, 0.1),
	RightKnee = v3(-1.85, 0, 0),
	RightAnkle = v3(-0.45, 0, 0),
	LeftHip = v3(1.45, 0, -0.25),
	LeftKnee = v3(-1.55, 0, 0),
	LeftAnkle = v3(0.12, 0, 0),
})
local landOffset = v3(0, -0.95, 0)

local back = pose(both({ Waist = v3(0.2, 0, 0), Neck = v3(-0.12, 0, 0) }, {
	Shoulder = v3(0.22, 0, 0),
	Hip = v3(0.45, 0, 0),
	Knee = v3(-0.22, 0, 0),
	Ankle = v3(0.1, 0, 0),
}))
local side = pose({
	Root = v3(0, 0, -0.06),
	Waist = v3(0, 0, -0.1),
	Neck = v3(0, 0, 0.08),
	RightShoulder = v3(0, 0, -0.25),
	LeftShoulder = v3(0, 0, -0.25),
	RightHip = v3(0, 0, -0.28),
	LeftHip = v3(0, 0, -0.28),
})
local climb = pose(merge(
	both({ Waist = v3(-0.04, 0, 0), Neck = v3(0.15, 0, 0) }, {
		Shoulder = v3(-0.12, 0, -0.18),
		Hip = v3(-0.12, 0, 0),
		Ankle = v3(-0.18, 0, 0),
	}),
	{ RightKnee = v3(0.25, 0, 0), LeftKnee = v3(0.12, 0, 0) }
))
local dive = pose(merge(
	both({ Waist = v3(-0.12, 0, 0), Neck = v3(-0.25, 0, 0) }, {
		Shoulder = v3(0.12, 0, 0.38),
		Elbow = v3(0.15, 0, 0),
		Ankle = v3(0.1, 0, 0),
	}),
	{
		RightHip = v3(0.55, 0, 0),
		LeftHip = v3(0.6, 0, 0),
		RightKnee = v3(-0.65, 0, 0),
		LeftKnee = v3(-0.85, 0, 0),
	}
))
local turn = pose({
	Waist = v3(0, 0.1, 0.06),
	Neck = v3(0, 0.25, 0),
	RightShoulder = v3(0, 0, 0.15),
	LeftShoulder = v3(0, 0, 0.15),
	RightHip = v3(0, 0, 0.22),
	LeftHip = v3(0, 0, 0.22),
})
local surge = pose(both({ Waist = v3(0.05, 0, 0), Neck = v3(-0.08, 0, 0) }, {
	Shoulder = v3(-0.25, 0, 0),
	Hip = v3(-0.3, 0, 0),
	Knee = v3(-0.15, 0, 0),
}))
local slide = pose({
	Waist = v3(0, 0, 0.05),
	RightShoulder = v3(0, 0, -0.18),
	LeftShoulder = v3(0, 0, -0.18),
	RightHip = v3(0, 0, -0.22),
	LeftHip = v3(0, 0, -0.22),
})
local breath = pose({
	Waist = v3(0.03, 0, 0),
	Neck = v3(-0.02, 0, 0),
	RightShoulder = v3(0, 0, 0.025),
	LeftShoulder = v3(0, 0, -0.025),
})

local drift = pose(both({
	Root = v3(0.02, 0.03, 0.02),
	Waist = v3(0.03, 0.04, 0.02),
	Neck = v3(0.06, 0.1, 0.04),
}, {
	Shoulder = v3(0.02, 0.02, 0.03),
	Elbow = v3(0.03, 0, 0),
	Wrist = v3(0.08, 0.05, 0.05),
	Hip = v3(0.05, 0.03, 0.03),
	Knee = v3(0.08, 0, 0),
	Ankle = v3(0.1, 0.04, 0.04),
}))
local wind = pose(both({
	Waist = v3(0.02, 0.02, 0.02),
	Neck = v3(0.03, 0.05, 0.02),
}, {
	Shoulder = v3(0.08, 0.05, 0.1),
	Elbow = v3(0.12, 0, 0),
	Wrist = v3(0.15, 0.1, 0.1),
	Hip = v3(0.08, 0.04, 0.06),
	Knee = v3(0.14, 0, 0),
	Ankle = v3(0.12, 0.05, 0.05),
}))
local tremble = pose(both({
	Waist = v3(0.015, 0.01, 0.012),
	Neck = v3(0.03, 0.025, 0.02),
}, {
	Shoulder = v3(0.045, 0.025, 0.04),
	Elbow = v3(0.03, 0, 0),
	Wrist = v3(0.06, 0.03, 0.03),
	Hip = v3(0.03, 0.012, 0.025),
	Knee = v3(0.035, 0, 0),
	Ankle = v3(0.05, 0.015, 0.015),
}))

local splay = pose(merge(
	both({ Waist = v3(0.1, 0, 0), Neck = v3(0.25, 0, 0) }, {
		Shoulder = v3(0.9, 0.2, 1.3),
		Elbow = v3(0.7, 0, 0),
		Wrist = v3(0.2, 0, 0),
		Ankle = v3(-0.3, 0, 0),
	}),
	{
		RightHip = v3(0.45, 0.1, 0.35),
		LeftHip = v3(0.25, -0.1, -0.35),
		RightKnee = v3(-0.75, 0, 0),
		LeftKnee = v3(-0.55, 0, 0),
	}
))
local thrash = pose(both({
	Root = v3(0.15, 0.15, 0.15),
	Waist = v3(0.35, 0.35, 0.3),
	Neck = v3(0.5, 0.6, 0.4),
}, {
	Shoulder = v3(1.3, 0.7, 1),
	Elbow = v3(0.8, 0.3, 0),
	Wrist = v3(0.6, 0.4, 0.5),
	Hip = v3(0.9, 0.3, 0.5),
	Knee = v3(0.8, 0, 0),
	Ankle = v3(0.5, 0.2, 0.25),
}))

local function limits(low: Spec, high: Spec): (Pose, Pose)
	local lows, highs = table.clone(low), table.clone(high)
	for name, value in low do
		local right = string.match(name, "^Right(.+)$")
		if right then
			lows["Left" .. right] = v3(value.X, -high[name].Y, -high[name].Z)
			highs["Left" .. right] = v3(high[name].X, -value.Y, -value.Z)
		end
	end
	return pose(lows), pose(highs)
end

local low, high = limits({
	Root = v3(-0.6, -0.6, -0.6),
	Waist = v3(-0.9, -0.8, -0.5),
	Neck = v3(-0.8, -1.2, -0.6),
	RightShoulder = v3(-1.5, -1, -0.7),
	RightElbow = v3(0, -0.6, -0.15),
	RightWrist = v3(-1, -0.7, -0.6),
	RightHip = v3(-1, -0.7, -0.5),
	RightKnee = v3(-2.6, -0.2, -0.1),
	RightAnkle = v3(-1.2, -0.4, -0.4),
}, {
	Root = v3(0.6, 0.6, 0.6),
	Waist = v3(0.6, 0.8, 0.5),
	Neck = v3(1.3, 1.2, 0.6),
	RightShoulder = v3(3.3, 1.8, 2.7),
	RightElbow = v3(2.6, 0.6, 0.15),
	RightWrist = v3(1, 0.7, 0.6),
	RightHip = v3(2.2, 0.7, 1.3),
	RightKnee = v3(0, 0.2, 0.1),
	RightAnkle = v3(0.7, 0.4, 0.4),
})

local stiffness = table.freeze({ 9, 9, 10, 9, 10, 12, 8.5, 10, 12, 8, 9, 11, 7.5, 8.5, 11 })
local inertia =
	table.freeze({ 0, 0.15, 0.35, 0.6, 0.35, 0.25, 0.6, 0.35, 0.25, 0.55, 0.35, 0.25, 0.55, 0.35, 0.25 })

local mix = {
	Armed = 0,
	Cruise = 0,
	Dash = 0,
	Stream = 0,
	Buffet = 0,
	Land = 0,
	Back = 0,
	Side = 0,
	Climb = 0,
	Dive = 0,
	Turn = 0,
	Surge = 0,
	Slide = 0,
	Breath = 0,
	Bob = 0,
	Sway = 0,
	Wind = 0,
	Snap = 1,
	Kick = 0,
}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

local function spring(x: Vector3, v: Vector3, goal: Vector3, omega: number, dt: number): (Vector3, Vector3)
	local decay = math.exp(-omega * dt)
	local gap = x - goal
	local push = (v + gap * omega) * dt
	return goal + (gap + push) * decay, (v - push * omega) * decay
end

local function noise(index: number, t: number, rate: number): Vector3
	local lane = index * 3.17
	local at = (t * rate) % 2048
	return v3(math.noise(at, lane, 0.5), math.noise(at, lane, 7.5), math.noise(at, lane, 13.5)) * 2
end

local function weigh(rig: Rig, input: Input)
	local speed = input.Speed
	local reference = math.max(speed, 6)
	local cruising = smooth((speed - 4) / 14)
	local dashing = smooth(input.Power / 0.15)
	local landing = smooth(input.Land)
	local still = (1 - dashing) * (1 - landing)
	local steer = cruising * still
	local forward = math.clamp(-input.Local.Z / reference, -1, 1)
	local vertical = math.clamp(input.Climb / reference, -1, 1)
	local pull = rig.Pull
	mix.Armed = if input.Armed then 1 else 0
	mix.Cruise = cruising
	mix.Dash = dashing
	mix.Stream = smooth((input.Power - 0.4) / 0.2)
	mix.Buffet = smooth((input.Power - 0.6) / 0.4) ^ 2 * dashing
	mix.Land = landing
	mix.Back = math.max(-forward, 0) * steer
	mix.Side = math.clamp(input.Local.X / reference, -1, 1) * steer
	mix.Climb = math.max(vertical, 0) * steer
	mix.Dive = math.max(-vertical, 0) * steer
	mix.Turn = math.clamp(input.Turn / 2.5, -1, 1) * math.max(cruising, dashing) * (1 - landing)
	mix.Surge = math.clamp(-pull.Z / 150, -1, 1) * (1 - landing)
	mix.Slide = math.clamp(pull.X / 150, -1, 1) * (1 - landing)
	local calm = still * (1 - 0.5 * cruising)
	mix.Breath = math.sin(tau * 0.23 * (input.Time + rig.Seed)) * calm
	mix.Bob = math.sin(tau * 0.31 * (input.Time + rig.Seed)) * calm
	mix.Sway = 1 - 0.6 * dashing
	mix.Wind = cruising * (1 - dashing) * math.min(speed / 60, 2)
	mix.Snap = (if input.Tumble then 0.8 else 1) * (1 + 1.5 * input.Land)
	mix.Kick = if input.Tumble then 0.9 else 0.35
end

local function target(index: number, t: number): Vector3
	local goal = hover[index]:Lerp(held[index], mix.Armed):Lerp(cruise[index], mix.Cruise)
	goal = goal:Lerp(dash[index]:Lerp(stream[index], mix.Stream), mix.Dash)
	goal += back[index] * mix.Back + side[index] * mix.Side + climb[index] * mix.Climb + dive[index] * mix.Dive
	goal += turn[index] * mix.Turn + surge[index] * mix.Surge + slide[index] * mix.Slide
	goal += breath[index] * mix.Breath
	goal += noise(index, t, 0.45) * (drift[index] * mix.Sway + wind[index] * mix.Wind)
	return goal:Lerp(land[index], mix.Land)
end

local function flail(index: number, t: number): Vector3
	return splay[index] + (noise(index, t, 1.1) + noise(index, t, 2.3) * 0.5) * thrash[index]
end

local function shake(index: number, t: number): Vector3
	local wave = v3(math.sin(t * 47 + index * 2.1), math.sin(t * 41 + index * 1.7), math.sin(t * 53 + index))
	return wave * tremble[index] * mix.Buffet
end

local function track(rig: Rig, input: Input, dt: number): Vector3
	local rotation = rig.Root.CFrame.Rotation
	local velocity = rotation:VectorToWorldSpace(input.Local)
	local last = rig.Facing
	rig.Facing = rotation
	if not last then
		rig.Velocity, rig.Pull, rig.Turning = velocity, zero, zero
		return zero
	end
	local accel = rotation:VectorToObjectSpace(velocity - rig.Velocity) / dt
	rig.Velocity = velocity
	local size = accel.Magnitude
	if size > 600 then
		accel *= 600 / size
	end
	rig.Pull = rig.Pull:Lerp(accel, 1 - math.exp(-5 * dt))
	local axis, angle = last:ToObjectSpace(rotation):ToAxisAngle()
	local rate = if angle > 1e-4 and angle < 0.6 then axis * (angle / dt) else zero
	if rate.Magnitude > 12 then
		rate = rate.Unit * 12
	end
	local kick = rate - rig.Turning
	rig.Turning = rate
	return kick
end

function Poses.Bind(model: Model): Rig?
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local found = table.create(count)
	for index, entry in skeleton do
		local joint = Joints.Find(model, entry[1], entry[2])
		if not joint then
			return nil
		end
		found[index] = joint
	end
	return {
		Model = model,
		Root = root,
		Joints = found,
		Angle = table.create(count, zero),
		Spin = table.create(count, zero),
		Offset = zero,
		OffsetSpeed = zero,
		Scale = root.Size.Y / 2,
		Seed = math.random() * 100,
		Velocity = zero,
		Pull = zero,
		Facing = nil,
		Turning = zero,
	}
end

function Poses.Update(rig: Rig, input: Input, dt: number)
	dt = math.clamp(dt, 1e-3, 0.1)
	local kick = track(rig, input, dt)
	weigh(rig, input)
	local t = input.Time + rig.Seed
	local tumble = input.Tumble
	local snap, push = mix.Snap, kick * mix.Kick
	local trembling = mix.Buffet > 0 and not tumble
	local lift = if tumble then zero else (landOffset * mix.Land + v3(0, 0.1 * mix.Bob, 0)) * rig.Scale
	rig.Offset, rig.OffsetSpeed = spring(rig.Offset, rig.OffsetSpeed, lift, 7 * snap, dt)
	local angles, spins, joints = rig.Angle, rig.Spin, rig.Joints
	for index = 1, count do
		local goal = if tumble then flail(index, t) else target(index, t)
		local angle, spin =
			spring(angles[index], spins[index] - push * inertia[index], goal, stiffness[index] * snap, dt)
		angle = angle:Max(low[index]):Min(high[index])
		angles[index], spins[index] = angle, spin
		if trembling then
			angle += shake(index, t)
		end
		local frame = CFrame.fromEulerAngles(angle.X, angle.Y, angle.Z, order)
		Joints.Set(joints[index], if index == 1 then frame + rig.Offset else frame)
	end
end

function Poses.Rest(rig: Rig)
	for index, joint in rig.Joints do
		Joints.Set(joint, CFrame.identity)
		rig.Angle[index], rig.Spin[index] = zero, zero
	end
	rig.Offset, rig.OffsetSpeed, rig.Velocity, rig.Pull, rig.Turning = zero, zero, zero, zero, zero
	rig.Facing = nil
end

return table.freeze(Poses)
