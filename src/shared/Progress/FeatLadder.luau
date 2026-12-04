--!strict

local Planet = require("../Config/Planet")
local Progress = require("../Config/Progress")

export type Sink = {
	Feat: (owner: any, name: string, chain: number) -> (),
	Record: (owner: any, stunt: string, value: number) -> (),
}

export type State = {
	Chain: number,
	ChainAt: number,
	Subsonic: boolean,
	BoomAt: number,
	HyperReady: boolean,
	HyperAt: number,
	FireReady: boolean,
	FireHeld: number,
	FireAt: number,
	Peak: number,
	Low: number,
	LowTime: number,
	LowOut: number,
	LowTier: number,
	LowAt: number,
	Smashed: number,
	SmashTier: number,
	SmashAt: number,
	Fall: number,
	FallAt: number,
	LandAt: number,
	OrbitReady: boolean,
	OrbitAt: number,
}

local rules = Progress.FeatRules
local never = -math.huge

local FeatLadder = {
	None = 0,
	Sea = 1,
	Ground = 2,
}

function FeatLadder.New(): State
	return {
		Chain = 0,
		ChainAt = never,
		Subsonic = true,
		BoomAt = never,
		HyperReady = true,
		HyperAt = never,
		FireReady = true,
		FireHeld = 0,
		FireAt = never,
		Peak = 0,
		Low = FeatLadder.None,
		LowTime = 0,
		LowOut = 0,
		LowTier = 0,
		LowAt = never,
		Smashed = 0,
		SmashTier = 0,
		SmashAt = never,
		Fall = 0,
		FallAt = never,
		LandAt = never,
		OrbitReady = false,
		OrbitAt = never,
	}
end

function FeatLadder.Multiplier(chain: number): number
	return math.min(1 + rules.ComboStep * (math.max(chain, 1) - 1), rules.ComboMax)
end

function FeatLadder.Points(feat: Progress.Feat, chain: number): number
	return math.round(feat.Points * FeatLadder.Multiplier(chain))
end

local function award(state: State, sink: Sink, owner: any, now: number, name: string)
	state.Chain = if now - state.ChainAt <= rules.ComboGap then state.Chain + 1 else 1
	state.ChainAt = now
	sink.Feat(owner, name, state.Chain)
end

local function ready(now: number, last: number, cooldown: number): boolean
	return now - last >= cooldown
end

local function boom(state: State, sink: Sink, owner: any, now: number, mach: number, power: number)
	if mach < rules.BoomRearm then
		state.Subsonic = true
	end
	if state.Subsonic and mach >= rules.BoomMach then
		state.Subsonic = false
		if power >= rules.BoomPower and ready(now, state.BoomAt, rules.BoomCooldown) then
			state.BoomAt = now
			award(state, sink, owner, now, "SonicBoom")
		end
	end
	if mach < rules.HyperRearm then
		state.HyperReady = true
	end
	if state.HyperReady and mach >= rules.HyperMach then
		state.HyperReady = false
		if power >= rules.HyperPower and ready(now, state.HyperAt, rules.HyperCooldown) then
			state.HyperAt = now
			award(state, sink, owner, now, "Hypersonic")
		end
	end
end

local function fireball(
	state: State,
	sink: Sink,
	owner: any,
	now: number,
	dt: number,
	mach: number,
	power: number
)
	if power < rules.FireRearm then
		state.FireReady = true
	end
	state.FireHeld = if power >= rules.FirePower and mach >= rules.FireMach then state.FireHeld + dt else 0
	if state.FireReady and state.FireHeld >= rules.FireSeconds then
		state.FireReady = false
		if ready(now, state.FireAt, rules.FireCooldown) then
			state.FireAt = now
			award(state, sink, owner, now, "Fireball")
		end
	end
	if power > 0 then
		state.Peak = math.max(state.Peak, mach)
	elseif state.Peak > 0 then
		if state.Peak >= rules.TopSpeedMach then
			sink.Record(owner, "TopSpeed", math.floor(state.Peak * 10) / 10)
		end
		state.Peak = 0
	end
end

local function finishRun(state: State, sink: Sink, owner: any, now: number)
	if state.LowTime >= 1 then
		sink.Record(
			owner,
			if state.Low == FeatLadder.Sea then "WaveSkim" else "GroundRip",
			math.floor(state.LowTime)
		)
	end
	if state.LowTier > 0 then
		state.LowAt = now
	end
	state.Low, state.LowTime, state.LowOut, state.LowTier = FeatLadder.None, 0, 0, 0
end

local function run(state: State, sink: Sink, owner: any, now: number, dt: number, low: number)
	if state.Low ~= FeatLadder.None and low ~= state.Low then
		state.LowOut += dt
		if low ~= FeatLadder.None or state.LowOut > rules.LowGrace then
			finishRun(state, sink, owner, now)
		end
	end
	if low == FeatLadder.None then
		return
	end
	local ladder = if low == FeatLadder.Sea then rules.Sea else rules.Ground
	state.Low = low
	state.LowTime += dt
	state.LowOut = 0
	if state.LowTier == 0 and not ready(now, state.LowAt, rules.LowCooldown) then
		state.LowTime = math.min(state.LowTime, ladder[1].At)
		return
	end
	local nextStep = ladder[state.LowTier + 1]
	if nextStep and state.LowTime >= nextStep.At then
		state.LowTier += 1
		award(state, sink, owner, now, nextStep.Feat)
	end
end

local function endStreak(state: State, sink: Sink, owner: any)
	if state.Smashed > 0 then
		sink.Record(owner, "Smash", state.Smashed)
	end
	state.Smashed, state.SmashTier = 0, 0
end

local function smashLevel(count: number): number
	local ladder = rules.Smash
	local top = ladder[#ladder]
	if count >= top.At then
		return #ladder + math.floor((count - top.At) / rules.SmashRepeat)
	end
	local level = 0
	for index, row in ladder do
		if count >= row.At then
			level = index
		end
	end
	return level
end

local function orbit(state: State, sink: Sink, owner: any, now: number, altitude: number)
	if altitude < rules.OrbitRearm then
		state.OrbitReady = true
		return
	end
	if state.OrbitReady and altitude >= Planet.OrbitAltitude * rules.OrbitShare then
		state.OrbitReady = false
		if ready(now, state.OrbitAt, rules.OrbitCooldown) then
			state.OrbitAt = now
			award(state, sink, owner, now, "Orbit")
		end
	end
end

function FeatLadder.Step(
	state: State,
	sink: Sink,
	owner: any,
	now: number,
	dt: number,
	mach: number,
	power: number,
	low: number,
	altitude: number,
	fall: number
)
	if fall >= state.Fall or now - state.FallAt > rules.FallWindow then
		state.Fall, state.FallAt = fall, now
	end
	if state.Smashed > 0 and now - state.SmashAt > rules.SmashGap then
		endStreak(state, sink, owner)
	end
	boom(state, sink, owner, now, mach, power)
	fireball(state, sink, owner, now, dt, mach, power)
	run(state, sink, owner, now, dt, low)
	orbit(state, sink, owner, now, altitude)
end

function FeatLadder.Smash(state: State, sink: Sink, owner: any, now: number, count: number)
	if count <= 0 then
		return
	end
	if now - state.SmashAt > rules.SmashGap then
		endStreak(state, sink, owner)
	end
	state.Smashed += count
	state.SmashAt = now
	local level = smashLevel(state.Smashed)
	if level > state.SmashTier then
		state.SmashTier = level
		local ladder = rules.Smash
		award(state, sink, owner, now, ladder[math.min(level, #ladder)].Feat)
	end
end

function FeatLadder.Land(state: State, sink: Sink, owner: any, now: number, speed: number)
	if not ready(now, state.LandAt, rules.LandingCooldown) then
		return
	end
	local recent = now - state.FallAt <= 2 * rules.FallWindow
	local plausible = if recent then state.Fall * rules.FallSlack + rules.FallMargin else rules.FallMargin
	local impact = math.min(speed, plausible)
	local reached: string? = nil
	for _, row in rules.Landing do
		if impact >= row.At then
			reached = row.Feat
		end
	end
	if reached then
		state.LandAt = now
		award(state, sink, owner, now, reached)
	end
end

return FeatLadder
