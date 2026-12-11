--!strict

local Expression = require(script.Parent.Parent.Expression)
local Gait = require(script.Parent.Parent.Gait)
local Types = require(script.Parent.Parent.Types)

type View = Types.View

local Rex = {}
local angles = CFrame.Angles

function Rex.Pose(view: View, dt: number, _now: number)
	local t = view.Elapsed
	local state = view.State
	local nod, jaw, low, lean, shake = 0, 0, 0, 0, 0
	if state == "Spot" then
		nod, low = 0.12, 0.1
	elseif state == "Creep" then
		nod, low = -0.12, if view.Speed < 15 then 0.35 else 0.1
	elseif state == "Roar" then
		nod, jaw, lean = 0.5, 1, 0.12
		shake = math.sin(t * 9) * 0.06
	elseif state == "Bite" then
		if t < 0.47 then
			nod, jaw, lean = -0.4, 1, 0.18
		elseif t < 1.2 then
			nod, jaw, lean = -0.3, 0.08, 0.12
		else
			nod, jaw = 0.65, 0.08
		end
	elseif state == "Meal" then
		local meal = view.Spec.Meal
		nod = 0.6 + math.sin(t * 3) * 0.08
		jaw = if meal then 0.1 + Gait.Pulse(t + meal.Every * 0.5, meal.Every, 0.5) * 0.6 else 0.3
	elseif state == "Shake" then
		nod = if t < 0.47 then -0.35 else 0.4
		jaw = if t < 0.47 then 1 else 0.05
		shake = if t > 0.6 and t < 2.7 then math.sin(t * 17) * 0.55 else 0
		if t > 2.6 then
			nod = 0.4 + Gait.Window(t, 2.6, 3) * 0.6
		end
	elseif state == "Snap" then
		nod, jaw = Gait.Window(t, 0, 0.8) * 0.5 - 0.2, Gait.Window(t, 0, 0.5)
	elseif state == "Idle" or state == "Rest" then
		nod = math.sin(t * 0.9) * 0.08
	elseif state == "Alert" then
		nod, lean = 0.2, -0.05
	elseif state == "Stalk" then
		nod, low = -0.15, 0.3
	end
	local overlay, weight = Expression.Active(view, os.clock())
	if overlay == "Growl" then
		jaw = math.max(jaw, 0.45 * weight)
	end
	Gait.Ease(view, "Nod", nod, 7, dt)
	Gait.Ease(view, "Jaw", jaw, 16, dt)
	Gait.Ease(view, "Low", low, 4, dt)
	Gait.Ease(view, "Lean", lean, 6, dt)
	Gait.Ease(view, "Shake", shake, 20, dt)
	local speed = view.Speed
	local phase = Gait.Advance(view, dt, 7)
	local moving = math.clamp(speed / 6, 0, 1)
	local run = math.clamp((speed - 12) / 14, 0, 1)
	local swing = (0.4 + run * 0.2) * moving
	local hip = view.Rig.Joints[1].Y
	local bob = math.abs(math.cos(phase)) * 0.08 * hip * moving
	local sway = math.sin(phase) * 0.05 * moving
	local idle = math.sin(os.clock() * 1.3) * 0.03
	view.Body = Gait.Pivot(
		view,
		angles(Gait.Get(view, "Lean") * -1 + math.sin(phase * 2) * 0.03 * moving, sway, sway * 0.6)
	)
	view.Lift = bob - Gait.Get(view, "Low") * hip * 0.18
	local leftLift = Gait.Lift(phase, math.pi / 2)
	local rightLift = Gait.Lift(phase, math.pi * 1.5)
	Gait.Set(view, "ThighL", angles(Gait.Swing(phase, 0, swing) + Gait.Get(view, "Low") * 0.4, 0, 0))
	Gait.Set(view, "ThighR", angles(Gait.Swing(phase, math.pi, swing) + Gait.Get(view, "Low") * 0.4, 0, 0))
	Gait.Set(view, "ShinL", angles(-leftLift * 0.75 * moving - Gait.Get(view, "Low") * 0.5, 0, 0))
	Gait.Set(view, "ShinR", angles(-rightLift * 0.75 * moving - Gait.Get(view, "Low") * 0.5, 0, 0))
	local yaw, pitch = Gait.Look(view, "Head", 0.7, 0.45)
	local shaking = Gait.Get(view, "Shake")
	Gait.Set(view, "Head", angles(Gait.Get(view, "Nod") + pitch * 0.6, yaw + shaking, shaking * 0.6))
	Gait.Set(view, "Jaw", angles(-Gait.Get(view, "Jaw") * 0.7, 0, 0))
	local tail = -sway * 2.2 + idle - shaking * 0.4
	Gait.Set(view, "Tail1", angles(0.02, tail, 0))
	Gait.Set(view, "Tail2", angles(0.04, tail * 1.5 + math.sin(os.clock() * 1.1) * 0.05, 0))
end

return Rex
