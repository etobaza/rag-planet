--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Vehicles)

type Caster = {
	Swivel: Motor6D,
	Roll: Motor6D,
	Radius: number,
	Heading: number,
	Angle: number,
}

export type State = {
	Crank: Motor6D?,
	Pedals: { Motor6D },
	CrankAngle: number,
	Casters: { Caster },
	Rollers: { { Motor6D } },
	RollerAngles: { number },
}

local RollingGear = {}
local tau = math.pi * 2

local function joint(model: Model, name: string): Motor6D?
	local found = model:FindFirstChild(name, true)
	return if found and found:IsA("Motor6D") then found else nil
end

function RollingGear.Bind(model: Model, row: Config.Row): State?
	if not row.Crank and not row.CasterSwivel and not row.Rollers then
		return nil
	end
	local result: State = {
		Crank = joint(model, "CrankJoint"),
		Pedals = {},
		CrankAngle = 0,
		Casters = {},
		Rollers = { {}, {} },
		RollerAngles = { 0, 0 },
	}
	for _, name in { "PedalLJoint", "PedalRJoint" } do
		local pedal = joint(model, name)
		if pedal then
			table.insert(result.Pedals, pedal)
		end
	end
	for index, spec in row.Casters do
		local swivel = joint(model, "CasterSwivel" .. index)
		local roll = joint(model, "CasterRoll" .. index)
		if swivel and roll then
			table.insert(
				result.Casters,
				{ Swivel = swivel, Roll = roll, Radius = spec[3], Heading = 0, Angle = 0 }
			)
		end
	end
	if row.Rollers then
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("Motor6D") and descendant.Name == "RollerJoint" then
				local side = if descendant:GetAttribute("Side") == 1 then 2 else 1
				table.insert(result.Rollers[side], descendant)
			end
		end
	end
	return result
end

local function casters(state: State, chassis: BasePart, dt: number)
	local frame = chassis.CFrame
	for _, caster in state.Casters do
		local pivot = frame * caster.Swivel.C0
		local velocity = pivot:VectorToObjectSpace(chassis:GetVelocityAtPosition(pivot.Position))
		local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
		if speed > 0.12 then
			local target = math.atan2(-velocity.X, -velocity.Z)
			local errorAngle = (target - caster.Heading + math.pi) % tau - math.pi
			caster.Heading = (caster.Heading + errorAngle * (1 - math.exp(-14 * dt))) % tau
			caster.Swivel.Transform = CFrame.Angles(0, caster.Heading, 0)
			caster.Angle = (caster.Angle - speed * math.cos(target - caster.Heading) * dt / caster.Radius)
				% tau
			caster.Roll.Transform = CFrame.Angles(caster.Angle, 0, 0)
		end
	end
end

function RollingGear.Step(state: State, chassis: BasePart, row: Config.Row, dt: number)
	local frame = chassis.CFrame
	if state.Crank then
		local speed = chassis.AssemblyLinearVelocity:Dot(frame.LookVector)
		if math.abs(speed) > 0.1 then
			state.CrankAngle = (state.CrankAngle - speed / row.Radius * Config.CrankRatio * dt) % tau
			state.Crank.Transform = CFrame.Angles(state.CrankAngle, 0, 0)
			local level = CFrame.Angles(-state.CrankAngle, 0, 0)
			for _, pedal in state.Pedals do
				pedal.Transform = level
			end
		end
	end
	casters(state, chassis, dt)
	local spec = row.Rollers
	if spec then
		for index, joints in state.Rollers do
			local mesh = joints[1] and joints[1].Part1
			if not mesh then
				continue
			end
			local point = frame * Vector3.new((2 * index - 3) * spec[1], 0, 0)
			local speed = chassis:GetVelocityAtPosition(point):Dot(frame.LookVector)
			if math.abs(speed) > 0.1 then
				state.RollerAngles[index] = (state.RollerAngles[index] - speed * dt / (mesh.Size.Y * 0.5))
					% tau
				local turn = CFrame.Angles(state.RollerAngles[index], 0, 0)
				for _, roller in joints do
					roller.Transform = turn
				end
			end
		end
	end
end

return RollingGear
