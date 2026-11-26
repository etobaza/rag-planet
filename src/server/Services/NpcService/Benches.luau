--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Nav = require(ReplicatedStorage.Sandbox.Nav)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Move = require(script.Parent.Move)
local Types = require(script.Parent.Types)

local Benches = {}
local sit = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local stand = TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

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
	local tween = TweenService:Create(rig.Root, sit, { CFrame = CFrame.lookAlong(spot, frame.LookVector) })
	seat.Tween = tween
	tween:Play()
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
	if seat.Tween then
		seat.Tween:Cancel()
		seat.Tween:Destroy()
		seat.Tween = nil
	end
	local function release()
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
	local tween = TweenService:Create(npc.Rig.Root, stand, { CFrame = seat.Stand })
	seat.Tween = tween
	tween.Completed:Once(function(result)
		if result == Enum.PlaybackState.Completed and npc.Seat == seat then
			release()
			tween:Destroy()
		end
	end)
	tween:Play()
end

return Benches
