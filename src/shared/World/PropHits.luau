--!strict

local Config = require("../Config/StreetProps")

local PropHits = {}

function PropHits.Lead(speed: number, long: number): number
	return long + math.max(Config.LeadMin, speed * Config.Lookahead)
end

function PropHits.Falls(tough: number, speed: number, weight: number, factor: number): boolean
	return tough * factor <= speed * weight
end

function PropHits.Granted(claimed: number, seen: number): number
	return math.min(claimed, seen * Config.ClaimSlack + Config.ClaimExtra)
end

function PropHits.Cut(speed: number, slow: number): number
	return math.min(speed * slow, Config.SlowCap)
end

function PropHits.Peak(earlier: number, speed: number): number
	return math.max(speed, earlier * Config.PeakDecay)
end

return PropHits
