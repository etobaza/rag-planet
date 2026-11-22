--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Theme)

local create = Vide.create

export type Props = {
	Activated: () -> (),
	Text: (string | () -> string)?,
	Style: ("Primary" | "Secondary")?,
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Disabled: (() -> boolean)?,
	Children: { any }?,
}

local function Button(props: Props): GuiObject
	local isPrimary = props.Style ~= "Secondary"
	local state = Vide.source(Enum.GuiState.Idle)
	local scale, spring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})

	local function disabled(): boolean
		return props.Disabled ~= nil and props.Disabled()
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

	return create("TextButton")({
		Name = props.Name or "Button",
		Size = props.Size or UDim2.fromOffset(Theme.ButtonSize.X, Theme.ButtonSize.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		BackgroundTransparency = 1,
		Text = "",
		Interactable = function()
			return not disabled()
		end,
		Activated = function()
			props.Activated()
		end,
		[1] = {
			Vide.changed("GuiState", state),
			create("Frame")({
				Name = "Body",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = function()
					return if disabled()
						then Theme.Colors.Disabled
						elseif isPrimary then Theme.Colors.Accent
						else Theme.Colors.Surface
				end,
				[1] = {
					create("UIScale")({ Scale = scale }),
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIStroke")({
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = Theme.Colors.Border,
						Thickness = Theme.StrokeThickness,
						Enabled = not isPrimary,
					}),
					if props.Text
						then create("TextLabel")({
							Name = "Text",
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Text = props.Text,
							TextSize = Theme.TextSize.Body,
							FontFace = Theme.Fonts.Bold,
							TextColor3 = function()
								return if disabled()
									then Theme.Colors.TextMuted
									elseif isPrimary then Theme.Colors.AccentText
									else Theme.Colors.Text
							end,
							TextWrapped = false,
							TextTruncate = Enum.TextTruncate.AtEnd,
						})
						else nil,
					props.Children,
				},
			}),
		},
	})
end

return Button
