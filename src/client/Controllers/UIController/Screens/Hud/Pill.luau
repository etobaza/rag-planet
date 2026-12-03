--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Cue = require(script.Parent.Parent.Parent.Cue)
local Unlocks = require(script.Parent.Parent.Parent.Unlocks)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Icon = require(script.Parent.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local State = require(script.Parent.State)

local create = Vide.create

local Pill = {}

function Pill.Render(state: State.State, layoutOrder: number): GuiObject
	local context = state.Context
	local kos = context.Data({ "Kos" })
	local function total(): number
		local value = kos()
		return if type(value) == "number" then value else 0
	end
	local flash, flashTween = VideRipple.useTween(0, { duration = 0.35, easing = "quadOut" })
	local done, doneTween = VideRipple.useTween(0, { duration = 0.45, easing = "quadIn" })
	local fill, fillTween = VideRipple.useTween(0, { duration = Theme.Motion.BarSeconds, easing = "quadOut" })
	local lastTotal: number? = nil
	local lastGoal: number? = nil

	Vide.effect(function()
		local value = total()
		local row, previous = Ladder.Next(value)
		local goal = if row then row.Kos else previous
		local ratio = if row then (value - previous) / math.max(1, row.Kos - previous) else 1
		if lastTotal and value > lastTotal then
			flashTween:setPosition(1)
			flashTween:setGoal(0)
			Cue.Play("Ko")
		end
		if lastGoal and goal ~= lastGoal then
			fillTween:setPosition(1)
			doneTween:setPosition(1)
			task.delay(0.7, function()
				doneTween:setGoal(0)
				fillTween:setGoal(ratio)
			end)
			Cue.Play("Reward")
		else
			fillTween:setGoal(ratio)
		end
		lastTotal, lastGoal = value, goal
	end)

	local function row(): Ladder.Row?
		local next = Ladder.Next(total())
		return next
	end

	return create("TextButton")({
		Name = "KoPill",
		Size = function()
			return if state.Compact() then UDim2.fromOffset(220, 56) else UDim2.fromOffset(280, 66)
		end,
		LayoutOrder = layoutOrder,
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Tile,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Activated = function()
			Cue.Play("Click")
			state.Ui:Toggle("Progress")
		end,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			create("UIPadding")({
				PaddingLeft = UDim.new(0, Theme.Spacing.Medium),
				PaddingRight = UDim.new(0, Theme.Spacing.Medium),
				PaddingTop = UDim.new(0, Theme.Spacing.Small),
				PaddingBottom = UDim.new(0, Theme.Spacing.Small),
			}),
			Icon({
				Name = "Ko",
				Icon = "Ko",
				Size = UDim2.fromOffset(30, 30),
				Position = UDim2.fromOffset(0, 0),
				Color = Theme.Colors.Gold,
			}),
			Label({
				Name = "Goal",
				Text = function()
					return string.upper(Unlocks.Goal(row()))
				end,
				Position = UDim2.fromOffset(38, 0),
				Size = UDim2.new(1, -38, 0, 22),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				Wrapped = false,
			}),
			Label({
				Name = "Count",
				Text = function()
					local current = row()
					return if current then `{total()}/{current.Kos}` else tostring(total())
				end,
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.fromScale(1, 1),
				Size = UDim2.fromOffset(84, 20),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Font = Theme.Fonts.Heavy,
				XAlignment = Enum.TextXAlignment.Right,
				Color = function()
					return Theme.Colors.TextSoft:Lerp(Theme.Colors.Positive, flash())
				end,
				Wrapped = false,
			}),
			create("Frame")({
				Name = "Track",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 38, 1, -5),
				Size = UDim2.new(1, -38 - 90, 0, 10),
				BackgroundColor3 = Theme.Colors.Text,
				BackgroundTransparency = Theme.Transparency.Track,
				BorderSizePixel = 0,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
					create("Frame")({
						Name = "Fill",
						Size = function()
							return UDim2.fromScale(math.clamp(fill(), 0, 1), 1)
						end,
						BackgroundColor3 = function()
							return Theme.Colors.Accent:Lerp(Theme.Colors.Positive, done())
						end,
						BorderSizePixel = 0,
						[1] = { create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }) },
					}),
				},
			}),
		},
	})
end

return Pill
