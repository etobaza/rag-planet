--!strict

local Icons = require(script.Parent.Icons)

local names: { [string]: string } = {
	Airstrike = "Jet",
	BlackHole = "BlackHoleEvent",
	Disco = "DiscoBall",
	DummyRain = "DummyRain",
	FireStorm = "FireStorm",
	FlashFreeze = "FlashFreeze",
	GiantDummy = "GiantDummy",
	MeteorRain = "Meteor",
	MiniDummies = "MiniDummies",
	Nuke = "Nuke",
	SharkRain = "Shark",
	Tornado = "Tornado",
	Tsunami = "Tsunami",
	ZeroGravity = "ZeroGravity",
	ZombieOutbreak = "ZombieOutbreak",
	BeeSwarm = "Bee",
	BullRun = "Bull",
	DogPack = "Dog",
	BearAttack = "Bear",
	GorillaRampage = "Gorilla",
	CrocRaid = "Croc",
	SnakeNest = "Snake",
	SpiderNest = "Spider",
	TRex = "TRex",
	Earthquake = "Quake",
	Lightning = "LightningStorm",
	Fireworks = "FireworksShow",
	Rescue = "Rescue",
}

return function(key: string): string
	local name = names[key]
	return if name and Icons.Has(name) then name else "Events"
end
