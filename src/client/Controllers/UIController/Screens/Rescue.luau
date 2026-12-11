--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Widgets.Label)

local create = Vide.create

local Rescue: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local rescue = context.Controllers.RescueController
		local function pin(): any
			return rescue:GetPin()
		end
		local shown, tween = VideRipple.useTween(0, { duration = 0.35, easing = "quadOut" })
		Vide.effect(function()
			tween:setGoal(if pin() then 1 else 0)
		end)
		local function fade(): number
			local current = pin()
			local base = if current and (current.Edge or current.Near) then 0 else 0.45
			return 1 - (1 - base) * shown()
		end
		return create("Frame")({
			Name = "Rescue",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Interactable = false,
			[1] = {
				create("Frame")({
					Name = "Ping",
					Visible = function()
						return shown() > 0.01
					end,
					Position = function()
						local current = pin()
						return if current
							then UDim2.fromScale(current.X, current.Y)
							else UDim2.fromScale(0.5, 0.5)
					end,
					Size = UDim2.fromOffset(0, 0),
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						Icon({
							Name = "Bearing",
							Icon = function()
								local current = pin()
								return if current and current.Edge then "EdgeArrow" else "Help"
							end,
							AnchorPoint = Vector2.new(0.5, 0.5),
							Size = UDim2.fromOffset(30, 30),
							Color = Theme.Colors.Negative,
							Transparency = fade,
							Rotation = function()
								local current = pin()
								return if current and current.Edge then current.Angle else 0
							end,
						}),
						Label({
							Name = "Range",
							Text = function()
								local current = pin()
								return if current then current.Text else ""
							end,
							Position = UDim2.fromOffset(0, 18),
							AnchorPoint = Vector2.new(0.5, 0),
							Size = UDim2.fromOffset(120, 22),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Heavy,
							Color = Theme.Colors.Negative,
							Transparency = fade,
							XAlignment = Enum.TextXAlignment.Center,
							Wrapped = false,
							Outlined = true,
						}),
					},
				}),
			},
		})
	end,
}

return Rescue
