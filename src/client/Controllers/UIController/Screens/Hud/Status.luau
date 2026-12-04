--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local State = require(script.Parent.State)

local create = Vide.create

local Status = {}

function Status.Render(state: State.State): GuiObject
	local context = state.Context
	local hitLines = context.Data({ "Settings", "HitLines" })
	local shown, tween = VideRipple.useTween(0, { duration = 0.18, easing = "quadOut" })
	local hintShown, hintTween = VideRipple.useTween(0, { duration = 0.2, easing = "quadOut" })

	local last = Vide.source({ Title = "", Detail = "" })
	Vide.effect(function()
		local line = state.Ui:GetHitLine()
		if line then
			last({ Title = line.Title, Detail = line.Detail })
		end
		tween:setGoal(if line and hitLines() ~= false then 1 else 0)
	end)
	Vide.effect(function()
		local flying = context.Controllers.FlightController:IsFlying()
		hintTween:setGoal(if state.Hint() and state.Walking() and not flying then 1 else 0)
	end)

	local function hitLine(): { Title: string, Detail: string }
		return last()
	end

	return create("Frame")({
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.new(0.5, 0, 1, -Theme.Spacing.Medium - 92 * context.Scale())
		end,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		[1] = {
			create("UIScale")({ Scale = context.Scale }),
			create("UIListLayout")({
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("Frame")({
				Name = "Hint",
				Size = UDim2.fromOffset(0, 40),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = 1,
				BackgroundColor3 = Theme.Colors.Background,
				BackgroundTransparency = function()
					return 1 - (1 - Theme.Transparency.Toast) * hintShown()
				end,
				BorderSizePixel = 0,
				Visible = function()
					return hintShown() > 0.01
				end,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIPadding")({
						PaddingLeft = UDim.new(0, Theme.Spacing.Large),
						PaddingRight = UDim.new(0, Theme.Spacing.Large),
					}),
					Label({
						Name = "Text",
						Text = function()
							return state.Hint() or ""
						end,
						Size = UDim2.fromScale(0, 1),
						AutomaticSize = Enum.AutomaticSize.X,
						Font = Theme.Fonts.Heavy,
						Transparency = function()
							return 1 - hintShown()
						end,
						Wrapped = false,
					}),
				},
			}),
			create("Frame")({
				Name = "HitLine",
				Size = UDim2.fromOffset(0, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				LayoutOrder = 2,
				BackgroundColor3 = Theme.Colors.Background,
				BackgroundTransparency = function()
					return 1 - (1 - Theme.Transparency.Tile) * shown()
				end,
				BorderSizePixel = 0,
				Visible = function()
					return shown() > 0.01
				end,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					create("UIPadding")({
						PaddingLeft = UDim.new(0, Theme.Spacing.Large),
						PaddingRight = UDim.new(0, Theme.Spacing.Large),
						PaddingTop = UDim.new(0, Theme.Spacing.Small),
						PaddingBottom = UDim.new(0, Theme.Spacing.Small),
					}),
					create("UIListLayout")({
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Label({
						Name = "Title",
						Text = function()
							return hitLine().Title
						end,
						Size = UDim2.fromOffset(0, 0),
						AutomaticSize = Enum.AutomaticSize.XY,
						Font = Theme.Fonts.Heavy,
						Color = Theme.Colors.HitLine,
						Transparency = function()
							return 1 - shown()
						end,
						Wrapped = false,
						LayoutOrder = 1,
					}),
					Label({
						Name = "Detail",
						Text = function()
							return hitLine().Detail
						end,
						Size = UDim2.fromOffset(0, 0),
						AutomaticSize = Enum.AutomaticSize.XY,
						TextSize = Theme.TextSize.Caption,
						Color = Theme.Colors.TextSoft,
						Transparency = function()
							return 1 - shown()
						end,
						Visible = function()
							return hitLine().Detail ~= ""
						end,
						Wrapped = false,
						LayoutOrder = 2,
					}),
				},
			}),
		},
	})
end

return Status
