--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Badges = require(script.Parent.Hud.Badges)
local Menu = require(script.Parent.Hud.Menu)
local Pill = require(script.Parent.Hud.Pill)
local State = require(script.Parent.Hud.State)

local create = Vide.create

local rowHeight = 56

local Topbar: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Insets = Enum.ScreenInsets.TopbarSafeInsets,
	Render = function(context: Types.Context): GuiObject
		local state = State.New(context)
		local marks = Badges(context)
		local function scale(): number
			return math.min(1, context.Size().Y / rowHeight)
		end
		local tiles: { any } = {
			create("UIScale")({ Scale = scale }),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}
		for _, tile in Menu.Corner(state, marks) do
			table.insert(tiles, tile)
		end
		return create("Frame")({
			Name = "Topbar",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return state.Device() == "Touch" and not state.Clean()
			end,
			[1] = {
				create("Frame")({
					Name = "Title",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, Theme.Spacing.Small, 0.5, 0),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = scale }),
						Pill.Render(state, 1),
					},
				}),
				create("Frame")({
					Name = "Corner",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -Theme.Spacing.Small, 0.5, 0),
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = tiles,
				}),
			},
		})
	end,
}

return Topbar
