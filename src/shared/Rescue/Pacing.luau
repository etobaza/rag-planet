--!strict

local Config = require("../Config/Rescue")

export type Walker = { Next: number, Calm: number, Roll: number }
export type Sense = {
	Enabled: boolean,
	Walking: boolean,
	Cruising: boolean,
	Wanted: boolean,
	Fought: number,
	Speed: number,
}

local Pacing = {}
local tune = Config.Pacing

function Pacing.New(now: number): Walker
	return { Next = now + tune.First, Calm = now, Roll = now }
end

function Pacing.Calm(walker: Walker, sense: Sense, now: number): boolean
	local calm = sense.Walking
		and not sense.Cruising
		and not sense.Wanted
		and sense.Speed <= tune.Run
		and now - sense.Fought >= tune.Fight
	if not calm then
		walker.Calm = now
	end
	return calm and now - walker.Calm >= tune.Calm
end

function Pacing.Due(walker: Walker, sense: Sense, now: number, active: number, roll: number): boolean
	local calm = Pacing.Calm(walker, sense, now)
	if not sense.Enabled or not calm or now < walker.Next or now < walker.Roll or active >= tune.Global then
		return false
	end
	walker.Roll = now + tune.Roll
	return roll < tune.Odds
end

function Pacing.Fired(walker: Walker, now: number, roll: number)
	local gap = tune.Gap
	walker.Next = now + gap[1] + (gap[2] - gap[1]) * math.clamp(roll, 0, 1)
end

return table.freeze(Pacing)
