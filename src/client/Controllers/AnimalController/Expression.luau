--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalSenses = require(ReplicatedStorage.Config.AnimalSenses)
local Types = require(script.Parent.Types)

type View = Types.View

local Expression = {}
local jolt = AnimalSenses.Jolt
local overlayLength = 0.9

function Expression.Level(view: View, now: number): number
	local extra = view.Extra
	local at: number? = extra.JoltAt
	if not at then
		return 0
	end
	local t = now - at
	local amount: number = extra.JoltAmount or 0
	if t < jolt.Rise then
		return amount * t / jolt.Rise
	end
	local level = amount * math.exp(-(t - jolt.Rise) * jolt.Fall)
	if level < 0.01 then
		extra.JoltAt = nil
		return 0
	end
	return level
end

function Expression.Kick(view: View, amount: number, now: number)
	local extra = view.Extra
	if now - (extra.JoltAt or -math.huge) < jolt.Gap or amount <= Expression.Level(view, now) then
		return
	end
	extra.JoltAt, extra.JoltAmount = now, math.min(1, amount)
end

function Expression.Overlay(view: View, name: string, now: number)
	view.Extra.React, view.Extra.ReactAt = name, now
	if name == "Flinch" then
		Expression.Kick(view, 1, now)
	end
end

function Expression.Active(view: View, now: number): (string?, number)
	local name: string? = view.Extra.React
	local at: number = view.Extra.ReactAt or 0
	local t = now - at
	if not name or t > overlayLength then
		return nil, 0
	end
	return name, math.sin(t / overlayLength * math.pi)
end

function Expression.Breath(view: View, dt: number, rate: number): number
	local extra = view.Extra
	local mood: string? = extra.Mood
	local scale = if mood then AnimalSenses.Breath[mood] or 1 else 1
	local phase = ((extra.Breath or 0) + dt * rate * scale) % (math.pi * 2)
	extra.Breath = phase
	return math.sin(phase)
end

function Expression.Apply(view: View, now: number)
	local level = Expression.Level(view, now)
	if level <= 0 then
		return
	end
	local joint = view.Rig.Joints[1]
	view.Lift -= level * 0.16 * math.max(joint.Y, 0.5)
	view.Body = view.Body * CFrame.new(joint) * CFrame.Angles(-level * 0.07, 0, 0) * CFrame.new(-joint)
end

return Expression
