--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Clips = {}
local library: { [string]: Animation } = {}
local drifts: { [string]: boolean } = {}
local found = false
local checkedAt = -math.huge

local fallbacks: { [string]: string } = {
	Burning = "Panic",
	Panic = "Run",
	Run = "Walk",
	Hop = "Limp",
	Limp = "Walk",
	ZombieWalk = "Walk",
	Shiver = "Idle",
	Idle2 = "Idle",
	Idle3 = "Idle",
	Idle4 = "Idle2",
	Walk2 = "Walk",
	Run2 = "Run",
	PanicRun2 = "Panic",
	Hunch = "Walk",
	LegDrag = "Limp",
	Dance2 = "Dance",
	Dance3 = "Dance",
	Talk2 = "Talk",
	Flail = "Fall",
	SwimIdle = "Swim",
	GetUpBack = "GetUpFront",
	GetUpFront = "GetUpBack",
	ZombieAttack = "Punch",
	Cheer = "Dance",
	Clap = "Dance",
}

function Clips.Load(now: number): boolean
	if found or now - checkedAt < 2 then
		return found
	end
	checkedAt = now
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local folder = rigs and rigs:FindFirstChild("Animations")
	if not folder then
		return false
	end
	local list = {}
	for _, item in folder:GetChildren() do
		if item:IsA("Animation") then
			library[item.Name] = item
			drifts[item.Name] = item:GetAttribute("RootDrift") ~= nil
			table.insert(list, item)
		end
	end
	found = #list > 0
	if found then
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, list)
		end)
	end
	return found
end

function Clips.Resolve(name: string): string?
	local current: string? = name
	for _ = 1, 4 do
		if not current then
			return nil
		end
		if library[current] then
			return current
		end
		current = fallbacks[current]
	end
	return nil
end

local function drifting(track: AnimationTrack?): boolean
	if not track or not track.IsPlaying then
		return false
	end
	return drifts[track.Animation.Name] == true
end

function Clips.Drifting(npc: Npc): boolean
	return drifts[npc.Gait] == true or drifting(npc.PoseTrack) or drifting(npc.ActionTrack)
end

function Clips.Looped(name: string, default: boolean): boolean
	local animation = library[name]
	local looped = animation and animation:GetAttribute("Looped")
	return if type(looped) == "boolean" then looped else default
end

function Clips.Track(npc: Npc, name: string, layer: "Gait" | "Pose" | "Action"): AnimationTrack?
	local key = layer .. name
	local track = npc.Tracks[key]
	if track then
		return track
	end
	local animation = library[name]
	if not animation then
		return nil
	end
	local ok, made = pcall(npc.Animator.LoadAnimation, npc.Animator, animation)
	if not ok then
		return nil
	end
	npc.Tracks[key] = made
	return made
end

function Clips.Play(
	npc: Npc,
	name: string,
	priority: Enum.AnimationPriority,
	looped: boolean,
	fade: number,
	speed: number,
	layer: "Gait" | "Pose" | "Action"
): AnimationTrack?
	local track = Clips.Track(npc, name, layer)
	if not track then
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	track:Play(fade, 1, speed)
	return track
end

function Clips.StopAll(npc: Npc, fade: number)
	for _, track in npc.Tracks do
		if track.IsPlaying then
			track:Stop(fade)
		end
	end
	npc.GaitTrack, npc.Gait = nil, ""
	npc.PoseTrack = nil
	npc.ActionTrack, npc.ActionName = nil, ""
end

function Clips.Pause(npc: Npc, paused: boolean)
	if npc.Paused == paused then
		return
	end
	npc.Paused = paused
	for _, track in npc.Tracks do
		if track.IsPlaying then
			if paused then
				npc.PauseSpeeds[track] = track.Speed
				track:AdjustSpeed(0)
			else
				track:AdjustSpeed(npc.PauseSpeeds[track] or 1)
			end
		end
	end
	if not paused then
		table.clear(npc.PauseSpeeds)
	end
end

return Clips
