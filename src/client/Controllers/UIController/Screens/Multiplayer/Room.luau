--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Button = require(script.Parent.Parent.Parent.Widgets.Button)
local State = require(script.Parent.State)

local create = Vide.create

local Room = {}

local chipHeight = 60

function Room.Render(state: State.State): GuiObject
	local chosen = Vide.source(Multiplayer.RoomDefaults)
	local chips: { any } = {
		create("UIGridLayout")({
			CellSize = UDim2.new(0.5, -Theme.Spacing.Small / 2, 0, chipHeight),
			CellPadding = UDim2.fromOffset(Theme.Spacing.Small, Theme.Spacing.Small),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, option in Multiplayer.Options do
		local function on(): boolean
			return bit32.btest(chosen(), option.Bit)
		end
		table.insert(
			chips,
			Button({
				Name = option.Name,
				Text = option.Label,
				Icon = option.Icon,
				Style = function()
					return if on() then "Primary" else "Secondary"
				end,
				Sound = "Toggle",
				TextSize = Theme.TextSize.Caption,
				LayoutOrder = index,
				Activated = function()
					chosen(bit32.bxor(Vide.untrack(chosen), option.Bit))
				end,
			})
		)
	end
	return create("Frame")({
		Name = "Room",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[1] = {
			create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Large),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("Frame")({
				Name = "Rules",
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				LayoutOrder = 1,
				[1] = chips,
			}),
			Button({
				Name = "Make",
				Text = "Make room",
				Icon = "Lock",
				Size = UDim2.new(1, 0, 0, Theme.ButtonSize.Y),
				LayoutOrder = 2,
				Disabled = state.Busy,
				Activated = function()
					state.Run("Make", Vide.untrack(chosen))
				end,
			}),
		},
	})
end

return Room
