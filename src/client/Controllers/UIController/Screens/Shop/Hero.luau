--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Cue = require(script.Parent.Parent.Parent.Cue)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Shine = require(script.Parent.Parent.Parent.Widgets.Shine)
local Card = require(script.Parent.Card)
local Catalog = require(script.Parent.Catalog)
local Look = require(script.Parent.Look)

local create = Vide.create

local priceWidth = 150
local rim = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
	ColorSequenceKeypoint.new(0.5, Color3.new(0.45, 0.45, 0.45)),
	ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
})

local function Hero(item: Catalog.Item, board: Look.Board, compact: boolean, shown: () -> boolean): GuiObject
	local tone = Look.Tones[item.Tone]
	local height = if compact then 84 else 104
	local state = Vide.source(Enum.GuiState.Idle)
	local pop, popSpring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})
	Card.Load(item, board)

	local function lit(): boolean
		return state() == Enum.GuiState.Hover or state() == Enum.GuiState.Press
	end
	local function never(): boolean
		return false
	end
	Vide.effect(function()
		local current = state()
		popSpring:setGoal(
			if current == Enum.GuiState.Press then 0.95 elseif current == Enum.GuiState.Hover then 1.08 else 1
		)
	end)

	return create("TextButton")({
		Name = "Hero",
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = 1,
		Visible = shown,
		BackgroundColor3 = Theme.Colors.Text,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Activated = function()
			Cue.Play("Click")
			board.Buy(item)
		end,
		[1] = {
			Vide.changed("GuiState", state),
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
			create("UIGradient")({ Color = tone.Plate }),
			create("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = tone.Accent,
				Thickness = 2,
				[1] = {
					create("UIGradient")({
						Color = rim,
						Rotation = function()
							return board.Phase() * 360
						end,
					}),
				},
			}),
			create("ImageLabel")({
				Name = "Art",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local bob = math.sin(board.Phase() * math.pi * 2) * 3
					return UDim2.new(0, height / 2 + 6, 0.5, bob)
				end,
				Size = UDim2.fromOffset(height - 10, height - 10),
				BackgroundTransparency = 1,
				Image = item.Art,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 2,
				[1] = { create("UIScale")({ Scale = pop }) },
			}),
			create("Frame")({
				Name = "Copy",
				Position = UDim2.fromOffset(height + 14, 0),
				Size = UDim2.new(1, -(height + 14) - priceWidth - 20, 1, 0),
				BackgroundTransparency = 1,
				ZIndex = 2,
				[1] = {
					create("UIListLayout")({
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 4),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					create("Frame")({
						Name = "Chips",
						Size = UDim2.new(1, 0, 0, 22),
						BackgroundTransparency = 1,
						LayoutOrder = 1,
						Visible = function()
							return Card.Tag(item, board) ~= ""
						end,
						[1] = {
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								Padding = UDim.new(0, 6),
								SortOrder = Enum.SortOrder.LayoutOrder,
							}),
							Look.Chip(function()
								return Card.Tag(item, board)
							end, Theme.Colors.Text, Theme.Colors.SelectedText, 1),
							Look.Chip(function()
								local percent = Card.Saving(item, board)
								return if item.Offer and percent then `SAVE {percent}%` else ""
							end, Theme.Colors.Text, Theme.Colors.SelectedText, 2),
						},
					}),
					create("TextLabel")({
						Name = "Title",
						Size = UDim2.new(1, 0, 0, if compact then 22 else 28),
						BackgroundTransparency = 1,
						LayoutOrder = 2,
						Text = string.upper(item.Name),
						TextSize = if compact then Theme.TextSize.Body else Theme.TextSize.Heading,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = Theme.Colors.Text,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
					}),
					create("TextLabel")({
						Name = "Pitch",
						Size = UDim2.new(1, 0, 0, if compact then 18 else 36),
						BackgroundTransparency = 1,
						LayoutOrder = 3,
						Text = item.Pitch,
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Bold,
						TextColor3 = Theme.Colors.TextSoft,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextWrapped = not compact,
						TextTruncate = Enum.TextTruncate.AtEnd,
					}),
				},
			}),
			create("Frame")({
				Name = "Buy",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(priceWidth, if compact then 44 else 72),
				BackgroundTransparency = 1,
				ZIndex = 2,
				[1] = {
					create("TextLabel")({
						Name = "Worth",
						Size = UDim2.new(1, 0, 0, 20),
						BackgroundTransparency = 1,
						Visible = not compact,
						RichText = true,
						Text = function()
							local worth = Card.Worth(item, board)
							return if worth then `<s>{Look.Robux} {worth}</s>` else ""
						end,
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = Theme.Colors.TextSoft,
					}),
					create("Frame")({
						Name = "Pill",
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.fromScale(0, 1),
						Size = UDim2.new(1, 0, 0, if compact then 44 else 48),
						BackgroundTransparency = 1,
						[1] = {
							Look.Pill(function()
								return Card.Price(item, board)
							end, never, lit),
						},
					}),
				},
			}),
			Shine({ Phase = board.Phase, Lead = 0.5, Radius = Theme.Radius.Large }),
		} :: { any },
	})
end

return Hero
