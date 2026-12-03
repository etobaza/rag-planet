--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)
local Icon = require(script.Parent.Icon)
local Label = require(script.Parent.Label)

local create = Vide.create

export type Props = {
	Text: string | () -> string,
	Name: string?,
	Icon: string?,
	Detail: (string | () -> string)?,
	LayoutOrder: number?,
	Height: number?,
	ControlWidth: number?,
	Visible: (boolean | () -> boolean)?,
	Children: { any }?,
}

local function Row(props: Props): GuiObject
	local height = props.Height or 64
	local controlWidth = props.ControlWidth or 132
	local leftInset = if props.Icon then height else Theme.Spacing.Medium
	local function hasDetail(): boolean
		local detail = props.Detail
		return (if type(detail) == "function" then detail() else detail or "") ~= ""
	end
	return create("Frame")({
		Name = props.Name or "Row",
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Card,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			if props.Icon
				then Icon({
					Icon = props.Icon,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, Theme.Spacing.Medium, 0.5, 0),
					Size = UDim2.fromOffset(height * 0.5, height * 0.5),
				})
				else nil,
			Label({
				Name = "Caption",
				Text = function()
					local text = props.Text
					return string.upper(if type(text) == "function" then text() else text)
				end,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.new(0, leftInset, 0.5, if hasDetail() then -10 else 0)
				end,
				Size = UDim2.new(1, -leftInset - controlWidth - Theme.Spacing.Medium * 2, 0, 0),
				Font = Theme.Fonts.Heavy,
				Wrapped = false,
			}),
			if props.Detail
				then Label({
					Name = "Detail",
					Text = props.Detail,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, leftInset, 0.5, 12),
					Size = UDim2.new(1, -leftInset - controlWidth - Theme.Spacing.Medium * 2, 0, 0),
					TextSize = Theme.TextSize.Caption,
					Color = Theme.Colors.TextMuted,
					Wrapped = false,
				})
				else nil,
			create("Frame")({
				Name = "Control",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -Theme.Spacing.Small, 0.5, 0),
				Size = UDim2.new(0, controlWidth, 1, -Theme.Spacing.Small * 2),
				BackgroundTransparency = 1,
				[1] = props.Children,
			}),
		},
	})
end

return Row
