--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ambience = require(ReplicatedStorage.Config.Ambience)
local Soundscape = require(ReplicatedStorage.World.Soundscape)

export type Bed = {
	Key: string,
	Path: string,
	Order: number,
	Goal: number,
	Score: number,
	Level: number,
	Applied: number,
	RetryAt: number,
	Sound: Sound?,
}
export type State = { List: { Bed }, Random: Random }

local Beds = {}

function Beds.Create(): State
	local list: { Bed } = {}
	for order, key in Ambience.Beds do
		list[order] = {
			Key = key,
			Path = `{Ambience.Category}/{key}`,
			Order = order,
			Goal = 0,
			Score = 0,
			Level = 0,
			Applied = 0,
			RetryAt = 0,
			Sound = nil,
		}
	end
	return { List = list, Random = Random.new() }
end

function Beds.Ease(level: number, goal: number, dt: number, seconds: number): number
	local step = dt / seconds * math.clamp(level * 3, Ambience.Soft, 1)
	if level < goal then
		return math.min(goal, level + step)
	end
	return math.max(goal, level - step)
end

local function ahead(list: { Bed }, bed: Bed): number
	local count = 0
	for _, other in list do
		if other.Score > bed.Score or (other.Score == bed.Score and other.Order < bed.Order) then
			count += 1
		end
	end
	return count
end

local function voice(state: State, audio: any, bed: Bed, now: number)
	local sound = bed.Sound
	if sound and bed.Level < Ambience.Audible then
		audio:Stop(sound)
		bed.Sound, bed.Applied = nil, 0
	elseif sound and math.abs(bed.Level - bed.Applied) > 0.004 then
		audio:SetLevel(sound, bed.Level)
		bed.Applied = bed.Level
	elseif not sound and bed.Level >= Ambience.Audible then
		local made: Sound? = audio:Bed(bed.Path, bed.Level)
		if made then
			made.TimePosition = state.Random:NextNumber() * made.TimeLength
			bed.Sound, bed.Applied = made, bed.Level
		else
			bed.RetryAt, bed.Level = now + Ambience.Retry, 0
		end
	end
end

function Beds.Step(state: State, audio: any, goals: Soundscape.Levels, dt: number, now: number, cap: number)
	local list = state.List
	for _, bed in list do
		local goal = goals[bed.Key]
		bed.Goal = goal
		bed.Score = if goal < Ambience.Audible or now < bed.RetryAt
			then 0
			elseif bed.Sound then goal * Ambience.Hold
			else goal
	end
	for _, bed in list do
		local kept = bed.Score > 0 and ahead(list, bed) < cap
		bed.Level = Beds.Ease(bed.Level, if kept then bed.Goal else 0, dt, Ambience.Ease)
		voice(state, audio, bed, now)
	end
end

function Beds.Clear(state: State, audio: any)
	for _, bed in state.List do
		if bed.Sound and audio then
			audio:Stop(bed.Sound)
		end
		bed.Sound, bed.Level, bed.Applied, bed.RetryAt = nil, 0, 0, 0
	end
end

return Beds
