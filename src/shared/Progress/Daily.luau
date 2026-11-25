--!strict

local Progress = require("../Config/Progress")

type Test = Progress.Test

local byId: { [string]: Test } = {}
local tiers: { { Test } } = { {}, {}, {} }
for _, test in Progress.Tests do
	byId[test.Id] = test
	table.insert(tiers[test.Tier], test)
end

local Daily = {
	ById = table.freeze(byId),
	Tiers = 3,
}

local function hash(a: number, b: number): number
	local h = bit32.bxor(a * 2654435761 % 4294967296, b * 40503)
	h = bit32.bxor(h, bit32.rshift(h, 15)) * 48271 % 4294967296
	return bit32.bxor(h, bit32.rshift(h, 13))
end

function Daily.Day(time: number): number
	return time // 86400
end

function Daily.Week(time: number): number
	return (time // 86400 + 3) // 7
end

function Daily.Order(day: number, tier: number): { Test }
	local list = table.clone(tiers[tier])
	local keys: { [Test]: number } = {}
	for index, test in list do
		keys[test] = hash(day * 4 + tier, index)
	end
	table.sort(list, function(a, b)
		return keys[a] < keys[b]
	end)
	return list
end

local function eligible(test: Test, owns: (key: string) -> boolean): boolean
	local tool = test.Tool
	return tool == nil or owns(tool)
end

function Daily.Roll(day: number, owns: (key: string) -> boolean): { string }
	local ids = {}
	for tier = 1, Daily.Tiers do
		local picked = ""
		for _, test in Daily.Order(day, tier) do
			if eligible(test, owns) then
				picked = test.Id
				break
			end
		end
		ids[tier] = picked
	end
	return ids
end

function Daily.Reroll(day: number, tier: number, current: string, owns: (key: string) -> boolean): string?
	local order = Daily.Order(day, tier)
	local start = 0
	for index, test in order do
		if test.Id == current then
			start = index
			break
		end
	end
	for offset = 1, #order - 1 do
		local test = order[(start + offset - 1) % #order + 1]
		if test.Id ~= current and eligible(test, owns) then
			return test.Id
		end
	end
	return nil
end

function Daily.Advance(test: Test, progress: number, value: number): number
	local mode = Progress.StuntByName[test.Stunt].Mode
	local next = if mode == "Max" then math.max(progress, value) else progress + value
	return math.min(next, test.Goal)
end

function Daily.Free(day: number): string
	local rotation = Progress.FreeRotation
	return rotation[day % #rotation + 1]
end

function Daily.Strong(day: number): string
	if day % Progress.TopEventEvery == 0 then
		return Progress.TopEvent
	end
	local strong = Progress.StrongEvents
	return strong[day % #strong + 1]
end

function Daily.HardBonus(day: number): boolean
	return day % Progress.HardBonusEvery == 0
end

function Daily.CalendarReward(claimed: number): Progress.Reward
	local calendar = Progress.Calendar
	return calendar[claimed % #calendar + 1]
end

function Daily.GiftReady(seconds: number, index: number): boolean
	local gift = Progress.Gifts[index]
	return gift ~= nil and seconds >= gift.Minutes * 60
end

return table.freeze(Daily)
