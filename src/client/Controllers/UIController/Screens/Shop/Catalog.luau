--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local EventsConfig = require(ReplicatedStorage.Config.Events)
local Progress = require(ReplicatedStorage.Config.Progress)
local Store = require(ReplicatedStorage.Config.Store)
local Tools = require(ReplicatedStorage.Sandbox.Tools)

export type Kind = "Pass" | "Product"
export type Tone = "Plain" | "Gold" | "Hot" | "Fresh" | "Cheap" | "Mid" | "Big"
export type Item = {
	Id: string,
	Kind: Kind,
	Key: string,
	Name: string,
	Pitch: string,
	Art: string,
	Tone: Tone,
	Tag: string?,
	Giftable: boolean,
	Event: string?,
	Phobia: string?,
	Offer: ("Starter" | "Comeback")?,
	Once: boolean,
}
export type Part = { Kind: Kind, Key: string, Count: number }
export type Page = { Heroes: { Item }, Items: { Item }, Packs: boolean }

local art = Images.Store
local passArt: { [string]: string } = art.Pass :: any
local eventArt: { [string]: string } = art.Event :: any
local toolArt: { [string]: string } = art.Tool :: any
local offerArt: { [string]: string } = art.Offer :: any

local passPitches: { [string]: string } = {
	Rocket = "Rocket launcher and sandbox barrels",
	Wardrobe = "Any colour for goo and outfits",
	Throwables = "Every throwable",
	Medic = "Every medic tool",
	Lab = "Time, gravity and spawn controls",
	Minigun = "Unlock the minigun",
	Melee = "Every melee weapon",
	Guns = "Every gun",
	Shockwave = "Blast the city any time you fly",
	DoubleKos = "Earn twice the KOs",
	Powers = "Every power",
	Zombie = "Undead dart and unlimited uprisings",
	Vip = "All tools in gold, Admin Panel, chat tag",
	MonsterTruck = "Drive the monster truck",
	UnlimitedEvents = "Start events without charges",
	Tank = "Drive the battle tank",
	Vehicles = "Monster truck and battle tank",
}
local passTones: { [string]: Tone } = { Everything = "Gold", Vip = "Gold", Shockwave = "Fresh" }
local passTags: { [string]: string } = { Shockwave = "NEW" }
local offers: { [string]: { string } } = {
	FirstEvent = { "First event", "Start any event once" },
	TrialTool = { "Tool trial", "Try a locked tool for 10 minutes" },
	TrialAll = { "All tools trial", "Every tool for 30 minutes" },
	StarterPack = { "Starter pack", "Rocket launcher, bow and 4 event charges" },
	WelcomeBack = { "Comeback bundle", "1000 KOs and 6 big event charges" },
	AllEvents = { "Every event", "One charge of each event" },
}
local tierTones: { [EventsConfig.Tier]: Tone } = { Cheap = "Cheap", Mid = "Mid", Big = "Big" }

local items: { [string]: Item } = {}

local function add(item: Item): Item
	items[item.Id] = table.freeze(item)
	return item
end

for _, pass in Store.Passes do
	add({
		Id = `Pass.{pass.Key}`,
		Kind = "Pass",
		Key = pass.Key,
		Name = pass.Name,
		Pitch = if #pass.Includes > 2 then `{#pass.Includes} passes in one` else passPitches[pass.Key],
		Art = passArt[pass.Key],
		Tone = passTones[pass.Key] or "Plain",
		Tag = passTags[pass.Key],
		Giftable = true,
		Once = false,
	})
end

local bestKos: Store.Product? = nil
local baseKos: Store.Product? = nil
for _, product in Store.Products do
	if product.Kos and not product.Offer then
		if not bestKos or product.Kos > (bestKos.Kos or 0) then
			bestKos = product
		end
		if not baseKos or product.Kos < (baseKos.Kos or 0) then
			baseKos = product
		end
	end
end

for _, product in Store.Products do
	local name = product.Name
	local offer = offers[name]
	if offer then
		add({
			Id = name,
			Kind = "Product",
			Key = name,
			Name = offer[1],
			Pitch = offer[2],
			Art = offerArt[name],
			Tone = if product.Once then "Hot" else "Plain",
			Tag = if name == "FirstEvent" then "ONE TIME" else nil,
			Giftable = product.Giftable == true,
			Offer = product.Offer,
			Once = product.Once == true,
		})
	elseif product.Kos then
		add({
			Id = name,
			Kind = "Product",
			Key = name,
			Name = `+{product.Kos} KOs`,
			Pitch = "Count toward every unlock",
			Art = offerArt[name],
			Tone = if product == bestKos then "Gold" else "Plain",
			Giftable = product.Giftable == true,
			Once = false,
		})
	elseif product.Tool and name:sub(1, 5) == "Tool." then
		local tool = Tools.ByKey[product.Tool]
		add({
			Id = name,
			Kind = "Product",
			Key = name,
			Name = if tool then tool.Name else product.Tool,
			Pitch = "Robux-only tool, yours forever",
			Art = toolArt[product.Tool],
			Tone = "Plain",
			Giftable = false,
			Once = false,
		})
	elseif product.Event and product.Count == 10 then
		local event = EventsConfig.ByKey[product.Event]
		add({
			Id = name,
			Kind = "Product",
			Key = name,
			Name = `{event.Name} x10`,
			Pitch = "10 charges",
			Art = eventArt[product.Event],
			Tone = tierTones[event.Tier],
			Giftable = true,
			Phobia = event.Phobia,
			Once = false,
		})
	end
end

for _, priced in Progress.Events do
	local event = EventsConfig.ByKey[priced.Key]
	add({
		Id = `Event.{priced.Key}`,
		Kind = "Product",
		Key = `Event.{priced.Key}`,
		Name = event.Name,
		Pitch = event.Blurb,
		Art = eventArt[priced.Key],
		Tone = tierTones[event.Tier],
		Giftable = true,
		Event = priced.Key,
		Phobia = event.Phobia,
		Once = false,
	})
end

local function pick(ids: { string }): { Item }
	local list = {}
	for _, id in ids do
		table.insert(list, items[id])
	end
	return list
end

local function rest(first: { string }, keep: (item: Item) -> boolean): { Item }
	local list = pick(first)
	local taken: { [Item]: boolean } = {}
	for _, item in list do
		taken[item] = true
	end
	for _, pass in Store.Passes do
		local item = items[`Pass.{pass.Key}`]
		if not taken[item] and keep(item) then
			table.insert(list, item)
		end
	end
	for _, product in Store.Products do
		local item = items[product.Name]
		if item and not taken[item] and keep(item) then
			table.insert(list, item)
		end
	end
	for _, priced in Progress.Events do
		local item = items[`Event.{priced.Key}`]
		if not taken[item] and keep(item) then
			table.insert(list, item)
		end
	end
	return list
end

local pages: { [string]: Page } = {
	Featured = {
		Heroes = pick({ "StarterPack", "WelcomeBack", "Pass.Everything" }),
		Items = pick({
			"WelcomeBack",
			"StarterPack",
			"FirstEvent",
			"Pass.Shockwave",
			"Pass.Vip",
			"Pass.Everything",
			"Pass.DoubleKos",
			"Pass.UnlimitedEvents",
			"TrialAll",
			"TrialTool",
		}),
		Packs = false,
	},
	Passes = {
		Heroes = pick({ "Pass.Everything" }),
		Items = rest(
			{ "Pass.Vip", "Pass.Shockwave", "Pass.DoubleKos", "Pass.UnlimitedEvents" },
			function(item)
				return item.Kind == "Pass" and item.Key ~= "Everything"
			end
		),
		Packs = false,
	},
	Events = {
		Heroes = pick({ "Pass.UnlimitedEvents" }),
		Items = rest({ "AllEvents" }, function(item)
			return item.Id:sub(1, 6) == "Event."
		end),
		Packs = true,
	},
	Tools = {
		Heroes = pick({ "Pass.Vip" }),
		Items = rest({}, function(item)
			if item.Kind == "Pass" then
				local pass = Store.PassByKey[item.Key]
				return #pass.Tools > 0 or (#pass.Categories == 1 and #pass.Perks == 0)
			end
			return item.Id:sub(1, 5) == "Tool." or item.Id:sub(1, 5) == "Trial"
		end),
		Packs = false,
	},
	Kos = {
		Heroes = pick({ "Pass.DoubleKos" }),
		Items = rest({}, function(item)
			return item.Id:sub(1, 3) == "Kos"
		end),
		Packs = false,
	},
	Gift = {
		Heroes = {},
		Items = rest({}, function(item)
			return item.Giftable
		end),
		Packs = true,
	},
}

local Catalog = {
	Tabs = table.freeze({ "Featured", "Tools", "Passes", "Events", "Kos" }),
	Pages = pages,
	Sizes = table.freeze({ 1, 3, 6 }),
}

function Catalog.Product(item: Item, size: number): string
	return if item.Event then `Event.{item.Event}.{size}` else item.Key
end

local function covered(pass: Store.Pass, others: { string }): boolean
	for _, key in others do
		local other = Store.PassByKey[key]
		if other ~= pass and #other.Includes == 0 then
			local inside = #other.Categories + #other.Perks + #other.Tools
				> #pass.Categories + #pass.Perks + #pass.Tools
			for _, list in { "Tools", "Categories", "Perks" } do
				for _, value in (pass :: any)[list] do
					inside = inside and table.find((other :: any)[list], value) ~= nil
				end
			end
			if inside then
				return true
			end
		end
	end
	return false
end

local function toolPart(key: string): Part?
	local pass = Progress.RobuxOnly[key]
	if pass and pass ~= "" then
		return { Kind = "Pass", Key = pass, Count = 1 }
	elseif pass == "" then
		return { Kind = "Product", Key = `Tool.{key}`, Count = 1 }
	elseif Store.ProductByName[`Skip.{key}`] then
		return { Kind = "Product", Key = `Skip.{key}`, Count = 1 }
	end
	return nil
end

local function chargePart(event: string, count: number): Part
	local pack = `Event.{event}.{count}`
	if Store.ProductByName[pack] then
		return { Kind = "Product", Key = pack, Count = 1 }
	end
	return { Kind = "Product", Key = `Event.{event}.1`, Count = count }
end

local function passParts(pass: Store.Pass): { Part }
	local parts: { Part } = {}
	local expanded: { string } = {}
	local function expand(key: string)
		local included = Store.PassByKey[key]
		if #included.Includes == 0 then
			table.insert(expanded, key)
		end
		for _, inner in included.Includes do
			expand(inner)
		end
	end
	for _, key in pass.Includes do
		expand(key)
	end
	for _, key in expanded do
		if not covered(Store.PassByKey[key], expanded) then
			table.insert(parts, { Kind = "Pass" :: Kind, Key = key, Count = 1 })
		end
	end
	return parts
end

local function productParts(product: Store.Product, own: string): { Part }
	local parts: { Part } = {}
	if product.Kos and baseKos and baseKos.Kos and baseKos.Name ~= own then
		table.insert(
			parts,
			{ Kind = "Product" :: Kind, Key = baseKos.Name, Count = product.Kos / baseKos.Kos }
		)
	end
	if product.Tools then
		for _, key in product.Tools do
			local part = toolPart(key)
			if part then
				table.insert(parts, part)
			end
		end
	end
	if product.Charges then
		for event, count in product.Charges do
			table.insert(parts, chargePart(event, count))
		end
	end
	if product.AllEvents then
		for _, priced in Progress.Events do
			table.insert(parts, chargePart(priced.Key, 1))
		end
	end
	if product.Event and (product.Count or 1) > 1 then
		table.insert(
			parts,
			{ Kind = "Product" :: Kind, Key = `Event.{product.Event}.1`, Count = product.Count or 1 }
		)
	end
	return parts
end

function Catalog.Parts(item: Item, size: number): { Part }
	if item.Kind == "Pass" then
		return passParts(Store.PassByKey[item.Key])
	end
	local name = Catalog.Product(item, size)
	local product = Store.ProductByName[name]
	return if product then productParts(product, name) else {}
end

function Catalog.Saving(
	item: Item,
	size: number,
	live: (kind: Kind, key: string) -> number?,
	listed: (kind: Kind, key: string) -> number
): (number?, number?)
	local parts = Catalog.Parts(item, size)
	if #parts == 0 then
		return nil, nil
	end
	local own = Catalog.Product(item, size)
	local known = live(item.Kind, own) ~= nil
	for _, part in parts do
		known = known and live(part.Kind, part.Key) ~= nil
	end
	local function price(kind: Kind, key: string): number
		return if known then live(kind, key) or 0 else listed(kind, key)
	end
	local worth = 0
	for _, part in parts do
		worth += part.Count * price(part.Kind, part.Key)
	end
	local paid = price(item.Kind, own)
	if paid <= 0 or worth < paid * 1.08 then
		return nil, nil
	end
	return math.floor((1 - paid / worth) * 100), math.round(worth)
end

return table.freeze(Catalog)
