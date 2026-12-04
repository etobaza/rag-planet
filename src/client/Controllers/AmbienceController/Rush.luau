--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ambience = require(ReplicatedStorage.Config.Ambience)

type Voice = { Layer: Ambience.Layer, Level: number, Applied: number, Pitch: number, Sound: Sound? }
export type State = { Voices: { Voice }, Random: Random }

local Rush = {}
local settings = Ambience.Rush

local function ramp(from: number, to: number, value: number): number
	return math.clamp((value - from) / (to - from), 0, 1)
end

function Rush.Create(): State
	local voices: { Voice } = {}
	for index, layer in settings.Layers do
		voices[index] = { Layer = layer, Level = 0, Applied = 0, Pitch = 0, Sound = nil }
	end
	return { Voices = voices, Random = Random.new() }
end

local function release(voice: Voice, audio: any)
	local sound = voice.Sound
	if sound then
		audio:Stop(sound)
	end
	voice.Sound, voice.Applied, voice.Pitch = nil, 0, 0
end

local function apply(state: State, voice: Voice, audio: any, pitch: number)
	local sound = voice.Sound
	if voice.Level < Ambience.Audible then
		release(voice, audio)
		return
	end
	if not sound then
		local made: Sound? = audio:Bed(voice.Layer.Key, voice.Level)
		if not made then
			voice.Level = 0
			return
		end
		made.TimePosition = state.Random:NextNumber() * made.TimeLength
		voice.Sound, voice.Applied, sound = made, voice.Level, made
	elseif math.abs(voice.Level - voice.Applied) > 0.01 then
		audio:SetLevel(sound, voice.Level)
		voice.Applied = voice.Level
	end
	if math.abs(pitch - voice.Pitch) > 0.005 then
		audio:SetPitch(sound, pitch)
		voice.Pitch = pitch
	end
end

function Rush.Step(state: State, audio: any, speed: number, altitude: number, dt: number): boolean
	local thin = math.exp(-math.max(altitude, 0) / settings.Thin)
	local busy = false
	for _, voice in state.Voices do
		local layer = voice.Layer
		local goal = ramp(layer.From, layer.Full, speed) * (layer.Floor + (1 - layer.Floor) * thin)
		local rate = (if goal > voice.Level then settings.Rise else settings.Fall) * dt
		voice.Level = math.clamp(goal, voice.Level - rate, voice.Level + rate)
		apply(
			state,
			voice,
			audio,
			layer.Low + (layer.High - layer.Low) * ramp(layer.PitchFrom, layer.PitchTo, speed)
		)
		busy = busy or goal > 0 or voice.Level > 0
	end
	return busy
end

function Rush.Clear(state: State, audio: any)
	for _, voice in state.Voices do
		voice.Level = 0
		release(voice, audio)
	end
end

return Rush
