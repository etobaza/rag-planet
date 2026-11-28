--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Clips = require(script.Parent.Clips)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Gait = {}
local random = Random.new()
local idles = { "Idle", "Idle2", "Idle3", "Idle4" }
local natives: { [string]: number } = {
	Walk = NpcLook.WalkSpeed,
	Walk2 = NpcLook.StrollSpeed,
	Run = NpcLook.RunSpeed,
	Run2 = NpcLook.JogSpeed,
	Panic = NpcLook.PanicSpeed,
	PanicRun2 = NpcLook.PanicSpeed,
	Burning = NpcLook.PanicSpeed,
	Limp = NpcLook.LimpSpeed,
	LegDrag = NpcLook.LimpSpeed,
	Hunch = NpcLook.HunchSpeed,
	Hop = NpcLook.LimpSpeed,
	ZombieWalk = NpcLook.ZombieSpeed,
	Swim = 12,
}

local function airborne(npc: Npc, vertical: number): (string?, string)
	if npc.Airborne < NpcLook.AirborneDelay then
		return nil, ""
	end
	if vertical < -NpcLook.FlailSpeed or npc.Airborne > 0.45 then
		return "Flail", ""
	end
	return if vertical > NpcLook.FallSpeed then "Jump" else "Fall", ""
end

local function special(npc: Npc): string?
	if npc.Humanoid.Sit then
		return "Sit"
	end
	local state = npc.Humanoid:GetState()
	if state == Enum.HumanoidStateType.Swimming or npc.Model:GetAttribute("Hazard") == "Water" then
		return if npc.Speed > NpcLook.MoveAbove then "Swim" else "SwimIdle"
	end
	return nil
end

local function idle(npc: Npc, now: number): (string, string)
	if npc.Status.Burning then
		return "Burning", ""
	elseif now < npc.Status.ThawUntil then
		return "Shiver", ""
	elseif npc.Status.Zombie then
		return "Idle2", "Hunch"
	end
	if now >= npc.IdleUntil then
		npc.IdleIndex = random:NextInteger(1, #idles)
		npc.IdleUntil = now + random:NextNumber(NpcLook.IdleSeconds[1], NpcLook.IdleSeconds[2])
	end
	return idles[npc.IdleIndex], ""
end

local function moving(npc: Npc): (string, string)
	local status = npc.Status
	if status.Zombie then
		return "ZombieWalk", ""
	elseif status.Burning then
		return "Burning", ""
	elseif npc.Legs == "Hop" then
		return "Hop", ""
	elseif npc.Legs == "Drag" then
		return "LegDrag", ""
	elseif npc.Legs == "Limp" then
		return "Limp", ""
	elseif npc.Model:GetAttribute("Gait") == "Hunch" then
		return "Hunch", ""
	end
	local wasFast = npc.Gait == "Run" or npc.Gait == "Run2" or npc.Gait == "Panic" or npc.Gait == "PanicRun2"
	local threshold = if wasFast then NpcLook.WalkBelow else NpcLook.RunAbove
	local fast = npc.Speed > threshold * math.sqrt(npc.Scale)
	if fast and (npc.Mode == "Flee" or npc.Mode == "Chase") then
		return if npc.Variant == 0 then "Panic" else "PanicRun2", ""
	elseif fast then
		return if npc.Variant == 0 then "Run" else "Run2", ""
	end
	return if npc.Variant == 0 then "Walk" else "Walk2", ""
end

function Gait.Choose(npc: Npc, now: number, vertical: number): (string, string)
	local other = special(npc)
	if other then
		return other, ""
	end
	local air, airStyle = airborne(npc, vertical)
	if air then
		return air, airStyle
	end
	if npc.Speed <= NpcLook.MoveAbove then
		return idle(npc, now)
	end
	return moving(npc)
end

local function rate(npc: Npc, clip: string): number
	local native = natives[clip]
	if not native then
		return 1
	end
	local scale = math.max(npc.Scale, 0.2)
	return math.clamp(npc.Speed / (native * scale), 0.3, 2.2)
end

local function priorityOf(clip: string): Enum.AnimationPriority
	if clip == "Flail" or clip == "Fall" or clip == "Jump" then
		return Enum.AnimationPriority.Action
	elseif string.sub(clip, 1, 4) == "Idle" or clip == "SwimIdle" then
		return Enum.AnimationPriority.Idle
	end
	return Enum.AnimationPriority.Movement
end

function Gait.Apply(npc: Npc, wanted: string, style: string)
	local clip = Clips.Resolve(wanted)
	npc.Style = style
	if not clip then
		return
	end
	local speed = rate(npc, clip)
	local track = npc.GaitTrack
	if clip == npc.Gait and track and track.IsPlaying then
		if math.abs(track.Speed - speed) > 0.05 and not npc.Paused then
			track:AdjustSpeed(speed)
		end
		return
	end
	local fade = if clip == "Sit"
		then NpcLook.SitFade
		elseif npc.Speed <= NpcLook.MoveAbove and npc.Gait ~= "" and npc.Gait ~= "Sit" then NpcLook.IdleFade
		else NpcLook.GaitFade
	if track then
		track:Stop(fade)
	end
	local looped = clip ~= "Jump"
	npc.Gait = clip
	npc.GaitTrack = Clips.Play(npc, clip, priorityOf(clip), looped, fade, speed, "Gait")
end

function Gait.Update(npc: Npc, now: number, dt: number): boolean
	local position = npc.Root.Position
	local delta = position - npc.LastPosition
	npc.LastPosition = position
	if dt <= 0 then
		return false
	end
	local moved = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
	local teleported = delta.Magnitude > NpcLook.TeleportStuds
	local flat = if teleported then 0 else moved / dt
	local vertical = if teleported then 0 else delta.Y / dt
	npc.Speed = if teleported then 0 else npc.Speed + (flat - npc.Speed) * (1 - math.exp(-dt * 10))
	local state = npc.Humanoid:GetState()
	local inAir = state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
	npc.Airborne = if inAir and not teleported then npc.Airborne + dt else 0
	local clip, style = Gait.Choose(npc, now, vertical)
	Gait.Apply(npc, clip, style)
	return teleported
end

local function wave(now: number, hertz: number, phase: number): number
	return math.sin((now * hertz + phase) * math.pi * 2)
end

function Gait.Turn(npc: Npc, now: number)
	local root = npc.Motors.Root
	if not root or npc.Speed > NpcLook.MoveAbove or npc.Root.Anchored or npc.Airborne > 0 or npc.Rise > 0 then
		npc.Facing, npc.TurnAngle = nil, 0
		return
	end
	local facing = npc.Root.CFrame.LookVector
	local before = npc.Facing
	npc.Facing = facing
	local t = math.clamp((now - npc.TurnAt) / NpcLook.TurnSeconds, 0, 1)
	local offset = npc.TurnAngle * (1 - t * t * (3 - 2 * t))
	if before and before:Dot(facing) < NpcLook.TurnCosine then
		local yaw = math.atan2(facing:Cross(before).Y, facing:Dot(before)) + offset
		offset = math.atan2(math.sin(yaw), math.cos(yaw))
		npc.TurnAngle, npc.TurnAt = offset, now
	end
	if math.abs(offset) > 0.002 then
		local pose = Joints.Current(npc, root)
		Joints.Pose(npc, root, CFrame.Angles(0, offset, 0) * pose.Rotation + pose.Position, 1)
	end
end

function Gait.Procedural(npc: Npc, now: number)
	local motors = npc.Motors
	local style = npc.Style
	local phase = npc.Id * 0.37
	local hunch = (if style == "Hunch" then 0.35 else 0)
		+ (if npc.TorsoHurt then 0.22 else 0)
		+ (if npc.Blood < 56 then 0.1 else 0)
	if hunch > 0 then
		hunch = math.min(hunch, 0.45)
		Joints.Add(npc, motors.Waist, CFrame.Angles(-hunch, 0, 0))
		Joints.Add(npc, motors.Neck, CFrame.Angles(hunch * 0.6, 0, 0))
	end
	if npc.Blood < 56 then
		local sway = wave(now, 0.8, phase)
		Joints.Add(npc, motors.Root, CFrame.Angles(0, 0, sway * math.rad(6)))
		Joints.Add(npc, motors.Waist, CFrame.Angles(0, 0, -sway * math.rad(4)))
	end
end

return Gait
