--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Images = require(ReplicatedStorage.Assets.Images)
local Flight = require(ReplicatedStorage.World.Flight)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Backdrop = require(script.Parent.Parent.Widgets.Backdrop)

local create = Vide.create
local bleed = Theme.SafeAreaBleed
local white = Color3.new(1, 1, 1)
local ember = Color3.fromRGB(255, 150, 70)
local scorch = Color3.fromRGB(255, 92, 24)
local cycle = 0.42

type Side = "Top" | "Bottom" | "Left" | "Right"

local function ramp(low: number, high: number, value: number): number
	return math.clamp((value - low) / (high - low), 0, 1)
end

local function lines(
	name: string,
	rush: () -> number,
	heat: () -> number,
	phase: () -> number,
	turn: number
): GuiObject
	return create("ImageLabel")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = 1 + 0.3 * phase()
			return UDim2.new(grow, bleed * 2 * grow, grow, bleed * 2 * grow)
		end,
		Rotation = turn,
		BackgroundTransparency = 1,
		Image = Images.Flight.SpeedLines,
		ImageColor3 = function()
			return white:Lerp(ember, heat())
		end,
		ImageTransparency = function()
			local wave = phase()
			return 1 - rush() * 0.6 * math.sin(wave * math.pi)
		end,
		ScaleType = Enum.ScaleType.Crop,
		Interactable = false,
		Visible = function()
			return rush() > 0.01
		end,
	})
end

local function edge(side: Side, alpha: () -> number): GuiObject
	local wide = side == "Left" or side == "Right"
	return create("Frame")({
		Name = side,
		AnchorPoint = if side == "Right"
			then Vector2.new(1, 0)
			elseif side == "Bottom" then Vector2.new(0, 1)
			else Vector2.zero,
		Position = if side == "Right"
			then UDim2.new(1, bleed, 0, -bleed)
			elseif side == "Bottom" then UDim2.new(0, -bleed, 1, bleed)
			else UDim2.fromOffset(-bleed, -bleed),
		Size = if wide then UDim2.new(0.22, bleed, 1, bleed * 2) else UDim2.new(1, bleed * 2, 0.26, bleed),
		BackgroundColor3 = scorch,
		BackgroundTransparency = function()
			return 1 - alpha()
		end,
		BorderSizePixel = 0,
		Interactable = false,
		Visible = function()
			return alpha() > 0.005
		end,
		[1] = {
			create("UIGradient")({
				Rotation = if side == "Top"
					then 90
					elseif side == "Bottom" then -90
					elseif side == "Left" then 0
					else 180,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.5, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		},
	})
end

local Rush: Types.Screen = {
	Layer = "World",
	StartsOpen = true,
	Insets = Enum.ScreenInsets.None,
	Render = function(context: Types.Context): GuiObject
		local flight = context.Controllers.FlightController
		local function dash(): (number, number)
			if flight and flight.GetDash then
				return flight:GetDash()
			end
			return 0, 0
		end
		local rushGoal = Vide.derive(function()
			local _, speed = dash()
			return math.round(ramp(Flight.Mach * 0.55, Flight.Mach * 1.15, speed) * 20) / 20
		end)
		local heatGoal = Vide.derive(function()
			local power = dash()
			return math.round(ramp(0.8, 0.97, power) * 20) / 20
		end)
		local rush, rushSpring = VideRipple.useSpring(0, { frequency = 1.1, dampingRatio = 1 })
		local heat, heatSpring = VideRipple.useSpring(0, { frequency = 0.8, dampingRatio = 1 })
		local phase, phaseTween = VideRipple.useTween(0, { duration = cycle, easing = "linear" })
		local echo, echoTween = VideRipple.useTween(0, { duration = cycle, easing = "linear" })
		local flash, flashTween = VideRipple.useTween(0, { duration = 0.05, easing = "quadOut" })
		local active = Vide.derive(function()
			return rushGoal() > 0
		end)
		local supersonic = false

		Vide.effect(function()
			rushSpring:setGoal(rushGoal())
		end)
		Vide.effect(function()
			heatSpring:setGoal(heatGoal())
		end)
		Vide.effect(function()
			local running = active()
			for index, tween in { phaseTween, echoTween } do
				tween:configure({ duration = cycle, repeats = if running then math.huge else 1 })
				tween:setPosition(if running then (index - 1) * 0.5 else 0)
				tween:setGoal(if running then 1 else 0)
			end
		end)
		Vide.effect(function()
			local _, speed = dash()
			local fast = speed >= Flight.Mach
			if fast and not supersonic then
				flashTween:setGoal(0.55, { duration = 0.05, easing = "quadOut" })
				task.delay(0.06, function()
					flashTween:setGoal(0, { duration = 0.8, easing = "quadIn" })
				end)
			end
			supersonic = fast
		end)

		local function glow(): number
			return heat() * (0.3 + 0.12 * math.sin(phase() * math.pi * 2))
		end

		return create("Frame")({
			Name = "Rush",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Interactable = false,
			[1] = {
				lines("Lines", rush, heat, phase, 0),
				lines("Echo", rush, heat, echo, 7),
				edge("Top", glow),
				edge("Bottom", glow),
				edge("Left", glow),
				edge("Right", glow),
				Backdrop({
					Name = "Boom",
					Color = white,
					Transparency = function()
						return 1 - flash()
					end,
				}),
			},
		})
	end,
}

return Rush
