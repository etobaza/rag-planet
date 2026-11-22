--!strict

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Backdrop = require(script.Parent.Backdrop)
local Button = require(script.Parent.Button)
local Label = require(script.Parent.Label)

local create = Vide.create

export type Props = {
	Context: Types.Context,
	Title: string | () -> string,
	Size: Vector2,
	Children: { any },
}

local closeSize = Theme.HeaderHeight - Theme.Spacing.Medium

local function crossBar(rotation: number): GuiObject
	return create("Frame")({
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.5, 0, 0, Theme.StrokeThickness * 2),
		Rotation = rotation,
		BackgroundColor3 = Theme.Colors.Text,
	})
end

local function Modal(props: Props): GuiObject
	local context = props.Context
	local design = props.Size

	local function close()
		context.Close(context.Name)
	end

	local function fit(): number
		local available = context.Size() - Vector2.one * Theme.Scale.Margin * 2
		return math.max(0, math.min(available.X / design.X, available.Y / design.Y, context.Scale()))
	end

	local window = create("TextButton")({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.new(
				0.5,
				0,
				0.5,
				(1 - context.Progress()) * Theme.Motion.ModalSlide * context.Scale()
			)
		end,
		Size = UDim2.fromOffset(design.X, design.Y),
		BackgroundColor3 = Theme.Colors.Background,
		Text = "",
		AutoButtonColor = false,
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
				Thickness = Theme.StrokeThickness,
			}),
			create("Frame")({
				Name = "Header",
				Size = UDim2.new(1, 0, 0, Theme.HeaderHeight),
				BackgroundTransparency = 1,
				[1] = {
					Label({
						Name = "Title",
						Text = props.Title,
						Size = UDim2.new(1, -Theme.HeaderHeight - Theme.Spacing.Medium, 1, 0),
						Position = UDim2.fromOffset(Theme.Spacing.Medium, 0),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Title,
						Font = Theme.Fonts.Heavy,
						Wrapped = false,
					}),
					Button({
						Name = "Close",
						Style = "Secondary",
						Size = UDim2.fromOffset(closeSize, closeSize),
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -Theme.Spacing.Small, 0.5, 0),
						Activated = close,
						Children = { crossBar(45), crossBar(-45) },
					}),
				},
			}),
			create("Frame")({
				Name = "Body",
				Position = UDim2.fromOffset(0, Theme.HeaderHeight),
				Size = UDim2.new(1, 0, 1, -Theme.HeaderHeight),
				BackgroundTransparency = 1,
				[1] = {
					create("UIPadding")({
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
			Backdrop({
				Transparency = function()
					return 1 - (1 - Theme.BackdropTransparency) * context.Progress()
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
