--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Progress = require(ReplicatedStorage.Config.Progress)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Crosshair = require(script.Crosshair)
local Hotbar = require(script.Hotbar)
local Legend = require(script.Legend)
local Menu = require(script.Menu)
local Pill = require(script.Pill)
local State = require(script.State)
local Status = require(script.Status)
local Touch = require(script.Touch)

local create = Vide.create

local goals: { [string]: number } = {}
for _, test in Progress.Tests do
	goals[test.Id] = test.Goal
end

local function badges(context: Types.Context): { [string]: () -> string? }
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

local Hud: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local state = State.New(context)
		local marks = badges(context)
		Vide.effect(function()
			local tool = state.Tool()
			if not (tool and tool.Key == "Talk" and state.Walking()) then
				task.defer(function()
					state.Ui:Close("Talk")
				end)
			end
		end)
		local function touch(): boolean
			return state.Device() == "Touch"
		end
		local corner: { any } = {
			create("UIScale")({ Scale = context.Scale }),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Pill.Render(state, 1),
		}
		for _, tile in Menu.Corner(state, marks) do
			table.insert(corner, tile)
		end
		return create("Frame")({
			Name = "Hud",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return not state.Clean()
			end,
			[1] = {
				create("Frame")({
					Name = "Left",
					AnchorPoint = function()
						return if touch() then Vector2.new(0, 0) else Vector2.new(0, 1)
					end,
					Position = function()
						return if touch()
							then UDim2.fromOffset(Theme.Spacing.Medium, Theme.Spacing.Small)
							else UDim2.new(0, Theme.Spacing.Medium, 1, -Theme.Spacing.Medium)
					end,
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							Padding = UDim.new(0, Theme.Spacing.Medium),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Touch.Row(state, 1),
						Menu.Grid(state, marks, 2),
						Legend.Render(state, 3),
					},
				}),
				create("Frame")({
					Name = "Corner",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -Theme.Spacing.Medium, 0, Theme.Spacing.Small),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = corner,
				}),
				Status.Render(state),
				Hotbar.Render(state),
				Crosshair.Render(state),
				Touch.Cluster(state),
			},
		})
	end,
}

return Hud
