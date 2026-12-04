--!strict

local roblox = require("@lune/roblox")
local env = getfenv(1)
env.Color3 = roblox.Color3

local Planet = require("../src/shared/Config/Planet")
local Progress = require("../src/shared/Config/Progress")
local FeatLadder = require("../src/shared/Progress/FeatLadder")

type Event = { Kind: string, Name: string, Value: number }

local events: { Event } = {}
local sink: FeatLadder.Sink = {
	Feat = function(_owner: any, name: string, chain: number)
		table.insert(events, { Kind = "Feat", Name = name, Value = chain })
	end,
	Record = function(_owner: any, stunt: string, value: number)
		table.insert(events, { Kind = "Record", Name = stunt, Value = value })
	end,
}

local dt = 1 / 30
local clock = 0

local function take(): { Event }
	local list = table.clone(events)
	table.clear(events)
	return list
end

local function fly(
	state: FeatLadder.State,
	seconds: number,
	mach: number,
	power: number,
	low: number?,
	altitude: number?,
	fall: number?
)
	for _ = 1, math.max(1, math.round(seconds / dt)) do
		clock += dt
		FeatLadder.Step(state, sink, "pilot", clock, dt, mach, power, low or 0, altitude or 200, fall or 0)
	end
end

local function only(list: { Event }, kind: string, name: string, message: string): Event
	assert(#list == 1, `{message}: expected one event, got {#list}`)
	assert(list[1].Kind == kind and list[1].Name == name, `{message}: got {list[1].Kind} {list[1].Name}`)
	return list[1]
end

local rules = Progress.FeatRules

for _, feat in Progress.Feats do
	assert(Progress.FeatByName[feat.Name] == feat, `feat {feat.Name} is indexed`)
	assert(feat.Tier >= 1 and feat.Tier <= 3 and feat.Points > 0, `feat {feat.Name} has a tier and points`)
	assert(feat.Stunt == nil or Progress.StuntByName[feat.Stunt], `feat {feat.Name} counts a known stunt`)
end
for _, ladder in { rules.Sea, rules.Ground, rules.Smash, rules.Landing } do
	for index, row in ladder do
		assert(Progress.FeatByName[row.Feat], `ladder feat {row.Feat} exists`)
		assert(index == 1 or row.At > ladder[index - 1].At, "ladder steps ascend")
	end
end
for _, name in { "TopSpeed", "WaveSkim", "GroundRip", "Smash", "HeroLanding" } do
	assert(Progress.StuntByName[name], `stunt {name} exists`)
end
assert(#Progress.Stunts <= 255, "stunt indices fit the U8 packets")
assert(#Progress.Feats <= 255, "feat indices fit the U8 packet")
assert(rules.LowCeiling >= 1.4 + rules.LowHeight, "the low gate covers land skims")

assert(
	FeatLadder.Multiplier(1) == 1 and FeatLadder.Multiplier(2) == 1.25,
	"the combo grows a quarter per feat"
)
assert(FeatLadder.Multiplier(50) == rules.ComboMax, "the combo caps")
assert(FeatLadder.Points(Progress.FeatByName.SonicBoom, 3) == 225, "points scale with the combo")

local state = FeatLadder.New()
fly(state, 1, 0.5, 0.1)
assert(#take() == 0, "subsonic cruising earns nothing")
fly(state, 0.2, 1.1, 0.4)
assert(
	only(take(), "Feat", "SonicBoom", "crossing Mach in a dash booms").Value == 1,
	"first feat starts a chain"
)
fly(state, 2, 1.4, 0.45)
assert(#take() == 0, "staying supersonic booms once")
fly(state, 0.5, 0.5, 0)
local dashEnd = take()
assert(
	only(dashEnd, "Record", "TopSpeed", "a dash ends with its top speed").Value == 1.4,
	"top speed is the peak"
)
fly(state, 0.2, 1.2, 0.4)
assert(#take() == 0, "a second crossing inside the cooldown is spent silently")
fly(state, 0.3, 0.5, 0)
take()
fly(state, rules.BoomCooldown, 0.5, 0)
fly(state, 0.2, 1.2, 0.1)
assert(#take() == 0, "crossing Mach without dash power earns nothing")
fly(state, 0.5, 1.3, 0.6)
assert(#take() == 0, "powering up after the crossing earns nothing")

state = FeatLadder.New()
fly(state, 0.1, 0.5, 0.3)
fly(state, 0.1, 1.2, 0.35)
fly(state, 0.1, 5.2, 0.6)
local ladderRun = take()
assert(#ladderRun == 2 and ladderRun[2].Name == "Hypersonic", "Mach 5 in a strong dash is hypersonic")
assert(ladderRun[2].Value == 2, "feats inside the gap chain")
fly(state, rules.FireSeconds - 0.1, 8, 0.9)
assert(#take() == 0, "the fireball needs the full hold")
fly(state, 0.2, 8, 0.9)
assert(
	only(take(), "Feat", "Fireball", "holding max power is a fireball").Value == 3,
	"the chain keeps growing"
)
fly(state, 3, 8, 0.95)
assert(#take() == 0, "one fireball per hold")
fly(state, 0.2, 8, 0.4)
fly(state, rules.FireSeconds + 0.2, 8, 0.9)
assert(#take() == 0, "the fireball cooldown holds")

state = FeatLadder.New()
clock += 100
fly(state, 1.6, 0.6, 0.3, FeatLadder.Sea)
assert(only(take(), "Feat", "WaveSkimmer", "skimming the sea").Value == 1, "a skim starts a chain")
fly(state, 0.3, 0.6, 0.3, FeatLadder.None)
fly(state, 2.5, 0.6, 0.3, FeatLadder.Sea)
assert(only(take(), "Feat", "WaveRider", "a short hop keeps the run").Name == "WaveRider", "tier two")
fly(state, 4, 0.6, 0.3, FeatLadder.Sea)
assert(only(take(), "Feat", "TidalRun", "a long skim").Name == "TidalRun", "tier three")
fly(state, 3, 0.6, 0.3, FeatLadder.Sea)
assert(#take() == 0, "the ladder tops out")
fly(state, rules.LowGrace + 0.1, 0.6, 0.3, FeatLadder.None)
assert(
	only(take(), "Record", "WaveSkim", "leaving the band ends the run").Value == 11,
	"the run length is recorded"
)
fly(state, 2, 0.6, 0.3, FeatLadder.Ground)
assert(#take() == 0, "a new run waits out the cooldown")
fly(state, rules.LowCooldown, 0.6, 0.3, FeatLadder.Ground)
assert(
	only(take(), "Feat", "GroundRipper", "ripping the ground after the cooldown").Name == "GroundRipper",
	"ok"
)
fly(state, 0.1, 0.6, 0.3, FeatLadder.Sea)
assert(
	only(take(), "Record", "GroundRip", "crossing to the sea ends the land run").Value == 3,
	"only scored time is recorded"
)

state = FeatLadder.New()
clock += 100
FeatLadder.Smash(state, sink, "pilot", clock, 3)
assert(#take() == 0, "a few strikes are not a feat")
FeatLadder.Smash(state, sink, "pilot", clock + 0.5, 3)
assert(only(take(), "Feat", "Wrecker", "a smash streak").Name == "Wrecker", "wrecking ball")
FeatLadder.Smash(state, sink, "pilot", clock + 1, 34)
assert(only(take(), "Feat", "CityWrecker", "a huge step jumps to the top tier").Name == "CityWrecker", "top")
FeatLadder.Smash(state, sink, "pilot", clock + 1.5, rules.SmashRepeat)
assert(only(take(), "Feat", "CityWrecker", "the top tier repeats").Name == "CityWrecker", "repeat")
clock += 1.5
fly(state, rules.SmashGap + 0.1, 0.5, 0)
assert(only(take(), "Record", "Smash", "a quiet gap ends the streak").Value == 80, "streak count")

state = FeatLadder.New()
clock += 100
fly(state, 0.5, 0.7, 0.4, FeatLadder.None, 100, 300)
FeatLadder.Land(state, sink, "pilot", clock, 300)
assert(only(take(), "Feat", "SuperLanding", "a fast dive lands big").Name == "SuperLanding", "landing")
FeatLadder.Land(state, sink, "pilot", clock + 1, 300)
assert(#take() == 0, "landings have a cooldown")
fly(state, rules.LandingCooldown, 0.3, 0, FeatLadder.None, 100, 100)
FeatLadder.Land(state, sink, "pilot", clock, 5000)
assert(
	only(take(), "Feat", "HeroLanding", "a claimed speed is capped by the tracked fall").Name == "HeroLanding",
	"cap"
)
clock += 10
FeatLadder.Land(state, sink, "pilot", clock, 5000)
assert(#take() == 0, "a landing long after any fall earns nothing")

state = FeatLadder.New()
clock += 100
fly(state, 0.1, 0, 0, FeatLadder.None, 500)
fly(state, 0.1, 0, 0, FeatLadder.None, Planet.OrbitAltitude)
assert(only(take(), "Feat", "Orbit", "reaching orbit").Name == "Orbit", "orbit")
fly(state, 1, 0, 0, FeatLadder.None, Planet.OrbitAltitude)
fly(state, 0.1, 0, 0, FeatLadder.None, 5000)
fly(state, 0.1, 0, 0, FeatLadder.None, Planet.OrbitAltitude)
assert(#take() == 0, "orbit has a cooldown")

state = FeatLadder.New()
fly(state, 0.1, 0.5, 0.3)
fly(state, 0.1, 1.2, 0.35)
take()
fly(state, rules.ComboGap + 0.5, 0.5, 0)
take()
fly(state, rules.BoomCooldown, 0.5, 0.3)
fly(state, 0.1, 1.2, 0.35)
local fresh = take()
assert(fresh[#fresh].Name == "SonicBoom" and fresh[#fresh].Value == 1, "a pause resets the chain")
