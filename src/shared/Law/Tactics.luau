--!strict

local Config = require("../Config/Law")

export type Box = { Center: Vector3, Right: Vector3, Look: Vector3, HalfX: number, HalfZ: number }

local Tactics = {}
local tune = Config.Tactics
local weights = tune.Weights

local function level(value: Vector3): Vector3
	return Vector3.new(value.X, 0, value.Z)
end

function Tactics.Chance(
	accuracy: number,
	gap: number,
	range: number,
	speed: number,
	mode: number,
	aimed: number
): number
	local skill = Config.Marksman
	local settled = math.clamp(aimed / skill.Settle, 0, 1)
	local chance = accuracy
		* skill.Skill
		* (1 - skill.Far * math.clamp(gap / range, 0, 1))
		* (skill.Fresh + (1 - skill.Fresh) * settled)
	if mode == 2 then
		return chance * Config.Flying.Hit
	elseif mode == 1 then
		return chance * Config.Driving
	end
	local pace = math.clamp((speed - skill.Walk) / (skill.Run - skill.Walk), 0, 1)
	return chance * (1 - (1 - skill.Running) * pace)
end

function Tactics.Between(from: Vector3, to: Vector3, point: Vector3, slack: number): boolean
	local span = to - from
	local length = span.Magnitude
	if length < 0.01 then
		return false
	end
	local along = (point - from):Dot(span) / length
	if along < 0 or along > length then
		return false
	end
	return (from + span * (along / length) - point).Magnitude <= slack
end

function Tactics.Turn(direction: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(direction.X * c - direction.Z * s, 0, direction.X * s + direction.Z * c)
end

function Tactics.Angle(base: Vector3, offset: Vector3): number
	return math.atan2(base.X * offset.Z - base.Z * offset.X, base.X * offset.X + base.Z * offset.Z)
end

function Tactics.Bearing(index: number, count: number): number
	if count <= 1 then
		return 0
	end
	local step = math.min(math.rad(tune.Arc) / (count - 1), math.rad(tune.Step))
	return (index - (count + 1) / 2) * step
end

function Tactics.Post(threat: Vector3, base: Vector3, offset: number, radius: number, height: number): Vector3
	local spot = threat + Tactics.Turn(base, offset) * radius
	return Vector3.new(spot.X, height, spot.Z)
end

function Tactics.Order(threat: Vector3, base: Vector3, spots: { Vector3 }): { number }
	local angles: { number } = table.create(#spots)
	local order: { number } = table.create(#spots)
	for index, spot in spots do
		angles[index] = Tactics.Angle(base, level(spot - threat))
		order[index] = index
	end
	table.sort(order, function(a: number, b: number): boolean
		if angles[a] == angles[b] then
			return a < b
		end
		return angles[a] < angles[b]
	end)
	return order
end

function Tactics.Moves(index: number, count: number, clock: number, period: number): boolean
	if count <= 1 then
		return true
	end
	return (index + math.floor(clock / period)) % 2 == 0
end

function Tactics.Masked(from: Vector3, to: Vector3, mates: { Vector3 }, own: number, width: number): boolean
	local span = level(to - from)
	local length = span:Dot(span)
	if length < 1 then
		return false
	end
	for index, mate in mates do
		if index == own then
			continue
		end
		local share = level(mate - from):Dot(span) / length
		if share <= 0.04 or share >= 0.97 then
			continue
		end
		local nearest = from + (to - from) * share
		if level(mate - nearest).Magnitude < width and math.abs(mate.Y - nearest.Y) < 5 then
			return true
		end
	end
	return false
end

function Tactics.Faces(box: Box, threat: Vector3, height: number, into: { Vector3 })
	local cover = tune.Cover
	for index, normal in { box.Right, -box.Right, box.Look, -box.Look } do
		local sideways = index <= 2
		local along = if sideways then box.Look else box.Right
		local out = if sideways then box.HalfX else box.HalfZ
		local wide = if sideways then box.HalfZ else box.HalfX
		local face = box.Center + normal * out
		local toward = level(threat - face)
		if toward.Magnitude < 0.1 or normal:Dot(toward.Unit) > -cover.Facing then
			continue
		end
		local stand = face + normal * cover.Pad
		for flip = -1, 1, 2 do
			local hide = stand + along * flip * math.max(wide - cover.Inset, 0)
			local peek = stand + along * flip * (wide + cover.Peek)
			table.insert(into, Vector3.new(hide.X, height, hide.Z))
			table.insert(into, Vector3.new(peek.X, height, peek.Z))
		end
	end
end

function Tactics.Score(
	spot: Vector3,
	at: Vector3,
	threat: Vector3,
	reach: number,
	aim: Vector3,
	posts: { Vector3 },
	own: number,
	hidden: boolean
): number
	local away = level(spot - threat)
	local gap = away.Magnitude
	local score = -weights.Travel * level(spot - at).Magnitude - weights.Range * math.abs(gap - reach)
	if gap > 0.5 then
		score += weights.Bearing * (away / gap):Dot(aim)
	end
	for index, post in posts do
		if index ~= own and level(post - spot).Magnitude < tune.Space then
			score -= weights.Crowd
		end
	end
	return if hidden then score + weights.Hidden else score
end

function Tactics.Sweep(center: Vector3, base: Vector3, index: number, count: number, lap: number): Vector3
	local sweep = tune.Sweep
	local turn = (index - 1) / math.max(count, 1) * math.pi * 2 + lap * math.rad(sweep.Turn)
	local radius = sweep.Start + math.min(lap, sweep.Laps) * sweep.Step
	local spot = center + Tactics.Turn(base, turn) * radius
	return Vector3.new(spot.X, center.Y, spot.Z)
end

function Tactics.Away(at: Vector3, hazard: Vector3, distance: number, fallback: Vector3): Vector3
	local away = level(at - hazard)
	local heading = if away.Magnitude > 0.3 then away.Unit else fallback
	local spot = hazard + heading * distance
	return Vector3.new(spot.X, at.Y, spot.Z)
end

function Tactics.Probe(
	threat: Vector3,
	base: Vector3,
	bearing: number,
	reach: number,
	height: number,
	try: number
): Vector3
	local probe = tune.Probe
	local ring = (try - 1) // #probe.Turns
	local turn = probe.Turns[(try - 1) % #probe.Turns + 1]
	local radius = reach * (probe.Rings[ring + 1] or probe.Rings[#probe.Rings])
	return Tactics.Post(threat, base, bearing + math.rad(turn), radius, height)
end

function Tactics.Stack(lead: Vector3, threat: Vector3, index: number, height: number): Vector3
	local stack = tune.Stack
	local back = level(lead - threat)
	local heading = if back.Magnitude > 0.3 then back.Unit else Vector3.zAxis
	local across = Vector3.new(-heading.Z, 0, heading.X)
	local side = if index % 2 == 0 then 1 else -1
	local row = (index + 1) // 2
	local spot = lead + heading * stack.Back * row + across * side * stack.Side
	return Vector3.new(spot.X, height, spot.Z)
end

return table.freeze(Tactics)
