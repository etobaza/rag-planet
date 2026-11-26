--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Clips = require(script.Parent.Clips)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Poses = {}
local riseEnds: { number } = table.create(NpcLook.MaxGetUps, 0)
local dances = { "Dance", "Dance2", "Dance3" }
local reactions: { [string]: string } = {
	Head = "Cower",
	UpperTorso = "HoldChest",
	LowerTorso = "HoldGut",
	LeftUpperArm = "HoldArm",
	LeftLowerArm = "HoldArm",
	LeftHand = "HoldArm",
	RightUpperArm = "HoldArm",
	RightLowerArm = "HoldArm",
	RightHand = "HoldArm",
	LeftUpperLeg = "Kneel",
	LeftLowerLeg = "Hop",
	LeftFoot = "Hop",
	RightUpperLeg = "Kneel",
	RightLowerLeg = "Hop",
	RightFoot = "Hop",
}

local function wantedPose(npc: Npc): string?
	local name = npc.PoseName
	if name == "" or (npc.Ragdolled and not (npc.Alive and npc.Awake)) then
		return nil
	end
	if name == "Dance" then
		return Clips.Resolve(dances[npc.Id % #dances + 1]) or Clips.Resolve("Dance")
	end
	return Clips.Resolve(name)
end

function Poses.Refresh(npc: Npc)
	local clip = wantedPose(npc)
	local target = if clip then Clips.Track(npc, clip, "Pose") else nil
	local current = npc.PoseTrack
	if current == target then
		return
	end
	if current then
		current:Stop(NpcLook.PoseFade)
	end
	npc.PoseTrack = nil
	if clip then
		local track = Clips.Play(
			npc,
			clip,
			Enum.AnimationPriority.Action,
			Clips.Looped(clip, true),
			NpcLook.PoseFade,
			1,
			"Pose"
		)
		if track and npc.Paused then
			track:AdjustSpeed(0)
		end
		npc.PoseTrack = track
	end
end

function Poses.Action(
	npc: Npc,
	name: string,
	seconds: number,
	priority: Enum.AnimationPriority,
	now: number
): boolean
	local clip = Clips.Resolve(name)
	if not clip or npc.Ragdolled then
		return false
	end
	local current = npc.ActionTrack
	if current and current.IsPlaying then
		if now < npc.ActionUntil and current.Priority.Value > priority.Value then
			return false
		end
		current:Stop(NpcLook.ActionFade)
	end
	local track = Clips.Play(npc, clip, priority, false, NpcLook.ActionFade, 1, "Action")
	npc.ActionTrack = track
	npc.ActionName = clip
	local length = if track and track.Length > 0 then track.Length else seconds
	npc.ActionUntil = now + math.min(seconds, length)
	return track ~= nil
end

function Poses.Thrash(npc: Npc, on: boolean, now: number)
	local clip = Clips.Resolve("Flail")
	local flailing = clip ~= nil and npc.ActionTrack ~= nil and npc.ActionName == clip
	if not on or not clip then
		if flailing and npc.ActionTrack then
			npc.ActionTrack:Stop(NpcLook.ActionFade)
			npc.ActionTrack, npc.ActionName = nil, ""
		end
		return
	end
	if npc.Ragdolled or npc.Tier < 1 or npc.Status.Frozen then
		return
	end
	npc.ActionUntil = now + NpcLook.ThrashSeconds
	if flailing then
		return
	end
	if npc.ActionTrack then
		npc.ActionTrack:Stop(NpcLook.ActionFade)
	end
	local track = Clips.Play(
		npc,
		clip,
		Enum.AnimationPriority.Action2,
		true,
		NpcLook.ActionFade,
		NpcLook.ThrashSpeed,
		"Action"
	)
	npc.ActionTrack = track
	npc.ActionName = if track then clip else ""
end

function Poses.React(npc: Npc, part: string, power: number, now: number)
	local name = reactions[part]
	if not name or power < NpcLook.ClutchPower then
		return
	end
	if name == "Kneel" and power < 50 then
		name = "Hop"
	end
	npc.ReactName = name
	npc.ReactFor = 1.2 + math.clamp(power / 100, 0, 1)
	npc.ReactAt = now + NpcLook.FlinchMin
end

local function canReact(npc: Npc): boolean
	return not npc.Ragdolled
		and npc.PoseName == ""
		and npc.Speed < 6
		and npc.Rise == 0
		and not npc.Status.Frozen
		and not npc.Status.Zombie
end

function Poses.Step(npc: Npc, now: number)
	if npc.ReactAt > 0 and now >= npc.ReactAt then
		npc.ReactAt = 0
		if canReact(npc) then
			Poses.Action(npc, npc.ReactName, npc.ReactFor, Enum.AnimationPriority.Action2, now)
		end
	end
	local track = npc.ActionTrack
	if track and now >= npc.ActionUntil then
		track:Stop(NpcLook.ActionFade)
		npc.ActionTrack, npc.ActionName = nil, ""
	end
end

function Poses.GetUp(npc: Npc, now: number)
	if npc.Tier < 2 then
		return
	end
	local slot = 0
	for index, ends in riseEnds do
		if ends <= now then
			slot = index
			break
		end
	end
	if slot == 0 then
		return
	end
	local name = if npc.FaceUp then "GetUpBack" else "GetUpFront"
	if not Poses.Action(npc, name, NpcLook.RiseSeconds, Enum.AnimationPriority.Action3, now) then
		return
	end
	local track = npc.ActionTrack
	if track and track.Length > 0 then
		track:AdjustSpeed(track.Length / NpcLook.RiseSeconds)
		npc.ActionUntil = now + NpcLook.RiseSeconds
	end
	riseEnds[slot] = npc.ActionUntil
	npc.Rise = now
end

function Poses.Blend(npc: Npc, now: number)
	local elapsed = now - npc.Rise
	if elapsed >= NpcLook.GetUpBlend or next(npc.Snapshot) == nil then
		npc.Rise = 0
		return
	end
	local alpha = elapsed / NpcLook.GetUpBlend
	local weight = 1 - alpha * alpha * (3 - 2 * alpha)
	local root, pelvis = npc.Motors.Root, npc.PelvisWorld
	local link = root and npc.Links[root]
	if link and pelvis then
		local localPose = (link.Part0.CFrame * link.C0):ToObjectSpace(pelvis * link.C1)
		if localPose.Position.Magnitude <= NpcLook.TeleportStuds * npc.Scale then
			Joints.Pose(npc, root, localPose, weight)
		end
	end
	for motor, pose in npc.Snapshot do
		Joints.Pose(npc, motor, pose, weight)
	end
end

function Poses.Reset()
	table.clear(riseEnds)
	for index = 1, NpcLook.MaxGetUps do
		riseEnds[index] = 0
	end
end

return Poses
