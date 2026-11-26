--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

local LoopBlend = {}
local seamless = { Idle = true, Idle2 = true, Walk = true, Run = true }

local function capture(npc: Types.Npc)
	for _, motor in npc.MotorList do
		npc.LoopPose[motor] = Joints.Current(npc, motor)
	end
end

function LoopBlend.Step(npc: Types.Npc, now: number, dt: number)
	local track = npc.ActionTrack
	if not track or not track.IsPlaying then
		track = npc.PoseTrack
	end
	if not track or not track.IsPlaying then
		track = npc.GaitTrack
	end
	if track ~= npc.LoopTrack then
		npc.LoopTrack = track
		npc.LoopPosition = 0
		npc.LoopBlendAt = 0
		table.clear(npc.LoopPose)
	end
	if not track or not track.Looped or seamless[track.Animation.Name] then
		return
	end
	local position = track.TimePosition
	if position < npc.LoopPosition and next(npc.LoopPose) then
		npc.LoopBlendAt = now
	end
	npc.LoopPosition = position
	if npc.LoopBlendAt > 0 then
		local t = (now - npc.LoopBlendAt) / NpcLook.LoopBlend
		if t < 1 then
			local weight = 1 - t * t * (3 - 2 * t)
			for motor, pose in npc.LoopPose do
				Joints.Pose(npc, motor, pose, weight)
			end
			return
		end
		npc.LoopBlendAt = 0
		table.clear(npc.LoopPose)
	end
	if track.Length > 0 and track.Length - position <= math.max(dt * 2, 0.06) * track.Speed then
		capture(npc)
	end
end

return LoopBlend
