--!strict

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Mix = require(script.Mix)

export type Options = {
	Volume: number?,
	Pitch: number?,
}

export type Place = BasePart | Attachment | Vector3

type Entry = Mix.Entry

type Voice = {
	Sound: Sound,
	Entry: Entry,
	Variant: number,
	Anchor: Attachment?,
	Looped: boolean,
	Started: number,
	Gain: number,
	Speed: number,
	Head: Instance?,
	Priority: number,
}

local AudioController = { Name = "AudioController" }
local maxVoices = 48
local idleLimit = 6
local live = 0
local alive = false
local timeScale = 1
local sweepClock = 0
local entries: { [string]: Entry } = {}
local missing: { [string]: boolean } = {}
local pairsCache: { [string]: { [string]: Entry } } = {}
local pairsMissing: { [string]: { [string]: boolean } } = {}
local voiceOf: { [Sound]: Voice } = {}
local entryOf: { [Sound]: Entry } = {}
local heads: { [Instance]: Voice } = {}
local anchors: { Attachment } = {}
local busVolume: { [Mix.Bus]: number } = table.clone(Mix.BusTrim)
local master = 1
local heartbeat: RBXScriptConnection? = nil
local random = Random.new()

local function finish(voice: Voice)
	local sound = voice.Sound
	if voiceOf[sound] ~= voice then
		return
	end
	voiceOf[sound] = nil
	live -= 1
	voice.Entry.Count -= 1
	if voice.Head and heads[voice.Head] == voice then
		heads[voice.Head] = nil
	end
	local intact = sound.Parent ~= nil
	if intact then
		sound:Stop()
		sound.Parent = nil
	end
	local anchor = voice.Anchor
	if anchor and anchor.Parent ~= nil then
		if anchor.Parent ~= workspace.Terrain then
			anchor.Parent = workspace.Terrain
		end
		table.insert(anchors, anchor)
	end
	local idle = voice.Entry.Idle[voice.Variant]
	if intact and #idle < idleLimit then
		table.insert(idle, sound)
	else
		entryOf[sound] = nil
		if intact then
			sound:Destroy()
		end
	end
end

local function lookup(category: string, key: string): Entry?
	local group: { [string]: Entry } = pairsCache[category] or {}
	local absent: { [string]: boolean } = pairsMissing[category] or {}
	pairsCache[category], pairsMissing[category] = group, absent
	local cached = group[key]
	if cached or absent[key] then
		return cached
	end
	local root = SoundService:FindFirstChild("Sfx")
	local folder = root and root:FindFirstChild(category)
	local holder = folder and folder:FindFirstChild(key)
	local found: Entry? = if holder then Mix.Entry(category, holder) else nil
	if found then
		group[key] = found
	else
		absent[key] = true
	end
	return found
end

local function resolve(path: string): Entry?
	local cached = entries[path]
	if cached or missing[path] then
		return cached
	end
	local slash = string.find(path, "/", 1, true)
	local found: Entry? = if slash
		then lookup(string.sub(path, 1, slash - 1), string.sub(path, slash + 1))
		else nil
	if found then
		entries[path] = found
	else
		missing[path] = true
	end
	return found
end

local function placeOf(at: Place?): Vector3?
	if at == nil then
		return nil
	elseif typeof(at) == "Vector3" then
		return at
	elseif (at :: Instance):IsA("Attachment") then
		return (at :: Attachment).WorldPosition
	end
	return (at :: BasePart).Position
end

local function steal(entry: Entry?): boolean
	local best: Voice? = nil
	local bestLeft = math.huge
	for _, voice in voiceOf do
		if voice.Looped or (entry and voice.Entry ~= entry) then
			continue
		end
		local sound = voice.Sound
		local left = if entry
			then -voice.Started
			else (sound.TimeLength - sound.TimePosition) / math.max(sound.PlaybackSpeed, 0.05)
		if left < bestLeft then
			best, bestLeft = voice, left
		end
	end
	if best then
		finish(best)
		return true
	end
	return false
end

local function borrow(entry: Entry, variant: number): Sound
	local sound = table.remove(entry.Idle[variant])
	if sound then
		return sound
	end
	local made = entry.Variants[variant]:Clone()
	Mix.Shape(made, entry)
	entryOf[made] = entry
	made.Ended:Connect(function()
		local voice = voiceOf[made]
		if voice then
			finish(voice)
		end
	end)
	return made
end

local function anchorAt(position: Vector3): Attachment
	local anchor: Attachment? = table.remove(anchors)
	if anchor == nil then
		local made = Instance.new("Attachment")
		made.Name = "Sound"
		made.Parent = workspace.Terrain
		anchor = made
	end
	local held = anchor :: Attachment
	held.WorldPosition = position
	return held
end

local function scaled(entry: Entry): number
	return if Mix.Scaled[entry.Bus] then timeScale else 1
end

local function start(entry: Entry, at: Place?, volume: number, pitch: number, looped: boolean): Voice?
	if not alive then
		return nil
	end
	local now = os.clock()
	if not looped and now - entry.LastAt < entry.Gap then
		return nil
	end
	local position = placeOf(at)
	local camera = workspace.CurrentCamera
	if position and camera and entry.Tier and not looped then
		if (position - camera.CFrame.Position).Magnitude > entry.Tier.Max then
			return nil
		end
	end
	if entry.Count >= entry.Limit and not steal(entry) then
		return nil
	end
	if live >= maxVoices and not steal(nil) then
		return nil
	end
	local variant = Mix.Pick(entry, random)
	local template = entry.Variants[variant]
	local sound = borrow(entry, variant)
	local vary = entry.Vary
	local gain = template.Volume * volume * (1 - random:NextNumber() * 2.5 * vary)
	local speed = template.PlaybackSpeed * pitch * (1 + random:NextNumber(-vary, vary))
	sound.Looped = looped or template.Looped
	sound.Volume = gain * busVolume[entry.Bus] * master
	sound.PlaybackSpeed = speed * scaled(entry)
	local anchor: Attachment? = nil
	if typeof(at) == "Vector3" then
		anchor = anchorAt(at)
		sound.Parent = anchor
	elseif at and (at :: Instance):IsA("BasePart") then
		anchor = anchorAt((at :: BasePart).Position)
		local holder = anchor :: Attachment
		holder.Parent = at :: BasePart
		holder.Position = Vector3.zero
		sound.Parent = holder
	else
		sound.Parent = if at then at :: Instance else SoundService
	end
	local voice: Voice = {
		Sound = sound,
		Entry = entry,
		Variant = variant,
		Anchor = anchor,
		Looped = sound.Looped,
		Started = now,
		Gain = gain,
		Speed = speed,
		Head = nil,
		Priority = 0,
	}
	voiceOf[sound] = voice
	live += 1
	entry.Count += 1
	entry.LastAt = now
	sound:Play()
	return voice
end

local function sweep()
	local now = os.clock()
	for sound, voice in voiceOf do
		if voice.Looped then
			if voice.Anchor and voice.Anchor.Parent == nil then
				finish(voice)
			end
			continue
		end
		local age = now - voice.Started
		local length = sound.TimeLength / math.max(sound.PlaybackSpeed, 0.05)
		if (age > 0.3 and not sound.IsPlaying) or (length > 0 and age > length + 1) or age > 30 then
			finish(voice)
		end
	end
end

local function step(dt: number)
	sweepClock += dt
	if sweepClock >= 1 then
		sweepClock = 0
		debug.profilebegin("Sandbox Audio Sweep")
		sweep()
		debug.profileend()
	end
end

function AudioController.Find(_self: any, category: string, key: string): Instance?
	local root = SoundService:FindFirstChild("Sfx")
	local group = root and root:FindFirstChild(category)
	return group and group:FindFirstChild(key)
end

function AudioController.Play(
	_self: any,
	key: string,
	second: (string | Place)?,
	third: (Place | number)?,
	fourth: (Options | number)?
): Sound?
	local entry: Entry?, at: Place?, volume: number, pitch: number
	if type(second) == "string" then
		local options = fourth :: Options?
		entry = lookup(key, second)
		at = third :: Place?
		volume = options and options.Volume or 1
		pitch = options and options.Pitch or 1
	else
		entry = resolve(key)
		at = second :: Place?
		volume = (third :: number?) or 1
		pitch = (fourth :: number?) or 1
	end
	local voice = entry and start(entry, at, volume, pitch, false)
	return voice and voice.Sound
end

function AudioController.Loop(_self: any, key: string, at: Place?, volume: number?, pitch: number?): () -> ()
	local entry = resolve(key)
	local voice = entry and start(entry, at, volume or 1, pitch or 1, true)
	return function()
		if voice then
			finish(voice)
			voice = nil
		end
	end
end

function AudioController.Bed(_self: any, key: string, volume: number): Sound?
	local entry = resolve(key)
	local voice = entry and start(entry, nil, volume, 1, true)
	return voice and voice.Sound
end

function AudioController.SetLevel(_self: any, sound: Sound, volume: number)
	local voice = voiceOf[sound]
	if not voice then
		return
	end
	voice.Gain = voice.Entry.Variants[voice.Variant].Volume * volume
	sound.Volume = voice.Gain * busVolume[voice.Entry.Bus] * master
end

function AudioController.Drone(_self: any, key: string, at: Place, volume: number, pitch: number): Sound?
	local entry = resolve(key)
	local voice = entry and start(entry, at, volume, pitch, true)
	return voice and voice.Sound
end

function AudioController.SetPitch(_self: any, sound: Sound, pitch: number)
	local voice = voiceOf[sound]
	if not voice then
		return
	end
	voice.Speed = voice.Entry.Variants[voice.Variant].PlaybackSpeed * pitch
	sound.PlaybackSpeed = voice.Speed * scaled(voice.Entry)
end

function AudioController.Voice(
	_self: any,
	head: BasePart,
	key: string,
	priority: number,
	volume: number?
): Sound?
	local current = heads[head]
	if current and voiceOf[current.Sound] == current and current.Sound.IsPlaying then
		if priority <= current.Priority then
			return nil
		end
		finish(current)
	end
	local entry = resolve(key)
	local voice = entry and start(entry, head, volume or 1, 1, false)
	if not voice then
		return nil
	end
	voice.Head, voice.Priority = head, priority
	heads[head] = voice
	return voice.Sound
end

function AudioController.Stop(_self: any, sound: Sound)
	local voice = voiceOf[sound]
	if voice then
		finish(voice)
	end
end

function AudioController.Reach(_self: any, key: string): number?
	local entry = resolve(key)
	local tier = entry and entry.Tier
	return tier and tier.Max
end

function AudioController.SetVolume(_self: any, bus: Mix.Bus, value: number)
	if bus == "Master" then
		master = math.clamp(value, 0, 1)
	else
		busVolume[bus] = Mix.BusTrim[bus] * math.clamp(value, 0, 1)
	end
	for sound, voice in voiceOf do
		sound.Volume = voice.Gain * busVolume[voice.Entry.Bus] * master
	end
end

function AudioController.SetTimeScale(_self: any, scale: number)
	timeScale = math.clamp(scale, 0.05, 2)
	for sound, voice in voiceOf do
		sound.PlaybackSpeed = voice.Speed * scaled(voice.Entry)
	end
end

function AudioController.Preload(_self: any, categories: { string })
	task.spawn(function()
		local root = SoundService:WaitForChild("Sfx", 10)
		if not root then
			return
		end
		local list: { Instance } = {}
		for _, category in categories do
			local folder = root:FindFirstChild(category)
			if folder then
				table.insert(list, folder)
			end
		end
		ContentProvider:PreloadAsync(list)
	end)
end

function AudioController.Init(_self: any, _registry: { [string]: any }) end

function AudioController.Start(self: any)
	alive = true
	heartbeat = RunService.Heartbeat:Connect(step)
	AudioController.Preload(self, Mix.Pinned)
end

function AudioController.Destroy(_self: any)
	alive = false
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	for _, voice in voiceOf do
		finish(voice)
	end
	for sound in entryOf do
		sound:Destroy()
	end
	for _, anchor in anchors do
		anchor:Destroy()
	end
	table.clear(entryOf)
	table.clear(entries)
	table.clear(missing)
	table.clear(pairsCache)
	table.clear(pairsMissing)
	table.clear(anchors)
	table.clear(heads)
	live = 0
end

return AudioController
