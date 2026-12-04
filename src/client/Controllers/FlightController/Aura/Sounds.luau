--!strict

local SoundService = game:GetService("SoundService")

export type Voice = { Sound: Sound, Gain: number, Pitch: number }

local Sounds = {}
local random = Random.new()

local function variants(key: string): { Sound }
	local root = SoundService:FindFirstChild("Sfx")
	local group = root and root:FindFirstChild("Flight")
	local holder = group and group:FindFirstChild(key)
	local found: { Sound } = {}
	if holder and holder:IsA("Sound") then
		table.insert(found, holder)
	elseif holder then
		for _, child in holder:GetChildren() do
			if child:IsA("Sound") then
				table.insert(found, child)
			end
		end
	end
	return found
end

function Sounds.Make(key: string, parent: Instance, near: number, far: number, index: number?): Voice?
	local found = variants(key)
	if #found == 0 then
		return nil
	end
	local template = found[((index or 1) - 1) % #found + 1]
	local sound = template:Clone()
	sound.Name = key
	sound.Volume = 0
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = near
	sound.RollOffMaxDistance = far
	sound.Parent = parent
	return { Sound = sound, Gain = template.Volume, Pitch = template.PlaybackSpeed }
end

function Sounds.Count(key: string): number
	return #variants(key)
end

function Sounds.Mix(voice: Voice?, volume: number, pitch: number)
	if not voice then
		return
	end
	local sound = voice.Sound
	if volume < 0.004 then
		if sound.IsPlaying then
			sound:Stop()
		end
		return
	end
	if not sound.IsPlaying then
		sound.TimePosition = random:NextNumber() * math.max(sound.TimeLength - 0.5, 0)
		sound:Play()
	end
	sound.Volume = voice.Gain * volume
	sound.PlaybackSpeed = voice.Pitch * pitch
end

function Sounds.Fire(voice: Voice?, volume: number, pitch: number)
	if not voice then
		return
	end
	local sound = voice.Sound
	sound.Volume = voice.Gain * volume
	sound.PlaybackSpeed = voice.Pitch * pitch * (1 + random:NextNumber(-0.05, 0.05))
	sound.TimePosition = 0
	sound:Play()
end

return table.freeze(Sounds)
