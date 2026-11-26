--!strict

local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Joints = {}
local tolerance = 1e-4

function Joints.Write(motor: Types.Motor, value: CFrame)
	if motor:IsA("Motor6D") then
		motor.Transform = value
		return
	end
	(motor :: AnimationConstraint).Transform = value
end

function Joints.Kept(npc: Npc, motor: Types.Motor, current: CFrame): boolean
	local written: CFrame? = npc.Written[motor]
	return if written then current:FuzzyEq(written, tolerance) else false
end

function Joints.Add(npc: Npc, motor: Types.Motor?, offset: CFrame)
	if not motor then
		return
	end
	local current = npc.Offsets[motor]
	if current then
		npc.Offsets[motor] = current * offset
	else
		npc.Offsets[motor] = offset
		table.insert(npc.Touched, motor)
	end
end

function Joints.Current(npc: Npc, motor: Types.Motor): CFrame
	local current = motor.Transform
	local base = if Joints.Kept(npc, motor, current) then npc.Bases[motor] else current
	return base * (npc.Offsets[motor] or CFrame.identity)
end

function Joints.Pose(npc: Npc, motor: Types.Motor?, target: CFrame, weight: number)
	if not motor or weight <= 0 then
		return
	end
	local pose = Joints.Current(npc, motor)
	Joints.Add(npc, motor, pose:ToObjectSpace(pose:Lerp(target, weight)))
end

function Joints.Commit(npc: Npc)
	for motor in npc.Written do
		if not npc.Offsets[motor] then
			if Joints.Kept(npc, motor, motor.Transform) then
				Joints.Write(motor, npc.Bases[motor])
			end
			npc.Written[motor] = nil
			npc.Bases[motor] = nil
		end
	end
	for _, motor in npc.Touched do
		local offset = npc.Offsets[motor]
		local current = motor.Transform
		local base = if Joints.Kept(npc, motor, current) then npc.Bases[motor] else current
		local result = base * offset
		Joints.Write(motor, result)
		npc.Bases[motor] = base
		npc.Written[motor] = result
		npc.Offsets[motor] = nil
	end
	table.clear(npc.Touched)
end

function Joints.Release(npc: Npc)
	for motor in npc.Written do
		if Joints.Kept(npc, motor, motor.Transform) then
			Joints.Write(motor, npc.Bases[motor])
		end
	end
	table.clear(npc.Written)
	table.clear(npc.Bases)
	table.clear(npc.Offsets)
	table.clear(npc.Touched)
end

function Joints.Snapshot(npc: Npc)
	for _, motor in npc.MotorList do
		local link = npc.Links[motor]
		if link and motor == npc.Motors.Root then
			npc.PelvisWorld = link.Part1.CFrame
		elseif link then
			npc.Snapshot[motor] = link.C0:Inverse()
				* link.Part0.CFrame:Inverse()
				* link.Part1.CFrame
				* link.C1
		end
	end
	npc.FaceUp = npc.Torso.CFrame.LookVector.Y > 0
end

return Joints
