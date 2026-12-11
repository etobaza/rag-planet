--!strict

export type Entry = {
	Score: number,
	Trust: number,
	Talks: number,
	Friend: boolean,
	Greeted: number,
	Thanked: number,
	HitAt: number,
	Merge: { [string]: number },
	Order: string,
	Fear: number,
	Seen: number,
	Doing: string,
	Met: number,
	Touched: number,
	Settled: number,
	Episodes: { string },
	Witnessed: { string },
	Feared: string,
	Called: number,
}

export type Mind<F> = {
	Memory: { [number]: Entry },
	Fears: { F },
	Used: number,
}

export type Deed = { Score: number, Trust: number, Fear: number }

export type Tune = {
	Cap: number,
	Players: number,
	Episodes: number,
	Witnessed: number,
	HalfLife: number,
	FearHalfLife: number,
	Merge: number,
	Share: number,
	ShareCap: number,
	Regular: number,
	FriendStanding: number,
	WarmStanding: number,
	WaryStanding: number,
	GrudgeStanding: number,
	AfraidFear: number,
	WitnessFor: number,
	ApologyLift: number,
	ApologyFloor: number,
	Bad: { string },
	Good: { string },
	Deeds: { [string]: Deed },
}

export type Mood = "Stranger" | "Afraid" | "Grudge" | "Wary" | "Neutral" | "Regular" | "Warm" | "Friend"

local Recall = {}

local never = -1000

function Recall.New(now: number): Entry
	return {
		Score = 0,
		Trust = 0,
		Talks = 0,
		Friend = false,
		Greeted = never,
		Thanked = never,
		HitAt = never,
		Merge = {},
		Order = "",
		Fear = 0,
		Seen = never,
		Doing = "",
		Met = 0,
		Touched = now,
		Settled = now,
		Episodes = {},
		Witnessed = {},
		Feared = "",
		Called = never,
	}
end

function Recall.Settle(entry: Entry, now: number, tune: Tune)
	local elapsed = now - entry.Settled
	if elapsed <= 0 then
		return
	end
	local keep = 0.5 ^ (elapsed / tune.HalfLife)
	entry.Score *= keep
	entry.Trust *= keep
	entry.Fear *= 0.5 ^ (elapsed / tune.FearHalfLife)
	entry.Settled = now
end

function Recall.Standing(entry: Entry?): number
	return if entry then math.clamp(entry.Score / 3, -1, 1) else 0
end

function Recall.Salience(entry: Entry, now: number, tune: Tune): number
	local bond = if entry.Friend then 3 else 0
	local age = math.max(0, now - entry.Touched) / tune.HalfLife
	return math.abs(entry.Score) + entry.Fear * 3 + bond + math.min(entry.Met, 10) * 0.2 - age
end

function Recall.Slot(memory: { [number]: Entry }, id: number, now: number, tune: Tune): Entry
	local existing = memory[id]
	if existing then
		return existing
	end
	local count, weakest, weakestId = 0, math.huge, nil
	for other, record in memory do
		count += 1
		local salience = Recall.Salience(record, now, tune)
		if salience < weakest then
			weakest, weakestId = salience, other
		end
	end
	if count >= tune.Players and weakestId then
		memory[weakestId] = nil
	end
	local entry = Recall.New(now)
	memory[id] = entry
	return entry
end

function Recall.Index(deed: string, tune: Tune): (boolean, number?)
	local bad = table.find(tune.Bad, deed)
	if bad then
		return true, bad
	end
	return false, table.find(tune.Good, deed)
end

local function push(list: { string }, deed: string, cap: number)
	local at = table.find(list, deed)
	if at then
		table.remove(list, at)
	end
	table.insert(list, 1, deed)
	list[cap + 1] = nil
end

function Recall.Deed(
	entry: Entry,
	deed: string,
	weight: number,
	now: number,
	tune: Tune,
	tool: string?,
	witnessed: boolean?
): boolean
	local effect = tune.Deeds[deed]
	assert(effect, deed)
	Recall.Settle(entry, now, tune)
	entry.Touched = now
	entry.Seen, entry.Doing = now, deed
	local key = if witnessed then "Saw" .. deed else deed
	local last = entry.Merge[key]
	entry.Merge[key] = now
	if last and now - last < tune.Merge then
		return false
	end
	local bad = Recall.Index(deed, tune)
	weight = math.clamp(weight, 0, 3)
	if deed == "Apology" then
		if entry.Score < 0 and entry.Score >= tune.ApologyFloor * 3 then
			entry.Score = math.min(0, entry.Score + tune.ApologyLift * 3)
		end
	else
		entry.Score = math.clamp(entry.Score + effect.Score * weight, -3, 3)
	end
	entry.Trust = math.clamp(entry.Trust + effect.Trust * weight, -1, 1)
	entry.Fear = math.clamp(entry.Fear + effect.Fear * weight, 0, 1)
	if witnessed then
		push(entry.Witnessed, deed, tune.Witnessed)
		return true
	end
	entry.Met += 1
	push(entry.Episodes, deed, tune.Episodes)
	if bad then
		entry.HitAt = now
		entry.Friend = entry.Friend and entry.Score > -2
		if tool and tool ~= "" then
			entry.Feared = tool
		end
	elseif entry.Score > 0 and effect.Score >= 1.5 then
		entry.Feared = ""
	end
	return true
end

function Recall.Mood(entry: Entry?, now: number, tune: Tune): Mood
	if not entry then
		return "Stranger"
	end
	Recall.Settle(entry, now, tune)
	local standing = Recall.Standing(entry)
	if entry.Fear >= tune.AfraidFear and standing < 0 then
		return "Afraid"
	elseif standing <= tune.GrudgeStanding then
		return "Grudge"
	elseif standing <= tune.WaryStanding then
		return "Wary"
	elseif entry.Friend or standing >= tune.FriendStanding then
		return "Friend"
	elseif standing >= tune.WarmStanding then
		return "Warm"
	elseif entry.Met >= tune.Regular then
		return "Regular"
	elseif entry.Met == 0 and #entry.Episodes == 0 and #entry.Witnessed == 0 then
		return "Stranger"
	end
	return "Neutral"
end

function Recall.Share(from: Entry, into: Entry, tune: Tune): boolean
	if math.abs(from.Score) < 0.75 then
		return false
	end
	local delta = from.Score * tune.Share
	local cap = tune.ShareCap
	local before = into.Score
	into.Score = if delta > 0
		then math.max(before, math.min(before + delta, cap))
		else math.min(before, math.max(before + delta, -cap))
	return into.Score ~= before
end

function Recall.Answer(entry: Entry?, now: number, tune: Tune): (string, number?)
	local mood = Recall.Mood(entry, now, tune)
	if not entry or mood == "Stranger" then
		return "Stranger", nil
	end
	local episode = entry.Episodes[1]
	if episode then
		local bad, index = Recall.Index(episode, tune)
		return if bad then "RecallBad" else "RecallGood", index
	end
	local seen = entry.Witnessed[1]
	if seen then
		local bad, index = Recall.Index(seen, tune)
		return "RecallSaw", if bad or not index then index else #tune.Bad + index
	end
	if mood == "Friend" or mood == "Warm" then
		return "GreetName", nil
	end
	return if mood == "Regular" then "Regular" else "Faint", nil
end

function Recall.Sighting(memory: { [number]: Entry }, now: number, tune: Tune): (number?, string)
	local best, bestAt, doing = nil, -math.huge, ""
	for id, entry in memory do
		if
			entry.Seen > bestAt
			and now - entry.Seen <= tune.WitnessFor
			and table.find(tune.Bad, entry.Doing) ~= nil
		then
			best, bestAt, doing = id, entry.Seen, entry.Doing
		end
	end
	return best, doing
end

function Recall.Grudge(
	memory: { [number]: Entry },
	present: { [number]: boolean },
	now: number,
	tune: Tune
): (number?, number)
	local worst, amount = nil, 0
	for id, entry in memory do
		if present[id] then
			Recall.Settle(entry, now, tune)
			local standing = Recall.Standing(entry)
			if standing <= tune.WaryStanding and -standing > amount then
				worst, amount = id, -standing
			end
		end
	end
	return worst, amount
end

function Recall.Claim<F>(minds: { [number]: Mind<F> }, id: number, now: number, tune: Tune): Mind<F>
	local mind = minds[id]
	if not mind then
		local count, oldest, oldestId = 0, math.huge, nil
		for other, held in minds do
			count += 1
			if held.Used < oldest then
				oldest, oldestId = held.Used, other
			end
		end
		if count >= tune.Cap and oldestId then
			minds[oldestId] = nil
		end
		mind = { Memory = {}, Fears = {}, Used = now }
		minds[id] = mind
	end
	mind.Used = now
	return mind
end

return Recall
