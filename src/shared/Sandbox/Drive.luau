--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vehicles = require(ReplicatedStorage.Config.Vehicles)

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
}

export type Rig = {
	Model: Model,
	Chassis: BasePart,
	Wheels: { Wheel },
	Align: AlignOrientation?,
	Turn: Torque?,
	Steer: number,
	Lean: number,
	Driven: number,
	Rear: number,
	Inertia: number,
}

export type Input = {
	Throttle: number,
	Steer: number,
	Brake: boolean,
}

local Drive = {}
local still: Input = table.freeze({ Throttle = 0, Steer = 0, Brake = true })

function Drive.Bind(model: Model): Rig?
	local chassis = model.PrimaryPart
	if not chassis then
		return nil
	end
	local wheels: { Wheel } = {}
	local driven, rear = 0, 0
	for _, item in model:GetDescendants() do
		if not item:IsA("CylindricalConstraint") or item.Name ~= "Axle" then
			continue
		end
		local mount = item.Attachment0
		local base = mount and mount:GetAttribute("Base")
		if not mount or typeof(base) ~= "CFrame" then
			continue
		end
		local steer = item:GetAttribute("Steer")
		local drives = item:GetAttribute("Drive") == true
		local side = item:GetAttribute("Side")
		local radius = item:GetAttribute("Radius")
		local spin = item:GetAttribute("Spin")
		local wheel: Wheel = {
			Joint = item,
			Mount = mount,
			Base = base,
			Steer = if type(steer) == "number" then steer else 0,
			Drive = drives,
			Side = if type(side) == "number" then side else 0,
			Radius = if type(radius) == "number" then radius else 1,
			Spin = if type(spin) == "number" then spin else -1,
			Velocity = item.AngularVelocity,
			Torque = item.MotorMaxTorque,
			Angle = 0,
		}
		if drives then
			driven += 1
		end
		if wheel.Steer == 0 then
			rear += 1
		end
		table.insert(wheels, wheel)
	end
	if #wheels == 0 then
		return nil
	end
	local align = chassis:FindFirstChild("Upright")
	local turn = chassis:FindFirstChild("Turn")
	local size = chassis.Size
	return {
		Model = model,
		Chassis = chassis,
		Wheels = wheels,
		Align = if align and align:IsA("AlignOrientation") then align else nil,
		Turn = if turn and turn:IsA("Torque") then turn else nil,
		Steer = 0,
		Lean = 0,
		Driven = math.max(driven, 1),
		Rear = math.max(rear, 1),
		Inertia = (size.X * size.X + size.Z * size.Z) / 12,
	}
end

local function motor(wheel: Wheel, speed: number, torque: number)
	local velocity = wheel.Spin * speed / wheel.Radius
	if math.abs(velocity - wheel.Velocity) > 0.01 then
		wheel.Velocity = velocity
		wheel.Joint.AngularVelocity = velocity
	end
	if math.abs(torque - wheel.Torque) > math.max(1, torque * 0.02) then
		wheel.Torque = torque
		wheel.Joint.MotorMaxTorque = torque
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

local function steerWheels(rig: Rig, row: Vehicles.Row, steer: number, forward: number)
	if row.SteerMax <= 0 then
		return
	end
	local limit = math.rad(row.SteerMax) * (1 - 0.55 * math.clamp(math.abs(forward) / row.Top, 0, 1))
	for _, wheel in rig.Wheels do
		if wheel.Steer == 0 then
			continue
		end
		local angle = -steer * limit * wheel.Steer
		if math.abs(angle - wheel.Angle) > 0.002 then
			wheel.Angle = angle
			wheel.Mount.CFrame = wheel.Base * CFrame.Angles(angle, 0, 0)
		end
	end
end

local function rolling(rig: Rig, row: Vehicles.Row, input: Input, mass: number, forward: number)
	local throttle = math.clamp(input.Throttle, -1, 1)
	local count = #rig.Wheels
	local brake = mass * row.Brake / count
	for _, wheel in rig.Wheels do
		local radius = wheel.Radius
		if input.Brake and wheel.Steer == 0 then
			motor(wheel, 0, mass * row.Brake * 1.4 * radius / rig.Rear)
		elseif throttle > 0.05 then
			if forward < -2 then
				motor(wheel, 0, brake * radius)
			elseif wheel.Drive then
				motor(wheel, row.Top, mass * row.Accel * throttle * radius / rig.Driven)
			else
				motor(wheel, 0, 0)
			end
		elseif throttle < -0.05 then
			if forward > 2 then
				motor(wheel, 0, brake * radius)
			elseif wheel.Drive then
				motor(wheel, -row.Reverse, mass * row.Accel * -throttle * radius / rig.Driven)
			else
				motor(wheel, 0, 0)
			end
		else
			motor(wheel, 0, mass * 2.5 * radius / count)
		end
	end
end

local function tracked(
	rig: Rig,
	row: Vehicles.Row,
	input: Input,
	mass: number,
	forward: number,
	steer: number
)
	local throttle = math.clamp(input.Throttle, -1, 1)
	local left = math.clamp(throttle + steer, -1, 1)
	local right = math.clamp(throttle - steer, -1, 1)
	local count = #rig.Wheels
	for _, wheel in rig.Wheels do
		local command = if wheel.Side < 0 then left else right
		local radius = wheel.Radius
		if input.Brake or math.abs(command) < 0.05 then
			motor(wheel, 0, mass * row.Brake * 0.6 * radius / count)
			continue
		end
		local speed = command * (if command > 0 then row.Top else row.Reverse)
		local slowing = speed * forward < 0 or math.abs(speed) < math.abs(forward)
		local push = if slowing then row.Brake else row.Accel
		motor(wheel, speed, mass * push * math.max(math.abs(command), 0.3) * radius / count)
	end
	local turn = rig.Turn
	if turn then
		local up = rig.Chassis.CFrame.UpVector
		local spin = rig.Chassis.AssemblyAngularVelocity:Dot(up)
		local inertia = mass * rig.Inertia
		local wanted = -steer * row.YawRate
		local amount = math.clamp(inertia * 8 * (wanted - spin), -inertia * 20, inertia * 20)
		turn.Torque = up * amount
	end
end

local function upright(rig: Rig, row: Vehicles.Row, steer: number, forward: number)
	local align = rig.Align
	if not align or not align.Enabled then
		return
	end
	local lean = steer * math.rad(row.Lean) * math.clamp(math.abs(forward) / 12, 0, 1)
	if math.abs(lean - rig.Lean) < 0.002 then
		return
	end
	rig.Lean = lean
	local right = rig.Chassis.CFrame.RightVector * Vector3.new(1, 0, 1)
	right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis
	align.PrimaryAxis = Vector3.yAxis * math.cos(lean) + right * math.sin(lean)
end

function Drive.Apply(rig: Rig, row: Vehicles.Row, input: Input, dt: number)
	local chassis = rig.Chassis
	local forward = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
	local mass = chassis.AssemblyMass
	local steer = ease(rig, row, math.clamp(input.Steer, -1, 1), dt)
	if row.Tracked then
		tracked(rig, row, input, mass, forward, steer)
	else
		steerWheels(rig, row, steer, forward)
		rolling(rig, row, input, mass, forward)
	end
	upright(rig, row, steer, forward)
end

function Drive.Park(rig: Rig, row: Vehicles.Row)
	rig.Steer = 0
	for _, wheel in rig.Wheels do
		if wheel.Angle ~= 0 then
			wheel.Angle = 0
			wheel.Mount.CFrame = wheel.Base
		end
	end
	if rig.Turn then
		rig.Turn.Torque = Vector3.zero
	end
	Drive.Apply(rig, row, still, 0)
end

function Drive.Forward(rig: Rig): number
	local chassis = rig.Chassis
	return chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
end

return Drive
