--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Cue = require(script.Parent.Parent.Cue)
local Theme = require(script.Parent.Parent.Theme)
local Icon = require(script.Parent.Icon)
local Shine = require(script.Parent.Shine)

local create = Vide.create

export type Props = {
	Icon: string | () -> string,
	Text: string | () -> string,
	Activated: () -> (),
	Name: string?,
	Size: (UDim2 | () -> UDim2)?,
	LayoutOrder: (number | () -> number)?,
	Badge: (() -> string?)?,
	Fresh: (() -> boolean)?,
	Selected: (() -> boolean)?,
	Visible: (boolean | () -> boolean)?,
	Color: (Color3 | () -> Color3)?,
	Promo: (() -> boolean)?,
}

local promoCycle = 6
local promoWindow = 0.17

local function Tile(props: Props): GuiObject
	local state = Vide.source(Enum.GuiState.Idle)
	local scale, spring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})
	Vide.effect(function()
		local current = state()
		spring:setGoal(
			if current == Enum.GuiState.Press
				then 0.94
				elseif current == Enum.GuiState.Hover then Theme.Motion.HoverScale
				else 1
		)
	end)
	local function selected(): boolean
		return props.Selected ~= nil and props.Selected()
	end
	local function badge(): string?
		return if props.Badge then props.Badge() else nil
	end
	local promo = props.Promo
	local phase, phaseTween = VideRipple.useTween(0, { duration = promoCycle, easing = "linear" })
	if promo then
		Vide.effect(function()
			local running = promo()
			phaseTween:configure({ duration = promoCycle, repeats = if running then math.huge else 1 })
			phaseTween:setPosition(0)
			phaseTween:setGoal(if running then 1 else 0)
		end)
	end
	local function stirred(): boolean
		return promo ~= nil and not selected()
	end
	local function burst(): number
		local at = if promo then phase() / promoWindow else 1
		return if at < 1 then at else 0
	end
	local function glow(): number
		return math.sin(burst() * math.pi)
	end
	return create("TextButton")({
		Name = props.Name or "Tile",
		Size = props.Size or UDim2.fromOffset(84, 78),
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
		BackgroundTransparency = 1,
		Text = "",
		Activated = function()
			Cue.Play("Click")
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
					return if selected() then Theme.Colors.Selected else Theme.Colors.Background
				end,
				BackgroundTransparency = function()
					return if selected()
						then 0.1
						elseif state() == Enum.GuiState.Hover then Theme.Transparency.Tile - 0.1
						else Theme.Transparency.Tile
				end,
				[1] = {
					create("UIScale")({ Scale = scale }),
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIStroke")({
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = Theme.Colors.Gold,
						Thickness = Theme.StrokeThickness,
						Enabled = stirred,
						Transparency = function()
							return 1 - glow()
						end,
					}),
					if promo
						then Shine({
							Phase = phase,
							Radius = Theme.Radius.Medium,
							Sweep = promoWindow,
							Visible = stirred,
						})
						else nil,
					Icon({
						Icon = props.Icon,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = function()
							return UDim2.fromScale(0.5, 0.1 - 0.07 * math.sin(burst() * math.pi))
						end,
						Rotation = function()
							local at = burst()
							return math.sin(at * math.pi * 4) * 16 * (1 - at)
						end,
						Size = UDim2.fromScale(0.5, 0.5),
						SizeConstraint = Enum.SizeConstraint.RelativeYY,
						Color = function()
							if selected() then
								return Theme.Colors.SelectedText
							elseif promo then
								return Theme.Colors.Text:Lerp(Theme.Colors.Gold, glow())
							end
							local color = props.Color
							return if type(color) == "function" then color() else color or Theme.Colors.Text
						end,
					}),
					create("TextLabel")({
						Name = "Text",
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.new(0.5, 0, 1, -4),
						Size = UDim2.new(1, -4, 0.28, 0),
						BackgroundTransparency = 1,
						Text = function()
							local text = props.Text
							return string.upper(if type(text) == "function" then text() else text)
						end,
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = function()
							return if selected() then Theme.Colors.SelectedText else Theme.Colors.Text
						end,
						TextTruncate = Enum.TextTruncate.AtEnd,
					}),
					create("Frame")({
						Name = "Fresh",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(1, -6, 0, 6),
						Size = UDim2.fromOffset(12, 12),
						BackgroundColor3 = Theme.Colors.Positive,
						BorderSizePixel = 0,
						ZIndex = 4,
						Visible = function()
							return props.Fresh ~= nil and props.Fresh() and badge() == nil
						end,
						[1] = {
							create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
							create("UIStroke")({ Color = Theme.Colors.Background, Thickness = 2 }),
						},
					}),
					create("TextLabel")({
						Name = "Badge",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.new(1, 5, 0, -5),
						Size = UDim2.fromOffset(22, 22),
						AutomaticSize = Enum.AutomaticSize.X,
						BackgroundColor3 = Theme.Colors.Negative,
						BorderSizePixel = 0,
						ZIndex = 4,
						Visible = function()
							return badge() ~= nil
						end,
						Text = function()
							return badge() or ""
						end,
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = Theme.Colors.Text,
						[1] = {
							create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
							create("UIStroke")({
								ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
								Color = Theme.Colors.Background,
								Thickness = 2,
							}),
							create("UIPadding")({
								PaddingLeft = UDim.new(0, 5),
								PaddingRight = UDim.new(0, 5),
							}),
						},
					}),
				},
			}),
		},
	})
end

return Tile
