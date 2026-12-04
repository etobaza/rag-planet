--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Traffic)
local Fleet = require(ReplicatedStorage.Traffic.Fleet)
local Rigs = require(script.Parent.Rigs)
local Show = require(script.Parent.Show)

type Voice = {
	View: Show.View,
	Rig: Rigs.Rig,
	Sound: Sound,
	Tune: Config.Voice,
	Detune: number,
	Fade: number,
	Load: number,
	Level: number,
	Pitch: number,
	Leaving: boolean,
}
export type State = {
	Audio: any,
	Voices: { Voice },
	Held: { [Show.View]: Voice },
	Near: { [Show.View]: boolean },
}

local Voices = {}
local kinds = Config.Kinds
local settings = Config.Voices

function Voices.New(audio: any): State
	return { Audio = audio, Voices = {}, Held = {}, Near = {} }
end

local function drop(state: State, index: number)
	local list = state.Voices
	local voice = list[index]
	state.Audio:Stop(voice.Sound)
	state.Held[voice.View] = nil
	list[index] = list[#list]
	list[#list] = nil
end

local function grant(state: State, view: Show.View, held: Rigs.Rig)
	local agent = view.Agent
	local tune = kinds[agent.Kind].Voice
	local sound = state.Audio:Drone(tune.Key, held.Shell, 0, tune.Low)
	if not sound then
		return
	end
	local voice: Voice = {
		View = view,
		Rig = held,
		Sound = sound,
		Tune = tune,
		Detune = 0.94 + (agent.Id % 7) * 0.02,
		Fade = 0,
		Load = 0,
		Level = 0,
		Pitch = 0,
		Leaving = false,
	}
	table.insert(state.Voices, voice)
	state.Held[view] = voice
end

function Voices.Assign(state: State, show: Show.State, cap: number)
	local wanted, near, list = show.Wanted, state.Near, state.Voices
	table.clear(near)
	for index = 1, math.min(#wanted, cap + settings.Keep) do
		local view = wanted[index]
		if view.Rig and not view.Empty and view.Agent.Mood < Fleet.Wreck then
			near[view] = true
		end
	end
	for index = #list, 1, -1 do
		local voice = list[index]
		if voice.View.Rig ~= voice.Rig then
			drop(state, index)
		else
			voice.Leaving = not near[voice.View]
		end
	end
	for index = 1, math.min(#wanted, cap) do
		if #list >= cap then
			break
		end
		local view = wanted[index]
		local held = view.Rig
		if held and near[view] and not state.Held[view] then
			grant(state, view, held)
		end
	end
end

function Voices.Step(state: State, span: number, eye: Vector3, reach: number)
	local list, audio = state.Voices, state.Audio
	local fade = span / settings.Fade
	for index = #list, 1, -1 do
		local voice = list[index]
		local view, tune = voice.View, voice.Tune
		local agent = view.Agent
		local goal = 0
		if not voice.Leaving then
			local gap = (view.Frame.Position - eye).Magnitude
			goal = math.clamp((reach - gap) / (reach * settings.Edge), 0, 1)
		end
		voice.Fade += math.clamp(goal - voice.Fade, -fade, fade)
		if voice.Leaving and voice.Fade <= 0 then
			drop(state, index)
			continue
		end
		local share = math.clamp(agent.V / tune.Cruise, 0, settings.Over)
		local push = math.clamp(agent.A / settings.Push, 0, 1)
		voice.Load += (push - voice.Load) * math.min(1, span * 4)
		local level = (tune.Idle + (tune.Loud - tune.Idle) * math.min(share, 1))
			* (1 + settings.Rev * voice.Load)
			* voice.Fade
		local pitch = (tune.Low + (tune.High - tune.Low) * share)
			* (1 + settings.Lift * voice.Load)
			* voice.Detune
		if math.abs(level - voice.Level) > 0.01 then
			voice.Level = level
			audio:SetLevel(voice.Sound, level)
		end
		if math.abs(pitch - voice.Pitch) > 0.004 then
			voice.Pitch = pitch
			audio:SetPitch(voice.Sound, pitch)
		end
	end
end

function Voices.Clear(state: State)
	for index = #state.Voices, 1, -1 do
		drop(state, index)
	end
	table.clear(state.Near)
end

return Voices
