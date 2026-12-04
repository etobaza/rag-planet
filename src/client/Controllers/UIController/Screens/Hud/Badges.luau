--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Progress = require(ReplicatedStorage.Config.Progress)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Types = require(script.Parent.Parent.Parent.Types)

local goals: { [string]: number } = {}
for _, test in Progress.Tests do
	goals[test.Id] = test.Goal
end

local function Badges(context: Types.Context): { [string]: () -> string? }
	local warmedUp = Vide.source(false)
	local timer = task.delay(60, function()
		warmedUp(true)
	end)
	Vide.cleanup(function()
		task.cancel(timer)
	end)
	local shopSeen = Vide.source(false)
	Vide.effect(function()
		if context.Modal() == "Shop" then
			shopSeen(true)
		end
	end)
	local gifts = context.Data({ "Gifts" })
	local events = context.Data({ "Events" })
	local daily = context.Data({ "Daily" })
	local calendar = context.Data({ "Calendar" })
	return {
		Shop = function()
			return if warmedUp() and not shopSeen() then "!" else nil
		end,
		Progress = function()
			local ready = 0
			local giftData = gifts()
			if type(giftData) == "table" then
				for index in Progress.Gifts do
					if
						Daily.GiftReady(giftData.Seconds or 0, index) and not (giftData.Claimed or {})[index]
					then
						ready += 1
					end
				end
			end
			local dailyData = daily()
			if type(dailyData) == "table" then
				for index, test in dailyData.Ids or {} do
					local goal = goals[test] or 0
					if
						goal > 0
						and (dailyData.Progress or {})[index] == goal
						and not (dailyData.Claimed or {})[index]
					then
						ready += 1
					end
				end
			end
			local calendarData = calendar()
			if type(calendarData) == "table" and calendarData.Last ~= Daily.Day(os.time()) then
				ready += 1
			end
			return if ready > 0 then tostring(ready) else nil
		end,
		Events = function()
			local data = events()
			if not warmedUp() or type(data) ~= "table" then
				return nil
			end
			local total = data.Any or 0
			for _, charges in data.Charges or {} do
				total += charges
			end
			if data.FreeDay ~= Daily.Day(os.time()) then
				total += 1
			end
			return if total <= 0 then nil elseif total > 99 then "99+" else tostring(total)
		end,
	}
end

return Badges
