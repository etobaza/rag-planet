--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Glide = require(ReplicatedStorage.Utils.Glide)
local Nav = require(ReplicatedStorage.Sandbox.Nav)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Move = require(script.Parent.Move)
local Types = require(script.Parent.Types)
local GlideRig = require(script.Parent.Parent.Parent.Utils.GlideRig)

local Benches = {}
local sitTime, standTime = 0.45, 0.25

local function glide(root: BasePart, from: CFrame, to: CFrame, seconds: number): GlideRig.Rig
	local rig = GlideRig.Between(root, from, to)
	GlideRig.Play(rig, { Glide.Ease("SineInOut", seconds, 0, 1) })
	return rig
end

function Benches.Reserve(world: Types.World, npc: Types.Npc): Vector3?
	local playground = world.Services.PlaygroundService
	if npc.Seat or not playground then
		return nil
	end
	local best, goal, gap = nil, nil, NpcConfig.BenchRange
	local spots: { CFrame } = playground:Spots("Seat")
	for index, spot in spots do
		local distance = Move.Distance(spot.Position, npc.Rig.Root.Position)
		if not world.Seats[index] and distance < gap then
			local point = Nav.SeatApproach(spot - Site.Center, NpcConfig.BenchStand * npc.Scale)
			if point then
				best, goal, gap = index, point + Site.Center, distance
			end
		end
	end
	if not best then
		return nil
	end
	local frame = spots[best]
	npc.Seat = { Index = best, Frame = frame, Leaving = false }
	world.Seats[best] = npc
	return goal
end

function Benches.Sit(npc: Types.Npc, seat: Types.BenchSeat)
	local rig, frame = npc.Rig, seat.Frame
	Move.Stop(npc)
	local spot = frame.Position
		+ (frame.LookVector * NpcConfig.BenchLean + Vector3.yAxis * NpcConfig.BenchSit) * npc.Scale
	seat.Stand = CFrame.lookAlong(rig.Root.Position, frame.LookVector)
	rig.Root.Anchored = true
	local motion = glide(rig.Root, rig.Root.CFrame, CFrame.lookAlong(spot, frame.LookVector), sitTime)
	seat.Glide = motion
	task.delay(sitTime, function()
		if seat.Glide == motion then
			GlideRig.Apply(motion, 1)
		end
	end)
end

function Benches.Approach(npc: Types.Npc, goal: Vector3, speed: number, now: number): string
	local seat = npc.Seat
	local rig = npc.Rig
	if not seat or rig.Root.Anchored or rig.Ragdolled then
		return "Failed"
	end
	local frame = seat.Frame
	local front = frame.Position + frame.LookVector * (NpcConfig.BenchStand * npc.Scale)
	if npc.Step == 0 then
		if not Move.To(npc, goal, speed, now) then
			return "Failed"
		end
		if not Move.Arrived(npc, 2.2) then
			return "Walking"
		end
		if Move.Distance(rig.Root.Position, goal) > 3 then
			return "Failed"
		end
		npc.Step = 1
		npc.Goal, npc.Path = front, nil
		rig.Humanoid:MoveTo(front)
	end
	if Move.Distance(rig.Root.Position, front) > 1.2 then
		return "Walking"
	end
	if math.abs(rig.Root.Position.Y - front.Y) > rig.Humanoid.HipHeight + rig.Root.Size.Y then
		return "Failed"
	end
	Benches.Sit(npc, seat)
	return "Seated"
end

function Benches.Leave(world: Types.World, npc: Types.Npc, immediate: boolean)
	local seat = npc.Seat
	if not seat or (seat.Leaving and not immediate) then
		return
	end
	local previous = seat.Glide
	local root = npc.Rig.Root
	local from = if previous then GlideRig.Pose(previous, GlideRig.Value(previous)) else root.CFrame
	local function release()
		local motion = seat.Glide
		if motion then
			seat.Glide = nil
			GlideRig.Release(motion)
		end
		npc.Seat = nil
		world.Seats[seat.Index] = nil
		if seat.Stand then
			npc.Rig.Root.Anchored = false
		end
	end
	if immediate or not seat.Stand then
		if npc.State == "ToBench" then
			Move.Stop(npc)
		end
		release()
		return
	end
	seat.Leaving = true
	local motion = glide(root, from, seat.Stand, standTime)
	seat.Glide = motion
	task.delay(standTime, function()
		if npc.Seat == seat and seat.Glide == motion then
			GlideRig.Apply(motion, 1)
			release()
		end
	end)
end

return Benches
