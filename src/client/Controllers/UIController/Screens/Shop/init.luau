--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Progress = require(ReplicatedStorage.Config.Progress)
local Vide = require(ReplicatedStorage.Packages.Vide)
local VideRipple = require(ReplicatedStorage.Packages.VideRipple)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.UsePasses)
local Button = require(script.Parent.Parent.Widgets.Button)
local Label = require(script.Parent.Parent.Widgets.Label)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Tabs = require(script.Parent.Parent.Widgets.Tabs)
local Card = require(script.Card)
local Catalog = require(script.Catalog)
local Hero = require(script.Hero)
local Look = require(script.Look)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(92, 47, 163), Color3.fromRGB(71, 35, 128))
local labels = { Kos = "KOs" }
local tabIcons = {
	Featured = "ShopOffers",
	Passes = "Ticket",
	Events = "ShopEvents",
	Tools = "ShopTools",
	Kos = "Ko",
}
local side = 148
local gap = 12
local cycle = 3.6

local Shop: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local ui = context.Controllers.UIController
		local player = Players.LocalPlayer
		local tab = Vide.source("Featured")
		local gifting = Vide.source(false)
		local recipient = Vide.source(nil :: Player?)
		local packs = Vide.source(3)
		local now = Vide.source(os.time())
		local passes = UsePasses()
		local others = Vide.source({} :: { Player })
		local redeemed = context.Data({ "Offers", "Once" })
		local comebackUnlocked = context.Data({ "Offers", "ComebackUnlocked" })
		local saved = context.Data({ "Settings" })
		local phase, phaseTween = VideRipple.useTween(0, { duration = cycle, easing = "linear" })

		local function refreshPlayers()
			local list = {}
			for _, other in Players:GetPlayers() do
				if other ~= player then
					table.insert(list, other)
				end
			end
			others(list)
		end
		refreshPlayers()
		Vide.cleanup(Players.PlayerAdded:Connect(refreshPlayers))
		Vide.cleanup(Players.PlayerRemoving:Connect(function()
			task.defer(refreshPlayers)
		end))

		local function gift(): Player?
			return if gifting() then recipient() else nil
		end
		local giftSent = false
		Vide.effect(function()
			local target = gift()
			if giftSent and (target == nil or not context.IsOpen()) then
				giftSent = false
				task.spawn(Requests.Progress, "GiftTo", 0)
			end
		end)

		local ticker: thread? = nil
		Vide.effect(function()
			local open = context.IsOpen()
			phaseTween:configure({ duration = cycle, repeats = if open then math.huge else 1 })
			phaseTween:setPosition(0)
			phaseTween:setGoal(if open then 1 else 0)
			if open and not ticker then
				ticker = task.spawn(function()
					while true do
						now(os.time())
						task.wait(1)
					end
				end)
			elseif not open and ticker then
				task.cancel(ticker)
				ticker = nil
			end
		end)
		Vide.cleanup(function()
			if ticker then
				task.cancel(ticker)
			end
		end)

		local function owned(item: Catalog.Item): boolean
			if item.Kind == "Pass" then
				return passes()[item.Key] == true
			end
			local once = redeemed()
			return item.Once and type(once) == "table" and once[item.Key] == true
		end
		local function available(item: Catalog.Item): boolean
			if item.Phobia and Requests.SettingValue(saved(), item.Phobia) == true then
				return false
			end
			return item.Offer ~= "Comeback" or comebackUnlocked() == true
		end

		local function sending(): boolean
			return gift() ~= nil
		end
		local board: Look.Board
		board = {
			Phase = phase,
			Appear = context.IsOpen,
			Size = packs,
			Countdown = function(): string
				return Look.Clock(-now() % Progress.ShopCountdownSeconds)
			end,
			Gifting = sending,
			Owned = owned,
			Buy = function(item: Catalog.Item)
				local kind: Catalog.Kind, key = "Product", ""
				Vide.untrack(function()
					kind, key = Card.Target(item, board)
				end)
				if not Requests.Buy(kind, key) then
					ui:Toast("This purchase isn't available yet.", "Bad")
				end
			end,
		}

		local function sizes(): GuiObject
			local row: { any } = {
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 6),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Label({
					Name = "Caption",
					Text = "EVENT PACK",
					Size = UDim2.fromOffset(110, 40),
					AutomaticSize = Enum.AutomaticSize.None,
					TextSize = Theme.TextSize.Caption,
					Font = Theme.Fonts.Heavy,
					Color = Theme.Colors.TextMuted,
					Wrapped = false,
					LayoutOrder = 0,
				}),
			}
			for _, size in Catalog.Sizes do
				table.insert(
					row,
					Button({
						Name = `Pack{size}`,
						Text = if size == 1 then "1 use" else `{size} uses`,
						Size = UDim2.fromOffset(104, 40),
						TextSize = Theme.TextSize.Caption,
						LayoutOrder = size,
						Sound = "Tab",
						Style = function()
							return if packs() == size then "Selected" else "Secondary"
						end,
						Activated = function()
							packs(size)
						end,
					})
				)
			end
			return create("Frame")({
				Name = "Packs",
				Size = UDim2.new(1, 0, 0, 40),
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				[1] = row,
			})
		end

		local function page(name: string): { any }
			local layout = Catalog.Pages[name]
			local function hero(): Catalog.Item?
				for _, item in layout.Heroes do
					if available(item) and not owned(item) then
						return item
					end
				end
				return nil
			end
			local content: { any } = {
				create("UIListLayout")({
					Padding = UDim.new(0, 8),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				create("UIPadding")({
					PaddingTop = UDim.new(0, 2),
					PaddingLeft = UDim.new(0, 2),
					PaddingRight = UDim.new(0, 12),
					PaddingBottom = UDim.new(0, 2),
				}),
			}
			for _, item in layout.Heroes do
				table.insert(
					content,
					Hero(item, board, name ~= "Featured" and name ~= "Passes", function()
						return hero() == item
					end)
				)
			end
			if layout.Packs then
				table.insert(content, sizes())
			end
			local cards: { any } = {
				create("UIGridLayout")({
					CellSize = UDim2.new(1 / 3, -6, 0, Card.Height),
					CellPadding = UDim2.fromOffset(8, 8),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
			}
			for index, item in layout.Items do
				table.insert(
					cards,
					create("Frame")({
						Name = item.Id,
						LayoutOrder = index,
						BackgroundTransparency = 1,
						Visible = function()
							return available(item) and hero() ~= item
						end,
						[1] = { Card.Render(item, index, board) },
					})
				)
			end
			table.insert(
				content,
				create("Frame")({
					Name = "Cards",
					Size = UDim2.fromScale(1, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					BackgroundTransparency = 1,
					LayoutOrder = 3,
					[1] = cards,
				})
			)
			return content
		end

		local pages: { [string]: (present: () -> boolean) -> any } = {}
		for name in Catalog.Pages do
			pages[name] = function()
				return create("ScrollingFrame")({
					Name = name,
					Position = function()
						return UDim2.fromOffset(side + gap, if gifting() then 60 else 0)
					end,
					Size = function()
						return UDim2.new(1, -side - gap, 1, if gifting() then -60 else 0)
					end,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					CanvasSize = UDim2.new(),
					[1] = page(name),
				})
			end
		end
		local cached = Vide.source(false)
		local release: thread? = nil
		Vide.effect(function()
			if release then
				task.cancel(release)
				release = nil
			end
			if context.IsOpen() then
				cached(true)
			else
				release = task.delay(Theme.Motion.CacheSeconds, function()
					release = nil
					cached(false)
				end)
			end
		end)
		Vide.cleanup(function()
			if release then
				task.cancel(release)
			end
		end)
		local shown = Vide.switch(function(): string?
			if not cached() then
				return nil
			elseif gifting() then
				return if recipient() then "Gift" else nil
			end
			return tab()
		end)(pages)

		return Modal({
			Context = context,
			Title = "Shop",
			Icon = "Shop",
			Tint = tint,
			Size = Vector2.new(720, 400),
			Zoom = 1.3,
			Children = {
				create("Frame")({
					Name = "Side",
					Size = UDim2.new(0, side, 1, 0),
					BackgroundTransparency = 1,
					[1] = {
						Tabs({
							Tabs = Catalog.Tabs,
							Labels = labels,
							Icons = tabIcons,
							Selected = function()
								return if gifting() then "" else tab()
							end,
							Select = function(name: string)
								gifting(false)
								tab(name)
							end,
							Vertical = true,
							Size = UDim2.new(1, 0, 1, -58),
						}),
						Button({
							Name = "Gift",
							Text = "Gift",
							Icon = "Gift",
							AnchorPoint = Vector2.new(0, 1),
							Position = UDim2.fromScale(0, 1),
							Size = UDim2.new(1, 0, 0, 52),
							TextSize = Theme.TextSize.Caption,
							Style = function()
								return if gifting() then "Selected" else "Secondary"
							end,
							Activated = function()
								gifting(not Vide.untrack(gifting))
							end,
						}),
					},
				}),
				create("Frame")({
					Name = "Recipients",
					Position = UDim2.fromOffset(side + gap, 0),
					Size = UDim2.new(1, -side - gap, 0, 52),
					BackgroundTransparency = 1,
					Visible = gifting,
					[1] = {
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							Padding = UDim.new(0, 6),
							SortOrder = Enum.SortOrder.LayoutOrder,
						}),
						Label({
							Name = "Empty",
							Text = "Nobody else is here to gift to.",
							Color = Theme.Colors.TextMuted,
							Visible = function()
								return #others() == 0
							end,
						}),
						Vide.indexes(others, function(other: () -> Player, index: number)
							return Button({
								Name = "Recipient",
								Text = function()
									return other().DisplayName
								end,
								Size = UDim2.fromOffset(150, 48),
								TextSize = Theme.TextSize.Caption,
								LayoutOrder = index,
								Style = function()
									return if recipient() == other() then "Selected" else "Secondary"
								end,
								Activated = function()
									local target = Vide.untrack(other)
									recipient(target)
									giftSent = true
									task.spawn(function()
										local problem = Requests.Progress("GiftTo", target.UserId)
										if problem then
											ui:Toast(problem, "Bad")
										end
									end)
								end,
							})
						end),
					},
				}),
				shown,
			},
		})
	end,
}

return Shop
