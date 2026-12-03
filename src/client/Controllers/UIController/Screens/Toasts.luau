--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Widgets.Label)

local create = Vide.create

local tones: { [Types.Tone]: Color3 } = {
	Info = Theme.Colors.Text,
	Good = Theme.Colors.Positive,
	Bad = Theme.Colors.Negative,
}

local band = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.12, 0),
	NumberSequenceKeypoint.new(0.88, 0),
	NumberSequenceKeypoint.new(1, 1),
})

local function toastView(toast: () -> Types.Toast, order: number): GuiObject
	local shown, tween = VideRipple.useTween(0, { duration = 0.18, easing = "quadOut" })
	tween:setGoal(1)
	return create("Frame")({
		Name = "Toast",
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = function()
			return 1 - (1 - Theme.Transparency.Toast) * shown()
		end,
		BorderSizePixel = 0,
		[1] = {
			create("UIGradient")({ Transparency = band }),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, 56),
				PaddingRight = UDim.new(0, 56),
			}),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Icon({
				Icon = function()
					return toast().Icon
				end,
				Size = UDim2.fromOffset(24, 24),
				LayoutOrder = 1,
				Color = function()
					return tones[toast().Tone]
				end,
				Transparency = function()
					return 1 - shown()
				end,
			}),
			Label({
				Name = "Text",
				LayoutOrder = 2,
				Text = function()
					return toast().Text
				end,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				Font = Theme.Fonts.Heavy,
				Color = function()
					return tones[toast().Tone]
				end,
				Transparency = function()
					return 1 - shown()
				end,
				Wrapped = false,
			}),
		},
	})
end

local Toasts: Types.Screen = {
	Layer = "Overlay",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local ui = context.Controllers.UIController
		local banner = function(): string?
			return if context.Modal() == nil then ui:GetBanner() else nil
		end
		return create("Frame")({
			Name = "Toasts",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				return UDim2.new(0.5, 0, 0, if context.Size().Y < 500 then 62 else 6)
			end,
			Size = UDim2.fromOffset(0, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Interactable = false,
			Visible = function()
				return not ui:IsOpen("Loading")
			end,
			[1] = {
				create("UIScale")({ Scale = context.Scale }),
				create("UIListLayout")({
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 4),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				create("Frame")({
					Name = "Banner",
					Size = UDim2.fromOffset(0, 40),
					AutomaticSize = Enum.AutomaticSize.X,
					LayoutOrder = 0,
					BackgroundColor3 = Theme.Colors.Background,
					BackgroundTransparency = Theme.Transparency.Toast,
					BorderSizePixel = 0,
					Visible = function()
						return banner() ~= nil
					end,
					[1] = {
						create("UIGradient")({ Transparency = band }),
						create("UIPadding")({
							PaddingLeft = UDim.new(0, 56),
							PaddingRight = UDim.new(0, 56),
						}),
						Label({
							Name = "Text",
							Text = function()
								return banner() or ""
							end,
							Size = UDim2.fromScale(0, 1),
							AutomaticSize = Enum.AutomaticSize.X,
							Font = Theme.Fonts.Heavy,
							Color = Theme.Colors.Gold,
							Wrapped = false,
						}),
					},
				}),
				Vide.indexes(function()
					return ui:GetToasts()
				end, function(toast: () -> Types.Toast, index: number)
					return toastView(toast, index)
				end),
			},
		})
	end,
}

return Toasts
