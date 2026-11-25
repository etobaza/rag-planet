--!strict

local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Joints = {}

function Joints.Add(npc: Npc, motor: Motor6D?, offset: CFrame)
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

function Joints.Commit(npc: Npc)
	for motor, written in npc.Written do
		if not npc.Offsets[motor] then
			if motor.Transform == written then
				motor.Transform = npc.Bases[motor]
			end
			npc.Written[motor] = nil
			npc.Bases[motor] = nil
		end
	end
	for _, motor in npc.Touched do
		local offset = npc.Offsets[motor]
		local current = motor.Transform
		local base = if npc.Written[motor] == current then npc.Bases[motor] else current
		local result = base * offset
		motor.Transform = result
		npc.Bases[motor] = base
		npc.Written[motor] = result
		npc.Offsets[motor] = nil
	end
	table.clear(npc.Touched)
end

function Joints.Release(npc: Npc)
	for motor, written in npc.Written do
		if motor.Transform == written then
			motor.Transform = npc.Bases[motor]
		end
	end
	table.clear(npc.Written)
	table.clear(npc.Bases)
	table.clear(npc.Offsets)
	table.clear(npc.Touched)
end

function Joints.Snapshot(npc: Npc)
	for _, motor in npc.MotorList do
		local part0, part1 = motor.Part0, motor.Part1
		if part0 and part1 and motor.Name ~= "Root" then
			npc.Snapshot[motor] = motor.C0:Inverse() * part0.CFrame:Inverse() * part1.CFrame * motor.C1
		end
	end
	npc.FaceUp = npc.Torso.CFrame.LookVector.Y > 0
end

return Joints
