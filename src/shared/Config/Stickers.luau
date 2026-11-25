--!strict

export type Sticker = { Id: string, Page: number, Stunt: string, Goal: number, Name: string }
export type Page = { Name: string, Kos: number, Event: string, Stickers: { Sticker } }

type Entry = { Stunt: string, Goal: number, Name: string }
type Row = { Name: string, Kos: number, Event: string, Entries: { Entry } }

local function entry(stunt: string, goal: number, name: string): Entry
	return { Stunt = stunt, Goal = goal, Name = name }
end

local function page(name: string, kos: number, event: string, entries: { Entry }): Row
	return { Name = name, Kos = kos, Event = event, Entries = entries }
end

local pageRows: { Row } = {
	page("First Day", 25, "DummyRain", {
		entry("Ko", 1, "First knockout"),
		entry("Throw", 1, "First throw"),
		entry("Launch", 50, "Fifty-stud fling"),
		entry("Rescue", 1, "First rescue"),
		entry("Scan", 1, "First scan"),
		entry("Revive", 1, "Back from the brink"),
		entry("Ko", 25, "Twenty-five down"),
		entry("Height", 50, "Up and away"),
		entry("Bones", 3, "Crunchy landing"),
		entry("Combo", 5, "Five-hit combo"),
		entry("Kill", 10, "Ten for the graves"),
		entry("Chain", 2, "Two in one blast"),
		entry("Throw", 50, "Arm day"),
		entry("Ko", 100, "Century"),
	}),
	page("Hard Landings", 35, "MiniDummies", {
		entry("Bones", 5, "Five bones, one fall"),
		entry("Bones", 10, "Ten bones, one fall"),
		entry("Bones", 15, "Every bone counts"),
		entry("Height", 100, "Cloud scraper"),
		entry("Height", 150, "Low orbit"),
		entry("Height", 250, "Weather balloon"),
		entry("Launch", 150, "Long haul"),
		entry("Launch", 300, "Out of the park"),
		entry("Launch", 500, "Postcode change"),
		entry("Trampoline", 1, "Boing"),
		entry("Seesaw", 1, "Seesaw slingshot"),
		entry("Slide", 1, "Slide finish"),
		entry("Dive", 1, "Belly flop"),
		entry("TowerDrop", 1, "Tower drop"),
	}),
	page("Sticky Situations", 50, "Disco", {
		entry("Lava", 1, "Hot tub"),
		entry("Quicksand", 1, "Sinking feeling"),
		entry("Honey", 1, "Stuck on you"),
		entry("Ice", 1, "Skate night"),
		entry("Acid", 1, "Sour bath"),
		entry("Drown", 1, "Deep end"),
		entry("WaterShock", 1, "Electric pool"),
		entry("Lava", 10, "Lava regular"),
		entry("Acid", 10, "Acid regular"),
		entry("Quicksand", 10, "Sand collector"),
		entry("Shredder", 1, "Paper jam"),
		entry("Crusher", 1, "Pancake"),
		entry("Tesla", 1, "Hair raiser"),
		entry("SpikeWall", 1, "Pinned"),
	}),
	page("First Aid", 60, "BeeSwarm", {
		entry("Bandage", 1, "Patched up"),
		entry("Splint", 1, "Straight again"),
		entry("Stitch", 1, "Sewn shut"),
		entry("Transfuse", 1, "Top-up"),
		entry("Cpr", 1, "Kiss of life"),
		entry("Defib", 1, "Clear!"),
		entry("Heart", 3, "Heart mechanic"),
		entry("Rescue", 10, "Ten saved"),
		entry("Rescue", 50, "Field medic"),
		entry("Revive", 10, "Second chances"),
		entry("Revive", 50, "Miracle worker"),
		entry("Limb", 1, "Spare part"),
		entry("Cure", 1, "Antidote"),
		entry("Alive", 5, "Walked it off"),
	}),
	page("Toolbox", 75, "FireStorm", {
		entry("HomeRun", 1, "Home run"),
		entry("AxeLimb", 3, "Lumberjack"),
		entry("Sever", 10, "Some assembly required"),
		entry("Gib", 1, "Confetti"),
		entry("ShakeRip", 1, "Shake it off"),
		entry("Pull", 1, "Pulled out"),
		entry("BowPin", 1, "Pinned to the wall"),
		entry("HarpoonPull", 1, "Reeled in"),
		entry("PushLaunch", 30, "Push it"),
		entry("Lasso", 1, "Yee-haw"),
		entry("Cuff", 1, "You're nicked"),
		entry("BalloonLift", 1, "Up, up and away"),
		entry("Portal", 1, "Now you see me"),
		entry("Combo", 10, "Ten-hit combo"),
	}),
	page("Odd Science", 90, "FlashFreeze", {
		entry("Giant", 1, "Big guy"),
		entry("Shrink", 1, "Pocket sized"),
		entry("Shatter", 2, "Ice sculptures"),
		entry("Zombie", 1, "Patient zero"),
		entry("Cure", 5, "Pharmacist"),
		entry("Singularity", 1, "Event horizon"),
		entry("Magnet", 1, "Magnetic personality"),
		entry("Arc", 3, "Chain lightning"),
		entry("Burn", 1, "Toasty"),
		entry("Freeze", 1, "Chilled"),
		entry("Sleep", 1, "Nap time"),
		entry("Poison", 1, "Bad lunch"),
		entry("Shock", 1, "Zapped"),
		entry("Portal", 5, "Portal hopper"),
	}),
	page("Machines", 100, "Tornado", {
		entry("Fan", 1, "Breezy"),
		entry("RocketRide", 1, "Lift-off"),
		entry("Cannon", 1, "Human cannonball"),
		entry("SpinArm", 1, "Batted away"),
		entry("Train", 1, "Wrong platform"),
		entry("CrashCar", 1, "Crash test"),
		entry("Gyro", 1, "Dizzy"),
		entry("FightRing", 1, "Last one standing"),
		entry("Catapult", 1, "Siege engine"),
		entry("Boulder", 1, "Rolling stone"),
		entry("Factory", 1, "Assembly line"),
		entry("Crane", 1, "Beam me down"),
		entry("WreckingBall", 1, "Wrecked"),
		entry("Target", 100, "Bullseye"),
	}),
	page("Big Events", 115, "BlackHole", {
		entry("EventAirstrike", 1, "Airstrike"),
		entry("EventBlackHole", 1, "Black hole"),
		entry("EventDisco", 1, "Disco party"),
		entry("EventDummyRain", 1, "Dummy rain"),
		entry("EventFireStorm", 1, "Fire storm"),
		entry("EventFlashFreeze", 1, "Flash freeze"),
		entry("EventGiantDummy", 1, "Giant dummy"),
		entry("EventMeteorRain", 1, "Meteor rain"),
		entry("EventMiniDummies", 1, "Mini dummies"),
		entry("EventNuke", 1, "Nuke"),
		entry("EventSharkRain", 1, "Shark rain"),
		entry("EventTornado", 1, "Tornado"),
		entry("EventTsunami", 1, "Tsunami"),
		entry("EventZeroGravity", 1, "Zero gravity"),
		entry("EventZombieOutbreak", 1, "Zombie outbreak"),
		entry("EventBeeSwarm", 1, "Bee swarm"),
	}),
	page("Wild Things", 130, "TRex", {
		entry("EventBullRun", 1, "Bull run"),
		entry("EventDogPack", 1, "Dog pack"),
		entry("EventBearAttack", 1, "Bear attack"),
		entry("EventGorillaRampage", 1, "Gorilla rampage"),
		entry("EventCrocRaid", 1, "Croc raid"),
		entry("EventSnakeNest", 1, "Snake nest"),
		entry("EventSpiderNest", 1, "Spider nest"),
		entry("EventTRex", 1, "T-rex attack"),
		entry("Feed", 1, "Feeding time"),
		entry("Feed", 10, "Zookeeper"),
		entry("AnimalRescue", 1, "Out of the jaws"),
		entry("AnimalRescue", 10, "Animal whisperer"),
		entry("DogFetch", 1, "Fetch!"),
		entry("Grave", 1, "Rest in pieces"),
	}),
	page("City Hero", 150, "Nuke", {
		entry("Catch", 1, "Caught you"),
		entry("Catch", 25, "Safety net"),
		entry("CatchScore", 500, "Last-second save"),
		entry("FlingHands", 200, "Hand-thrown"),
		entry("FlingTool", 400, "Tool-assisted"),
		entry("FlingToy", 600, "Machine-assisted"),
		entry("FlingFlight", 1000, "Air mail"),
		entry("FlingFlight", 3000, "Cross-town express"),
		entry("Juggle", 3, "Juggler"),
		entry("Juggle", 7, "Sky juggle"),
		entry("Splat", 1, "Window cleaner"),
		entry("Crowd", 10, "Crowd pleaser"),
	}),
}

local pages: { Page } = {}
local all: { Sticker } = {}
local byId: { [string]: Sticker } = {}
local byStunt: { [string]: { Sticker } } = {}
for pageIndex, row in pageRows do
	local list: { Sticker } = {}
	for index, item in row.Entries do
		local sticker: Sticker = table.freeze({
			Id = `{pageIndex}.{index}`,
			Page = pageIndex,
			Stunt = item.Stunt,
			Goal = item.Goal,
			Name = item.Name,
		})
		table.insert(list, sticker)
		table.insert(all, sticker)
		byId[sticker.Id] = sticker
		local bucket = byStunt[sticker.Stunt]
		if not bucket then
			bucket = {}
			byStunt[sticker.Stunt] = bucket
		end
		table.insert(bucket, sticker)
	end
	table.insert(
		pages,
		table.freeze({ Name = row.Name, Kos = row.Kos, Event = row.Event, Stickers = table.freeze(list) })
	)
end
for _, bucket in byStunt do
	table.freeze(bucket)
end

return table.freeze({
	Pages = table.freeze(pages),
	All = table.freeze(all),
	ById = table.freeze(byId),
	ByStunt = table.freeze(byStunt),
})
