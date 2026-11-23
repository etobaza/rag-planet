--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Images = require(ReplicatedStorage.Assets.Images)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)

local LensDust: Types.Screen = {
	Layer = "Overlay",
	StartsOpen = true,
	Insets = Enum.ScreenInsets.None,
	Render = function(context: Types.Context): GuiObject
		local level, spring = VideRipple.useSpring(0, { frequency = 0.9, dampingRatio = 1 })
		Vide.effect(function()
			spring:setGoal(context.Controllers.FlightController:GetGrit())
		end)
		local bleed = Theme.SafeAreaBleed * 2
		return Vide.create("ImageLabel")({
			Name = "LensDust",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, bleed, 1, bleed),
			BackgroundTransparency = 1,
			Image = Images.Effects.LensGrit,
			ImageColor3 = Theme.Colors.Text,
			ScaleType = Enum.ScaleType.Crop,
			Interactable = false,
			Visible = function()
				return level() > 0.01
			end,
			ImageTransparency = function()
				return 1 - math.clamp(level(), 0, 1) * 0.85
			end,
		})
	end,
}

return LensDust
