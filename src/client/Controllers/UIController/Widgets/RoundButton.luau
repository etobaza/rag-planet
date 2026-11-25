--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Theme)
local Icon = require(script.Parent.Icon)

local create = Vide.create

export type Props = {
	Icon: string | () -> string,
	Text: string | () -> string,
	Diameter: number | () -> number,
	Name: string?,
	Position: (UDim2 | () -> UDim2)?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Visible: (boolean | () -> boolean)?,
	Active: (() -> boolean)?,
	Pressed: ((down: boolean) -> ())?,
	Activated: (() -> ())?,
}

local function RoundButton(props: Props): GuiObject
	local state = Vide.source(Enum.GuiState.Idle)
	local scale, spring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})
	Vide.effect(function()
		spring:setGoal(if state() == Enum.GuiState.Press then 0.9 else 1)
	end)
	local function active(): boolean
		return props.Active ~= nil and props.Active()
	end
	local function diameter(): number
		local value = props.Diameter
		return if type(value) == "function" then value() else value
	end
	local button = create("TextButton")({
		Name = props.Name or "Round",
		Size = function()
			local size = diameter()
			return UDim2.fromOffset(size, size)
		end,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
		BackgroundTransparency = 1,
		Text = "",
		Activated = props.Activated,
		InputBegan = function(input: InputObject)
			if
				props.Pressed
				and (
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				)
			then
				props.Pressed(true)
			end
		end,
		InputEnded = function(input: InputObject)
			if
				props.Pressed
				and (
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				)
			then
				props.Pressed(false)
			end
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
					return if active() then Theme.Colors.Selected else Theme.Colors.Background
				end,
				BackgroundTransparency = function()
					return if active() then 0.15 else Theme.Transparency.Round
				end,
				[1] = {
					create("UIScale")({ Scale = scale }),
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					create("UIStroke")({
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = Theme.Colors.Ring,
						Transparency = Theme.Transparency.Ring,
						Thickness = 2,
					}),
					Icon({
						Icon = props.Icon,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.38),
						Size = UDim2.fromScale(0.44, 0.44),
						Color = function()
							return if active() then Theme.Colors.SelectedText else Theme.Colors.Text
						end,
					}),
					create("TextLabel")({
						Name = "Text",
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.fromScale(0.5, 0.62),
						Size = UDim2.fromScale(1, 0.24),
						BackgroundTransparency = 1,
						Text = function()
							local text = props.Text
							return string.upper(if type(text) == "function" then text() else text)
						end,
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = function()
							return if active() then Theme.Colors.SelectedText else Theme.Colors.Text
						end,
						TextStrokeTransparency = function()
							return if active() then 1 else 0.4
						end,
					}),
				},
			}),
		},
	})
	return button
end

return RoundButton
