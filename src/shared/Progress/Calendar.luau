--!strict

local Progress = require("../Config/Progress")
local Ladder = require("./Ladder")

export type Owner = {
	Tool: (key: string) -> boolean,
	Title: (key: string) -> boolean,
	Skin: (key: string) -> boolean,
	Unlimited: (event: string) -> boolean,
}

local Calendar = {
	Length = #Progress.Calendar,
	Week = Progress.CalendarWeek,
}

function Calendar.Reward(claimed: number): Progress.Reward
	return Progress.Calendar[claimed % Calendar.Length + 1]
end

function Calendar.Ready(last: number, day: number): boolean
	return last < day
end

function Calendar.Streak(streak: number, last: number, day: number): number
	if last >= day then
		return streak
	end
	return if last == day - 1 then streak + 1 else 1
end

function Calendar.Running(streak: number, last: number, day: number): number
	return if last >= day - 1 then streak else 0
end

function Calendar.Bonus(streak: number): number
	return Progress.Streak.Kos * math.clamp(streak - 1, 0, Progress.Streak.Cap)
end

function Calendar.Done(days: number, last: number, day: number): number
	local done = days % Calendar.Length
	return if done == 0 and days > 0 and last >= day then Calendar.Length else done
end

function Calendar.Jackpot(index: number): boolean
	return index % Calendar.Week == 0
end

local function pick(reward: Progress.Reward, owner: Owner): string?
	if reward.NextTool then
		return Ladder.NextTool(owner.Tool)
	elseif reward.TrialBand then
		return Ladder.Strongest(reward.TrialBand, owner.Tool)
	end
	return reward.Tool
end

function Calendar.Resolve(reward: Progress.Reward, owner: Owner): Progress.Reward
	local resolved: Progress.Reward = { Kos = reward.Kos, TrialAll = reward.TrialAll }
	local wantsTool = reward.Tool ~= nil or reward.NextTool == true or reward.TrialBand ~= nil
	local key = pick(reward, owner)
	local missed = wantsTool and (key == nil or owner.Tool(key))
	if wantsTool and not missed then
		resolved.Tool, resolved.Trial = key, reward.Trial
	end
	local event = reward.Event
	if event and owner.Unlimited(event) then
		missed = true
	elseif event then
		resolved.Event, resolved.Count = event, reward.Count or 1
	end
	if reward.Title and not owner.Title(reward.Title) then
		resolved.Title = reward.Title
	end
	if reward.Skin and not owner.Skin(reward.Skin) then
		resolved.Skin = reward.Skin
	end
	if missed then
		resolved.Kos = (reward.Kos or 0) + (reward.Fallback or 0)
	end
	return resolved
end

return table.freeze(Calendar)
