--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Cue = require(script.Parent.Parent.Cue)
local Theme = require(script.Parent.Parent.Theme)
local Icon = require(script.Parent.Icon)

local create = Vide.create

export type Props = {
	Activated: () -> (),
	Text: (string | () -> string)?,
	Style: (Theme.Kind | () -> Theme.Kind)?,
	Icon: (string | () -> string)?,
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	TextSize: number?,
	Disabled: (() -> boolean)?,
	Visible: (boolean | () -> boolean)?,
	Sound: string?,
	Children: { any }?,
}

local flat: { [Theme.Kind]: Color3 } = {
	Selected = Theme.Colors.Selected,
	Locked = Theme.Colors.Locked,
	Disabled = Theme.Colors.Disabled,
}

local flatKinds: { [Theme.Kind]: boolean } = { Selected = true, Locked = true, Disabled = true }

local textColors: { [Theme.Kind]: Color3 } = {
	Selected = Theme.Colors.SelectedText,
	Locked = Theme.Colors.LockedText,
	Disabled = Theme.Colors.DisabledText,
}

local function Button(props: Props): GuiObject
	local state = Vide.source(Enum.GuiState.Idle)
	local scale, spring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})

	local function disabled(): boolean
		return props.Disabled ~= nil and props.Disabled()
	end

	local function kind(): Theme.Kind
		if disabled() then
			return "Disabled"
		end
		local style = props.Style
		local value: Theme.Kind? = (if type(style) == "function" then style() else style) :: any
		return value or "Primary"
	end

	Vide.effect(function()
		local current = state()
		spring:setGoal(
			if current == Enum.GuiState.Press
				then Theme.Motion.PressScale
				elseif current == Enum.GuiState.Hover then Theme.Motion.HoverScale
				else 1
		)
	end)

	local function textColor(): Color3
		return textColors[kind()] or Theme.Colors.Text
	end

	local content: { any } = {}
	if props.Icon and props.Text then
		table.insert(
			content,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			})
		)
	end
	if props.Icon then
		table.insert(
			content,
			Icon({
				Icon = props.Icon,
				Size = if props.Text then UDim2.fromScale(0.55, 0.55) else UDim2.fromScale(0.62, 0.62),
				Position = if props.Text then nil else UDim2.fromScale(0.5, 0.5),
				AnchorPoint = if props.Text then nil else Vector2.new(0.5, 0.5),
				Color = textColor,
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				LayoutOrder = 1,
			})
		)
	end
	if props.Text then
		local text = props.Text
		table.insert(
			content,
			create("TextLabel")({
				Name = "Text",
				Size = if props.Icon then UDim2.fromScale(0, 1) else UDim2.fromScale(1, 1),
				AutomaticSize = if props.Icon then Enum.AutomaticSize.X else Enum.AutomaticSize.None,
				BackgroundTransparency = 1,
				Text = function()
					return string.upper(if type(text) == "function" then text() else text)
				end,
				TextSize = props.TextSize or Theme.TextSize.Body,
				FontFace = Theme.Fonts.Heavy,
				TextColor3 = textColor,
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LayoutOrder = 2,
			})
		)
	end

	return create("TextButton")({
		Name = props.Name or "Button",
		Size = props.Size or UDim2.fromOffset(Theme.ButtonSize.X, Theme.ButtonSize.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
		BackgroundTransparency = 1,
		Text = "",
		Interactable = function()
			return not disabled()
		end,
		Activated = function()
			Cue.Play(props.Sound or "Click")
			props.Activated()
		end,
		[1] = {
			Vide.changed("GuiState", state),
			create("Frame")({
				Name = "Body",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				BackgroundColor3 = function()
					return flat[kind()] or Theme.Colors.Text
				end,
				[1] = {
					create("UIScale")({ Scale = scale }),
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIGradient")({
						Rotation = 90,
						Enabled = function()
							return not flatKinds[kind()]
						end,
						Color = function()
							local gradients = Theme.Gradients :: { [string]: ColorSequence }
							return gradients[kind()] or Theme.Gradients.Primary
						end,
					}),
					create("Frame")({
						Name = "Sheen",
						Size = UDim2.fromScale(1, 1),
						BorderSizePixel = 0,
						ZIndex = 2,
						Interactable = false,
						BackgroundColor3 = function()
							return if state() == Enum.GuiState.Press
								then Theme.Colors.Outline
								else Theme.Colors.Text
						end,
						BackgroundTransparency = function()
							return if state() == Enum.GuiState.Idle
									or state() == Enum.GuiState.NonInteractable
								then 1
								else Theme.Motion.Sheen
						end,
						[1] = { create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }) },
					}),
					create("Frame")({
						Name = "Content",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						ZIndex = 3,
						[1] = {
							create("UIPadding")({
								PaddingLeft = UDim.new(0, Theme.Spacing.Small),
								PaddingRight = UDim.new(0, Theme.Spacing.Small),
							}),
							content,
						},
					}),
					props.Children,
				},
			}),
		},
	})
end

return Button
