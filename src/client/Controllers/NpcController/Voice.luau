--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcLook = require(ReplicatedStorage.Config.NpcLook)
local Moods = require(script.Parent.Moods)
local Types = require(script.Parent.Types)

type Npc = Types.Npc
type Audio = {
	Find: (self: Audio, category: string, key: string) -> Instance?,
	Play: (
		self: Audio,
		category: string,
		key: string,
		at: BasePart?,
		options: { Volume: number?, Pitch: number? }?
	) -> Sound?,
	Stop: (self: Audio, sound: Sound) -> (),
}
type Route = { Category: string, Key: string }

local Voice = {}
local random = Random.new()
local audio: Audio? = nil
local routes: { [string]: { [string]: Route | false } } = {}
local retryAt: { [string]: number } = {}
local sets = { "Male", "Female", "Zombie" }
local voices = {
	"Hurt",
	"Gag",
	"Panic",
	"Scared",
	"Cry",
	"Groan",
	"Hiss",
	"Effort",
	"Surprise",
	"Cough",
	"Laugh",
	"Chew",
}
local candidates: { [string]: { [string]: { Route } } } = {}

for _, set in sets do
	candidates[set] = {}
	routes[set] = {}
	for _, mood in voices do
		candidates[set][mood] = {
			{ Category = "Voice", Key = set .. mood },
			{ Category = "Voice", Key = mood },
			{ Category = "Body", Key = "Voice" .. set .. mood },
			{ Category = "Body", Key = "Voice" .. mood },
		}
	end
end

function Voice.Bind(controller: Audio?)
	audio = controller
end

function Voice.Blank(): Types.Voice
	return { Sound = nil, Mood = nil, At = 0, NextAmbient = 0 }
end

local function setOf(npc: Npc): string
	return if npc.Status.Zombie then "Zombie" elseif npc.Female then "Female" else "Male"
end

local function route(set: string, mood: string, now: number): Route?
	local known = routes[set][mood]
	if type(known) == "table" then
		return known
	end
	local key = set .. mood
	if known == false and now < (retryAt[key] or 0) then
		return nil
	end
	local controller = audio
	if not controller then
		return nil
	end
	local options = candidates[set][mood]
	if not options then
		return nil
	end
	for _, option in options do
		if controller:Find(option.Category, option.Key) then
			routes[set][mood] = option
			return option
		end
	end
	if set ~= "Male" then
		local fallback = route("Male", mood, now)
		if fallback then
			routes[set][mood] = fallback
			return fallback
		end
	end
	routes[set][mood] = false
	retryAt[key] = now + 10
	return nil
end

local function pitch(npc: Npc): number
	local range = NpcLook.PitchRange
	return Moods.Pitch(npc.Scale, range[1], range[2]) * (1 + random:NextNumber(-1, 1) * NpcLook.PitchJitter)
end

local function emit(npc: Npc, mood: string, now: number): boolean
	local controller = audio
	local head = npc.Head
	local path = route(setOf(npc), mood, now)
	if not controller or not head or not path then
		return false
	end
	local sound = controller:Play(path.Category, path.Key, head, { Pitch = pitch(npc) })
	if not sound then
		return false
	end
	local state = npc.Voice
	state.Sound, state.Mood, state.At = sound, mood, now
	return true
end

local function playing(state: Types.Voice): boolean
	local sound = state.Sound
	return sound ~= nil and sound.IsPlaying and sound.Parent ~= nil
end

function Voice.Say(npc: Npc, mood: string, now: number): boolean
	local state = npc.Voice
	if npc.Distance > NpcLook.FullDistance * 1.5 then
		return false
	end
	if not Moods.Cuts(state.Mood, playing(state), mood) then
		return false
	end
	local sound = state.Sound
	if sound and audio and playing(state) then
		audio:Stop(sound)
	end
	return emit(npc, mood, now)
end

function Voice.Ambient(npc: Npc, now: number)
	local state = npc.Voice
	if now < state.NextAmbient or playing(state) then
		return
	end
	state.NextAmbient = now + random:NextNumber(NpcLook.AmbientSeconds[1], NpcLook.AmbientSeconds[2])
	local status = npc.Status
	local mood = if status.Burning
		then "Panic"
		elseif status.Zombie then (if random:NextNumber() < 0.5 then "Groan" else "Hiss")
		elseif status.Poison > 0 or status.Scald > 0 then (if random:NextNumber() < 0.6
			then "Cough"
			else "Gag")
		elseif npc.Blood < 56 then "Groan"
		elseif npc.Limbs:find("[bx]") then "Groan"
		else nil
	if mood then
		Voice.Say(npc, mood, now)
	end
end

function Voice.Reset()
	for _, set in sets do
		table.clear(routes[set])
	end
	table.clear(retryAt)
end

return Voice
