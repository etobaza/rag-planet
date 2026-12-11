--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Images = require(ReplicatedStorage.Assets.Images)
local Cue = require(script.Parent.Parent.Cue)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Backdrop = require(script.Parent.Backdrop)
local Icon = require(script.Parent.Icon)
local Label = require(script.Parent.Label)

local create = Vide.create

export type Props = {
	Context: Types.Context,
	Title: string | () -> string,
	Size: Vector2,
	Children: { any },
	Tint: ColorSequence?,
	Icon: string?,
	Stat: (string | () -> string)?,
	TitleColor: Color3?,
	Docked: boolean?,
	Zoom: number?,
}

local closeHit = 60
local closeSize = 46
local defaultTint = ColorSequence.new(Color3.fromRGB(48, 53, 60), Color3.fromRGB(39, 43, 49))

local function crossBar(rotation: number): GuiObject
	return create("Frame")({
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.5, 0, 0, 4),
		Rotation = rotation,
		BorderSizePixel = 0,
		BackgroundColor3 = Theme.Colors.Text,
	})
end

local function closeButton(color: Color3, close: () -> ()): GuiObject
	local state = Vide.source(Enum.GuiState.Idle)
	local scale, spring = VideRipple.useSpring(1, {
		frequency = Theme.Motion.PressFrequency,
		dampingRatio = Theme.Motion.PressDamping,
	})
	Vide.effect(function()
		spring:setGoal(if state() == Enum.GuiState.Press then 0.9 else 1)
	end)
	return create("TextButton")({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -(Theme.HeaderHeight - closeHit) / 2, 0.5, 0),
		Size = UDim2.fromOffset(closeHit, closeHit),
		BackgroundTransparency = 1,
		Text = "",
		Activated = function()
			Cue.Play("Close")
			close()
		end,
		[1] = {
			Vide.changed("GuiState", state),
			create("Frame")({
				Name = "Square",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(closeSize, closeSize),
				BorderSizePixel = 0,
				BackgroundColor3 = function()
					return if state() == Enum.GuiState.Hover
						then color:Lerp(Theme.Colors.Text, 0.12)
						else color
				end,
				[1] = {
					create("UIScale")({ Scale = scale }),
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					crossBar(45),
					crossBar(-45),
				},
			}),
		},
	})
end

local function Modal(props: Props): GuiObject
	local context = props.Context
	local design = props.Size
	local docked = props.Docked == true
	local zoom = props.Zoom or 1
	local tint = props.Tint or defaultTint
	local barColor = tint.Keypoints[1].Value
	local bottom = tint.Keypoints[#tint.Keypoints].Value
	local squareTint =
		ColorSequence.new(barColor:Lerp(bottom, 1 - Theme.Radius.Large / Theme.HeaderHeight), bottom)

	local function close()
		context.Close(context.Name)
	end

	local function fit(): number
		local available = context.Size() - Vector2.one * Theme.Scale.Margin * 2
		return math.max(0, math.min(available.X / design.X, available.Y / design.Y, context.Scale() * zoom))
	end

	local function slide(): number
		return 1 - context.Progress()
	end

	local window = create("TextButton")({
		Name = "Window",
		AnchorPoint = if docked then Vector2.new(1, 0.5) else Vector2.new(0.5, 0.5),
		Position = function()
			local size = context.Size()
			if docked then
				return UDim2.new(1, -Theme.Scale.Margin + slide() * 0.04 * size.X, 0.5, 0)
			end
			return UDim2.new(0.5, 0, 0.5, slide() * Theme.Motion.ModalSlide * size.Y)
		end,
		Size = UDim2.fromOffset(design.X, design.Y),
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Window,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Modal = docked,
		Selectable = false,
		SelectionGroup = true,
		SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
		SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
		SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
		SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
		Interactable = context.IsOpen,
		[1] = {
			create("UIScale")({ Scale = fit }),
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
			create("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Theme.Colors.Border,
				Thickness = 1,
			}),
			create("ImageLabel")({
				Name = "Shadow",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 8),
				Size = UDim2.new(1, 48, 1, 48),
				BackgroundTransparency = 1,
				Image = Images.Icons.Shadow,
				ImageTransparency = 0.45,
				ScaleType = Enum.ScaleType.Slice,
				SliceCenter = Rect.new(44, 44, 84, 84),
				ZIndex = 0,
				Interactable = false,
			}),
			create("Frame")({
				Name = "Header",
				Size = UDim2.new(1, 0, 0, Theme.HeaderHeight),
				BackgroundColor3 = Theme.Colors.Text,
				BorderSizePixel = 0,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Large) }),
					create("UIGradient")({ Color = tint, Rotation = 90 }),
					create("Frame")({
						Name = "Square",
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.fromScale(0, 1),
						Size = UDim2.new(1, 0, 0, Theme.Radius.Large),
						BackgroundColor3 = Theme.Colors.Text,
						BorderSizePixel = 0,
						[1] = {
							create("UIGradient")({ Color = squareTint, Rotation = 90 }),
						},
					}),
					create("Frame")({
						Name = "Heading",
						Size = UDim2.new(1, -Theme.HeaderHeight - Theme.Spacing.Medium, 1, 0),
						Position = UDim2.fromOffset(Theme.Spacing.Large, 0),
						BackgroundTransparency = 1,
						[1] = {
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								Padding = UDim.new(0, Theme.Spacing.Medium),
								SortOrder = Enum.SortOrder.LayoutOrder,
							}),
							if props.Icon
								then Icon({
									Icon = props.Icon,
									Size = UDim2.fromOffset(40, 40),
									Color = props.TitleColor,
									LayoutOrder = 1,
								})
								else nil,
							Label({
								Name = "Title",
								Text = function()
									local title = props.Title
									return string.upper(if type(title) == "function" then title() else title)
								end,
								Size = UDim2.fromScale(0, 1),
								AutomaticSize = Enum.AutomaticSize.X,
								TextSize = Theme.TextSize.Title,
								Font = Theme.Fonts.Heavy,
								Color = props.TitleColor,
								Wrapped = false,
								LayoutOrder = 2,
							}),
						},
					}),
					if props.Stat
						then Label({
							Name = "Stat",
							Text = props.Stat,
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -Theme.HeaderHeight - Theme.Spacing.Small, 0.5, 0),
							Size = UDim2.fromOffset(0, Theme.TextSize.Body),
							AutomaticSize = Enum.AutomaticSize.X,
							Color = Theme.Colors.Stat,
							XAlignment = Enum.TextXAlignment.Right,
							Wrapped = false,
						})
						else nil,
					closeButton(barColor:Lerp(Theme.Colors.Outline, 0.3), close),
				},
			}),
			create("Frame")({
				Name = "Body",
				Position = UDim2.fromOffset(0, Theme.HeaderHeight),
				Size = UDim2.new(1, 0, 1, -Theme.HeaderHeight),
				BackgroundTransparency = 1,
				[1] = {
					create("UIPadding")({
						PaddingTop = UDim.new(0, Theme.Spacing.Medium),
						PaddingLeft = UDim.new(0, Theme.Spacing.Medium),
						PaddingRight = UDim.new(0, Theme.Spacing.Medium),
						PaddingBottom = UDim.new(0, Theme.Spacing.Medium),
					}),
					props.Children,
				},
			}),
		},
	})

	Vide.effect(function()
		if context.IsOpen() then
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				task.defer(function()
					if Vide.untrack(context.IsOpen) then
						GuiService:Select(window)
					end
				end)
			end
		else
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(window) then
				GuiService.SelectedObject = nil
			end
		end
	end)

	return create("Frame")({
		Name = context.Name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		[1] = {
			if docked
				then nil
				else Backdrop({
					Transparency = function()
						return 1 - (1 - Theme.BackdropTransparency) * math.clamp(context.Progress(), 0, 1)
					end,
					Activated = close,
					Interactable = context.IsOpen,
					FreeMouse = true,
				}),
			window,
		},
	})
end

return Modal
