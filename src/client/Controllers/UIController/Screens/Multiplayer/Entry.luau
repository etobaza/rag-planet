--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Multiplayer = require(ReplicatedStorage.Config.Multiplayer)
local Directory = require(ReplicatedStorage.Multiplayer.Directory)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Button = require(script.Parent.Parent.Parent.Widgets.Button)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)

local create = Vide.create

export type Props = {
	Row: () -> Directory.Row,
	Title: () -> string,
	Here: () -> boolean,
	Busy: () -> boolean,
	Join: () -> (),
	Name: string?,
	LayoutOrder: number?,
}

local height = 56
local joinWidth = 96
local iconSize = 22
local ruleIcons: { Multiplayer.Option } = {}
for _, option in Multiplayer.Options do
	if option.Name ~= "FriendsOnly" then
		table.insert(ruleIcons, option)
	end
end
local sideWidth = joinWidth + (iconSize + Theme.Spacing.Small) * #ruleIcons

local function Entry(props: Props): GuiObject
	local function full(): boolean
		return not Directory.Open(props.Row().Count)
	end
	local side: { any } = {
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, Theme.Spacing.Small),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Button({
			Name = "Join",
			Size = UDim2.new(0, joinWidth, 1, 0),
			LayoutOrder = 100,
			TextSize = Theme.TextSize.Caption,
			Text = function()
				return if props.Here() then "Here" elseif full() then "Full" else "Join"
			end,
			Disabled = function()
				return props.Here() or full() or props.Busy()
			end,
			Activated = props.Join,
		}),
	}
	for _, option in ruleIcons do
		table.insert(
			side,
			Icon({
				Name = option.Name,
				Icon = option.Icon,
				Size = UDim2.fromOffset(iconSize, iconSize),
				Color = Theme.Colors.TextSoft,
				LayoutOrder = option.Bit,
				Visible = function()
					return Directory.Has(props.Row().Flags, option.Name)
				end,
			})
		)
	end
	return create("Frame")({
		Name = props.Name or "Entry",
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = props.LayoutOrder,
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Card,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			Label({
				Name = "Title",
				Text = props.Title,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Theme.Spacing.Medium, 0.5, -10),
				Size = UDim2.new(1, -sideWidth - Theme.Spacing.Medium * 2, 0, 0),
				Font = Theme.Fonts.Heavy,
				Wrapped = false,
			}),
			Label({
				Name = "Detail",
				Text = function()
					return Directory.Summary(props.Row())
				end,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Theme.Spacing.Medium, 0.5, 12),
				Size = UDim2.new(1, -sideWidth - Theme.Spacing.Medium * 2, 0, 0),
				TextSize = Theme.TextSize.Caption,
				Color = Theme.Colors.TextMuted,
				Wrapped = false,
			}),
			create("Frame")({
				Name = "Side",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -Theme.Spacing.Small, 0.5, 0),
				Size = UDim2.new(0, sideWidth, 1, -Theme.Spacing.Small * 2),
				BackgroundTransparency = 1,
				[1] = side,
			}),
		},
	})
end

return Entry
