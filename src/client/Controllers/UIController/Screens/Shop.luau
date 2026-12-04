--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Store = require(ReplicatedStorage.Config.Store)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local EventIcons = require(script.Parent.Parent.EventIcons)
local Icons = require(script.Parent.Parent.Icons)
local Requests = require(script.Parent.Parent.Requests)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Parent.Types)
local UsePasses = require(script.Parent.Parent.UsePasses)
local Button = require(script.Parent.Parent.Widgets.Button)
local Icon = require(script.Parent.Parent.Widgets.Icon)
local Label = require(script.Parent.Parent.Widgets.Label)
local Modal = require(script.Parent.Parent.Widgets.Modal)
local Tabs = require(script.Parent.Parent.Widgets.Tabs)

local create = Vide.create

local tint = ColorSequence.new(Color3.fromRGB(92, 47, 163), Color3.fromRGB(71, 35, 128))
local robux = utf8.char(0xE002)
local tabs = { "Offers", "Passes", "Events", "Tools", "Kos" }
local labels = { Kos = "KOs" }
local tabIcons = {
	Offers = "ShopOffers",
	Passes = "Ticket",
	Events = "ShopEvents",
	Tools = "ShopTools",
	Kos = "Ko",
}

type Item = {
	Kind: "Pass" | "Product",
	Key: string,
	Name: string,
	Pitch: string,
	Term: string,
	Robux: number,
	Icon: string,
	Tab: string,
	Giftable: boolean,
}

local function eventName(key: string): string
	return (key:gsub("(%l)(%u)", "%1 %2"))
end

local function productItem(product: Store.Product): Item?
	local name = product.Name
	local item: Item = {
		Kind = "Product",
		Key = name,
		Name = name,
		Pitch = "",
		Term = "One use",
		Robux = product.Robux,
		Icon = "Shop",
		Tab = "Offers",
		Giftable = product.Giftable == true,
	}
	if product.Kos then
		item.Name = `+{product.Kos} KOs`
		item.Pitch = "Count toward every unlock"
		item.Icon = "Ko"
		item.Tab = if product.Offer then "Offers" else "Kos"
	end
	if product.Offer == "Starter" then
		item.Name, item.Pitch, item.Term, item.Icon =
			"Starter pack", "Rocket launcher, bow and event charges", "One time", "Starter"
	elseif product.Offer == "Comeback" then
		item.Name, item.Pitch, item.Term, item.Icon =
			"Comeback bundle", "KOs and big event charges", "One time", "Comeback"
	elseif name == "FirstEvent" then
		item.Name, item.Pitch, item.Term, item.Icon =
			"First event", "Start any event once", "One time", "FirstEvent"
	elseif name == "TrialTool" then
		item.Name, item.Pitch, item.Term, item.Icon =
			"Tool trial", "Try a locked tool", "10 minutes", "TrialTool"
	elseif name == "TrialAll" then
		item.Name, item.Pitch, item.Term, item.Icon =
			"All tools", "Every tool unlocked", "30 minutes", "TrialAll"
	elseif name == "AllEvents" then
		item.Name, item.Pitch, item.Icon, item.Tab =
			"Every event", "One charge of each event", "AllEvents", "Events"
	elseif name:sub(1, 6) == "Event." then
		local key, count = name:match("^Event%.(%w+)%.(%d+)$")
		if not key or count ~= "1" and count ~= "10" then
			return nil
		end
		item.Name = `{eventName(key)} x{count}`
		item.Pitch = "Event charges"
		item.Term = if count == "1" then "1 use" else `{count} uses`
		item.Icon = EventIcons(key)
		item.Tab = "Events"
	elseif name:sub(1, 5) == "Tool." and product.Tool then
		local tool = Tools.ByKey[product.Tool]
		item.Name = if tool then tool.Name else product.Tool
		item.Pitch = "Robux-only tool"
		item.Term = "Forever"
		item.Icon = if Icons.Has(product.Tool) then product.Tool else "Tools"
		item.Tab = "Tools"
	elseif name:sub(1, 5) == "Skip." or name:sub(1, 5) == "Gift." then
		return nil
	end
	return item
end

local passIcons: { [string]: string } = {
	Wardrobe = "Palette",
	Throwables = "TabThrow",
	Medic = "TabMedic",
	Lab = "Lab",
	Melee = "TabMelee",
	Guns = "TabGuns",
	DoubleKos = "DoubleKo",
	Powers = "TabPower",
	Vip = "Crown",
	MonsterTruck = "MonsterTruck",
	UnlimitedEvents = "UnlimitedEvents",
	Tank = "Tank",
	Vehicles = "Vehicles",
	Everything = "Everything",
}

local passPitches: { [string]: string } = {
	Rocket = "Rocket launcher and sandbox barrels",
	Wardrobe = "Any colour for goo and outfits",
	Throwables = "Every throwable",
	Medic = "Every medic tool",
	Lab = "Time, gravity and spawn controls",
	Minigun = "Unlock the minigun",
	Melee = "Every melee weapon",
	Guns = "Every gun",
	DoubleKos = "Earn twice the KOs",
	Powers = "Every power",
	Zombie = "Undead dart and unlimited uprisings",
	Vip = "All tools, gold tools, Admin Panel, chat tag",
	MonsterTruck = "Drive the monster truck",
	UnlimitedEvents = "Start events without charges",
	Tank = "Drive the battle tank",
	Vehicles = "Monster truck and battle tank",
	Everything = "Every pass in one",
}

local function passIcon(pass: Store.Pass): string
	local tool = pass.Tools[1]
	local named = passIcons[pass.Key]
	return if tool and Icons.Has(tool) then tool elseif named and Icons.Has(named) then named else "New"
end

local catalog: { Item } = {}
for _, pass in Store.Passes do
	local tool = pass.Tools[1]
	table.insert(catalog, {
		Kind = "Pass",
		Key = pass.Key,
		Name = pass.Name,
		Pitch = passPitches[pass.Key] or pass.Name,
		Term = "Forever",
		Robux = pass.Robux,
		Icon = passIcon(pass),
		Tab = if tool then "Tools" else "Passes",
		Giftable = true,
	})
end
for _, product in Store.Products do
	local item = productItem(product)
	if item then
		table.insert(catalog, item)
	end
end

local function card(item: Item, order: number, owned: () -> boolean, gift: () -> Player?, ui: any): GuiObject
	return create("Frame")({
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		LayoutOrder = order,
		BackgroundColor3 = Theme.Colors.Background,
		BackgroundTransparency = Theme.Transparency.Card,
		BorderSizePixel = 0,
		[1] = {
			create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
			create("Frame")({
				Name = "Art",
				Position = UDim2.fromOffset(8, 8),
				Size = UDim2.fromOffset(72, 72),
				BackgroundColor3 = Theme.Colors.Robux,
				BackgroundTransparency = 0.55,
				BorderSizePixel = 0,
				[1] = {
					create("UICorner")({ CornerRadius = UDim.new(0, Theme.Radius.Medium) }),
					Icon({
						Icon = item.Icon,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(0.7, 0.7),
					}),
				},
			}),
			Label({
				Name = "Title",
				Text = string.upper(item.Name),
				Position = UDim2.fromOffset(90, 6),
				Size = UDim2.new(1, -98, 0, 22),
				AutomaticSize = Enum.AutomaticSize.None,
				Font = Theme.Fonts.Heavy,
				TextSize = Theme.TextSize.Caption,
				Wrapped = false,
			}),
			Label({
				Name = "Pitch",
				Text = item.Pitch,
				Position = UDim2.fromOffset(90, 28),
				Size = UDim2.new(1, -98, 0, 38),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Color = Theme.Colors.TextSoft,
				YAlignment = Enum.TextYAlignment.Top,
				Wrapped = true,
			}),
			Label({
				Name = "Term",
				Text = item.Term,
				Position = UDim2.fromOffset(90, 66),
				Size = UDim2.new(1, -98, 0, 20),
				AutomaticSize = Enum.AutomaticSize.None,
				TextSize = Theme.TextSize.Caption,
				Color = Theme.Colors.TextMuted,
				Wrapped = false,
			}),
			Button({
				Name = "Buy",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 8, 1, -8),
				Size = UDim2.new(1, -16, 0, 40),
				TextSize = Theme.TextSize.Caption,
				Sound = "Click",
				Text = function()
					if owned() and not gift() then
						return "Owned"
					end
					return if Requests.CanBuy(item.Kind, item.Key) then `{robux} {item.Robux}` else "Soon"
				end,
				Style = function()
					return if owned() and not gift() then "Locked" else "Robux"
				end,
				Disabled = function()
					return owned() and not gift()
				end,
				Activated = function()
					local recipient = Vide.untrack(gift)
					local kind: "Pass" | "Product" = if recipient then "Product" else item.Kind
					local key = if recipient and item.Kind == "Pass" then `Gift.{item.Key}` else item.Key
					if not Requests.Buy(kind, key) then
						ui:Toast("This purchase isn't available yet.", "Bad")
					end
				end,
			}),
		},
	})
end

local Shop: Types.Screen = {
	Layer = "Modal",
	Render = function(context: Types.Context): GuiObject
		local ui = context.Controllers.UIController
		local player = Players.LocalPlayer
		local tab = Vide.source("Offers")
		local gifting = Vide.source(false)
		local recipient = Vide.source(nil :: Player?)
		local passes = UsePasses()
		local others = Vide.source({} :: { Player })
		local once = context.Data({ "Offers", "Once" })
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

		local function page(name: string): { any }
			local cards: { any } = {
				create("UIGridLayout")({
					CellSize = UDim2.new(0.5, -6, 0, 136),
					CellPadding = UDim2.fromOffset(8, 8),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				create("UIPadding")({ PaddingRight = UDim.new(0, 10) }),
			}
			for index, item in catalog do
				local shown = if name == "Gift" then item.Giftable else item.Tab == name
				if shown then
					local function owned(): boolean
						if item.Kind == "Pass" then
							return passes()[item.Key] == true
						end
						local flags = once()
						return type(flags) == "table" and flags[item.Key] == true
					end
					table.insert(
						cards,
						create("Frame")({
							Name = item.Key,
							LayoutOrder = index,
							BackgroundTransparency = 1,
							[1] = { card(item, index, owned, gift, ui) },
						})
					)
				end
			end
			return cards
		end
		local pages: { [string]: (present: () -> boolean) -> any } = {}
		for _, name in { "Offers", "Passes", "Events", "Tools", "Kos", "Gift" } do
			pages[name] = function()
				return create("ScrollingFrame")({
					Name = name,
					Position = function()
						return UDim2.fromOffset(160, if gifting() then 60 else 0)
					end,
					Size = function()
						return UDim2.new(1, -160, 1, if gifting() then -60 else 0)
					end,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 6,
					ScrollBarImageTransparency = 0.45,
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
		local cards = Vide.switch(function(): string?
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
			Children = {
				create("Frame")({
					Name = "Side",
					Size = UDim2.new(0, 148, 1, 0),
					BackgroundTransparency = 1,
					[1] = {
						Tabs({
							Tabs = tabs,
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
					Position = UDim2.fromOffset(160, 0),
					Size = UDim2.new(1, -160, 0, 52),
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
				cards,
			},
		})
	end,
}

return Shop
