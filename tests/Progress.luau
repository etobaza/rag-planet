--!strict

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Color3 = roblox.Color3

local Progress = require("../src/shared/Config/Progress")
local Stickers = require("../src/shared/Config/Stickers")
local Store = require("../src/shared/Config/Store")
local Vehicles = require("../src/shared/Config/Vehicles")
local Ladder = require("../src/shared/Progress/Ladder")
local Daily = require("../src/shared/Progress/Daily")
local Calendar = require("../src/shared/Progress/Calendar")
local Book = require("../src/shared/Progress/Book")

local function count(map: { [any]: any }): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

local milestones = Progress.Milestones
assert(#milestones == 40, "40 milestones")
assert(milestones[1].Kos == 13 and milestones[40].Kos == 21500, "milestones run from 13 to 21,500 KOs")
local kinds = { Title = 0, Skin = 0, Event = 0 }
local unlockAt: { [number]: boolean } = {}
for _, kos in Progress.Unlocks do
	unlockAt[kos] = true
end
for index, milestone in milestones do
	assert(index == 1 or milestone.Kos > milestones[index - 1].Kos, "milestones ascend")
	assert(not unlockAt[milestone.Kos], `milestone {milestone.Kos} sits between tool unlocks`)
	local reward = milestone.Reward
	local kind = if reward.Title then "Title" elseif reward.Skin then "Skin" else "Event"
	kinds[kind] += 1
	assert(reward.Event == nil or Progress.EventByKey[reward.Event], "milestone event exists")
end
assert(kinds.Title == 19 and kinds.Skin == 15 and kinds.Event == 6, "19 titles, 15 skins, 6 event charges")
assert(#Progress.Skins == 17 and #Progress.Titles >= 22, "17 skin colours and every title named")

assert(#Progress.Events >= 24, "at least the 24 reference events")
assert(#Progress.FreeRotation == 43, "43-slot free rotation")
for _, key in Progress.FreeRotation do
	assert(Progress.EventByKey[key], `rotation event {key} exists`)
end
assert(#Progress.Calendar == 28, "28 calendar days")
assert(#Progress.Gifts == 5, "5 playtime gifts")
for index, minutes in { 10, 30, 60, 120, 180 } do
	assert(Progress.Gifts[index].Minutes == minutes, "gift times")
end
assert(#Progress.Settings >= 50, "about 50 settings")
assert(#Progress.Boards.Names >= 4, "at least 4 boards")

local tiers = { 0, 0, 0 }
for _, test in Progress.Tests do
	tiers[test.Tier] += 1
	assert(Progress.StuntByName[test.Stunt], `test {test.Id} uses a known stunt`)
end
assert(tiers[1] >= 7 and tiers[2] >= 10 and tiers[3] >= 11, "daily pools cover every reference test")

assert(#Stickers.Pages == 10 and #Stickers.All == 140, "140 stickers on 10 pages")
for _, sticker in Stickers.All do
	assert(Progress.StuntByName[sticker.Stunt], `sticker {sticker.Id} uses a known stunt`)
end
assert(Stickers.Pages[1].Kos == 25 and Stickers.Pages[10].Kos == 150, "page rewards rise from 25 to 150")

assert(#Store.Passes == 18, "18 passes")
assert(count(Store.Setup.Passes) == 18, "every pass has a setup id")
for name in Store.Setup.Products do
	assert(Store.ProductByName[name], `setup product {name} exists`)
end
local events, gifts = 0, 0
for _, product in Store.Products do
	if product.Event then
		events += 1
	elseif product.Pass then
		gifts += 1
	end
	assert(product.Robux > 0, "every product has a price")
end
assert(events == #Progress.Events * 3 + 2 and gifts == 18, "event packs and pass gift twins")
local function drawn(folder: string, name: string)
	assert(fs.isFile(`assets/images/Store/{folder}/{name}.png`), `store art for {folder} {name}`)
end
for _, pass in Store.Passes do
	drawn("Pass", pass.Key)
end
for _, event in Progress.Events do
	drawn("Event", event.Key)
end
for _, product in Store.Products do
	if product.Tool and product.Name:sub(1, 5) == "Tool." then
		drawn("Tool", product.Tool)
	elseif
		product.Kos
		or product.Offer
		or product.Once
		or product.Trial
		or product.TrialAll
		or product.AllEvents
	then
		drawn("Offer", product.Name)
	end
end
local listed: { [number]: string } = {}
for _, pass in Store.Passes do
	local id = Store.Setup.Passes[pass.Key]
	assert(id > 0 and not listed[id], `pass {pass.Key} has its own live id`)
	listed[id] = pass.Key
end
for _, product in Store.Products do
	local id = Store.Setup.Products[product.Name] or 0
	assert(id > 0 and not listed[id], `product {product.Name} has its own live id`)
	listed[id] = product.Name
	assert(Store.NameById[id] == product.Name, `product {product.Name} is granted by its id`)
end
assert(Store.SkipPrice(2) == 9 and Store.SkipPrice(8400) == 129, "skip prices at the ends")
local mid, late = Store.SkipPrice(200), Store.SkipPrice(3600)
assert(mid >= 15 and mid <= 39 and late >= 49 and late <= 89, "skip price bands")

local source = fs.readFile("src/shared/Sandbox/Tools.luau")
local families = { Hand = true, Melee = true, Gun = true, Throw = true, Launcher = true }
for family in Store.Families do
	families[family] = true
end
local seen = 0
for key, family in string.gmatch(source, '\n%s*{%s*"(%w+)",%s*"[^"]*",%s*"(%w+)"') do
	if families[family] then
		seen += 1
		assert(
			key == Progress.Always or Progress.Unlocks[key] or Progress.RobuxOnly[key],
			`tool {key} needs a KO unlock row or a Robux-only entry in Config/Progress`
		)
	end
end
assert(seen > 0, "tool catalogue parsed")

local next, previous = Ladder.Next(0)
assert(next and next.Kos == 2 and previous == 0, "first carrot is at 2 KOs")
local crossed = Ladder.Crossed(0, 5)
assert(#crossed == 4, "kick, golf club, shovel and bat unlock by 5 KOs")
assert(
	#Ladder.Crossed(12, 13) == 1 and Ladder.Crossed(12, 13)[1].Milestone == 1,
	"13 KOs is the first milestone"
)
assert(Ladder.Owns({}, {}, "Pistol", "Gun") and Ladder.Owns({}, {}, "Hand", "Hand"), "starters are owned")
assert(not Ladder.Owns({}, {}, "Sniper", "Gun"), "locked tools are not owned")
local vip = Ladder.Expand({ Vip = true })
assert(
	Ladder.Owns({}, vip, "Sniper", "Gun") and not Ladder.Owns({}, vip, "Rocket", "Launcher"),
	"VIP owns KO tools only"
)
assert(Ladder.Perks(vip).Gold, "VIP turns tools gold")
local everything = Ladder.Expand({ Everything = true })
assert(everything.Vip and everything.Rocket and not everything.Tank, "everything except vehicles")
assert(Ladder.Perks(everything).Shockwave, "everything fires the shockwave")
assert(not Ladder.Perks(vip).Shockwave, "the shockwave is its own pass")
local sold: { [string]: boolean } = {}
for _, pass in Store.Passes do
	for _, key in pass.Tools do
		assert(Progress.RobuxOnly[key], `pass tool {key} is Robux-only`)
		sold[key] = true
	end
end
for _, product in Store.Products do
	if product.Tool then
		sold[product.Tool] = true
	end
end
for key in Progress.RobuxOnly do
	assert(sold[key], `Robux-only tool {key} is sold by a pass or a product`)
end
local zombie = Ladder.Perks(Ladder.Expand({ Zombie = true }))
assert(Ladder.Unlimited(zombie, "ZombieOutbreak"), "the zombie pass starts outbreaks without charges")
assert(not Ladder.Unlimited(zombie, "Nuke"), "the zombie pass frees only the outbreak")
assert(
	Ladder.Unlimited(Ladder.Perks({ UnlimitedEvents = true }), "Nuke"),
	"unlimited events frees every event"
)
assert(
	Ladder.Perks(everything).Barrels and Ladder.Perks({ Rocket = true }).Barrels,
	"rocket pass places barrels"
)
local garage = Ladder.Perks(Ladder.Expand({ Vehicles = true }))
local gated = 0
for kind, row in Vehicles.Rows do
	if row.Pass then
		gated += 1
		assert(
			Store.PassByKey[row.Pass] and garage[row.Pass],
			`{kind} is unlocked by a pass and the vehicle pack`
		)
		assert(not Ladder.Perks(everything)[row.Pass], `{kind} stays out of the everything pass`)
	end
end
assert(gated == 2, "the monster truck and the tank are pass vehicles")
assert(count(Ladder.Unmask(Ladder.Mask(everything))) == count(everything), "pass mask round trip")
assert(Ladder.Trial({ Sniper = 30 }, 0, "Sniper") and Ladder.Trial({}, 10, "Bat"), "trials grant use")

local owns = function(_key: string): boolean
	return false
end
local ids = Daily.Roll(20000, owns)
assert(#ids == 3, "three daily tests")
for tier, id in ids do
	local test = Daily.ById[id]
	assert(test and test.Tier == tier and test.Tool == nil, "tool tests need the tool")
end
local again = Daily.Roll(20000, owns)
assert(ids[1] == again[1] and ids[2] == again[2] and ids[3] == again[3], "same tests for everyone that day")
local other = Daily.Reroll(20000, 1, ids[1], owns)
assert(other and other ~= ids[1], "reroll picks another test")
local launch = Daily.ById.Launch100
assert(Daily.Advance(launch, 40, 80) == 80 and Daily.Advance(launch, 80, 40) == 80, "max tests keep the best")
assert(
	Daily.Advance(Daily.ById.Kos5, 2, 2) == 4 and Daily.Advance(Daily.ById.Kos5, 4, 9) == 5,
	"add tests stack"
)
assert(Daily.Free(20000) ~= nil and Daily.Strong(14 * 1500) == "Nuke", "top event every 14th day")
assert(Daily.Week(0) == 0 and Daily.Week(4 * 86400) == 1, "weeks start on Monday")
assert(Daily.GiftReady(600, 1) and not Daily.GiftReady(599, 1), "first gift at 10 minutes")

assert(Calendar.Length == 28 and Calendar.Week == 7, "four weeks of seven reward days")
for index, reward in Progress.Calendar do
	assert(reward.Event == nil or Progress.EventByKey[reward.Event], `calendar day {index} event exists`)
	local swaps = reward.Event or reward.NextTool or reward.TrialBand or reward.Tool
	assert(not swaps or (reward.Fallback or 0) > 0, `calendar day {index} pays KOs when its prize is moot`)
	if Calendar.Jackpot(index) then
		local tool = reward.Tool
		assert(tool and Progress.RobuxOnly[tool], `calendar day {index} is a tool to keep`)
		drawn("Tool", tool :: string)
	end
end
assert(
	Calendar.Reward(0) == Progress.Calendar[1] and Calendar.Reward(28) == Progress.Calendar[1],
	"calendar loops"
)
assert(Calendar.Ready(99, 100) and not Calendar.Ready(100, 100), "one calendar claim a day")
assert(
	Calendar.Streak(3, 99, 100) == 4 and Calendar.Streak(3, 98, 100) == 1,
	"a missed day restarts the streak"
)
assert(Calendar.Streak(3, 100, 100) == 3, "a claimed day keeps its streak")
assert(Calendar.Running(3, 99, 100) == 3 and Calendar.Running(3, 98, 100) == 0, "a streak lapses after a day")
assert(Calendar.Bonus(1) == 0 and Calendar.Bonus(4) == 3 * Progress.Streak.Kos, "streak bonus grows daily")
assert(Calendar.Bonus(99) == Progress.Streak.Kos * Progress.Streak.Cap, "streak bonus caps")
assert(Calendar.Done(10, 100, 100) == 10 and Calendar.Done(28, 99, 100) == 0, "a new cycle starts empty")
assert(Calendar.Done(28, 100, 100) == 28, "the last day shows the full calendar")
local function never(_key: string): boolean
	return false
end
local function always(_key: string): boolean
	return true
end
local newcomer: Calendar.Owner = { Tool = never, Title = never, Skin = never, Unlimited = never }
local collector: Calendar.Owner = { Tool = always, Title = always, Skin = always, Unlimited = always }
local jackpot = Calendar.Resolve(Progress.Calendar[7], newcomer)
assert(jackpot.Tool == "Laser" and jackpot.Title == "Regular" and jackpot.Kos == nil, "day 7 is the laser")
local repeated = Calendar.Resolve(Progress.Calendar[7], collector)
assert(repeated.Tool == nil and repeated.Title == nil and repeated.Kos == 500, "an owned jackpot pays KOs")
local charge = Calendar.Resolve(Progress.Calendar[2], newcomer)
assert(charge.Event == "DummyRain" and charge.Count == 2 and charge.Kos == nil, "day 2 is event charges")
assert(Calendar.Resolve(Progress.Calendar[2], collector).Kos == 40, "unlimited events swap charges for KOs")
assert(Ladder.NextTool(never) == "Kick" and Ladder.NextTool(always) == nil, "next tool is the lowest rung")
assert(Calendar.Resolve(Progress.Calendar[6], newcomer).Tool == "Kick", "day 6 skips to the next tool")
local trial = Calendar.Resolve(Progress.Calendar[3], newcomer)
assert(trial.Tool == "GravityGun" and trial.Trial == 600, "day 3 lends the strongest mid-ladder tool")
assert(Calendar.Resolve(Progress.Calendar[10], collector).TrialAll == 900, "day 10 lends every tool")

local bests = Book.Insert({}, 50, 5) :: { number }
for _, value in { 10, 80, 30, 70, 60 } do
	bests = Book.Insert(bests, value, 5) or bests
end
assert(#bests == 5 and bests[1] == 80 and bests[5] == 30, "top five bests kept")
assert(Book.Insert(bests, 20, 5) == nil, "a lower value is not a best")
local crowd = Book.Multiplier({ Witnesses = 40 })
assert(crowd == Progress.CrowdCap, "crowd bonus caps")
local alive = Book.Multiplier({ Alive = true, Conscious = true, Late = 0.2 })
assert(alive == Progress.ConsciousBonus * 3, "conscious landing and a late catch multiply")
assert(Book.Impact(0, -10, 60) == 0, "a body at the ground lands now")
assert(math.abs(Book.Impact(30, 0, 60) - 1) < 1e-9, "30 studs at rest falls in a second")
assert(Book.Impact(30, -30, 60) < Book.Impact(30, 0, 60), "falling faster lands sooner")
for _, map in { Progress.HazardStunts, Progress.TreatStunts } do
	for origin, kind in map do
		assert(Progress.StuntByName[kind], `{origin} reports a known stunt`)
	end
end
local earned = Book.Earned("Ko", 1, 25, {})
assert(#earned == 2, "lifetime count earns every reached sticker")
local limbs = { Head = { Bleed = 0 }, Torso = { Bleed = 0 } }
local healthy =
	{ Alive = true, Conscious = true, Frozen = 0, Burning = 0, Blood = 100, Pain = 0, Limbs = limbs }
assert(Book.Trouble(healthy) == 0, "healthy dummies are fine")
assert(Book.Trouble({
	Alive = false,
	Conscious = false,
	Frozen = 0,
	Burning = 0,
	Blood = 10,
	Pain = 0,
	Limbs = limbs,
}) == 2, "dead dummies are in deep trouble")
assert(Book.Trouble({
	Alive = true,
	Conscious = true,
	Frozen = 0,
	Burning = 0,
	Blood = 75,
	Pain = 0,
	Limbs = limbs,
}) == 1, "low blood is trouble")
