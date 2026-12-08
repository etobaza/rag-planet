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
	Grip: VectorForce?,
	Params: RaycastParams,
	Base: number,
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
local gripLimit = 60
local parkBrake = 2.2
local flatDrag = Vehicles.Parts.FlatDrag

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
	local grip = chassis:FindFirstChild("Grip")
	local size = chassis.Size
	local front, back = math.huge, -math.huge
	for _, wheel in wheels do
		local z = wheel.Base.Position.Z
		front, back = math.min(front, z), math.max(back, z)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	return {
		Model = model,
		Chassis = chassis,
		Wheels = wheels,
		Align = if align and align:IsA("AlignOrientation") then align else nil,
		Turn = if turn and turn:IsA("Torque") then turn else nil,
		Grip = if grip and grip:IsA("VectorForce") then grip else nil,
		Params = params,
		Base = math.max(back - front, 1),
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

local function lock(row: Vehicles.Row, forward: number): number
	return math.rad(row.SteerMax) * (1 - 0.55 * math.clamp(math.abs(forward) / row.Top, 0, 1))
end

local function turnWheels(rig: Rig, angle: number)
	for _, wheel in rig.Wheels do
		if wheel.Steer == 0 then
			continue
		end
		local target = angle * wheel.Steer
		if math.abs(target - wheel.Angle) > 0.002 then
			wheel.Angle = target
			wheel.Mount.CFrame = wheel.Base * CFrame.Angles(target, 0, 0)
		end
	end
end

local function steerWheels(rig: Rig, row: Vehicles.Row, steer: number, forward: number)
	if row.SteerMax > 0 then
		turnWheels(rig, -steer * lock(row, forward))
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
		elseif wheel.Joint:GetAttribute("Flat") then
			motor(wheel, 0, mass * flatDrag * radius / count)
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

local function grounded(rig: Rig, row: Vehicles.Row): boolean
	local frame = rig.Chassis.CFrame
	return workspace:Raycast(frame.Position, Vector3.new(0, -(row.Chassis[4] + 1.5), 0), rig.Params) ~= nil
end

local function hold(rig: Rig, row: Vehicles.Row, mass: number, at: Vector3)
	local grip = rig.Grip
	if not grip then
		return
	end
	local right = rig.Chassis.CFrame.RightVector * Vector3.new(1, 0, 1)
	right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis
	local slide = rig.Chassis:GetVelocityAtPosition(at):Dot(right)
	grip.Force = -right * math.clamp(slide * row.Grip * 8, -gripLimit, gripLimit) * mass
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
	local share = if math.abs(throttle) > 0.05 then 0.5 * math.abs(throttle) else 1
	local left = math.clamp(throttle + steer * share, -1, 1)
	local right = math.clamp(throttle - steer * share, -1, 1)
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
		local amount = math.clamp(inertia * 40 * (wanted - spin), -inertia * 40, inertia * 40)
		turn.Torque = up * amount
	end
	if rig.Grip then
		if grounded(rig, row) then
			hold(rig, row, mass, rig.Chassis.Position)
		else
			rig.Grip.Force = Vector3.zero
		end
	end
end

local function upright(rig: Rig, row: Vehicles.Row, steer: number, forward: number)
	local align = rig.Align
	if not align or not align.Enabled then
		return
	end
	local lean = steer * math.rad(row.Lean) * math.clamp(math.abs(forward) / 12, 0, 1)
	rig.Lean = lean
	local right = rig.Chassis.CFrame.RightVector * Vector3.new(1, 0, 1)
	right = if right.Magnitude > 0.05 then right.Unit else Vector3.xAxis
	local axis = Vector3.yAxis * math.cos(lean) + right * math.sin(lean)
	if (axis - align.PrimaryAxis).Magnitude > 0.002 then
		align.PrimaryAxis = axis
	end
end

local function assist(rig: Rig, row: Vehicles.Row, mass: number, forward: number, steer: number)
	local turn, grip = rig.Turn, rig.Grip
	local limit = lock(row, forward)
	if not turn or not grip then
		turnWheels(rig, -steer * limit)
		return
	end
	local chassis = rig.Chassis
	local frame = chassis.CFrame
	if not grounded(rig, row) then
		turn.Torque = Vector3.zero
		grip.Force = Vector3.zero
		turnWheels(rig, -steer * limit)
		return
	end
	local anchor = frame.Position
	for _, wheel in rig.Wheels do
		local hub = wheel.Joint.Attachment1
		if wheel.Steer == 0 and hub then
			anchor = hub.WorldPosition
		end
	end
	hold(rig, row, mass, anchor)
	local heading = -steer * limit
	for _, wheel in rig.Wheels do
		local hub = wheel.Joint.Attachment1
		local tire = hub and hub.Parent
		if wheel.Steer ~= 0 and tire and tire:IsA("BasePart") then
			local axle = tire.CFrame.RightVector
			if axle:Dot(frame.RightVector) < 0 then
				axle = -axle
			end
			heading = math.atan2(axle:Dot(frame.LookVector), axle:Dot(frame.RightVector))
		end
	end
	local wanted = forward * math.tan(math.clamp(heading, -limit, limit)) / rig.Base
	local spin = chassis.AssemblyAngularVelocity.Y
	local inertia = mass * rig.Inertia
	turn.Torque = Vector3.yAxis * math.clamp(inertia * 30 * (wanted - spin), -inertia * 80, inertia * 80)
	turnWheels(rig, -steer * limit)
end

function Drive.Apply(rig: Rig, row: Vehicles.Row, input: Input, dt: number)
	local chassis = rig.Chassis
	local forward = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
	local mass = chassis.AssemblyMass
	local steer = ease(rig, row, math.clamp(input.Steer, -1, 1), dt)
	if row.Tracked then
		tracked(rig, row, input, mass, forward, steer)
	else
		if row.Upright then
			assist(rig, row, mass, forward, steer)
		else
			steerWheels(rig, row, steer, forward)
		end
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
	Drive.Apply(rig, row, still, 0)
	local brake = rig.Chassis.AssemblyMass * row.Brake * parkBrake / #rig.Wheels
	for _, wheel in rig.Wheels do
		motor(wheel, 0, brake * wheel.Radius)
	end
	if rig.Turn then
		rig.Turn.Torque = Vector3.zero
	end
	if rig.Grip then
		rig.Grip.Force = Vector3.zero
	end
end

function Drive.Forward(rig: Rig): number
	local chassis = rig.Chassis
	return chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
end

return Drive
