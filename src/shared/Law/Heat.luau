--!strict

local Config = require("../Config/Law")

export type Record = {
	Heat: number,
	Stars: number,
	CrimeAt: number,
	SeenAt: number,
	RaisedAt: number,
	Search: number,
	Until: number,
}

local Heat = {
	Calm = 0,
	Chase = 1,
	Search = 2,
}

function Heat.New(): Record
	return {
		Heat = 0,
		Stars = 0,
		CrimeAt = -math.huge,
		SeenAt = -math.huge,
		RaisedAt = -math.huge,
		Search = Heat.Calm,
		Until = 0,
	}
end

function Heat.Stars(heat: number): number
	local stars = 0
	for index, threshold in Config.Stars do
		if heat >= threshold then
			stars = index
		end
	end
	return stars
end

function Heat.Ceiling(cap: number?): number
	local stars = cap or Config.MaxStars
	return if stars >= Config.MaxStars then Config.HeatCap else Config.Stars[stars + 1] - 1
end

function Heat.Wait(record: Record, now: number): number
	local stars = record.Stars
	if stars == 0 or stars >= Config.MaxStars then
		return 0
	end
	return math.max(0, record.RaisedAt + Config.Climb[stars] - now)
end

local function climb(record: Record, now: number): boolean
	local stars = record.Stars
	if stars >= Config.MaxStars or record.Heat < Config.Stars[stars + 1] or Heat.Wait(record, now) > 0 then
		return false
	end
	record.Stars, record.RaisedAt = stars + 1, now
	return true
end

function Heat.Add(record: Record, amount: number, seen: boolean, now: number, cap: number?): boolean
	if amount <= 0 then
		return false
	end
	local before = record.Stars
	local gain = amount * (if seen then 1 else Config.Unseen)
	record.Heat = math.max(record.Heat, math.min(Heat.Ceiling(cap), record.Heat + gain))
	record.CrimeAt = now
	local raised = climb(record, now)
	if record.Stars > 0 and (seen or before == 0) then
		record.SeenAt, record.Search = now, Heat.Chase
	end
	return raised
end

function Heat.Floor(record: Record, stars: number, now: number): boolean
	local wanted = math.clamp(stars, 0, Config.MaxStars)
	if wanted <= record.Stars then
		return false
	end
	record.Heat = math.max(record.Heat, Config.Stars[wanted])
	record.Stars, record.CrimeAt, record.SeenAt, record.Search = wanted, now, now, Heat.Chase
	record.RaisedAt = now
	return true
end

function Heat.Relief(record: Record, amount: number): number
	local floor = if record.Stars > 0 then Config.Stars[record.Stars] else 0
	local before = record.Heat
	record.Heat = math.max(floor, math.min(before, before - amount))
	return before - record.Heat
end

function Heat.Clear(record: Record)
	record.Heat, record.Stars, record.Search, record.Until = 0, 0, Heat.Calm, 0
end

function Heat.Step(record: Record, seen: boolean, now: number, dt: number): string?
	if record.Stars == 0 then
		if record.Heat > 0 and now - record.CrimeAt > Config.CoolAfter then
			record.Heat = math.max(0, record.Heat - Config.Cool * dt)
		end
		return nil
	end
	if seen then
		record.SeenAt = now
		if record.Search == Heat.Search then
			record.Search = Heat.Chase
			return "Found"
		end
		return if climb(record, now) then "Raised" else nil
	end
	if record.Search ~= Heat.Search then
		if now - record.SeenAt >= Config.Lose[record.Stars] then
			record.Search, record.Until = Heat.Search, now + Config.Search[record.Stars]
			return "Search"
		end
		return if climb(record, now) then "Raised" else nil
	end
	if now >= record.Until then
		Heat.Clear(record)
		return "Evaded"
	end
	return nil
end

function Heat.Left(record: Record, now: number): number
	if record.Search ~= Heat.Search then
		return 0
	end
	return math.max(0, record.Until - now)
end

return Heat
