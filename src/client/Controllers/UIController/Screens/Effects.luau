--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Images = require(ReplicatedStorage.Assets.Images)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Backdrop = require(script.Parent.Parent.Widgets.Backdrop)

local create = Vide.create

local flashColor = Color3.fromRGB(96, 44, 160)
local vignetteDepth = 0.08
local bleed = Theme.SafeAreaBleed

type Side = "Front" | "Back" | "Left" | "Right"

local function edge(name: string, side: Side, alpha: () -> number, color: Color3, depth: number): GuiObject
	local horizontal = side == "Left" or side == "Right"
	local rotation = if side == "Front"
		then 90
		elseif side == "Back" then -90
		elseif side == "Left" then 0
		else 180
	return create("Frame")({
		Name = name,
		AnchorPoint = if side == "Right"
			then Vector2.new(1, 0)
			elseif side == "Back" then Vector2.new(0, 1)
			else Vector2.new(0, 0),
		Position = if side == "Right"
			then UDim2.new(1, bleed, 0, -bleed)
			elseif side == "Back" then UDim2.new(0, -bleed, 1, bleed)
			else UDim2.fromOffset(-bleed, -bleed),
		Size = if horizontal
			then UDim2.new(depth, bleed, 1, bleed * 2)
			else UDim2.new(1, bleed * 2, depth, bleed),
		BackgroundColor3 = color,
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
				Rotation = rotation,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.6, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		},
	})
end

local sides: { [number]: string } = { "Front", "Right", "Back", "Left" }

local function scopeOverlay(shown: () -> boolean): GuiObject
	local function side(name: string, anchor: number): GuiObject
		return create("Frame")({
			Name = name,
			AnchorPoint = Vector2.new(1 - anchor, 0.5),
			Position = UDim2.fromScale(anchor, 0.5),
			Size = UDim2.new(0, 4000, 1, bleed * 2),
			BackgroundColor3 = Theme.Colors.Backdrop,
			BorderSizePixel = 0,
		})
	end
	local function hair(size: UDim2): GuiObject
		return create("Frame")({
			Name = "Hair",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = size,
			BackgroundColor3 = Theme.Colors.Backdrop,
			BorderSizePixel = 0,
		})
	end
	return create("ImageLabel")({
		Name = "Scope",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, bleed * 2, 1, bleed * 2),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundTransparency = 1,
		Image = Images.Icons.Scope,
		Visible = shown,
		[1] = {
			side("Left", 0),
			side("Right", 1),
			hair(UDim2.new(1, 0, 0, 2)),
			hair(UDim2.new(0, 2, 1, 0)),
			hair(UDim2.new(0.1, 0, 0, 6)),
			hair(UDim2.new(0, 6, 0.1, 0)),
		},
	})
end

local Effects: Types.Screen = {
	Layer = "Overlay",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local sandbox = context.Controllers.SandboxController
		local hurt, hurtTween = VideRipple.useTween(0, { duration = 0.5, easing = "sineInOut" })
		local black, blackTween = VideRipple.useTween(0, { duration = 0.22, easing = "quadOut" })
		local flashes: { [string]: VideRipple.Tween<number> } = {}
		local alphas: { [string]: () -> number } = {}
		for _, side in sides do
			local alpha, tween = VideRipple.useTween(0, { duration = 0.27, easing = "quadOut" })
			flashes[side] = tween
			alphas[side] = alpha
		end
		local seenFlash = 0

		Vide.effect(function()
			hurtTween:setGoal(sandbox:GetHurt())
		end)
		Vide.effect(function()
			local current = sandbox:GetFlash()
			if current.Stamp == seenFlash or current.Stamp == 0 then
				return
			end
			seenFlash = current.Stamp
			local tween = flashes[sides[current.Side] or "Front"]
			tween:setGoal(0.5, { duration = 0.08, easing = "quadOut" })
			task.delay(0.08, function()
				tween:setGoal(0, { duration = 0.27, easing = "quadIn" })
			end)
		end)
		Vide.effect(function()
			local alpha, seconds = sandbox:GetFade()
			blackTween:setGoal(
				alpha,
				{ duration = math.max(seconds, 0.01), easing = if alpha > 0 then "quadOut" else "quadIn" }
			)
		end)

		local function vignette(): number
			return hurt() * (1 - 0.62)
		end

		local scoped = Vide.source(false)
		local player = Players.LocalPlayer
		if player then
			local function read()
				local value = player:GetAttribute("Scoped")
				scoped(value == true or (type(value) == "number" and value > 0))
			end
			read()
			Vide.cleanup(player:GetAttributeChangedSignal("Scoped"):Connect(read))
		end

		return create("Frame")({
			Name = "Effects",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Interactable = false,
			[1] = {
				edge("HurtTop", "Front", vignette, Theme.Colors.Hurt, vignetteDepth),
				edge("HurtBottom", "Back", vignette, Theme.Colors.Hurt, vignetteDepth),
				edge("HurtLeft", "Left", vignette, Theme.Colors.Hurt, vignetteDepth),
				edge("HurtRight", "Right", vignette, Theme.Colors.Hurt, vignetteDepth),
				edge("FlashFront", "Front", alphas["Front"], flashColor, 0.16),
				edge("FlashBack", "Back", alphas["Back"], flashColor, 0.16),
				edge("FlashLeft", "Left", alphas["Left"], flashColor, 0.12),
				edge("FlashRight", "Right", alphas["Right"], flashColor, 0.12),
				scopeOverlay(function()
					return scoped()
				end),
				Backdrop({
					Name = "Fade",
					Transparency = function()
						return 1 - black()
					end,
				}),
			},
		})
	end,
}

return Effects
