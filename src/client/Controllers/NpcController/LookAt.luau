--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local LookAt = {}
local random = Random.new()
local behind = math.rad(110)
local lookYaw, lookPitch = math.rad(NpcLook.LookDegrees), math.rad(NpcLook.LookPitch)
local glanceYaw, glancePitch = math.rad(NpcLook.GlanceDegrees), math.rad(NpcLook.GlancePitch)

function LookAt.Blank(): Types.Look
	return {
		User = 0,
		Target = nil,
		Glance = nil,
		Point = nil,
		Until = 0,
		Rest = 0,
		PendingPart = nil,
		PendingPoint = nil,
		PendingAt = 0,
		PendingFor = 0,
		Yaw = 0,
		Pitch = 0,
		NextScan = 0,
	}
end

function LookAt.Notice(npc: Npc, part: BasePart?, point: Vector3?, now: number, delay: number)
	local look = npc.Look
	if look.Target or (look.PendingAt > 0 and look.PendingAt <= now + delay) then
		return
	end
	look.PendingPart, look.PendingPoint = part, point
	look.PendingAt = now + delay
	look.PendingFor = random:NextNumber(NpcLook.GlanceSeconds[1], NpcLook.GlanceSeconds[2])
end

function LookAt.Scan(npc: Npc, passers: { BasePart }, now: number)
	local look = npc.Look
	if look.Target or now < look.NextScan or now < look.Until + look.Rest then
		return
	end
	look.NextScan = now + 0.25
	local root = npc.Root.CFrame
	local best, gap = nil, NpcLook.GlanceDistance
	for _, part in passers do
		if part ~= npc.Root then
			local offset = root:PointToObjectSpace(part.Position)
			local distance = offset.Magnitude
			if distance < gap and math.abs(math.atan2(-offset.X, -offset.Z)) < behind then
				best, gap = part, distance
			end
		end
	end
	if best then
		local head = best.Parent and best.Parent:FindFirstChild("Head")
		look.Glance = if head and head:IsA("BasePart") then head else best
		look.Point = nil
		look.Until = now + random:NextNumber(NpcLook.GlanceSeconds[1], NpcLook.GlanceSeconds[2])
		look.Rest = random:NextNumber(NpcLook.GlanceRest[1], NpcLook.GlanceRest[2])
	end
end

local function goal(look: Types.Look, now: number): (Vector3?, boolean)
	local target = look.Target
	if target and target.Parent then
		return target.Position, false
	end
	if look.PendingAt > 0 and now >= look.PendingAt then
		look.Glance, look.Point = look.PendingPart, look.PendingPoint
		look.Until = now + look.PendingFor
		look.Rest = random:NextNumber(NpcLook.GlanceRest[1], NpcLook.GlanceRest[2]) * 0.5
		look.PendingAt, look.PendingPart, look.PendingPoint = 0, nil, nil
	end
	if now < look.Until then
		local glance = look.Glance
		if glance and glance.Parent then
			return glance.Position, true
		end
		return look.Point, true
	end
	return nil, false
end

function LookAt.Apply(npc: Npc, now: number, dt: number): boolean
	local look = npc.Look
	local position, glancing = goal(look, now)
	local wantYaw, wantPitch = 0, 0
	local head = npc.Head
	local performing = npc.Gesture ~= "" or npc.ActionTrack ~= nil or npc.PoseTrack ~= nil
	if position and head and npc.Rise == 0 and not (glancing and performing) then
		local offset = npc.Root.CFrame:VectorToObjectSpace(position - head.Position)
		local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
		local yaw = math.atan2(-offset.X, -offset.Z)
		if offset.Magnitude <= NpcLook.LookDistance and math.abs(yaw) < behind then
			local yawLimit = if glancing then glanceYaw else lookYaw
			local pitchLimit = if glancing then glancePitch else lookPitch
			wantYaw = math.clamp(yaw, -yawLimit, yawLimit)
			wantPitch = math.clamp(math.atan2(offset.Y, flat), -pitchLimit, pitchLimit)
		end
	end
	local blend = 1 - math.exp(-dt * 3 / NpcLook.LookSmoothing)
	look.Yaw += (wantYaw - look.Yaw) * blend
	look.Pitch += (wantPitch - look.Pitch) * blend
	if math.abs(look.Yaw) + math.abs(look.Pitch) < 0.002 then
		look.Yaw, look.Pitch = 0, 0
		return false
	end
	Joints.Add(npc, npc.Motors.Waist, CFrame.fromEulerAnglesYXZ(look.Pitch * 0.3, look.Yaw * 0.4, 0))
	Joints.Add(npc, npc.Motors.Neck, CFrame.fromEulerAnglesYXZ(look.Pitch * 0.7, look.Yaw * 0.6, 0))
	return true
end

return LookAt
