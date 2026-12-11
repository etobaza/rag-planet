--!strict

local Boats = require("../Config/Boats")
local Planet = require("../Config/Planet")
local Vehicles = require("../Config/Vehicles")

export type State = {
	Steer: number,
	Throttle: number,
	Wet: number,
	Prop: boolean,
	Speed: number,
	Plane: number,
	Float: number,
	Slap: number,
}
export type Body = {
	Frame: CFrame,
	Center: Vector3,
	Velocity: Vector3,
	Spin: Vector3,
	Mass: number,
	Gravity: number,
}
export type Input = { Throttle: number, Steer: number, Brake: boolean }
export type Surface = (x: number, z: number) -> number
export type Mark = { X: number, Z: number, At: number, Height: number, Source: Model? }
export type Hull = {
	Model: Model,
	Chassis: BasePart,
	Row: Vehicles.Row,
	Spec: Boats.Hull,
	Points: { Vector3 },
	Prop: Vector3,
	Force: VectorForce,
	Torque: Torque,
	State: State,
	Applied: number,
}

local Sail = {}
local swell = Boats.Swell
local wake = Boats.Wake
local level = Planet.RenderHeight + Planet.SeaLevel * Planet.SurfaceScale
local still: Input = table.freeze({ Throttle = 0, Steer = 0, Brake = false })
local live: { [Model]: Hull } = setmetatable({}, { __mode = "k" }) :: any
local marks: { Mark } = {}

Sail.Level = level

local function smooth(low: number, high: number, value: number): number
	local t = math.clamp((value - low) / (high - low), 0, 1)
	return t * t * (3 - 2 * t)
end

function Sail.Swell(x: number, z: number, t: number): number
	local height = 0
	for _, wave in swell do
		height += wave[1] * math.sin(x * wave[2] + z * wave[3] - t * wave[4])
	end
	return height
end

function Sail.Chop(list: { Mark }, x: number, z: number, t: number): number
	local height = 0
	for _, mark in list do
		local age = t - mark.At
		local ring = 4 + age * wake.Spread
		local distance = math.sqrt((x - mark.X) ^ 2 + (z - mark.Z) ^ 2)
		local gap = (distance - ring) / wake.Width
		if gap > -3 and gap < 3 then
			height += mark.Height * math.exp(-age / wake.Life * 1.5) * math.exp(-gap * gap)
		end
	end
	return math.min(height, wake.Cap)
end

function Sail.New(): State
	return { Steer = 0, Throttle = 0, Wet = 0, Prop = false, Speed = 0, Plane = 0, Float = 1, Slap = 0 }
end

local function buoy(
	spec: Boats.Hull,
	state: State,
	body: Body,
	surface: Surface,
	points: { Vector3 }
): (Vector3, Vector3, number, number, number)
	local frame, center = body.Frame, body.Center
	local weight = body.Mass * body.Gravity / #points
	local k = weight / spec.Soft
	local right, look = frame.RightVector, frame.LookVector
	local force, torque = Vector3.zero, Vector3.zero
	local wet, pitch, roll, slap = 0, 0, 0, 0
	for _, point in points do
		local at = frame:PointToWorldSpace(point)
		local offset = at - center
		local along, across = offset:Dot(look), offset:Dot(right)
		pitch += k * along * along
		roll += k * across * across
		local depth = surface(at.X, at.Z) - at.Y
		if depth > 0 then
			wet += 1
			local lift = math.clamp(weight + k * (depth - spec.Draft), 0, weight * spec.Cap)
				* math.min(depth / (0.6 * spec.Draft), 1)
				* state.Float
			local push = Vector3.new(0, lift, 0)
			force += push
			torque += offset:Cross(push)
			if depth < 0.6 then
				slap = math.max(slap, -(body.Velocity + body.Spin:Cross(offset)).Y)
			end
		end
	end
	state.Slap = slap
	return force, torque, wet / #points, pitch, roll
end

local function damp(
	spec: Boats.Hull,
	body: Body,
	share: number,
	hold: number,
	pitch: number,
	roll: number
): (Vector3, Vector3)
	local mass, frame, spin = body.Mass, body.Frame, body.Spin
	local length, beam, depth = spec.Length, spec.Beam, spec.Depth
	local pitchInertia = mass * (length * length + depth * depth) / 12
	local rollInertia = mass * (beam * beam + depth * depth) / 12
	local heave = math.min(2 * spec.Damping * mass * math.sqrt(body.Gravity / spec.Soft), 0.8 * mass / hold)
	local pitchDamp = math.min(2 * spec.Damping * math.sqrt(pitch * pitchInertia), 0.8 * pitchInertia / hold)
	local rollDamp = math.min(2 * spec.Damping * math.sqrt(roll * rollInertia), 0.8 * rollInertia / hold)
	local right, look = frame.RightVector, frame.LookVector
	local force = Vector3.new(0, -heave * body.Velocity.Y * share, 0)
	local torque = -right * (pitchDamp * spin:Dot(right) * share) - look * (rollDamp * spin:Dot(look) * share)
	return force, torque
end

local function ease(
	spec: Boats.Hull,
	state: State,
	input: Input,
	forward: number,
	dt: number,
	wrecked: boolean
)
	local want = math.clamp(input.Throttle, -1, 1)
	if input.Brake then
		want = if forward > 2 then -1 else 0
	end
	if wrecked then
		want = 0
	end
	state.Throttle += math.clamp(want - state.Throttle, -spec.Spool * dt, spec.Spool * dt)
	local steer = math.clamp(input.Steer, -1, 1)
	state.Steer += math.clamp(steer - state.Steer, -spec.SteerRate * dt, spec.SteerRate * dt)
	state.Speed = forward
end

function Sail.Step(
	spec: Boats.Hull,
	row: Vehicles.Row,
	state: State,
	body: Body,
	input: Input,
	surface: Surface,
	dt: number,
	points: { Vector3 },
	prop: Vector3,
	wrecked: boolean
): (Vector3, Vector3)
	local hold = math.max(dt, 1 / 60)
	state.Float = if wrecked then math.max(0, state.Float - dt / spec.Sink) else 1
	local force, torque, share, pitch, roll = buoy(spec, state, body, surface, points)
	local frame, center, velocity, mass = body.Frame, body.Center, body.Velocity, body.Mass
	local look, right, up = frame.LookVector, frame.RightVector, frame.UpVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.3 then velocity:Dot(flat.Unit) else 0
	ease(spec, state, input, forward, dt, wrecked)
	state.Wet = share
	if not wrecked and center.Y < surface(center.X, center.Z) - 2 * spec.Depth then
		force += Vector3.new(0, mass * body.Gravity * 1.5, 0)
	end
	if share <= 0 then
		state.Prop, state.Plane = false, 0
		return force, torque
	end
	local dampForce, dampTorque = damp(spec, body, share, hold, pitch, roll)
	force += dampForce
	torque += dampTorque
	local pitchStiff, rollStiff = pitch + spec.Right * roll, roll * (1 + spec.Right)
	torque += up:Cross(Vector3.yAxis) * (roll * spec.Right * share)
	if flat.Magnitude <= 0.3 then
		return force, torque
	end
	flat = flat.Unit
	local side = Vector3.new(-flat.Z, 0, flat.X)
	local top, accel = row.Top, row.Accel
	local share01 = math.clamp(forward / top, 0, 1)
	local propAt = frame:PointToWorldSpace(prop)
	state.Prop = surface(propAt.X, propAt.Z) > propAt.Y
	local throttle = state.Throttle
	local thrust = 0
	if state.Prop and throttle > 0 then
		thrust = mass * accel * throttle
	elseif state.Prop and throttle < 0 then
		thrust = mass
			* throttle
			* (if forward > 1 then row.Brake else accel * 0.6 * math.clamp(1 + forward / row.Reverse, 0, 1))
	end
	local drag = mass
		* (
			accel * spec.Linear / top * forward
			+ accel * (1 - spec.Linear) / (top * top) * forward * math.abs(forward)
		)
	if math.abs(throttle) < 0.1 then
		drag += mass * spec.Settle * forward
	end
	local slide = velocity:Dot(side)
	local keel = mass * math.min(spec.Keel, 0.8 / hold) * slide * share
	local push = flat * thrust
	force += push + flat * (-drag * share) - side * keel
	torque += (propAt - center):Cross(push)
	local plane = smooth(0.12, spec.Plane, share01)
	state.Plane = plane
	force += Vector3.new(0, mass * body.Gravity * spec.Lift * plane * share, 0)
	local hump = smooth(0.08, spec.Plane, share01) * (1 - smooth(spec.Plane, 0.8, share01))
	local trim = spec.Trim * hump + spec.Run * smooth(spec.Plane * 0.8, 0.9, share01)
	torque += right * (pitchStiff * trim * share)
	local bank = spec.Bank * state.Steer * math.clamp(forward / (0.5 * top), 0, 1)
	torque += flat * (rollStiff * bank * share)
	local way = math.clamp(math.abs(forward) / spec.Way, 0, 1)
	local authority = math.max(way, math.abs(throttle) * spec.Wash) * (if state.Prop then 1 else 0.35)
	local direction = if forward < -1 then -1 else 1
	local target = -state.Steer * spec.YawRate * (1 - spec.Fade * share01) * authority * direction
	local yawInertia = mass * (spec.Length * spec.Length + spec.Beam * spec.Beam) / 12
	local gain = math.min(spec.YawGain, 0.8 / hold)
	torque += Vector3.new(0, yawInertia * gain * (target - body.Spin.Y) * share, 0)
	return force, torque
end

function Sail.Spec(model: Model): (Vehicles.Row?, Boats.Hull?)
	local kind = model:GetAttribute("Kind")
	local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
	local name = row and row.Hull
	return row, if name then Boats.Hulls[name] else nil
end

function Sail.Bind(model: Model): Hull?
	local chassis = model.PrimaryPart
	local row, spec = Sail.Spec(model)
	if not chassis or not row or not spec then
		return nil
	end
	local known = live[model]
	if known and known.Chassis == chassis then
		return known
	end
	local lift = Vector3.new(0, row.Chassis[4], 0)
	local points: { Vector3 } = {}
	for _, point in spec.Points do
		table.insert(points, Vector3.new(point[1], point[2], point[3]) - lift)
	end
	local force = chassis:FindFirstChild("Grip")
	local turn = chassis:FindFirstChild("Turn")
	if not force or not force:IsA("VectorForce") or not turn or not turn:IsA("Torque") then
		return nil
	end
	local hull: Hull = {
		Model = model,
		Chassis = chassis,
		Row = row,
		Spec = spec,
		Points = points,
		Prop = Vector3.new(spec.Prop[1], spec.Prop[2], spec.Prop[3]) - lift,
		Force = force,
		Torque = turn,
		State = Sail.New(),
		Applied = 0,
	}
	live[model] = hull
	return hull
end

function Sail.Live(model: Model): Hull?
	return live[model]
end

function Sail.Mark(model: Model, position: Vector3, power: number, now: number)
	table.insert(
		marks,
		{ X = position.X, Z = position.Z, At = now, Height = power * wake.Height, Source = model }
	)
	while #marks > wake.Boats * wake.Keep do
		table.remove(marks, 1)
	end
end

function Sail.Apply(hull: Hull, input: Input, dt: number)
	local chassis = hull.Chassis
	if chassis.Anchored then
		return
	end
	local now = workspace:GetServerTimeNow()
	local position = chassis.Position
	local near: { Mark } = {}
	for _, mark in marks do
		if
			mark.Source ~= hull.Model
			and now - mark.At < wake.Life
			and math.abs(mark.X - position.X) < 160
			and math.abs(mark.Z - position.Z) < 160
		then
			table.insert(near, mark)
		end
	end
	local function surface(x: number, z: number): number
		return level + Sail.Swell(x, z, now) + (if #near > 0 then Sail.Chop(near, x, z, now) else 0)
	end
	local body: Body = {
		Frame = chassis.CFrame,
		Center = chassis.AssemblyCenterOfMass,
		Velocity = chassis.AssemblyLinearVelocity,
		Spin = chassis.AssemblyAngularVelocity,
		Mass = chassis.AssemblyMass,
		Gravity = workspace.Gravity,
	}
	local wrecked = hull.Model:GetAttribute("Wrecked") == true
	local force, torque =
		Sail.Step(hull.Spec, hull.Row, hull.State, body, input, surface, dt, hull.Points, hull.Prop, wrecked)
	hull.Force.Force = force
	hull.Torque.Torque = torque
	hull.Applied = os.clock()
end

function Sail.Park(hull: Hull)
	local state = hull.State
	state.Throttle, state.Steer = 0, 0
	if game:GetService("RunService"):IsServer() then
		hull.Force.Force = Vector3.zero
		hull.Torque.Torque = Vector3.zero
		return
	end
	Sail.Apply(hull, still, 1 / 60)
end

return Sail
