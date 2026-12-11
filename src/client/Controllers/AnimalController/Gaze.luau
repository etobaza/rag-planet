--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnimalSenses = require(ReplicatedStorage.Config.AnimalSenses)
local Types = require(script.Parent.Types)

type View = Types.View

local Gaze = {}
local look = AnimalSenses.Look
local random = Random.new()

local function resolve(focus: Vector3): BasePart?
	local best: BasePart? = nil
	local gap = look.Follow
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root then
			local distance = (root.Position - focus).Magnitude
			if distance < gap then
				best, gap = root, distance
			end
		end
	end
	return best
end

function Gaze.Focus(view: View, focus: Vector3?)
	view.Extra.Focus = focus
	view.Extra.FocusPart = if focus then resolve(focus) else nil
end

local function glance(view: View, now: number): Vector3?
	local extra = view.Extra
	if now >= (extra.GlanceAt or 0) then
		extra.GlanceAt = now + random:NextNumber(look.Glance[1], look.Glance[2])
		local yaw = random:NextNumber(-1.1, 1.1)
		local reach = random:NextNumber(8, 16)
		local rise = random:NextNumber(-1.5, 2.5)
		local turned = view.Root * CFrame.Angles(0, yaw, 0)
		extra.Glance = turned.Position + turned.LookVector * reach + Vector3.new(0, rise, 0)
	end
	return extra.Glance
end

local function curious(view: View, now: number, me: BasePart?): Vector3?
	local range = look.Curious[view.Kind]
	if not me or not range then
		return nil
	end
	local position = me.Position
	if (position - view.Root.Position).Magnitude > range then
		return nil
	end
	local extra = view.Extra
	if now >= (extra.AttendAt or 0) then
		extra.AttendAt = now + random:NextNumber(look.Glance[1], look.Glance[2]) * 1.5
		extra.Attend = random:NextNumber() < look.Attend
	end
	return if extra.Attend then position + Vector3.new(0, look.Local, 0) else nil
end

function Gaze.Update(view: View, now: number, me: BasePart?)
	local extra = view.Extra
	if view.Look then
		extra.Gaze = view.Look
		return
	end
	local focus: Vector3? = extra.Focus
	if focus then
		local part: BasePart? = extra.FocusPart
		if part and part.Parent and (part.Position - focus).Magnitude < look.Lost then
			extra.Gaze = part.Position + Vector3.new(0, look.Local, 0)
		else
			extra.FocusPart = nil
			extra.Gaze = focus
		end
		return
	end
	if view.Speed > look.Fast then
		extra.Gaze = nil
		return
	end
	extra.Gaze = curious(view, now, me) or glance(view, now)
end

return Gaze
