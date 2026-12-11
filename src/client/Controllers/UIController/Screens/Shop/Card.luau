--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Cue = require(script.Parent.Parent.Parent.Cue)
local Prices = require(script.Parent.Parent.Parent.Prices)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Shine = require(script.Parent.Parent.Parent.Widgets.Shine)
local Catalog = require(script.Parent.Catalog)
local Look = require(script.Parent.Look)

local create = Vide.create

local Card = { Height = 190 }

function Card.Target(item: Catalog.Item, board: Look.Board): (Catalog.Kind, string)
	if board.Gifting() and item.Kind == "Pass" then
		return "Product", `Gift.{item.Key}`
	end
	return item.Kind, Catalog.Product(item, board.Size())
end

function Card.Load(item: Catalog.Item, board: Look.Board)
	Vide.effect(function()
		local size = board.Size()
		Prices.Load(Card.Target(item, board))
		Prices.Load(item.Kind, Catalog.Product(item, size))
		for _, part in Catalog.Parts(item, size) do
			Prices.Load(part.Kind, part.Key)
		end
	end)
end

function Card.Saving(item: Catalog.Item, board: Look.Board): (number?, number?)
	return Catalog.Saving(item, board.Size(), Prices.Live, Prices.Listed)
end

function Card.Worth(item: Catalog.Item, board: Look.Board): number?
	return (select(2, Card.Saving(item, board)))
end

function Card.Tag(item: Catalog.Item, board: Look.Board): string
	if item.Offer and not board.Owned(item) then
		return `LOOP {board.Countdown()}`
	end
	local percent = Card.Saving(item, board)
	return if percent then `SAVE {percent}%` else item.Tag or ""
end

function Card.Price(item: Catalog.Item, board: Look.Board): string
	if board.Owned(item) and not board.Gifting() then
		return "OWNED"
	end
	return `{Look.Robux} {Prices.Get(Card.Target(item, board))}`
end

function Card.Render(item: Catalog.Item, order: number, board: Look.Board): GuiObject
	local tone = Look.Tones[item.Tone]
	local state = Vide.source(Enum.GuiState.Idle)
	local pop, popSpring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})
	local slide, slideTween = VideRipple.useTween(0, { duration = 0.22, easing = "quintOut" })
	Card.Load(item, board)

	local function owned(): boolean
		return board.Owned(item) and not board.Gifting()
	end
	local function lit(): boolean
		return state() == Enum.GuiState.Hover or state() == Enum.GuiState.Press
	end
	Vide.effect(function()
		local current = state()
		popSpring:setGoal(
			if current == Enum.GuiState.Press then 0.94 elseif current == Enum.GuiState.Hover then 1.1 else 1
		)
	end)
	Vide.effect(function()
		if not board.Appear() then
			return
		end
		slideTween:setPosition(0)
		task.delay(order * Theme.Motion.CardStagger, function()
			slideTween:setGoal(1)
		end)
	end)

	return create("TextButton")({
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		Interactable = function()
			return not owned()
		end,
		Activated = function()
			Cue.Play("Click")
			board.Buy(item)
		end,
		[1] = {
			Vide.changed("GuiState", state),
			create("Frame")({
				Name = "Body",
				Position = function()
					return UDim2.fromOffset(0, (1 - slide()) * 14)
				end,
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Theme.Colors.Background,
				BackgroundTransparency = Theme.Transparency.Card,
				BorderSizePixel = 0,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIStroke")({
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = tone.Accent,
						Thickness = Theme.StrokeThickness,
						Transparency = function()
							return if owned() then 1 elseif lit() then 0.1 elseif tone.Shiny then 0.45 else 0.82
						end,
					}),
					create("Frame")({
						Name = "Plate",
						Position = UDim2.fromOffset(6, 6),
						Size = UDim2.new(1, -12, 0, 80),
						BackgroundColor3 = Theme.Colors.Text,
						BackgroundTransparency = function()
							return if owned() then 0.6 else 0
						end,
						BorderSizePixel = 0,
						[1] = {
							create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
							create("UIGradient")({ Color = tone.Plate, Rotation = 90 }),
							create("ImageLabel")({
								Name = "Art",
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromScale(0.5, 0.5),
								Size = UDim2.fromOffset(78, 78),
								BackgroundTransparency = 1,
								Image = item.Art,
								ImageTransparency = function()
									return if owned() then 0.45 else 0
								end,
								ScaleType = Enum.ScaleType.Fit,
								ZIndex = 2,
								[1] = { create("UIScale")({ Scale = pop }) },
							}),
						},
					}),
					create("Frame")({
						Name = "Tags",
						Position = UDim2.fromOffset(10, 10),
						Size = UDim2.new(1, -20, 0, 22),
						BackgroundTransparency = 1,
						ZIndex = 4,
						[1] = {
							Look.Chip(function()
								return Card.Tag(item, board)
							end, tone.Accent, tone.Ink, 1),
						},
					}),
					create("TextLabel")({
						Name = "Title",
						Position = UDim2.fromOffset(6, 88),
						Size = UDim2.new(1, -12, 0, 20),
						BackgroundTransparency = 1,
						Text = string.upper(item.Name),
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Heavy,
						TextColor3 = Theme.Colors.Text,
						TextTruncate = Enum.TextTruncate.AtEnd,
					}),
					create("TextLabel")({
						Name = "Pitch",
						Position = UDim2.fromOffset(8, 108),
						Size = UDim2.new(1, -16, 0, 36),
						BackgroundTransparency = 1,
						Text = item.Pitch,
						TextSize = Theme.TextSize.Caption,
						FontFace = Theme.Fonts.Body,
						TextColor3 = Theme.Colors.TextMuted,
						TextWrapped = true,
						TextTruncate = Enum.TextTruncate.AtEnd,
						TextYAlignment = Enum.TextYAlignment.Top,
					}),
					create("Frame")({
						Name = "Buy",
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.new(0, 6, 1, -6),
						Size = UDim2.new(1, -12, 0, 38),
						BackgroundTransparency = 1,
						[1] = {
							Look.Pill(function()
								return Card.Price(item, board)
							end, owned, lit),
						},
					}),
					if tone.Shiny
						then Shine({
							Phase = board.Phase,
							Lead = order * 0.07,
							Radius = Theme.Radius.Medium,
							Visible = function()
								return not owned()
							end,
						})
						else nil,
				},
			}),
		},
	})
end

return Card
