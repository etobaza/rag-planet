--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local ReplicaClient = require(ReplicatedStorage.Packages.ReplicaClient)
local Progress = require(ReplicatedStorage.Config.Progress)
local Stickers = require(ReplicatedStorage.Config.Stickers)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local Bar = require(script.Parent.Parent.Widgets.Bar)
local Button = require(script.Parent.Parent.Widgets.Button)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Widgets.Label)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Panel = require(script.Parent.Parent.Widgets.Panel)
local Setting = require(script.Parent.Parent.Widgets.Setting)
local Tabs = require(script.Parent.Parent.Widgets.Tabs)
local Unlocks = require(script.Parent.Parent.Unlocks)

local create = Vide.create

local titleNames = { "None" }
local titleByKey: { [string]: string } = {}
for _, title in Progress.Titles do
	table.insert(titleNames, title.Name)
	titleByKey[title.Key] = title.Name
end

local tint = ColorSequence.new(Color3.fromRGB(32, 114, 66), Color3.fromRGB(24, 88, 52))
local tabs = { "Track", "Daily", "Calendar", "Gifts", "Stickers", "Ranks" }
local tabIcons = {
	Track = "Ko",
	Daily = "Daily",
	Calendar = "Calendar",
	Gifts = "PlaytimeGift",
	Stickers = "Sticker",
	Ranks = "Podium",
}
local boardNames = {
	Kos = "Most KOs",
	Time = "Most time",
	VipKos = "VIP KOs",
	VipTime = "VIP time",
	FlingWeek = "Best fling",
}

local tests: { [string]: Progress.Test } = {}
for _, test in Progress.Tests do
	tests[test.Id] = test
end

local function rewardText(reward: Progress.Reward?): string
	if not reward then
		return ""
	end
	local parts: { string } = {}
	if reward.Kos then
		table.insert(parts, `{reward.Kos} KOs`)
	end
	if reward.Event then
		table.insert(parts, `{reward.Count or 1} {Unlocks.Name("Event", reward.Event)}`)
	end
	if reward.Title then
		table.insert(parts, `title {titleByKey[reward.Title] or reward.Title}`)
	end
	if reward.Skin then
		table.insert(parts, `{Unlocks.Name("Skin", reward.Skin)} skin`)
	end
	if reward.Trial then
		table.insert(parts, `{reward.Trial // 60} min trial`)
	end
	if reward.StrongEvent then
		table.insert(parts, "big event")
	end
	return table.concat(parts, " + ")
end

local function clock(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", total // 3600, total % 3600 // 60)
end

local function scroller(name: string, visible: () -> boolean, children: { any }, layout: any?): GuiObject
	return create("ScrollingFrame")({
		Name = name,
		Position = UDim2.fromOffset(160, 0),
		Size = UDim2.new(1, -160, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageTransparency = 0.45,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = visible,
		[1] = {
			create("UIPadding")({ PaddingRight = UDim.new(0, 10) }),
			layout or create("UIListLayout")({
				Padding = UDim.new(0, Theme.Spacing.Small),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			children,
		},
	})
end

local function claim(ui: any, action: string, value: number?, success: string)
	task.spawn(function()
		local problem = Requests.Progress(action, value)
		if problem then
			ui:Toast(problem, "Bad")
		else
			ui:Toast(success, "Good")
		end
	end)
end

local function useBoards(): () -> { [string]: any }
	local data = Vide.source({} :: { [string]: any })
	local changed: any = nil
	local created = ReplicaClient.OnNew("Boards", function(replica: any)
		data(table.clone(replica.Data))
		if changed then
			changed:Disconnect()
		end
		changed = replica:OnChange(function()
			data(table.clone(replica.Data))
		end)
	end)
	Vide.cleanup(function()
		created:Disconnect()
		if changed then
			changed:Disconnect()
		end
	end)
	return function()
		return data()
	end
end

local ProgressScreen: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local ui = context.Controllers.UIController
		local tab = Vide.source("Track")
		local now = Vide.source(os.time())
		local kos = context.Data({ "Kos" })
		local daily = context.Data({ "Daily" })
		local calendar = context.Data({ "Calendar" })
		local gifts = context.Data({ "Gifts" })
		local stunts = context.Data({ "Stunts" })
		local settings = context.Data({ "Settings" })
		local titles = context.Data({ "Cosmetics", "Titles" })
		local function ownsTitle(index: number): boolean
			local owned = titles()
			local title = Progress.Titles[index]
			return index == 0 or (type(owned) == "table" and title ~= nil and owned[title.Key] == true)
		end
		local page = Vide.source(1)
		local boards = useBoards()

		local ticker: thread? = nil
		Vide.effect(function()
			if ticker then
				task.cancel(ticker)
				ticker = nil
			end
			if context.IsOpen() then
				now(os.time())
				ticker = task.spawn(function()
					while true do
						task.wait(20)
						now(os.time())
					end
				end)
			end
		end)
		Vide.cleanup(function()
			if ticker then
				task.cancel(ticker)
			end
		end)

		local function total(): number
			local value = kos()
			return if type(value) == "number" then value else 0
		end
		local function untilTomorrow(): number
			local t = now()
			return 86400 - t % 86400
		end

		local function buildTrack(): { any }
			local trackRows: { any } = {
				Panel({
					Name = "Summary",
					Size = UDim2.new(1, 0, 0, 74),
					LayoutOrder = -1,
					Children = {
						Icon({
							Icon = "Ko",
							Position = UDim2.fromOffset(12, 13),
							Size = UDim2.fromOffset(48, 48),
							Color = Theme.Colors.Gold,
						}),
						Label({
							Name = "Total",
							Text = function()
								return `{total()} KOs`
							end,
							Position = UDim2.fromOffset(72, 8),
							Size = UDim2.new(1, -84, 0, 30),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Heading,
							Font = Theme.Fonts.Heavy,
							Wrapped = false,
						}),
						Label({
							Name = "Next",
							Text = function()
								return `Next: {Unlocks.Goal((Ladder.Next(total())))}`
							end,
							Position = UDim2.fromOffset(72, 40),
							Size = UDim2.new(1, -84, 0, 24),
							AutomaticSize = Enum.AutomaticSize.None,
							Color = Theme.Colors.TextSoft,
							TextSize = Theme.TextSize.Caption,
							Wrapped = false,
						}),
					},
				}),
				Setting({
					Setting = "Title",
					Text = "Title",
					Saved = settings,
					Choices = titleNames,
					Allowed = ownsTitle,
					Locked = function()
						return next(titles() or {}) == nil
					end,
					LayoutOrder = 0,
				}),
			}
			for index, row in Ladder.Track do
				local name = if row.Tool
					then (Tools.ByKey[row.Tool] and Tools.ByKey[row.Tool].Name or row.Tool)
					else Unlocks.Goal(row)
				table.insert(
					trackRows,
					create("Frame")({
						Name = `Rung{index}`,
						Size = UDim2.new(1, 0, 0, 30),
						BackgroundTransparency = 1,
						LayoutOrder = index,
						[1] = {
							Icon({
								Name = "Tick",
								Icon = function()
									return if total() >= row.Kos then "Check" else "Lock"
								end,
								Size = UDim2.fromOffset(22, 22),
								Position = UDim2.fromOffset(4, 4),
								Color = function()
									return if total() >= row.Kos
										then Theme.Colors.Positive
										else Theme.Colors.LockedTint
								end,
							}),
							Label({
								Name = "Kos",
								Text = tostring(row.Kos),
								Position = UDim2.fromOffset(36, 0),
								Size = UDim2.new(0, 70, 1, 0),
								AutomaticSize = Enum.AutomaticSize.None,
								TextSize = Theme.TextSize.Caption,
								Font = Theme.Fonts.Heavy,
								Color = Theme.Colors.Gold,
							}),
							Label({
								Name = "Unlock",
								Text = name,
								Position = UDim2.fromOffset(110, 0),
								Size = UDim2.new(1, -110, 1, 0),
								AutomaticSize = Enum.AutomaticSize.None,
								TextSize = Theme.TextSize.Caption,
								Color = function()
									return if total() >= row.Kos
										then Theme.Colors.Text
										else Theme.Colors.TextMuted
								end,
								Wrapped = false,
							}),
						},
					})
				)
			end
			return trackRows
		end

		local dailyRows: { any } = {
			Label({
				Name = "Reset",
				Text = function()
					return `New tests in {clock(untilTomorrow())}`
				end,
				Color = Theme.Colors.TextMuted,
				TextSize = Theme.TextSize.Caption,
				LayoutOrder = 0,
			}),
		}
		for index = 1, 3 do
			local function entry(): { Test: Progress.Test?, Value: number, Claimed: boolean, Ready: boolean }
				local data = daily()
				if type(data) ~= "table" then
					return { Test = nil, Value = 0, Claimed = false, Ready = false }
				end
				local test = tests[(data.Ids or {})[index] or ""]
				local value = (data.Progress or {})[index] or 0
				return {
					Test = test,
					Value = value,
					Claimed = (data.Claimed or {})[index] == true,
					Ready = test ~= nil and value >= test.Goal,
				}
			end
			table.insert(
				dailyRows,
				Panel({
					Name = `Test{index}`,
					Size = UDim2.new(1, 0, 0, 84),
					LayoutOrder = index,
					Children = {
						Label({
							Name = "Text",
							Text = function()
								local current = entry().Test
								return if current then current.Text else "Come back soon"
							end,
							Position = UDim2.fromOffset(12, 8),
							Size = UDim2.new(1, -190, 0, 24),
							AutomaticSize = Enum.AutomaticSize.None,
							Font = Theme.Fonts.Heavy,
							Wrapped = false,
						}),
						Label({
							Name = "Reward",
							Text = function()
								return `{Progress.TestRewards[index]} KOs`
							end,
							Position = UDim2.fromOffset(12, 32),
							Size = UDim2.new(1, -190, 0, 20),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Caption,
							Color = Theme.Colors.Gold,
						}),
						Bar({
							Name = "Progress",
							Value = function()
								local current = entry()
								return if current.Test then current.Value / current.Test.Goal else 0
							end,
							Position = UDim2.new(0, 12, 1, -20),
							Size = UDim2.new(1, -190, 0, 8),
						}),
						Label({
							Name = "Count",
							Text = function()
								local current = entry()
								return if current.Test
									then `{math.floor(current.Value)}/{current.Test.Goal}`
									else ""
							end,
							AnchorPoint = Vector2.new(1, 0),
							Position = UDim2.new(1, -170, 0, 32),
							Size = UDim2.fromOffset(90, 20),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Caption,
							XAlignment = Enum.TextXAlignment.Right,
						}),
						Button({
							Name = "Claim",
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -8, 0.5, -22),
							Size = UDim2.fromOffset(150, 34),
							TextSize = Theme.TextSize.Caption,
							Text = function()
								local current = entry()
								return if current.Claimed
									then "Claimed"
									elseif current.Ready then "Claim"
									else "In progress"
							end,
							Style = function()
								local current = entry()
								return if not current.Claimed and current.Ready then "Primary" else "Locked"
							end,
							Disabled = function()
								local current = entry()
								return current.Claimed or not current.Ready
							end,
							Activated = function()
								claim(ui, "Daily", index, "Test reward claimed!")
							end,
						}),
						Button({
							Name = "Reroll",
							Text = "Swap",
							Icon = "Reroll",
							Style = "Secondary",
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -8, 0.5, 20),
							Size = UDim2.fromOffset(150, 34),
							TextSize = Theme.TextSize.Caption,
							Disabled = function()
								local data = daily()
								return entry().Claimed
									or (
										type(data) == "table"
										and (data.Rerolls or 0) >= Progress.RerollsPerDay
									)
							end,
							Activated = function()
								claim(ui, "Reroll", index, "Test swapped")
							end,
						}),
					},
				})
			)
		end

		local function cycleDays(): number
			local data = calendar()
			local days = if type(data) == "table" then data.Days or 0 else 0
			return days % #Progress.Calendar
		end
		local calendarCells: { any } = {}
		for day = 1, #Progress.Calendar do
			local reward = Progress.Calendar[day]
			local big = reward.Title ~= nil or reward.Skin ~= nil
			table.insert(
				calendarCells,
				create("Frame")({
					Name = `Day{day}`,
					LayoutOrder = day,
					BackgroundColor3 = function()
						return if day <= cycleDays()
							then Theme.Colors.Accent
							elseif big then Theme.Colors.Gold
							else Theme.Colors.Background
					end,
					BackgroundTransparency = function()
						return if day <= cycleDays() then 0.2 elseif big then 0.5 else Theme.Transparency.Card
					end,
					BorderSizePixel = 0,
					[1] = {
						create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Small) }),
						Label({
							Name = "Number",
							Text = tostring(day),
							Size = UDim2.fromScale(1, 0.5),
							AutomaticSize = Enum.AutomaticSize.None,
							Font = Theme.Fonts.Heavy,
							XAlignment = Enum.TextXAlignment.Center,
						}),
						Label({
							Name = "Reward",
							Text = if reward.Kos
								then `{reward.Kos}`
								else if reward.Title
									then "Title"
									elseif reward.Skin then "Skin"
									else "Event",
							Position = UDim2.fromScale(0, 0.5),
							Size = UDim2.fromScale(1, 0.45),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Caption,
							Color = Theme.Colors.TextSoft,
							XAlignment = Enum.TextXAlignment.Center,
							Wrapped = false,
						}),
					},
				})
			)
		end
		local function calendarReady(): boolean
			local data = calendar()
			return type(data) == "table" and data.Last ~= Daily.Day(now())
		end

		local giftRows: { any } = {
			Label({
				Name = "Played",
				Text = function()
					local data = gifts()
					local seconds = if type(data) == "table" then data.Seconds or 0 else 0
					return `{seconds // 60} minutes played today`
				end,
				Font = Theme.Fonts.Heavy,
				LayoutOrder = 0,
			}),
		}
		for index, gift in Progress.Gifts do
			local function state(): { Claimed: boolean, Ready: boolean, Left: number }
				local data = gifts()
				local seconds = if type(data) == "table" then data.Seconds or 0 else 0
				return {
					Claimed = type(data) == "table" and (data.Claimed or {})[index] == true,
					Ready = Daily.GiftReady(seconds, index),
					Left = gift.Minutes - seconds // 60,
				}
			end
			table.insert(
				giftRows,
				Panel({
					Name = `Gift{index}`,
					Size = UDim2.new(1, 0, 0, 56),
					LayoutOrder = index,
					Children = {
						Icon({
							Icon = "PlaytimeGift",
							Position = UDim2.fromOffset(10, 10),
							Size = UDim2.fromOffset(36, 36),
							Color = Theme.Colors.Gold,
						}),
						Label({
							Name = "Reward",
							Text = `{gift.Minutes} min · {rewardText(gift.Reward)}`,
							Position = UDim2.fromOffset(56, 0),
							Size = UDim2.new(1, -230, 1, 0),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Heavy,
							Wrapped = false,
						}),
						Button({
							Name = "Claim",
							AnchorPoint = Vector2.new(1, 0.5),
							Position = UDim2.new(1, -8, 0.5, 0),
							Size = UDim2.fromOffset(160, 40),
							TextSize = Theme.TextSize.Caption,
							Text = function()
								local current = state()
								return if current.Claimed
									then "Claimed"
									elseif current.Ready then "Claim"
									else `{current.Left} min left`
							end,
							Style = function()
								local current = state()
								return if current.Ready and not current.Claimed then "Primary" else "Locked"
							end,
							Disabled = function()
								local current = state()
								return current.Claimed or not current.Ready
							end,
							Activated = function()
								claim(ui, "Gift", index, "Gift claimed!")
							end,
						}),
					},
				})
			)
		end
		table.insert(
			giftRows,
			Panel({
				Name = "Group",
				Size = UDim2.new(1, 0, 0, 56),
				LayoutOrder = 10,
				Children = {
					Icon({
						Icon = "Group",
						Position = UDim2.fromOffset(10, 10),
						Size = UDim2.fromOffset(36, 36),
					}),
					Label({
						Name = "Text",
						Text = "Join the group · bat forever",
						Position = UDim2.fromOffset(56, 0),
						Size = UDim2.new(1, -230, 1, 0),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Caption,
						Font = Theme.Fonts.Heavy,
						Wrapped = false,
					}),
					Button({
						Name = "Claim",
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -8, 0.5, 0),
						Size = UDim2.fromOffset(160, 40),
						TextSize = Theme.TextSize.Caption,
						Text = function()
							local data = gifts()
							return if type(data) == "table" and data.Group then "Claimed" else "Claim"
						end,
						Disabled = function()
							local data = gifts()
							return type(data) == "table" and data.Group == true
						end,
						Activated = function()
							claim(ui, "Group", 0, "Group reward claimed!")
						end,
					}),
				},
			})
		)

		local function have(): { [string]: boolean }
			local data = stunts()
			return if type(data) == "table" and type(data.Stickers) == "table" then data.Stickers else {}
		end
		local stickerCells: { any } = {}
		local maxStickers = 0
		for _, sheet in Stickers.Pages do
			maxStickers = math.max(maxStickers, #sheet.Stickers)
		end
		for slot = 1, maxStickers do
			local function sticker(): Stickers.Sticker?
				local sheet = Stickers.Pages[page()]
				return sheet and sheet.Stickers[slot]
			end
			table.insert(
				stickerCells,
				create("Frame")({
					Name = `Sticker{slot}`,
					LayoutOrder = slot,
					Visible = function()
						return sticker() ~= nil
					end,
					BackgroundColor3 = function()
						local current = sticker()
						return if current and have()[current.Id]
							then Theme.Colors.Accent
							else Theme.Colors.Background
					end,
					BackgroundTransparency = Theme.Transparency.Card,
					BorderSizePixel = 0,
					[1] = {
						create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
						create("UIPadding")({ PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
						Label({
							Name = "Name",
							Text = function()
								local current = sticker()
								return if current then current.Name else ""
							end,
							Size = UDim2.fromScale(1, 1),
							AutomaticSize = Enum.AutomaticSize.None,
							TextSize = Theme.TextSize.Caption,
							Font = Theme.Fonts.Heavy,
							XAlignment = Enum.TextXAlignment.Center,
						}),
					},
				})
			)
		end

		local function boardRows(name: string, order: number): GuiObject
			return Panel({
				Name = name,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = order,
				Children = {
					create("UIPadding")({
						PaddingLeft = UDim.new(0, 10),
						PaddingRight = UDim.new(0, 10),
						PaddingTop = UDim.new(0, 6),
						PaddingBottom = UDim.new(0, 6),
					}),
					create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
					Label({
						Name = "Heading",
						Text = string.upper(boardNames[name] or name),
						Font = Theme.Fonts.Heavy,
						Color = Theme.Colors.Gold,
						LayoutOrder = 0,
					}),
					Vide.indexes(function()
						local rows = boards()[name]
						return if type(rows) == "table"
							then table.move(rows, 1, math.min(#rows, Progress.Boards.Size), 1, {})
							else {}
					end, function(row: () -> any, index: number)
						return Label({
							Name = "Entry",
							Text = function()
								local entry = row()
								return `#{index}  {entry.Name}  ·  {entry.Value}`
							end,
							TextSize = Theme.TextSize.Caption,
							LayoutOrder = index,
							Wrapped = false,
						})
					end),
				},
			})
		end

		return Modal({
			Context = context,
			Title = "Hero Journal",
			Icon = "Progress",
			Tint = tint,
			Size = Vector2.new(720, 400),
			Stat = function()
				return `{total()} KOs`
			end,
			Children = {
				Tabs({
					Tabs = tabs,
					Icons = tabIcons,
					Selected = function()
						return tab()
					end,
					Select = function(name: string)
						tab(name)
					end,
					Vertical = true,
					Size = UDim2.new(0, 148, 1, 0),
				}),
				Vide.show(function()
					return context.IsOpen() and tab() == "Track"
				end, function()
					return scroller("Track", function()
						return true
					end, buildTrack())
				end),
				scroller("Daily", function()
					return tab() == "Daily"
				end, dailyRows),
				create("Frame")({
					Name = "Calendar",
					Position = UDim2.fromOffset(160, 0),
					Size = UDim2.new(1, -160, 1, 0),
					BackgroundTransparency = 1,
					Visible = function()
						return tab() == "Calendar"
					end,
					[1] = {
						create("Frame")({
							Name = "Grid",
							Size = UDim2.new(1, 0, 1, -56),
							BackgroundTransparency = 1,
							[1] = {
								create("UIGridLayout")({
									CellSize = UDim2.new(1 / 7, -6, 0.25, -6),
									CellPadding = UDim2.fromOffset(6, 6),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								calendarCells,
							},
						}),
						Button({
							Name = "Claim",
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.fromScale(0, 1),
							Size = UDim2.new(1, 0, 0, 48),
							TextSize = Theme.TextSize.Caption,
							Text = function()
								local days = cycleDays()
								return if calendarReady()
									then `Claim day {days + 1}: {rewardText(Progress.Calendar[days + 1])}`
									else `Next day in {clock(untilTomorrow())}`
							end,
							Style = function()
								return if calendarReady() then "Primary" else "Locked"
							end,
							Disabled = function()
								return not calendarReady()
							end,
							Activated = function()
								claim(ui, "Calendar", 0, "Calendar reward claimed!")
							end,
						}),
					},
				}),
				scroller("Gifts", function()
					return tab() == "Gifts"
				end, giftRows),
				create("Frame")({
					Name = "Stickers",
					Position = UDim2.fromOffset(160, 0),
					Size = UDim2.new(1, -160, 1, 0),
					BackgroundTransparency = 1,
					Visible = function()
						return tab() == "Stickers"
					end,
					[1] = {
						Label({
							Name = "Page",
							Text = function()
								local sheet = Stickers.Pages[page()]
								local got = 0
								for _, current in sheet.Stickers do
									if have()[current.Id] then
										got += 1
									end
								end
								return `{string.upper(sheet.Name)}  {got}/{#sheet.Stickers}  ·  {sheet.Kos} KOs + {Unlocks.Name(
									"Event",
									sheet.Event
								)}`
							end,
							Position = UDim2.fromOffset(60, 6),
							Size = UDim2.new(1, -120, 0, 30),
							AutomaticSize = Enum.AutomaticSize.None,
							Font = Theme.Fonts.Heavy,
							XAlignment = Enum.TextXAlignment.Center,
							Wrapped = false,
						}),
						Button({
							Name = "Previous",
							Icon = "Back",
							Style = "Secondary",
							Size = UDim2.fromOffset(48, 44),
							Activated = function()
								page((Vide.untrack(page) - 2) % #Stickers.Pages + 1)
							end,
						}),
						Button({
							Name = "Next",
							Icon = "Forward",
							Style = "Secondary",
							AnchorPoint = Vector2.new(1, 0),
							Position = UDim2.fromScale(1, 0),
							Size = UDim2.fromOffset(48, 44),
							Activated = function()
								page(Vide.untrack(page) % #Stickers.Pages + 1)
							end,
						}),
						create("Frame")({
							Name = "Grid",
							Position = UDim2.fromOffset(0, 54),
							Size = UDim2.new(1, 0, 1, -54),
							BackgroundTransparency = 1,
							[1] = {
								create("UIGridLayout")({
									CellSize = UDim2.new(0.25, -6, 0, 52),
									CellPadding = UDim2.fromOffset(6, 6),
									SortOrder = Enum.SortOrder.LayoutOrder,
								}),
								stickerCells,
							},
						}),
					},
				}),
				scroller("Ranks", function()
					return tab() == "Ranks"
				end, {
					boardRows("Kos", 1),
					boardRows("Time", 2),
					boardRows("FlingWeek", 3),
					boardRows("VipKos", 4),
					boardRows("VipTime", 5),
				}),
			},
		})
	end,
}

return ProgressScreen
