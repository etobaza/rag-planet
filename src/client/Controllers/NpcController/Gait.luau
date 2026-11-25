--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Clips = require(script.Parent.Clips)
local Joints = require(script.Parent.Joints)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Gait = {}
local random = Random.new()
local idles = { "Idle", "Idle2", "Idle", "Idle2" }
local idleStyles = { "", "", "Scan", "Shift" }
local natives: { [string]: number } = {
	Walk = NpcLook.WalkSpeed,
	Run = NpcLook.RunSpeed,
	Panic = NpcLook.PanicSpeed,
	Burning = NpcLook.PanicSpeed,
	Limp = NpcLook.LimpSpeed,
	Hop = NpcLook.LimpSpeed,
	ZombieWalk = NpcLook.ZombieSpeed,
	Swim = 12,
	Climb = 8,
}
local styleNatives: { [string]: number } = {
	Stroll = 0.85,
	Jog = 0.82,
	Drag = 0.7,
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
	if state == Enum.HumanoidStateType.Swimming then
		return if npc.Speed > NpcLook.MoveAbove then "Swim" else "SwimIdle"
	elseif state == Enum.HumanoidStateType.Climbing then
		return "Climb"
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
	return idles[npc.IdleIndex], idleStyles[npc.IdleIndex]
end

local function moving(npc: Npc): (string, string)
	local status = npc.Status
	if status.Zombie then
		return "ZombieWalk", "Hunch"
	elseif status.Burning then
		return "Burning", ""
	elseif npc.Legs == "Hop" then
		return "Hop", ""
	elseif npc.Legs == "Drag" then
		return "Limp", "Drag"
	elseif npc.Legs == "Limp" then
		return "Limp", ""
	end
	local fast = npc.Speed > NpcLook.RunAbove
	if fast and (npc.Mode == "Flee" or npc.Mode == "Chase") then
		return if npc.Variant == 0 then "Panic" else "Run", if npc.Variant == 0 then "" else "Scream"
	elseif fast then
		return "Run", if npc.Variant == 0 then "" else "Jog"
	end
	return "Walk", if npc.Variant == 0 then "" else "Stroll"
end

function Gait.Choose(npc: Npc, now: number, vertical: number): (string, string)
	local air, airStyle = airborne(npc, vertical)
	if air then
		return air, airStyle
	end
	local other = special(npc)
	if other then
		return other, ""
	end
	if npc.Speed <= NpcLook.MoveAbove then
		return idle(npc, now)
	end
	return moving(npc)
end

local function rate(npc: Npc, clip: string, style: string): number
	local native = natives[clip]
	if not native then
		return 1
	end
	local scale = math.max(npc.Scale, 0.2)
	local styled = native * (styleNatives[style] or 1)
	return math.clamp(npc.Speed / (styled * scale), 0.4, 2.2)
end

local function priorityOf(clip: string): Enum.AnimationPriority
	if clip == "Flail" or clip == "Fall" or clip == "Jump" then
		return Enum.AnimationPriority.Action
	elseif clip == "Idle" or clip == "Idle2" or clip == "SwimIdle" then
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
	local speed = rate(npc, wanted, style)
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
	npc.GaitTrack = Clips.Play(npc, clip, priorityOf(clip), looped, fade, speed)
end

function Gait.Update(npc: Npc, now: number, dt: number): boolean
	local position = npc.Root.Position
	local delta = position - npc.LastPosition
	npc.LastPosition = position
	if dt <= 0 then
		return false
	end
	local moved = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
	local teleported = moved > NpcLook.TeleportStuds
	local flat = if teleported then 0 else moved / dt
	local vertical = if teleported then 0 else delta.Y / dt
	npc.Speed += (flat - npc.Speed) * math.min(1, dt * 8)
	npc.Airborne = if math.abs(vertical) > NpcLook.FallSpeed then npc.Airborne + dt else 0
	local clip, style = Gait.Choose(npc, now, vertical)
	Gait.Apply(npc, clip, style)
	return teleported
end

local function wave(now: number, hertz: number, phase: number): number
	return math.sin((now * hertz + phase) * math.pi * 2)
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
	if npc.Blood < 56 or style == "Drag" then
		local sway = wave(now, 0.8, phase)
		Joints.Add(npc, motors.Root, CFrame.Angles(0, 0, sway * math.rad(6)))
		Joints.Add(npc, motors.Waist, CFrame.Angles(0, 0, -sway * math.rad(4)))
	end
	if style == "Jog" then
		Joints.Add(npc, motors.Waist, CFrame.Angles(-math.rad(7), 0, 0))
	elseif style == "Scream" then
		local flap = wave(now, 3.2, phase) * math.rad(18)
		Joints.Add(npc, motors.LeftShoulder, CFrame.Angles(math.rad(125) + flap, 0, -math.rad(10)))
		Joints.Add(npc, motors.RightShoulder, CFrame.Angles(math.rad(125) - flap, 0, math.rad(10)))
	elseif style == "Stroll" then
		Joints.Add(npc, motors.Waist, CFrame.Angles(math.rad(3), wave(now, 0.8, phase) * math.rad(4), 0))
	elseif style == "Scan" and npc.Look.Yaw == 0 then
		Joints.Add(npc, motors.Neck, CFrame.Angles(0, wave(now, 0.18, phase) * math.rad(35), 0))
	elseif style == "Shift" then
		local shift = wave(now, 0.22, phase)
		Joints.Add(
			npc,
			motors.Root,
			CFrame.new(shift * 0.08, 0, 0) * CFrame.Angles(0, 0, shift * math.rad(3))
		)
	end
end

return Gait
