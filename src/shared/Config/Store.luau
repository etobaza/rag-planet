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
	"Shockwave",
}

local passes: { Pass } = {
	pass("Rocket", "Rocket Launcher", 39, { "Rocket" }, {}, { "Barrels" }, {}),
	pass("Wardrobe", "Paint Job", 49, {}, {}, { "CustomColors" }, {}),
	pass("Throwables", "Pitcher Kit", 69, {}, { "Throw" }, {}, {}),
	pass("Medic", "Paramedic Kit", 69, {}, { "Medic" }, {}, {}),
	pass("Lab", "Admin Panel", 69, {}, {}, { "Lab" }, {}),
	pass("Minigun", "Minigun", 79, { "Minigun" }, {}, {}, {}),
	pass("Melee", "Brawler Kit", 79, {}, { "Melee" }, {}, {}),
	pass("Guns", "Gunslinger Kit", 99, {}, { "Guns" }, {}, {}),
	pass("Shockwave", "Shockwave", 99, {}, {}, { "Shockwave" }, {}),
	pass("DoubleKos", "2x KOs", 129, {}, {}, { "DoubleKos" }, {}),
	pass("Powers", "Superpower Kit", 129, {}, { "Power" }, {}, {}),
	pass("Zombie", "Undead Dart", 199, { "ZombieDart" }, {}, { "ZombieOutbreak" }, {}),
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
	pass("Everything", "Ultimate Bundle", 699, {}, {}, {}, everythingIncludes),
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
		Rocket = 2107481535,
		Wardrobe = 2107187903,
		Throwables = 2109616357,
		Medic = 2107889416,
		Lab = 2109010565,
		Minigun = 2105669901,
		Melee = 2109400426,
		Guns = 2103893940,
		DoubleKos = 2109142495,
		Powers = 2109664346,
		Zombie = 2109394418,
		Vip = 2108111416,
		MonsterTruck = 2107823360,
		UnlimitedEvents = 2103995978,
		Tank = 2107799507,
		Vehicles = 2105537939,
		Everything = 2109352471,
		Shockwave = 2116315160,
	} :: { [string]: number },
	Products = {
		["FirstEvent"] = 3738786544,
		["TrialTool"] = 3738786555,
		["TrialAll"] = 3738786561,
		["Kos500"] = 3738786568,
		["Kos1500"] = 3738786574,
		["Kos4000"] = 3738786578,
		["StarterPack"] = 3738786584,
		["WelcomeBack"] = 3738786589,
		["AllEvents"] = 3738786595,
		["Skip.Kick"] = 3738786796,
		["Skip.GolfClub"] = 3738786801,
		["Skip.Shovel"] = 3738786804,
		["Skip.Bat"] = 3738786811,
		["Skip.Banana"] = 3738786817,
		["Skip.Slam"] = 3738786822,
		["Skip.HandCannon"] = 3738786829,
		["Skip.Bandage"] = 3738786832,
		["Skip.FireAxe"] = 3738786836,
		["Skip.PushGun"] = 3738786839,
		["Skip.BubbleWrap"] = 3738786841,
		["Skip.Slingshot"] = 3738786850,
		["Skip.FireJar"] = 3738786860,
		["Skip.Bottle"] = 3738786862,
		["Skip.Boomerang"] = 3738786870,
		["Skip.Rock"] = 3738786873,
		["Skip.Brick"] = 3738786878,
		["Skip.Balloon"] = 3738786883,
		["Skip.Rope"] = 3738786887,
		["Skip.Bow"] = 3738786890,
		["Skip.Lasso"] = 3738786896,
		["Skip.Mop"] = 3738786901,
		["Skip.Star"] = 3738786911,
		["Skip.Megaphone"] = 3738787367,
		["Skip.Knife"] = 3738786927,
		["Skip.NailGun"] = 3738786931,
		["Skip.PoisonDart"] = 3738786934,
		["Skip.Sign"] = 3738786941,
		["Skip.Antidote"] = 3738786943,
		["Skip.Spear"] = 3738786946,
		["Skip.Taser"] = 3738786957,
		["Skip.Splint"] = 3738786959,
		["Skip.SleepDart"] = 3738786966,
		["Skip.PoisonSplash"] = 3738786974,
		["Skip.BurnGel"] = 3738786979,
		["Skip.Defibrillator"] = 3738786983,
		["Skip.MedicineDart"] = 3738787152,
		["Skip.Handcuffs"] = 3738787158,
		["Skip.GrowthRay"] = 3738787162,
		["Skip.ShrinkRay"] = 3738787170,
		["Skip.Cape"] = 3738787173,
		["Skip.Medkit"] = 3738787179,
		["Skip.Fireworks"] = 3738787185,
		["Skip.BloodBag"] = 3738787191,
		["Skip.Harpoon"] = 3738787197,
		["Skip.Crossbow"] = 3738787201,
		["Skip.Shotgun"] = 3738787205,
		["Skip.SwapRay"] = 3738787211,
		["Skip.Revolver"] = 3738787216,
		["Skip.Grenade"] = 3738787220,
		["Skip.Flamethrower"] = 3738787225,
		["Skip.Crowbar"] = 3738787231,
		["Skip.BoilingWater"] = 3738787233,
		["Skip.Sword"] = 3738787240,
		["Skip.Katana"] = 3738787246,
		["Skip.Adrenaline"] = 3738787250,
		["Skip.PortalGun"] = 3738787257,
		["Skip.Mine"] = 3738787262,
		["Skip.TNT"] = 3738787268,
		["Skip.StickyBomb"] = 3738787271,
		["Skip.StitchKit"] = 3738787275,
		["Skip.FreezeRay"] = 3738787281,
		["Skip.C4"] = 3738787284,
		["Skip.Magnet"] = 3738787292,
		["Skip.Sledgehammer"] = 3738787301,
		["Skip.Prosthetic"] = 3738787307,
		["Skip.GravityGun"] = 3738787312,
		["Skip.Rifle"] = 3738787316,
		["Skip.CombatRifle"] = 3738787326,
		["Skip.Sniper"] = 3738787333,
		["Skip.Lightning"] = 3738787337,
		["Tool.BlackHole"] = 3738787346,
		["Tool.Chainsaw"] = 3738787351,
		["Tool.Laser"] = 3738787356,
		["Tool.EnergyBlade"] = 3738787364,
		["Event.DummyRain.1"] = 3738787576,
		["Event.DummyRain.3"] = 3738787579,
		["Event.DummyRain.6"] = 3738787582,
		["Event.DummyRain.10"] = 3738787591,
		["Event.MiniDummies.1"] = 3738787594,
		["Event.MiniDummies.3"] = 3738787599,
		["Event.MiniDummies.6"] = 3738787604,
		["Event.Disco.1"] = 3738787610,
		["Event.Disco.3"] = 3738787616,
		["Event.Disco.6"] = 3738787622,
		["Event.BeeSwarm.1"] = 3738787629,
		["Event.BeeSwarm.3"] = 3738787634,
		["Event.BeeSwarm.6"] = 3738787638,
		["Event.DogPack.1"] = 3738787645,
		["Event.DogPack.3"] = 3738787653,
		["Event.DogPack.6"] = 3738787660,
		["Event.BullRun.1"] = 3738787668,
		["Event.BullRun.3"] = 3738787674,
		["Event.BullRun.6"] = 3738787682,
		["Event.SnakeNest.1"] = 3738787685,
		["Event.SnakeNest.3"] = 3738787691,
		["Event.SnakeNest.6"] = 3738787698,
		["Event.SpiderNest.1"] = 3738787706,
		["Event.SpiderNest.3"] = 3738787711,
		["Event.SpiderNest.6"] = 3738787718,
		["Event.FireStorm.1"] = 3738787722,
		["Event.FireStorm.3"] = 3738787724,
		["Event.FireStorm.6"] = 3738787727,
		["Event.FlashFreeze.1"] = 3738787733,
		["Event.FlashFreeze.3"] = 3738787738,
		["Event.FlashFreeze.6"] = 3738787748,
		["Event.Tsunami.1"] = 3738787752,
		["Event.Tsunami.3"] = 3738787757,
		["Event.Tsunami.6"] = 3738787763,
		["Event.ZeroGravity.1"] = 3738787766,
		["Event.ZeroGravity.3"] = 3738787774,
		["Event.ZeroGravity.6"] = 3738787782,
		["Event.GiantDummy.1"] = 3738787788,
		["Event.GiantDummy.3"] = 3738787796,
		["Event.GiantDummy.6"] = 3738787800,
		["Event.SharkRain.1"] = 3738787806,
		["Event.SharkRain.3"] = 3738787811,
		["Event.SharkRain.6"] = 3738787818,
		["Event.BearAttack.1"] = 3738787995,
		["Event.BearAttack.3"] = 3738787999,
		["Event.BearAttack.6"] = 3738788002,
		["Event.GorillaRampage.1"] = 3738788007,
		["Event.GorillaRampage.3"] = 3738788013,
		["Event.GorillaRampage.6"] = 3738788019,
		["Event.CrocRaid.1"] = 3738788022,
		["Event.CrocRaid.3"] = 3738788029,
		["Event.CrocRaid.6"] = 3738788038,
		["Event.ZombieOutbreak.1"] = 3738788046,
		["Event.ZombieOutbreak.3"] = 3738788053,
		["Event.ZombieOutbreak.6"] = 3738788057,
		["Event.MeteorRain.1"] = 3738788061,
		["Event.MeteorRain.3"] = 3738788066,
		["Event.MeteorRain.6"] = 3738788073,
		["Event.Tornado.1"] = 3738788077,
		["Event.Tornado.3"] = 3738788082,
		["Event.Tornado.6"] = 3738788087,
		["Event.Airstrike.1"] = 3738788095,
		["Event.Airstrike.3"] = 3738788104,
		["Event.Airstrike.6"] = 3738788110,
		["Event.BlackHole.1"] = 3738788117,
		["Event.BlackHole.3"] = 3738788120,
		["Event.BlackHole.6"] = 3738788127,
		["Event.TRex.1"] = 3738788135,
		["Event.TRex.3"] = 3738788139,
		["Event.TRex.6"] = 3738788148,
		["Event.Nuke.1"] = 3738788153,
		["Event.Nuke.3"] = 3738788157,
		["Event.Nuke.6"] = 3738788163,
		["Event.Nuke.10"] = 3738788170,
		["Event.Fireworks.1"] = 3738788174,
		["Event.Fireworks.3"] = 3738788178,
		["Event.Fireworks.6"] = 3738788185,
		["Event.Rescue.1"] = 3738788193,
		["Event.Rescue.3"] = 3738788198,
		["Event.Rescue.6"] = 3738788204,
		["Event.Earthquake.1"] = 3738788213,
		["Event.Earthquake.3"] = 3738788218,
		["Event.Earthquake.6"] = 3738788224,
		["Event.Lightning.1"] = 3738788229,
		["Event.Lightning.3"] = 3738788235,
		["Event.Lightning.6"] = 3738788244,
		["Gift.Rocket"] = 3738788350,
		["Gift.Wardrobe"] = 3738788359,
		["Gift.Throwables"] = 3738788362,
		["Gift.Medic"] = 3738788369,
		["Gift.Lab"] = 3738788374,
		["Gift.Minigun"] = 3738788380,
		["Gift.Melee"] = 3738788384,
		["Gift.Guns"] = 3738788391,
		["Gift.DoubleKos"] = 3738788398,
		["Gift.Powers"] = 3738788401,
		["Gift.Zombie"] = 3738788412,
		["Gift.Vip"] = 3738788421,
		["Gift.MonsterTruck"] = 3738788424,
		["Gift.UnlimitedEvents"] = 3738788430,
		["Gift.Tank"] = 3738788434,
		["Gift.Vehicles"] = 3738788441,
		["Gift.Everything"] = 3738788445,
		["Gift.Shockwave"] = 3742599773,
	} :: { [string]: number },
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
