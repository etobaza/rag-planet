--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Badges = require(script.Badges)
local Hotbar = require(script.Hotbar)
local Legend = require(script.Legend)
local Menu = require(script.Menu)
local Pill = require(script.Pill)
local State = require(script.State)
local Status = require(script.Status)
local Touch = require(script.Touch)

local create = Vide.create

local Hud: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local state = State.New(context)
		local marks = Badges(context)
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
					Visible = function()
						return not touch()
					end,
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -Theme.Spacing.Medium, 0, Theme.Spacing.Small),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = corner,
				}),
				Status.Render(state),
				Hotbar.Render(state),
				Touch.Cluster(state),
			},
		})
	end,
}

return Hud
