--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Calendar = require(ReplicatedStorage.Progress.Calendar)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Types = require(script.Parent.Parent.Types)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Board = require(script.Board)

local tint = ColorSequence.new(Color3.fromRGB(168, 104, 22), Color3.fromRGB(132, 76, 14))

local Rewards: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local calendar = context.Data({ "Calendar" })
		return Modal({
			Context = context,
			Title = "Daily Rewards",
			Icon = "Calendar",
			Tint = tint,
			Size = Vector2.new(720, 480),
			Stat = function()
				local data = calendar()
				if type(data) ~= "table" then
					return ""
				end
				local day = Daily.Day(os.time())
				local done = Calendar.Done(data.Days, data.Last, day)
				local current = if Calendar.Ready(data.Last, day) then done + 1 else done
				return `Day {math.clamp(current, 1, Calendar.Length)} of {Calendar.Length}`
			end,
			Children = {
				Board({ Context = context, Active = context.IsOpen }),
			},
		})
	end,
}

return Rewards
