--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Backdrop = require(script.Parent.Parent.Widgets.Backdrop)
local Button = require(script.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Widgets.Label)

local create = Vide.create

local track = Color3.fromRGB(46, 46, 50)
local fill = Color3.fromRGB(150, 182, 208)
local tips = {
	"Grab a dummy with empty hands, then throw it.",
	"Every knockout counts toward your next tool.",
	"Press Revive to bring every dummy back.",
	"Scan a dummy to see what hurts.",
	"Fly anywhere in the city from the Travel window.",
	"Turn on player fights in Multiplayer to brawl with friends.",
}

local Loading: Types.Screen = {
	Layer = "Overlay",
	StartsOpen = true,
	Insets = Enum.ScreenInsets.None,
	Render = function(context: Types.Context): GuiObject
		local data = context.Controllers.DataController
		local steps = Vide.source(0)
		local tip = Vide.source(1)
		local progress, progressTween = VideRipple.useTween(0, { duration = 0.3, easing = "quadOut" })
		Vide.effect(function()
			progressTween:setGoal(steps() / 3)
		end)
		local function finish()
			context.Close(context.Name)
		end
		local thread = task.spawn(function()
			local player = Players.LocalPlayer
			local started = os.clock()
			while context.IsOpen() do
				local count = 1
				if data:IsLoaded() then
					count += 1
				end
				if player and player.Character then
					count += 1
				end
				steps(count)
				if count >= 3 and os.clock() - started > 0.8 then
					task.wait(0.3)
					finish()
					return
				end
				tip(math.floor((os.clock() - started) / 4) % #tips + 1)
				task.wait(0.25)
			end
		end)
		Vide.cleanup(function()
			task.cancel(thread)
		end)
		return create("Frame")({
			Name = "Loading",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			[1] = {
				Backdrop({
					Color = Color3.fromRGB(12, 13, 16),
					Transparency = function()
						return 1 - math.clamp(context.Progress(), 0, 1)
					end,
					Activated = function() end,
					Interactable = context.IsOpen,
				}),
				create("Frame")({
					Name = "Center",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.55),
					Size = UDim2.fromOffset(560, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							Padding = UDim.new(0, Theme.Spacing.Medium),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						create("Frame")({
							Name = "Track",
							Size = UDim2.new(1, 0, 0, 14),
							BackgroundColor3 = track,
							BorderSizePixel = 0,
							LayoutOrder = 1,
							[1] = {
								create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
								create("Frame")({
									Name = "Fill",
									Size = function()
										return UDim2.fromScale(progress(), 1)
									end,
									BackgroundColor3 = fill,
									BorderSizePixel = 0,
									[1] = { create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) },
								}),
							},
						}),
						Label({
							Name = "Tip",
							Text = function()
								return tips[tip()]
							end,
							TextSize = Theme.TextSize.Body,
							Color = Theme.Colors.TextSoft,
							XAlignment = Enum.TextXAlignment.Center,
							LayoutOrder = 2,
						}),
						Button({
							Name = "Skip",
							Text = "Skip",
							Style = "Secondary",
							Size = UDim2.fromOffset(160, 52),
							TextSize = Theme.TextSize.Caption,
							LayoutOrder = 3,
							Activated = finish,
						}),
					},
				}),
			},
		})
	end,
}

return Loading
