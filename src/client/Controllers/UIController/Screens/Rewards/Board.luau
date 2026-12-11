--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Calendar = require(ReplicatedStorage.Progress.Calendar)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Requests = require(script.Parent.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.Parent.UsePasses)
local Button = require(script.Parent.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Parent.Widgets.Label)
local Day = require(script.Parent.Day)
local Prize = require(script.Parent.Prize)

local create = Vide.create

export type Props = {
	Context: Types.Context,
	Active: () -> boolean,
	Name: string?,
	Position: UDim2?,
	Size: UDim2?,
	Visible: (() -> boolean)?,
}

type Saved = { Days: number, Last: number, Streak: number }

local statusHeight = 30
local actionHeight = 58
local gap = Theme.Spacing.Small
local rowTrim = (statusHeight + actionHeight + gap * 3) / 2
local cycle = 3.6
local weeks = Calendar.Length // Calendar.Week
local empty: Saved = table.freeze({ Days = 0, Last = 0, Streak = 0 })
local nothing: { [string]: boolean } = table.freeze({})

local function clock(seconds: number): string
	return string.format("%02d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
end

local function flags(value: any, key: string?): { [string]: boolean }
	local found = if key and type(value) == "table" then value[key] else value
	return if type(found) == "table" then found else nothing
end

local function useOwner(context: Types.Context): Calendar.Owner
	local owned = context.Data({ "Tools", "Owned" })
	local cosmetics = context.Data({ "Cosmetics" })
	local passes = UsePasses()
	return {
		Tool = function(key: string): boolean
			local tool = Tools.ByKey[key]
			return Ladder.Owns(flags(owned()), passes(), key, if tool then tool.Family else "")
		end,
		Title = function(key: string): boolean
			return flags(cosmetics(), "Titles")[key] == true
		end,
		Skin = function(key: string): boolean
			return flags(cosmetics(), "Skins")[key] == true
		end,
		Unlimited = function(event: string): boolean
			return Ladder.Unlimited(Ladder.Perks(passes()), event)
		end,
	}
end

local function Board(props: Props): GuiObject
	local context = props.Context
	local ui = context.Controllers.UIController
	local calendar = context.Data({ "Calendar" })
	local owner = useOwner(context)
	local now = Vide.source(os.time())
	local view = Vide.source(nil :: number?)
	local busy = Vide.source(false)
	local phase, phaseTween = VideRipple.useTween(0, { duration = cycle, easing = "linear" })

	local ticker: thread? = nil
	Vide.effect(function()
		local active = props.Active()
		phaseTween:configure({ duration = cycle, repeats = if active then math.huge else 1 })
		phaseTween:setPosition(0)
		phaseTween:setGoal(if active then 1 else 0)
		if active and not ticker then
			ticker = task.spawn(function()
				while true do
					now(os.time())
					task.wait(1)
				end
			end)
		elseif not active then
			if ticker then
				task.cancel(ticker)
				ticker = nil
			end
			view(nil)
		end
	end)
	Vide.cleanup(function()
		if ticker then
			task.cancel(ticker)
		end
	end)

	local function saved(): Saved
		local data = calendar()
		return if type(data) == "table" then data else empty
	end
	local function today(): number
		return Daily.Day(now())
	end
	local function ready(): boolean
		return type(calendar()) == "table" and Calendar.Ready(saved().Last, today())
	end
	local function done(): number
		local data = saved()
		return Calendar.Done(data.Days, data.Last, today())
	end
	local function home(): number
		local focus = if ready() then done() else math.max(done() - 1, 0)
		return math.min(focus // Calendar.Week, weeks - 1)
	end
	local function week(): number
		return view() or home()
	end
	local function streak(): number
		local data = saved()
		return Calendar.Running(data.Streak or 0, data.Last, today())
	end
	local function bonus(): number
		local data = saved()
		local nextStreak = if ready()
			then Calendar.Streak(data.Streak or 0, data.Last, today())
			else (data.Streak or 0) + 1
		return Calendar.Bonus(nextStreak)
	end
	local function teaser(): string
		if week() ~= home() then
			return `WEEK {week() + 1} OF {weeks}`
		end
		local base = done() % Calendar.Length
		local jackpot = (base // Calendar.Week + 1) * Calendar.Week
		local wait = jackpot - base - (if ready() then 1 else 0)
		local name = string.upper(Prize.Of(jackpot, owner).Name)
		return if wait <= 0
			then `{name} TODAY`
			elseif wait == 1 then `{name} TOMORROW`
			else `{name} IN {wait} DAYS`
	end

	local function claim()
		if Vide.untrack(busy) or not Vide.untrack(ready) then
			return
		end
		local index = Vide.untrack(done) + 1
		local summary = Vide.untrack(function()
			return Prize.Summary(Prize.Of(index, owner), bonus())
		end)
		busy(true)
		task.spawn(function()
			local problem = Requests.Progress("Calendar", 0)
			busy(false)
			if problem then
				ui:Toast(problem, "Bad")
			else
				view(nil)
				ui:Toast(`Day {index}: {summary}`, "Good")
			end
		end)
	end

	local function day(slot: number, wide: boolean, size: UDim2): GuiObject
		local function index(): number
			return week() * Calendar.Week + slot
		end
		local card: Day.Props = {
			Name = `Day{slot}`,
			Size = size,
			LayoutOrder = slot,
			Day = index,
			Prize = function()
				local at = index()
				return if at <= done() then Prize.Past(at) else Prize.Of(at, owner)
			end,
			State = function(): Day.State
				local at, claimed = index(), done()
				return if at <= claimed
					then "Claimed"
					elseif at > claimed + 1 then "Ahead"
					elseif ready() then "Today"
					else "Next"
			end,
			Phase = phase,
			Claim = claim,
		}
		return if wide then Day.Jackpot(card) else Day.Card(card)
	end

	local function row(name: string, order: number, cards: { GuiObject }): GuiObject
		return create("Frame")({
			Name = name,
			Size = UDim2.new(1, 0, 0.5, -rowTrim),
			LayoutOrder = order,
			BackgroundTransparency = 1,
			[1] = {
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, gap),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				cards,
			},
		})
	end

	local quarter = UDim2.new(0.25, -gap * 3 / 4, 1, 0)
	local half = UDim2.new(0.5, -gap / 2, 1, 0)
	local first: { GuiObject } = {}
	for slot = 1, 4 do
		table.insert(first, day(slot, false, quarter))
	end

	return create("Frame")({
		Name = props.Name or "Board",
		Position = props.Position,
		Size = props.Size or UDim2.fromScale(1, 1),
		Visible = props.Visible,
		BackgroundTransparency = 1,
		[1] = {
			create("UIListLayout")({
				Padding = UDim.new(0, gap),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("Frame")({
				Name = "Status",
				Size = UDim2.new(1, 0, 0, statusHeight),
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				[1] = {
					create("Frame")({
						Name = "Streak",
						Size = UDim2.fromScale(0, 1),
						AutomaticSize = Enum.AutomaticSize.X,
						BackgroundTransparency = 1,
						[1] = {
							create("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								VerticalAlignment = Enum.VerticalAlignment.Center,
								Padding = UDim.new(0, gap),
								SortOrder = Enum.SortOrder.LayoutOrder,
							}),
							create("ImageLabel")({
								Name = "Flame",
								Size = UDim2.fromOffset(statusHeight, statusHeight),
								LayoutOrder = 1,
								BackgroundTransparency = 1,
								Image = Prize.Streak.Image,
								ImageRectOffset = Prize.Streak.Offset,
								ImageRectSize = Prize.Streak.Size,
								ImageTransparency = function()
									return if streak() > 0 then 0 else 0.6
								end,
								ScaleType = Enum.ScaleType.Fit,
							}),
							Label({
								Name = "Days",
								Text = function()
									local days = streak()
									return if days > 0 then `{days}-DAY STREAK` else "START A STREAK"
								end,
								Size = UDim2.fromScale(0, 1),
								AutomaticSize = Enum.AutomaticSize.X,
								Font = Theme.Fonts.Heavy,
								Wrapped = false,
								LayoutOrder = 2,
							}),
							Label({
								Name = "Bonus",
								Text = function()
									return `+{bonus()} KOs`
								end,
								Visible = function()
									return bonus() > 0
								end,
								Size = UDim2.fromScale(0, 1),
								AutomaticSize = Enum.AutomaticSize.X,
								TextSize = Theme.TextSize.Caption,
								Font = Theme.Fonts.Heavy,
								Color = Theme.Colors.Gold,
								Wrapped = false,
								LayoutOrder = 3,
							}),
						},
					}),
					Label({
						Name = "Teaser",
						Text = teaser,
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.fromScale(1, 0),
						Size = UDim2.fromScale(0.5, 1),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Caption,
						Font = Theme.Fonts.Heavy,
						Color = Theme.Colors.Gold,
						XAlignment = Enum.TextXAlignment.Right,
						Wrapped = false,
					}),
				},
			}),
			row("First", 2, first),
			row("Second", 3, { day(5, false, quarter), day(6, false, quarter), day(7, true, half) }),
			create("Frame")({
				Name = "Actions",
				Size = UDim2.new(1, 0, 0, actionHeight),
				LayoutOrder = 4,
				BackgroundTransparency = 1,
				[1] = {
					Button({
						Name = "Earlier",
						Icon = "Back",
						Style = "Secondary",
						Size = UDim2.fromOffset(actionHeight, actionHeight),
						Sound = "Tab",
						Disabled = function()
							return week() <= 0
						end,
						Activated = function()
							view(math.max(Vide.untrack(week) - 1, 0))
						end,
					}),
					Button({
						Name = "Claim",
						Position = UDim2.fromOffset(actionHeight + gap, 0),
						Size = UDim2.new(1, -(actionHeight + gap) * 2, 1, 0),
						Text = function()
							if ready() then
								return `Claim day {done() + 1}`
							elseif type(calendar()) ~= "table" then
								return "Loading"
							end
							return `Next reward in {clock(86400 - now() % 86400)}`
						end,
						Style = function(): Theme.Kind
							return if ready() then "Primary" else "Locked"
						end,
						Disabled = function()
							return busy() or not ready()
						end,
						Activated = claim,
					}),
					Button({
						Name = "Later",
						Icon = "Forward",
						Style = "Secondary",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.fromScale(1, 0),
						Size = UDim2.fromOffset(actionHeight, actionHeight),
						Sound = "Tab",
						Disabled = function()
							return week() >= weeks - 1
						end,
						Activated = function()
							view(math.min(Vide.untrack(week) + 1, weeks - 1))
						end,
					}),
				},
			}),
		},
	})
end

return Board
