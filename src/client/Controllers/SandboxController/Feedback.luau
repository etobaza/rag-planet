--!strict

local HapticService = game:GetService("HapticService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Camera = require(script.Parent.Camera)
local Feel = require(script.Parent.Feel)
local Types = require(script.Parent.Types)

type Tier = "Light" | "Medium" | "Heavy" | "KO"
export type Marker = { Stamp: number, Decisive: boolean }
export type State = {
	Camera: Camera.State,
	Wake: () -> (),
	Marker: Vide.Source<Marker>,
	Bucket: Feel.Bucket,
	Wave: { number },
	WaveAt: number,
	WaveLength: number,
	LastPulse: number,
	LastKo: number,
	Rapid: number,
	Motor: boolean,
	Muted: boolean,
	Paused: { [AnimationTrack]: number },
	Animator: Animator?,
	ResumeAt: number,
}

local Feedback = {}

local waves: { [Tier]: { number } } = {
	Light = { 0.3, 0, 0.045 },
	Medium = { 0.55, 0.4, 0.09 },
	Heavy = { 0.85, 0.55, 0.14 },
	KO = { 1, 0.7, 0.23 },
}

function Feedback.New(camera: Camera.State, wake: () -> ()): State
	local supported = HapticService:IsVibrationSupported(Enum.UserInputType.Gamepad1)
		and HapticService:IsMotorSupported(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large)
	return {
		Camera = camera,
		Wake = wake,
		Marker = Vide.source({ Stamp = 0, Decisive = false }),
		Bucket = Feel.Bucket(8, 3, os.clock()),
		Wave = { 0, 0, 0 },
		WaveAt = 0,
		WaveLength = 0,
		LastPulse = 0,
		LastKo = 0,
		Rapid = 0,
		Motor = supported,
		Muted = false,
		Paused = {},
		Animator = nil,
		ResumeAt = 0,
	}
end

local function allowed(state: State, tier: Tier, now: number): boolean
	if state.Muted or not state.Motor then
		return false
	end
	if tier == "KO" then
		if now - state.LastKo < 0.12 then
			return false
		end
		state.LastKo = now
	else
		state.Rapid = if now - state.LastPulse < 0.3 then state.Rapid + 1 else 0
		if now - state.LastPulse < 0.1 or (state.Rapid > 0 and state.Rapid % 3 ~= 0) then
			return false
		end
	end
	return Feel.Take(state.Bucket, now)
end

function Feedback.Haptic(state: State, tier: Tier)
	local now = os.clock()
	if not allowed(state, tier, now) then
		return
	end
	state.LastPulse = now
	state.Wave = waves[tier]
	state.WaveAt = now
	state.WaveLength = state.Wave[3]
	state.Wake()
end

function Feedback.Stop(state: State, seconds: number)
	local now = os.clock()
	local hold = math.clamp(seconds, 0, 0.15)
	state.Camera.StopUntil = math.max(state.Camera.StopUntil, now + hold)
	state.ResumeAt = math.max(state.ResumeAt, now + hold)
	local animator = state.Animator
	if animator and next(state.Paused) == nil then
		for _, track in animator:GetPlayingAnimationTracks() do
			state.Paused[track] = track.Speed
			track:AdjustSpeed(0)
		end
	end
	state.Wake()
end

local function resume(state: State)
	for track, speed in state.Paused do
		track:AdjustSpeed(speed)
	end
	table.clear(state.Paused)
end

function Feedback.Step(state: State, now: number)
	if next(state.Paused) ~= nil and now >= state.ResumeAt then
		resume(state)
	end
	if state.WaveLength <= 0 then
		return
	end
	local t = (now - state.WaveAt) / state.WaveLength
	local wave = state.Wave
	local value = if t >= 1
		then 0
		elseif t < 0.5 then wave[1] + (wave[2] - wave[1]) * t * 2
		else wave[2] * (2 - t * 2)
	HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, value)
	HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, value * 0.6)
	if t >= 1 then
		state.WaveLength = 0
	end
end

function Feedback.Active(state: State): boolean
	return state.WaveLength > 0 or next(state.Paused) ~= nil
end

function Feedback.Clear(state: State)
	resume(state)
	if state.Motor and state.WaveLength > 0 then
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
	end
	state.WaveLength = 0
end

function Feedback.Build(state: State): Types.Feedback
	return {
		Kick = function(weight: number)
			Camera.Kick(state.Camera, weight)
			state.Wake()
		end,
		Shake = function(trauma: number)
			Camera.Shake(state.Camera, trauma)
			state.Wake()
		end,
		Punch = function(degrees: number)
			Camera.Punch(state.Camera, degrees)
			state.Wake()
		end,
		Stop = function(seconds: number)
			Feedback.Stop(state, seconds)
		end,
		Marker = function(decisive: boolean)
			local previous = state.Marker()
			state.Marker({ Stamp = previous.Stamp + 1, Decisive = decisive })
		end,
		Haptic = function(tier: Tier)
			Feedback.Haptic(state, tier)
		end,
	}
end

return Feedback
