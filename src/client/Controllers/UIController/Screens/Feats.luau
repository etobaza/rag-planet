--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Packets = require(ReplicatedStorage.Packets)
local Progress = require(ReplicatedStorage.Config.Progress)
local FeatLadder = require(ReplicatedStorage.Progress.FeatLadder)
local Input = require(script.Parent.Parent.Input)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)

local create = Vide.create

type Entry = { Feat: Progress.Feat, Points: number }

local rules = Progress.FeatRules
local windowSlack = 0.25
local bankSeconds = 1.1
local fadeSeconds = 0.35

local tierFills: { ColorSequence } = {
	ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(110, 214, 255)),
	ColorSequence.new(Color3.fromRGB(255, 247, 200), Color3.fromRGB(240, 176, 40)),
	ColorSequence.new(Color3.fromRGB(255, 238, 120), Color3.fromRGB(255, 84, 30)),
}
local tierTints: { Color3 } = {
	Color3.fromRGB(150, 226, 255),
	Theme.Colors.Gold,
	Color3.fromRGB(255, 132, 64),
}
local tierScales = { 1, 1.05, 1.12 }
local roundRow = 6 * 62 + 5 * Theme.Spacing.Small
local flyButton = 66
local popScale = 1.25

local function grouped(value: number): string
	local text = tostring(math.round(value))
	local tail = ""
	while #text > 3 do
		tail = "," .. string.sub(text, -3) .. tail
		text = string.sub(text, 1, -4)
	end
	return text .. tail
end

local function text(props: {
	Name: string,
	Text: () -> string,
	TextSize: number,
	Color: (() -> Color3)?,
	Transparency: () -> number,
	Stroke: number,
	LayoutOrder: number?,
	Visible: (() -> boolean)?,
	Fill: (() -> ColorSequence)?,
}): GuiObject
	return create("TextLabel")({
		Name = props.Name,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Text = props.Text,
		TextSize = props.TextSize,
		FontFace = Theme.Fonts.Heavy,
		TextColor3 = props.Color or Theme.Colors.Text,
		TextTransparency = props.Transparency,
		LayoutOrder = props.LayoutOrder,
		Visible = props.Visible,
		[1] = {
			create("UIStroke")({
				Color = Theme.Colors.Outline,
				Thickness = props.Stroke,
				Transparency = props.Transparency,
			}),
			if props.Fill
				then create("UIGradient")({
					Color = props.Fill,
					Rotation = 90,
				})
				else nil,
		},
	})
end

local Feats: Types.Screen = {
	Layer = "Hud",
	StartsOpen = true,
	Render = function(context: Types.Context): GuiObject
		local audio = context.Controllers.AudioController
		local device = Input.UseDevice()
		local enabled = context.Data({ "Settings", "HitLines" })
		local headline = Vide.source(nil :: Entry?)
		local chain = Vide.source(0)
		local total = Vide.source(0)
		local banked = Vide.source(false)

		local shown, shownTween = VideRipple.useTween(0, { duration = 0.08, easing = "quadOut" })
		local pop, popSpring = VideRipple.useSpring(1, { frequency = 3.2, dampingRatio = 0.42 })
		local count, countTween = VideRipple.useTween(1, { duration = 0.5, easing = "quadOut" })
		local comboPop, comboSpring = VideRipple.useSpring(1, { frequency = 4, dampingRatio = 0.45 })
		local tally, tallyTween = VideRipple.useTween(0, { duration = 0.45, easing = "quadOut" })
		local window, windowTween = VideRipple.useTween(0, { duration = rules.ComboGap, easing = "linear" })

		local timer: thread? = nil
		local function schedule(seconds: number, callback: () -> ())
			if timer then
				task.cancel(timer)
			end
			timer = task.delay(seconds, function()
				timer = nil
				callback()
			end)
		end
		Vide.cleanup(function()
			if timer then
				task.cancel(timer)
			end
		end)

		local function clear()
			headline(nil)
			chain(0)
			banked(false)
		end
		local function fade()
			shownTween:setGoal(0, { duration = fadeSeconds, easing = "quadIn" })
			schedule(fadeSeconds, clear)
		end
		local function expire()
			local streak = Vide.untrack(chain)
			if streak < 2 then
				fade()
				return
			end
			banked(true)
			comboSpring:setPosition(1.45)
			audio:Play("UI", "FeatBank", nil, { Pitch = 1 + 0.03 * math.min(streak, 10) })
			schedule(bankSeconds, fade)
		end

		local function push(index: number, points: number, streak: number)
			local feat = Progress.Feats[index]
			if not feat or Vide.untrack(enabled) == false then
				return
			end
			headline({ Feat = feat, Points = points })
			chain(streak)
			banked(false)
			local sum = if streak > 1 then Vide.untrack(total) + points else points
			total(sum)
			if streak > 1 then
				tallyTween:setGoal(sum)
				comboSpring:setPosition(1.3)
			else
				tallyTween:setPosition(sum)
			end
			shownTween:setGoal(1, { duration = 0.08, easing = "quadOut" })
			popSpring:setPosition(popScale)
			countTween:setPosition(0)
			countTween:setGoal(1)
			windowTween:setPosition(1)
			windowTween:setGoal(0, { duration = rules.ComboGap + windowSlack, easing = "linear" })
			schedule(rules.ComboGap + windowSlack, expire)
			audio:Play("UI", "Feat", nil, { Pitch = 1 + 0.06 * (math.min(streak, 10) - 1) })
			if feat.Tier >= 2 then
				audio:Play("UI", "FeatBig", nil, {
					Volume = if feat.Tier == 3 then 1 else 0.55,
					Pitch = if feat.Tier == 3 then 0.92 else 1.12,
				})
			end
		end

		local event = Packets.FlightFeat.OnClientEvent
		if event then
			local connection = event:Connect(push)
			Vide.cleanup(function()
				connection:Disconnect()
			end)
		end

		local function tier(): number
			local entry = headline()
			return if entry then entry.Feat.Tier else 1
		end
		local function fadeFrom(base: number): () -> number
			return function()
				return 1 - (1 - base) * shown()
			end
		end
		return create("Frame")({
			Name = "Feats",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Interactable = false,
			Visible = function()
				return enabled() ~= false and headline() ~= nil
			end,
			[1] = {
				create("Frame")({
					Name = "Feed",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = function()
						if device() == "Touch" then
							return UDim2.new(
								0.5,
								(roundRow - flyButton) * context.Scale() / 2,
								0,
								Theme.Spacing.Small
							)
						end
						return UDim2.new(0.5, 0, 0, 50 + 64 * context.Scale())
					end,
					Size = UDim2.fromOffset(0, 0),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					[1] = {
						create("UIScale")({ Scale = context.Scale }),
						create("UIListLayout")({
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						create("Frame")({
							Name = "Callout",
							Size = UDim2.fromOffset(0, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
							BackgroundTransparency = 1,
							LayoutOrder = 1,
							[1] = {
								create("UIScale")({
									Scale = function()
										return pop() * tierScales[tier()]
									end,
								}),
								create("UIListLayout")({
									FillDirection = Enum.FillDirection.Horizontal,
									VerticalAlignment = Enum.VerticalAlignment.Center,
									Padding = UDim.new(0, Theme.Spacing.Small),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								text({
									Name = "Title",
									Text = function()
										local entry = headline()
										return if entry then entry.Feat.Text else ""
									end,
									TextSize = Theme.TextSize.Heading,
									Transparency = fadeFrom(0),
									Stroke = 2,
									LayoutOrder = 1,
									Fill = function()
										return tierFills[tier()]
									end,
								}),
								text({
									Name = "Points",
									Text = function()
										local entry = headline()
										return if entry then `+{grouped(entry.Points * count())}` else ""
									end,
									TextSize = Theme.TextSize.Body,
									Transparency = fadeFrom(0),
									Stroke = 2,
									LayoutOrder = 2,
								}),
								text({
									Name = "Multiplier",
									Text = function()
										return string.format("x%g", FeatLadder.Multiplier(chain()))
									end,
									TextSize = Theme.TextSize.Body,
									Color = function()
										return tierTints[tier()]
									end,
									Transparency = fadeFrom(0),
									Stroke = 2,
									LayoutOrder = 3,
									Visible = function()
										return chain() > 1
									end,
								}),
							},
						}),
						create("Frame")({
							Name = "Combo",
							Size = UDim2.fromOffset(0, 0),
							AutomaticSize = Enum.AutomaticSize.XY,
							BackgroundTransparency = 1,
							LayoutOrder = 2,
							Visible = function()
								return chain() > 1
							end,
							[1] = {
								create("UIScale")({ Scale = comboPop }),
								create("UIListLayout")({
									HorizontalAlignment = Enum.HorizontalAlignment.Center,
									Padding = UDim.new(0, 2),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								text({
									Name = "Streak",
									Text = function()
										if banked() then
											return `BANKED +{grouped(total())}`
										end
										return `COMBO {chain()}  ·  {grouped(tally())}`
									end,
									TextSize = Theme.TextSize.Caption,
									Color = function()
										return if banked() then Theme.Colors.Gold else Theme.Colors.Text
									end,
									Transparency = fadeFrom(0),
									Stroke = 1.5,
									LayoutOrder = 1,
								}),
								create("Frame")({
									Name = "Window",
									Size = UDim2.fromOffset(96, 3),
									BackgroundColor3 = Theme.Colors.Outline,
									BackgroundTransparency = fadeFrom(0.45),
									BorderSizePixel = 0,
									LayoutOrder = 2,
									Visible = function()
										return not banked()
									end,
									[1] = {
										create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
										create("Frame")({
											Name = "Fill",
											Size = function()
												return UDim2.fromScale(window(), 1)
											end,
											BackgroundColor3 = function()
												return tierTints[tier()]
											end,
											BackgroundTransparency = fadeFrom(0),
											BorderSizePixel = 0,
											[1] = {
												create("UICorner")({ CornerRadius = UDim.new(1, 0) }),
											},
										}),
									},
								}),
							},
						}),
					},
				}),
			},
		})
	end,
}

return Feats
