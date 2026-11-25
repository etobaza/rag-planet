--!strict

local Progress = require("./Progress")

export type Pass = {
	Key: string,
	Name: string,
	Robux: number,
	Tools: { string },
	Categories: { string },
	Perks: { string },
	Includes: { string },
}

export type Product = {
	Name: string,
	Robux: number,
	Kos: number?,
	Event: string?,
	Count: number?,
	Any: number?,
	Tool: string?,
	Tools: { string }?,
	Charges: { [string]: number }?,
	Trial: number?,
	TrialAll: number?,
	AllEvents: boolean?,
	Pass: string?,
	Once: boolean?,
	Offer: ("Starter" | "Comeback")?,
	Giftable: boolean?,
}

local function pass(
	key: string,
	name: string,
	robux: number,
	tools: { string },
	categories: { string },
	perks: { string },
	includes: { string }
): Pass
	return table.freeze({
		Key = key,
		Name = name,
		Robux = robux,
		Tools = table.freeze(tools),
		Categories = table.freeze(categories),
		Perks = table.freeze(perks),
		Includes = table.freeze(includes),
	})
end

local everythingIncludes = {
	"Rocket",
	"Wardrobe",
	"Throwables",
	"Medic",
	"Lab",
	"Minigun",
	"Melee",
	"Guns",
	"DoubleKos",
	"Powers",
	"Zombie",
	"Vip",
	"UnlimitedEvents",
}

local passes: { Pass } = {
	pass("Rocket", "Rocket Launcher", 39, { "Rocket" }, {}, { "Barrels" }, {}),
	pass("Wardrobe", "Wardrobe", 49, {}, {}, { "CustomColors" }, {}),
	pass("Throwables", "All Throwables", 69, {}, { "Throw" }, {}, {}),
	pass("Medic", "All Medic", 69, {}, { "Medic" }, {}, {}),
	pass("Lab", "Lab Controls", 69, {}, {}, { "Lab" }, {}),
	pass("Minigun", "Minigun", 79, { "Minigun" }, {}, {}, {}),
	pass("Melee", "All Melee", 79, {}, { "Melee" }, {}, {}),
	pass("Guns", "All Guns", 99, {}, { "Guns" }, {}, {}),
	pass("DoubleKos", "Double KOs", 129, {}, {}, { "DoubleKos" }, {}),
	pass("Powers", "All Powers", 129, {}, { "Power" }, {}, {}),
	pass("Zombie", "Zombie Dart", 199, { "ZombieDart" }, {}, { "ZombieOutbreak" }, {}),
	pass(
		"Vip",
		"VIP",
		199,
		{},
		{ "Melee", "Guns", "Throw", "Power", "Medic" },
		{ "Gold", "Lab", "ChatTag", "VipBoards" },
		{}
	),
	pass("MonsterTruck", "Monster Truck", 249, {}, {}, { "MonsterTruck" }, {}),
	pass("UnlimitedEvents", "Unlimited Events", 299, {}, {}, { "Events" }, {}),
	pass("Tank", "Battle Tank", 399, {}, {}, { "Tank" }, {}),
	pass("Vehicles", "Both Vehicles", 549, {}, {}, {}, { "MonsterTruck", "Tank" }),
	pass("Everything", "Everything", 699, {}, {}, {}, everythingIncludes),
}
local passByKey: { [string]: Pass } = {}
for _, item in passes do
	passByKey[item.Key] = item
end

local families: { [string]: string } = {
	Melee = "Melee",
	Gun = "Guns",
	Launcher = "Guns",
	Throw = "Throw",
	Explosive = "Throw",
	Beam = "Power",
	Gadget = "Power",
	Medic = "Medic",
}

local function nearest(options: { number }, t: number): number
	return options[math.clamp(math.round(t * (#options - 1)) + 1, 1, #options)]
end

local function skipPrice(kos: number): number
	if kos <= 35 then
		return 9
	elseif kos <= 475 then
		return nearest({ 15, 19, 25, 29, 35, 39 }, math.log(kos / 40) / math.log(475 / 40))
	elseif kos <= 5650 then
		return nearest({ 49, 59, 69, 79, 89 }, math.log(kos / 525) / math.log(5650 / 525))
	end
	return 129
end

local oneOff: { [string]: number } = { Laser = 99, Chainsaw = 149, EnergyBlade = 199, BlackHole = 299 }
local packSizes = { 1, 3, 6 }
local packPrices = {
	{ { 15, 29, 49 }, { 19, 39, 69 } },
	{ { 25, 59, 99 }, { 29, 69, 119 } },
	{ { 35, 79, 129 }, { 39, 89, 139 } },
}
local pricier: { [string]: boolean } = {
	BeeSwarm = true,
	DogPack = true,
	BullRun = true,
	SnakeNest = true,
	SpiderNest = true,
	BearAttack = true,
	GorillaRampage = true,
	CrocRaid = true,
	TRex = true,
	Nuke = true,
}
local tens: { [string]: number } = { DummyRain = 99, Nuke = 129 }

local products: { Product } = {
	{ Name = "FirstEvent", Robux = 5, Any = 1, Once = true },
	{ Name = "TrialTool", Robux = 9, Trial = Progress.TrialToolSeconds },
	{ Name = "TrialAll", Robux = 39, TrialAll = Progress.TrialAllSeconds },
	{ Name = "Kos500", Robux = 25, Kos = 500, Giftable = true },
	{ Name = "Kos1500", Robux = 49, Kos = 1500, Giftable = true },
	{ Name = "Kos4000", Robux = 99, Kos = 4000, Giftable = true },
	{
		Name = "StarterPack",
		Robux = 39,
		Tools = { "Rocket", "Bow" },
		Charges = { MeteorRain = 3, Nuke = 1 },
		Once = true,
		Offer = "Starter",
	},
	{
		Name = "WelcomeBack",
		Robux = 49,
		Kos = 1000,
		Charges = { Nuke = 3, BlackHole = 3 },
		Once = true,
		Offer = "Comeback",
	},
	{ Name = "AllEvents", Robux = 149, AllEvents = true, Giftable = true },
}

local skipKeys = {}
for key, kos in Progress.Unlocks do
	if kos > 0 then
		table.insert(skipKeys, key)
	end
end
table.sort(skipKeys, function(a, b)
	return Progress.Unlocks[a] < Progress.Unlocks[b] or Progress.Unlocks[a] == Progress.Unlocks[b] and a < b
end)
for _, key in skipKeys do
	table.insert(products, { Name = `Skip.{key}`, Robux = skipPrice(Progress.Unlocks[key]), Tool = key })
end
for key, robux in oneOff do
	table.insert(products, { Name = `Tool.{key}`, Robux = robux, Tool = key })
end
for _, event in Progress.Events do
	local prices = packPrices[event.Tier][if pricier[event.Key] then 2 else 1]
	for index, size in packSizes do
		table.insert(products, {
			Name = `Event.{event.Key}.{size}`,
			Robux = prices[index],
			Event = event.Key,
			Count = size,
			Giftable = true,
		})
	end
	local ten = tens[event.Key]
	if ten then
		table.insert(
			products,
			{ Name = `Event.{event.Key}.10`, Robux = ten, Event = event.Key, Count = 10, Giftable = true }
		)
	end
end
for _, item in passes do
	table.insert(products, { Name = `Gift.{item.Key}`, Robux = item.Robux, Pass = item.Key, Giftable = true })
end

local productByName: { [string]: Product } = {}
for _, product in products do
	productByName[product.Name] = table.freeze(product)
end

local Setup = {
	Passes = {
		Rocket = 0,
		Wardrobe = 0,
		Throwables = 0,
		Medic = 0,
		Lab = 0,
		Minigun = 0,
		Melee = 0,
		Guns = 0,
		DoubleKos = 0,
		Powers = 0,
		Zombie = 0,
		Vip = 0,
		MonsterTruck = 0,
		UnlimitedEvents = 0,
		Tank = 0,
		Vehicles = 0,
		Everything = 0,
	} :: { [string]: number },
	Products = {} :: { [string]: number },
}

local productIds: { [number]: string } = {}
for name, id in Setup.Products do
	if id > 0 then
		productIds[id] = name
	end
end

return table.freeze({
	Passes = table.freeze(passes),
	PassByKey = table.freeze(passByKey),
	Families = table.freeze(families),
	Products = table.freeze(products),
	ProductByName = table.freeze(productByName),
	Setup = table.freeze({ Passes = table.freeze(Setup.Passes), Products = table.freeze(Setup.Products) }),
	NameById = table.freeze(productIds),
	SkipPrice = skipPrice,
})
