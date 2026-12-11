--!strict

local Expression = require(script.Parent.Parent.Expression)
local Gait = require(script.Parent.Parent.Gait)
local Types = require(script.Parent.Parent.Types)

type View = Types.View

local Water = {}
local angles = CFrame.Angles

local function wave(view: View, dt: number, frequency: number): number
	local extra = view.Extra
	local w = (extra.Wave or 0) + dt * frequency * math.pi * 2
	extra.Wave = w
	return w
end

function Water.Shark(view: View, dt: number, _now: number)
	local t = view.Elapsed
	local state = view.State
	local speed = view.Speed
	local w = wave(view, dt, 0.55 + math.min(speed, 40) / 40 * 1.8)
	local climb = math.clamp(math.atan2(view.Climb, math.max(speed, 5)), -0.55, 0.55)
	local jaw = 0
	local thrash = 0
	local nose = 0
	if state == "Hunt" then
		jaw = 0.35
	elseif state == "Bite" then
		thrash = math.sin(t * 10) * 0.35
		local meal = view.Spec.Meal
		jaw = if meal then 1 - Gait.Pulse(t + meal.Every * 0.5, meal.Every, 0.45) else 0.4
		jaw = math.clamp(jaw, 0.15, 1)
	elseif state == "Ram" then
		nose = Gait.Window(t, 0, 1) * 0.45
		jaw = math.max(0, 1 - t * 2.5)
	elseif state == "Snap" then
		jaw = Gait.Window(t, 0, 0.5)
	elseif state == "Surface" then
		nose, jaw = 0.15, 0.2
	elseif state == "Thrash" then
		thrash, jaw = math.sin(t * 11) * 0.4, 0.6
	elseif state == "Dive" then
		nose = -0.4
	end
	Gait.Ease(view, "Pitch", climb + nose, 4, dt)
	Gait.Ease(view, "Jaw", jaw, 14, dt)
	Gait.Ease(view, "Thrash", thrash, 12, dt)
	local amplitude = 0.7 + math.min(speed, 40) / 40 * 0.6
	local pitch = Gait.Get(view, "Pitch")
	local thrashing = Gait.Get(view, "Thrash")
	view.Body = Gait.Pivot(view, angles(pitch, math.sin(w) * 0.05 * amplitude + thrashing, thrashing * 0.4))
	view.Lift = 0
	local yaw, lookPitch = Gait.Look(view, "Head", 0.45, 0.35)
	Gait.Set(view, "Head", angles(lookPitch * 0.5, -math.sin(w - 0.4) * 0.1 * amplitude + yaw * 0.6, 0))
	Gait.Set(view, "Jaw", angles(-Gait.Get(view, "Jaw") * 0.55, 0, 0))
	Gait.Set(view, "Tail", angles(0, math.sin(w + 0.6) * 0.24 * amplitude - thrashing, 0))
	Gait.Set(view, "Fin", angles(0, math.sin(w + 1.3) * 0.42 * amplitude, 0))
end

function Water.Croc(view: View, dt: number, _now: number)
	local t = view.Elapsed
	local state = view.State
	local speed = view.Speed
	local w = wave(view, dt, 1 / 6 + math.min(speed, 34) / 34 * 1.3)
	local jaw, roll, pitch, yank = 0, 0, 0, 0
	local swimming = speed > 1.2
	if state == "Bask" then
		jaw = 0.55
	elseif state == "Hunt" then
		jaw = 0.15
	elseif state == "Lunge" then
		jaw, pitch = if t < 0.32 then 1 else 0, 0.18
	elseif state == "Tug" or state == "Assist" then
		yank = math.sin(t * 7) * 0.45
		jaw = 0.1
	elseif state == "PullDown" then
		pitch = -0.4
	elseif state == "Roll" then
		roll = t * 9
	elseif state == "Meal" then
		local meal = view.Spec.Meal
		jaw = if meal then 0.15 + Gait.Pulse(t + meal.Every * 0.5, meal.Every, 0.5) * 0.7 else 0.3
	elseif state == "Snap" then
		jaw = Gait.Window(t, 0, 0.6)
	elseif state == "Surface" then
		jaw = 0.2
	elseif state == "Thrash" then
		jaw, yank, roll = 0.6, math.sin(t * 9) * 0.4, math.sin(t * 7) * 0.5
	elseif state == "Dive" then
		pitch = -0.35
	end
	local overlay, weight = Expression.Active(view, os.clock())
	if overlay == "Growl" then
		jaw = math.max(jaw, 0.5 * weight)
	end
	Gait.Ease(view, "Jaw", jaw, 16, dt)
	Gait.Ease(view, "Pitch", pitch, 5, dt)
	Gait.Ease(view, "Tuck", if swimming then 1 else 0, 3, dt)
	local tuck = Gait.Get(view, "Tuck")
	local amplitude = 0.6 + math.min(speed, 34) / 34 * 0.9
	view.Body =
		Gait.Pivot(view, angles(Gait.Get(view, "Pitch"), math.sin(w) * 0.05 * amplitude + yank * 0.3, roll))
	view.Lift = 0
	local yaw = Gait.Look(view, "Head", 0.5, 0.2)
	Gait.Set(view, "Head", angles(0, -math.sin(w - 0.5) * 0.08 * amplitude + yaw * 0.5 + yank, 0))
	Gait.Set(view, "Jaw", angles(-Gait.Get(view, "Jaw") * 0.75, 0, 0))
	Gait.Set(view, "Tail1", angles(0, math.sin(w + 0.8) * 0.22 * amplitude, 0))
	Gait.Set(view, "Tail2", angles(0, math.sin(w + 1.6) * 0.36 * amplitude, 0))
	local paddle = math.sin(w * 3) * 0.35 * (1 - tuck)
	Gait.Set(view, "LegFL", angles(0, tuck * 1.1 + paddle, -tuck * 0.2))
	Gait.Set(view, "LegFR", angles(0, -tuck * 1.1 - paddle, tuck * 0.2))
	Gait.Set(view, "LegBL", angles(0, tuck * 1.2 - paddle, -tuck * 0.2))
	Gait.Set(view, "LegBR", angles(0, -tuck * 1.2 + paddle, tuck * 0.2))
end

return Water
