--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local EventsConfig = require(ReplicatedStorage.Config.Events)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Prices = require(script.Parent.Parent.Prices)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.UsePasses)
local Button = require(script.Parent.Parent.Widgets.Button)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local EventIcons = require(script.Parent.Parent.EventIcons)
local Label = require(script.Parent.Parent.Widgets.Label)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Panel = require(script.Parent.Parent.Widgets.Panel)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(168, 28, 94), Color3.fromRGB(133, 21, 74))
local tierColors: { [string]: Color3 } = {
	Cheap = Color3.fromRGB(63, 214, 122),
	Mid = Color3.fromRGB(232, 188, 74),
	Big = Color3.fromRGB(239, 91, 75),
}
local resultText: { [number]: string } = {
	[EventsConfig.Results.Started] = "Event started!",
	[EventsConfig.Results.Queued] = "Event queued, it starts next.",
	[EventsConfig.Results.Busy] = "Too many events are waiting. Try again soon.",
	[EventsConfig.Results.NoCharge] = "You need a charge for that event.",
	[EventsConfig.Results.Unknown] = "That event can't start right now.",
	[EventsConfig.Results.Limited] = "Slow down a moment and try again.",
}

local Events: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local controller = context.Controllers.EventController
		local ui = context.Controllers.UIController
		local saved = context.Data({ "Settings" })
		local charges = context.Data({ "Events" })
		local passes = UsePasses()
		local catalog: { EventsConfig.Event } = controller:Catalog()
		local selected = Vide.source(catalog[1])
		local busy = Vide.source(false)

		local function hidden(event: EventsConfig.Event): boolean
			return event.Phobia ~= nil and Requests.SettingValue(saved(), event.Phobia) == true
		end
		local function held(event: EventsConfig.Event): (number, number)
			local data = charges()
			local own = if type(data) == "table" and type(data.Charges) == "table"
				then data.Charges[event.Key] or 0
				else 0
			return own, if type(data) == "table" then data.Any or 0 else 0
		end
		local function status(event: EventsConfig.Event): string
			if Ladder.Unlimited(Ladder.Perks(passes()), event.Key) then
				return "Unlimited"
			end
			if controller:FreeToday().Key == event.Key then
				return "Free today"
			end
			local own, any = held(event)
			return `You have {own} + {any} any`
		end
		local function ready(event: EventsConfig.Event): boolean
			local own, any = held(event)
			return own + any > 0
				or Ladder.Unlimited(Ladder.Perks(passes()), event.Key)
				or controller:FreeToday().Key == event.Key
		end
		local function offer(event: EventsConfig.Event)
			if not Requests.Buy("Product", `Event.{event.Key}.1`) then
				ui:Toast("This purchase isn't available yet.", "Bad")
			end
		end

		local tiles: { any } = {
			create("UIGridLayout")({
				CellSize = UDim2.new(1 / 3, -6, 0, 88),
				CellPadding = UDim2.fromOffset(6, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("UIPadding")({ PaddingRight = UDim.new(0, 8) }),
		}
		for index, event in catalog do
			table.insert(
				tiles,
				create("TextButton")({
					Name = event.Key,
					LayoutOrder = index,
					BackgroundColor3 = function()
						return if selected() == event then Theme.Colors.Selected else Theme.Colors.Background
					end,
					BackgroundTransparency = function()
						return if selected() == event then 0.1 else Theme.Transparency.Card
					end,
					BorderSizePixel = 0,
					AutoButtonColor = false,
					Text = "",
					Visible = function()
						return not hidden(event)
					end,
					Activated = function()
						selected(event)
					end,
					[1] = {
						create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
						create("Frame")({
							Name = "Tier",
							Size = UDim2.new(1, 0, 0, 4),
							BackgroundColor3 = tierColors[(event :: any).Tier] or Theme.Colors.Text,
							BorderSizePixel = 0,
						}),
						Icon({
							Icon = EventIcons((event :: any).Key),
							AnchorPoint = Vector2.new(0.5, 0),
							Position = UDim2.new(0.5, 0, 0, 10),
							Size = UDim2.fromOffset(36, 36),
							Color = function()
								return if selected() == event
									then Theme.Colors.SelectedText
									else Theme.Colors.Text
							end,
						}),
						Label({
							Name = "Name",
							Text = string.upper(event.Name),
							AnchorPoint = Vector2.new(0.5, 1),
							Position = UDim2.new(0.5, 0, 1, -6),
							Size = UDim2.new(1, -8, 0, 22),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Heavy,
							Color = function()
								return if selected() == event
									then Theme.Colors.SelectedText
									else Theme.Colors.Text
							end,
							XAlignment = Enum.TextXAlignment.Center,
							Wrapped = false,
						}),
					},
				})
			)
		end

		local function buy(count: number): GuiObject
			return Button({
				Name = `Buy{count}`,
				Text = function()
					return `x{count} {Prices.Text("Product", `Event.{selected().Key}.{count}`)}`
				end,
				Style = "Robux",
				Size = UDim2.new(1 / 3, -4, 0, 40),
				TextSize = Theme.TextSize.Caption,
				LayoutOrder = count,
				Activated = function()
					if not Requests.Buy("Product", `Event.{Vide.untrack(selected).Key}.{count}`) then
						ui:Toast("This purchase isn't available yet.", "Bad")
					end
				end,
			})
		end

		return Modal({
			Context = context,
			Title = "Events",
			Icon = "Events",
			Tint = tint,
			Size = Vector2.new(720, 400),
			Stat = function()
				return `Free today: {controller:FreeToday().Name}`
			end,
			Children = {
				create("ScrollingFrame")({
					Name = "Grid",
					Size = UDim2.new(1, -282, 1, 0),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					[1] = tiles,
				}),
				Panel({
					Name = "Detail",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.new(0, 272, 1, 0),
					Children = {
						create("UIPadding")({
							PaddingLeft = UDim.new(0, 10),
							PaddingRight = UDim.new(0, 10),
							PaddingTop = UDim.new(0, 10),
							PaddingBottom = UDim.new(0, 10),
						}),
						create("UIListLayout")({
							Padding = UDim.new(0, Theme.Spacing.Small),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Label({
							Name = "Name",
							Text = function()
								return string.upper(selected().Name)
							end,
							TextSize = Theme.TextSize.Heading,
							Font = Theme.Fonts.Heavy,
							LayoutOrder = 1,
						}),
						Label({
							Name = "Blurb",
							Text = function()
								return selected().Blurb
							end,
							TextSize = Theme.TextSize.Caption,
							Color = Theme.Colors.TextSoft,
							LayoutOrder = 2,
						}),
						Label({
							Name = "Status",
							Text = function()
								return status(selected())
							end,
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Heavy,
							Color = Theme.Colors.Gold,
							LayoutOrder = 3,
						}),
						Button({
							Name = "Use",
							Text = function()
								local event = selected()
								return if busy()
									then "Starting..."
									elseif ready(event) then "Start"
									else `Start {Prices.Text("Product", `Event.{event.Key}.1`)}`
							end,
							Style = function()
								return if ready(selected()) then "Primary" else "Robux"
							end,
							Size = UDim2.new(1, 0, 0, 52),
							LayoutOrder = 4,
							Disabled = function()
								return busy()
							end,
							Activated = function()
								local event = Vide.untrack(selected)
								local stocked = Vide.untrack(function(): boolean
									return ready(event)
								end)
								if not stocked then
									offer(event)
									return
								end
								busy(true)
								task.spawn(function()
									local result = controller:Request(event.Id)
									busy(false)
									local good = result == EventsConfig.Results.Started
										or result == EventsConfig.Results.Queued
									if result == EventsConfig.Results.NoCharge then
										offer(event)
										return
									end
									ui:Toast(
										resultText[result] or resultText[EventsConfig.Results.Unknown],
										if good then "Good" else "Bad"
									)
									if good then
										context.Close(context.Name)
									end
								end)
							end,
						}),
						create("Frame")({
							Name = "Packs",
							Size = UDim2.new(1, 0, 0, 40),
							BackgroundTransparency = 1,
							LayoutOrder = 5,
							[1] = {
								create("UIListLayout")({
									FillDirection = Enum.FillDirection.Horizontal,
									Padding = UDim.new(0, 6),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								buy(1),
								buy(3),
								buy(6),
							},
						}),
						Button({
							Name = "Unlimited",
							Text = function()
								return `Unlimited events {Prices.Text("Pass", "UnlimitedEvents")}`
							end,
							Style = "Robux",
							Size = UDim2.new(1, 0, 0, 40),
							TextSize = Theme.TextSize.Caption,
							LayoutOrder = 6,
							Visible = function()
								return Ladder.Perks(passes()).Events ~= true
							end,
							Activated = function()
								if not Requests.Buy("Pass", "UnlimitedEvents") then
									ui:Toast("This purchase isn't available yet.", "Bad")
								end
							end,
						}),
					},
				}),
			},
		})
	end,
}

return Events
