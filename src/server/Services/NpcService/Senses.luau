--!strict

export type Tune = {
	HearRange: number,
	Loudness: { [string]: number },
	MinDelay: number,
	Stagger: number,
	Jitter: number,
	BusyDelay: number,
	TimidDelay: number,
	SnapNear: number,
	DuckLoudness: number,
	FreezeCourage: number,
	DiveRange: number,
	SightCone: number,
	BearingFamilies: { [string]: string },
}

export type Snap = string

local Senses = {}

local loudKinds = { Shot = true, Blast = true, Crash = true }

function Senses.Loudness(kind: string, given: number?, tune: Tune): number
	return math.clamp(given or tune.Loudness[kind] or 0.4, 0, 1)
end

function Senses.Heard(distance: number, loud: number, tune: Tune): boolean
	return distance <= loud * tune.HearRange
end

function Senses.Sees(distance: number, ahead: number, tune: Tune): boolean
	return distance < 1 or ahead >= distance * tune.SightCone
end

function Senses.Jitter(id: number): number
	return (id * 0.6180339887) % 1
end

function Senses.Delay(distance: number, courage: number, busy: boolean, id: number, tune: Tune): number
	local busyDelay = if busy then tune.BusyDelay else 0
	return tune.MinDelay
		+ distance * tune.Stagger
		+ busyDelay
		+ math.clamp(courage, 0, 1) * tune.TimidDelay
		+ Senses.Jitter(id) * tune.Jitter
end

function Senses.Snap(
	kind: string,
	distance: number,
	loud: number,
	courage: number,
	facing: boolean,
	tune: Tune
): Snap?
	local near = distance <= tune.SnapNear
	if kind == "Car" then
		return if distance <= tune.DiveRange then "Dive" else "Turn"
	elseif kind == "Weapon" then
		return if facing and distance <= tune.SnapNear * 2 then "HandsUp" else "Turn"
	elseif loudKinds[kind] then
		if near and loud >= tune.DuckLoudness then
			return "Duck"
		end
		return if courage < tune.FreezeCourage then "Freeze" else "Startle"
	elseif kind == "Whiz" and near then
		return "Duck"
	end
	return "Turn"
end

function Senses.Bearing(family: string?, tune: Tune): string
	return if family then tune.BearingFamilies[family] or "Plain" else "Plain"
end

function Senses.Push<T>(queue: { T }, item: T, cap: number, when: (T) -> number): boolean
	local at, due = #queue + 1, when(item)
	for index, other in queue do
		if due < when(other) then
			at = index
			break
		end
	end
	if at > cap then
		return false
	end
	table.insert(queue, at, item)
	queue[cap + 1] = nil
	return true
end

return Senses
