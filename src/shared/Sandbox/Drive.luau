--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Sail = require(script.Parent.Sail)
local Handling = require(script.Parent.Handling)

export type Wheel = {
	Joint: CylindricalConstraint,
	Mount: Attachment,
	Base: CFrame,
	Steer: number,
	Drive: boolean,
	Side: number,
	Radius: number,
	Spin: number,
	Velocity: number,
	Torque: number,
	Angle: number,
	Front: boolean,
	Share: number,
	Lever: number,
}

export type Rig = {
	Model: Model,
	Chassis: BasePart,
	Wheels: { Wheel },
	Align: AlignOrientation?,
	Turn: Torque?,
	Grip: VectorForce?,
	Params: RaycastParams,
	Base: number,
	Half: number,
	Tail: number,
	Height: number,
	Counter: number,
	Driven: number,
	Steer: number,
	Lean: number,
	Inertia: number,
	Tilt: number,
	Unsprung: number,
	Gravity: number,
	Pause: number,
	Gear: number,
	Shift: number,
	Aloft: number,
	Twist: Vector3,
	Slide: Vector3,
	Hull: Sail.Hull?,
}

export type Input = {
	Throttle: number,
	Steer: number,
	Brake: boolean,
}

type Motion = {
	Forward: number,
	Sideways: number,
	Yaw: number,
	Mass: number,
	Moving: number,
	Weight: number,
	Grip: number,
	Ground: boolean,
}

local Drive = {}
local tuning = Vehicles.Handling
local engine, brakes, steering, yaw = tuning.Engine, tuning.Brakes, tuning.Steering, tuning.Yaw
local air, grips, flats, leaning = tuning.Air, tuning.Grip, tuning.Flat, tuning.Lean
local flatGrip = Vehicles.Parts.FlatGrip
local motion: Motion = {
	Forward = 0,
	Sideways = 0,
	Yaw = 0,
	Mass = 0,
	Moving = 0,
	Weight = 0,
	Grip = 0,
	Ground = false,
}

local function balance(rig: Rig)
	local chassis = rig.Chassis
	local centre = chassis.CFrame:PointToObjectSpace(chassis.AssemblyCenterOfMass)
	local front, back, ground, half, counter, driven = math.huge, -math.huge, math.huge, 0, 0, 0
	for _, wheel in rig.Wheels do
		local at = wheel.Base.Position
		front, back = math.min(front, at.Z), math.max(back, at.Z)
		ground = math.min(ground, at.Y - wheel.Radius)
		half = math.max(half, math.abs(at.X))
		counter = math.max(counter, -wheel.Steer)
		driven += if wheel.Drive then 1 else 0
	end
	local span = back - front
	rig.Base = math.max(span, 1)
	rig.Half = math.max(half, 0.5)
	rig.Height = math.max(centre.Y - ground, 0)
	rig.Tail = math.clamp(back - centre.Z, 0, rig.Base)
	rig.Counter = counter
	rig.Driven = math.max(driven, 1)
	local count = #rig.Wheels
	if span < 0.5 then
		for _, wheel in rig.Wheels do
			wheel.Front, wheel.Share, wheel.Lever = false, 1 / count, 0
		end
		return
	end
	local middle = (front + back) / 2
	local fronts = 0
	for _, wheel in rig.Wheels do
		wheel.Front = wheel.Base.Position.Z < middle
		fronts += if wheel.Front then 1 else 0
	end
	local backs = count - fronts
	local ahead = math.clamp((back - centre.Z) / span, 0.1, 0.9)
	for _, wheel in rig.Wheels do
		if wheel.Front then
			wheel.Share, wheel.Lever = ahead / fronts, -1 / fronts
		else
			wheel.Share, wheel.Lever = (1 - ahead) / backs, 1 / backs
		end
	end
end

local function fit(item: CylindricalConstraint, mount: Attachment, base: CFrame): Wheel
	local steer = item:GetAttribute("Steer")
	local side = item:GetAttribute("Side")
	local radius = item:GetAttribute("Radius")
	local spin = item:GetAttribute("Spin")
	return {
		Joint = item,
		Mount = mount,
		Base = base,
		Steer = if type(steer) == "number" then steer else 0,
		Drive = item:GetAttribute("Drive") == true,
		Side = if type(side) == "number" then side else 0,
		Radius = if type(radius) == "number" then radius else 1,
		Spin = if type(spin) == "number" then spin else -1,
		Velocity = item.AngularVelocity,
		Torque = item.MotorMaxTorque,
		Angle = 0,
		Front = false,
		Share = 0,
		Lever = 0,
	}
end

function Drive.Bind(model: Model): Rig?
	local hull = Sail.Bind(model)
	if hull then
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { model }
		return (
			{
				Model = model,
				Chassis = hull.Chassis,
				Wheels = {},
				Params = params,
				Steer = 0,
				Lean = 0,
				Hull = hull,
			} :: any
		) :: Rig
	end
	local chassis = model.PrimaryPart
	if not chassis then
		return nil
	end
	local wheels: { Wheel } = {}
	local unsprung = 0
	for _, item in model:GetDescendants() do
		if not item:IsA("CylindricalConstraint") or item.Name ~= "Axle" then
			continue
		end
		local mount = item.Attachment0
		local base = mount and mount:GetAttribute("Base")
		if not mount or typeof(base) ~= "CFrame" then
			continue
		end
		local tyre = item.Attachment1 and item.Attachment1.Parent
		if tyre and tyre:IsA("BasePart") then
			unsprung += tyre.Mass
		end
		table.insert(wheels, fit(item, mount, base))
	end
	if #wheels == 0 then
		return nil
	end
	local found = chassis:FindFirstChild("Upright")
	local align = if found and found:IsA("AlignOrientation") then found else nil
	found = chassis:FindFirstChild("Turn")
	local turn = if found and found:IsA("Torque") then found else nil
	found = chassis:FindFirstChild("Grip")
	local grip = if found and found:IsA("VectorForce") then found else nil
	local size = chassis.Size
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	local rig: Rig = {
		Model = model,
		Chassis = chassis,
		Wheels = wheels,
		Align = align,
		Turn = turn,
		Grip = grip,
		Params = params,
		Base = 1,
		Half = 0.5,
		Tail = 0,
		Height = 0,
		Counter = 0,
		Driven = 1,
		Steer = 0,
		Lean = 0,
		Inertia = (size.X * size.X + size.Z * size.Z) / 12,
		Tilt = (size.X * size.X + 2 * size.Y * size.Y + size.Z * size.Z) / 24,
		Unsprung = unsprung,
		Gravity = workspace.Gravity,
		Pause = brakes.Engage,
		Gear = 1,
		Shift = 0,
		Aloft = 0,
		Twist = if turn then turn.Torque else Vector3.zero,
		Slide = if grip then grip.Force else Vector3.zero,
	}
	balance(rig)
	return rig
end

local function motor(wheel: Wheel, speed: number, force: number)
	local velocity = wheel.Spin * speed / wheel.Radius
	if math.abs(velocity - wheel.Velocity) > 0.01 then
		wheel.Velocity = velocity
		wheel.Joint.AngularVelocity = velocity
	end
	local torque = force * wheel.Radius
	if math.abs(torque - wheel.Torque) > math.max(1, torque * 0.02) then
		wheel.Torque = torque
		wheel.Joint.MotorMaxTorque = torque
	end
end

local function twist(rig: Rig, torque: Vector3)
	local turn = rig.Turn
	if turn and (torque - rig.Twist).Magnitude > 0.03 * math.max(torque.Magnitude, rig.Twist.Magnitude) then
		rig.Twist = torque
		turn.Torque = torque
	end
end

local function slide(rig: Rig, force: Vector3)
	local grip = rig.Grip
	if grip and (force - rig.Slide).Magnitude > 0.03 * math.max(force.Magnitude, rig.Slide.Magnitude) then
		rig.Slide = force
		grip.Force = force
	end
end

local function ease(rig: Rig, row: Vehicles.Row, target: number, dt: number): number
	local current = rig.Steer
	local growing = math.abs(target) > math.abs(current) and target * current >= 0
	local rate = if growing then row.SteerIn else row.SteerOut
	current += math.clamp(target - current, -rate * dt, rate * dt)
	rig.Steer = current
	return current
end

local function measure(rig: Rig, row: Vehicles.Row): Motion
	local chassis = rig.Chassis
	local frame = chassis.CFrame
	local velocity = chassis.AssemblyLinearVelocity
	local mass = chassis.AssemblyMass
	motion.Forward = velocity:Dot(frame.LookVector)
	motion.Sideways = velocity:Dot(frame.RightVector)
	motion.Yaw = -chassis.AssemblyAngularVelocity:Dot(frame.UpVector)
	motion.Mass = mass
	motion.Moving = mass + 1.5 * rig.Unsprung
	motion.Weight = (mass + rig.Unsprung) * rig.Gravity
	motion.Grip = row.Grip * rig.Gravity
	motion.Ground = workspace:Raycast(frame.Position, Vector3.new(0, -(row.Chassis[4] + 1.5), 0), rig.Params)
		~= nil
	return motion
end

local function turnWheels(rig: Rig, angle: number, rear: number)
	for _, wheel in rig.Wheels do
		local steer = wheel.Steer
		if steer == 0 then
			continue
		end
		local target = -angle * steer * (if steer < 0 then rear else 1)
		if math.abs(target - wheel.Angle) > 0.002 then
			wheel.Angle = target
			wheel.Mount.CFrame = wheel.Base * CFrame.Angles(target, 0, 0)
		end
	end
end

local function aim(rig: Rig, row: Vehicles.Row, state: Motion, counter: boolean): (number, number)
	local forward = state.Forward
	local speed = math.abs(forward)
	local rear = math.clamp(1 - speed / steering.RearFade, 0, 1)
	local base = rig.Base / (1 + rig.Counter * rear)
	local limit = math.rad(row.SteerMax)
	local angle = rig.Steer * Handling.Lock(speed, limit, base, steering.Share * row.Feel.Slip * state.Grip)
	if counter and forward > steering.CounterFrom then
		angle += Handling.Counter(
			state.Sideways - state.Yaw * rig.Tail,
			forward,
			steering.Counter,
			math.rad(steering.CounterDead),
			math.rad(steering.CounterMax)
		)
	end
	angle = math.clamp(angle, -limit, limit)
	turnWheels(rig, angle, rear)
	return angle, base
end

local function settle(wheel: Wheel, push: number, drag: number, target: number)
	if push > drag then
		motor(wheel, target, push - drag)
	else
		motor(wheel, 0, drag - push)
	end
end

local function shift(rig: Rig, row: Vehicles.Row, forward: number, rising: boolean, dt: number)
	local gear = Handling.Gear(forward, row.Top, row.Gears)
	if rising and gear > rig.Gear and row.Gears >= 2 then
		rig.Shift = engine.Shift
	else
		rig.Shift = math.max(rig.Shift - dt, 0)
	end
	rig.Gear = gear
end

local function demand(
	rig: Rig,
	row: Vehicles.Row,
	throttle: number,
	state: Motion,
	dt: number
): (number, number, number, number)
	local forward = state.Forward
	local speed = math.abs(forward)
	local moving = state.Moving
	local mode, pause = Handling.Mode(throttle, forward, rig.Pause, dt, brakes.Creep, brakes.Engage)
	rig.Pause = pause
	shift(rig, row, forward, mode == "Push" and throttle > 0, dt)
	local budget = Handling.Budget(forward * state.Yaw, state.Grip * brakes.Circle, brakes.CircleFloor)
	if mode == "Push" then
		local top = if throttle > 0 then row.Top else row.Reverse
		local thrust = Handling.Thrust(speed / top, math.abs(throttle), row.Feel.Knee, engine.Over)
		if rig.Shift > 0 then
			thrust = math.min(thrust, engine.ShiftCut)
		end
		local along = if throttle > 0 then forward else -forward
		local target = Handling.Lead(along, engine.Spin, engine.SpinStep, top) * math.sign(throttle)
		return moving * math.clamp(row.Accel * thrust, 0, budget),
			0,
			moving * row.Accel * math.max(-thrust, 0),
			target
	elseif mode == "Brake" then
		return 0, moving * math.min(row.Brake * Handling.Pedal(throttle, brakes.Pedal), budget), 0, 0
	elseif mode == "Hold" or speed < brakes.Creep then
		return 0, moving * row.Brake, 0, 0
	end
	return 0, 0, moving * row.Feel.Coast * Handling.Coast(math.min(speed / row.Top, 1), engine.CoastFloor), 0
end

local function hand(rig: Rig, row: Vehicles.Row, state: Motion)
	local force = state.Moving * row.Brake
	local count = #rig.Wheels
	if math.abs(state.Forward) < brakes.Hold then
		for _, wheel in rig.Wheels do
			motor(wheel, 0, force * brakes.Park / count)
		end
		return
	end
	local rears = 0
	for _, wheel in rig.Wheels do
		rears += if wheel.Front then 0 else 1
	end
	for _, wheel in rig.Wheels do
		motor(wheel, 0, if wheel.Front then 0 else force * brakes.Hand / rears)
	end
end

local function rolling(rig: Rig, row: Vehicles.Row, input: Input, state: Motion, dt: number)
	if input.Brake then
		rig.Pause = brakes.Engage
		shift(rig, row, state.Forward, false, dt)
		hand(rig, row, state)
		return
	end
	local push, brake, resist, target = demand(rig, row, math.clamp(input.Throttle, -1, 1), state, dt)
	local forward, weight = state.Forward, state.Weight
	local along = if push > 0
		then (push - resist) * math.sign(target)
		else -(brake + resist) * math.sign(forward)
	local transfer = along * rig.Height / rig.Base
	local share = math.min(math.abs(forward) / row.Top, 1)
	local count = #rig.Wheels
	for _, wheel in rig.Wheels do
		local load = Handling.Load(wheel.Share, weight, wheel.Lever, transfer)
		local flat = wheel.Joint:GetAttribute("Flat") == true
		local cap = brakes.Abs * row.Grip * load * (if flat then flatGrip else 1)
		local drag = math.min(brake * load / weight, cap) + resist / count
		if flat then
			drag += math.min(Handling.Flat(load, share, flats.Roll, flats.Rise), cap)
		end
		settle(wheel, if wheel.Drive then push / rig.Driven else 0, drag, target)
	end
end

local function hold(rig: Rig, row: Vehicles.Row, state: Motion, at: Vector3, dt: number)
	local right = rig.Chassis.CFrame.RightVector * Vector3.new(1, 0, 1)
	right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis
	local sliding = rig.Chassis:GetVelocityAtPosition(at):Dot(right)
	local gain = Handling.Gain(grips.Gain * row.Grip, dt)
	slide(rig, -right * math.clamp(sliding * gain, -grips.Max, grips.Max) * state.Mass)
end

local function airborne(rig: Rig, state: Motion, level: boolean, dt: number)
	local chassis = rig.Chassis
	local up = chassis.CFrame.UpVector
	local turning = Handling.Gain(air.Turn, dt) * (state.Yaw - rig.Steer * air.Yaw)
	local torque = up * math.clamp(turning, -air.Max, air.Max) * rig.Inertia
	if level and up.Y > 0.5 then
		local spin = chassis.AssemblyAngularVelocity
		local tumble = spin - up * spin:Dot(up)
		local fix = up:Cross(Vector3.yAxis) * Handling.Gain(air.Level, dt)
			- tumble * Handling.Gain(air.Damp, dt)
		if fix.Magnitude > air.Max then
			fix = fix.Unit * air.Max
		end
		torque += fix * rig.Tilt
	end
	twist(rig, torque * state.Mass)
end

local function aloft(rig: Rig, state: Motion, level: boolean, dt: number): boolean
	if state.Ground then
		rig.Aloft = 0
		return false
	end
	rig.Aloft += dt
	slide(rig, Vector3.zero)
	if rig.Aloft > air.Delay then
		airborne(rig, state, level, dt)
	else
		twist(rig, Vector3.zero)
	end
	return true
end

local function steady(
	rig: Rig,
	row: Vehicles.Row,
	input: Input,
	state: Motion,
	angle: number,
	base: number,
	dt: number
)
	local forward = state.Forward
	local inertia = state.Mass * rig.Inertia
	local up = rig.Chassis.CFrame.UpVector
	if input.Brake and math.abs(forward) >= brakes.Hold then
		local target = rig.Steer * row.YawRate * math.clamp(forward / yaw.HandFull, -1, 1)
		local turning = Handling.Gain(yaw.HandGain, dt) * (state.Yaw - target)
		twist(rig, up * math.clamp(turning, -yaw.HandMax, yaw.HandMax) * inertia)
	elseif forward > yaw.From then
		local excess = Handling.Over(state.Yaw, forward * math.tan(angle) / base, yaw.Band)
		twist(rig, up * math.clamp(Handling.Gain(yaw.Gain, dt) * excess, -yaw.Max, yaw.Max) * inertia)
	else
		twist(rig, Vector3.zero)
	end
end

local function wheeled(rig: Rig, row: Vehicles.Row, input: Input, state: Motion, dt: number)
	local angle, base = aim(rig, row, state, not input.Brake)
	rolling(rig, row, input, state, dt)
	if not aloft(rig, state, true, dt) then
		steady(rig, row, input, state, angle, base, dt)
	end
end

local function rear(rig: Rig): Vector3
	for _, wheel in rig.Wheels do
		local hub = wheel.Joint.Attachment1
		if not wheel.Front and hub then
			return hub.WorldPosition
		end
	end
	return rig.Chassis.Position
end

local function lean(rig: Rig, row: Vehicles.Row, state: Motion, dt: number)
	local align = rig.Align
	if not align or not align.Enabled then
		return
	end
	local target = if state.Ground
		then Handling.Lean(state.Forward * state.Yaw, state.Grip * leaning.Share, math.rad(row.Lean))
		else rig.Lean
	rig.Lean += (target - rig.Lean) * math.min(leaning.Rate * dt, 1)
	local right = rig.Chassis.CFrame.RightVector * Vector3.new(1, 0, 1)
	right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis
	local axis = Vector3.yAxis * math.cos(rig.Lean) + right * math.sin(rig.Lean)
	if (axis - align.PrimaryAxis).Magnitude > 0.002 then
		align.PrimaryAxis = axis
	end
end

local function balanced(rig: Rig, row: Vehicles.Row, input: Input, state: Motion, dt: number)
	local angle, base = aim(rig, row, state, false)
	rolling(rig, row, input, state, dt)
	if not aloft(rig, state, false, dt) then
		local target = state.Forward * math.tan(angle) / base
		local turning = Handling.Gain(yaw.Bike, dt) * (state.Yaw - target)
		local up = rig.Chassis.CFrame.UpVector
		twist(rig, up * math.clamp(turning, -yaw.BikeMax, yaw.BikeMax) * state.Mass * rig.Inertia)
		hold(rig, row, state, rear(rig), dt)
	end
	lean(rig, row, state, dt)
end

local function track(rig: Rig, row: Vehicles.Row, wheel: Wheel, input: Input, state: Motion, spin: number)
	local throttle = math.clamp(input.Throttle, -1, 1)
	local moving = state.Moving / #rig.Wheels
	local forward = state.Forward
	local idle = math.abs(throttle) < 0.05 and math.abs(rig.Steer) < 0.05
	if input.Brake or (idle and math.abs(forward) < brakes.Creep) then
		motor(wheel, 0, moving * row.Brake)
		return
	elseif idle then
		local share = math.min(math.abs(forward) / row.Top, 1)
		motor(wheel, 0, moving * row.Feel.Coast * Handling.Coast(share, engine.CoastFloor))
		return
	end
	local side = if wheel.Side < 0 then rig.Half else -rig.Half
	local target = throttle * (if throttle > 0 then row.Top else row.Reverse) + spin * side
	local current = forward + state.Yaw * side
	local amount = math.max(math.abs(throttle), math.abs(rig.Steer), 0.3)
	if target * current < 0 or math.abs(target) < math.abs(current) then
		motor(wheel, target, moving * row.Brake * amount)
		return
	end
	local share = math.min(math.abs(current) / row.Top, 1)
	local thrust = math.max(Handling.Thrust(share, amount, row.Feel.Knee, engine.Over), 0.3 * amount)
	motor(wheel, target, moving * row.Accel * thrust)
end

local function tracked(rig: Rig, row: Vehicles.Row, input: Input, state: Motion, dt: number)
	local spin = rig.Steer * row.YawRate
	for _, wheel in rig.Wheels do
		track(rig, row, wheel, input, state, spin)
	end
	if not aloft(rig, state, true, dt) then
		local turning = Handling.Gain(yaw.Track, dt) * (state.Yaw - spin)
		local up = rig.Chassis.CFrame.UpVector
		twist(rig, up * math.clamp(turning, -yaw.Track, yaw.Track) * state.Mass * rig.Inertia)
		hold(rig, row, state, rig.Chassis.Position, dt)
	end
end

function Drive.Apply(rig: Rig, row: Vehicles.Row, input: Input, dt: number)
	if rig.Hull then
		Sail.Apply(rig.Hull, input, dt)
		return
	end
	local state = measure(rig, row)
	ease(rig, row, math.clamp(input.Steer, -1, 1), dt)
	if row.Tracked then
		tracked(rig, row, input, state, dt)
	elseif row.Upright then
		balanced(rig, row, input, state, dt)
	else
		wheeled(rig, row, input, state, dt)
	end
end

function Drive.Park(rig: Rig, row: Vehicles.Row)
	if rig.Hull then
		Sail.Park(rig.Hull)
		return
	end
	rig.Steer, rig.Lean, rig.Shift, rig.Aloft, rig.Pause = 0, 0, 0, 0, brakes.Engage
	local brake = rig.Chassis.AssemblyMass * row.Brake * brakes.Park / #rig.Wheels
	for _, wheel in rig.Wheels do
		if wheel.Angle ~= 0 then
			wheel.Angle = 0
			wheel.Mount.CFrame = wheel.Base
		end
		motor(wheel, 0, brake)
	end
	twist(rig, Vector3.zero)
	slide(rig, Vector3.zero)
	local align = rig.Align
	if align and align.Enabled and align.PrimaryAxis ~= Vector3.yAxis then
		align.PrimaryAxis = Vector3.yAxis
	end
end

function Drive.Forward(rig: Rig): number
	local chassis = rig.Chassis
	return chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
end

return Drive
