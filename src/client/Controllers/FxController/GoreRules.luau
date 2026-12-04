--!strict

local GoreRules = {}

GoreRules.PoolMax = 3.5
GoreRules.PoolGrowSeconds = 2.6
GoreRules.PoolStart = 0.25
GoreRules.PoolEvery = 3
GoreRules.FadeSeconds = 0.45
GoreRules.ShrinkSeconds = 0.35
GoreRules.Bruises = table.freeze({ 20, 50, 90, 140, 200, 270, 350 })
GoreRules.BurnStops = table.freeze({ 34, 67, 90 })
GoreRules.AcidStops = table.freeze({ 40, 100 })

function GoreRules.Ease(t: number): number
	local clamped = math.clamp(t, 0, 1)
	return 1 - (1 - clamped) * (1 - clamped)
end

function GoreRules.PoolRadius(bleed: number): number
	return math.min(0.3 + 0.06 * math.max(bleed, 0), 0.75)
end

function GoreRules.Merge(a: number, b: number): number
	return math.min(math.sqrt(a * a + b * b), GoreRules.PoolMax)
end

function GoreRules.Touches(distance: number, radius: number): boolean
	return distance <= 0.8 * radius
end

function GoreRules.Wiped(radius: number): number
	local area = math.pi * radius * radius
	local left = area - math.max(area * 0.4, 2.5)
	if left <= 0 then
		return 0
	end
	local remaining = math.sqrt(left / math.pi)
	return if remaining < 0.3 then 0 else remaining
end

function GoreRules.Bruise(total: number): number
	local step = 0
	for index, threshold in GoreRules.Bruises do
		if total >= threshold then
			step = index
		end
	end
	if step == 0 then
		return 0
	end
	return 0.8 * (0.42 + (step - 1) * (0.58 / 6))
end

function GoreRules.Segment(level: number, stops: { number }): (number, number)
	local previous = 0
	for index, stop in stops do
		if level < stop then
			return index - 1, math.max(level - previous, 0) / (stop - previous)
		end
		previous = stop
	end
	return #stops, 1
end

GoreRules.Rounds = table.freeze({
	Head = 0.6,
	UpperTorso = 0.45,
	LowerTorso = 0.6,
	LeftHand = 0.6,
	RightHand = 0.6,
	LeftFoot = 0.6,
	RightFoot = 0.6,
})
GoreRules.LimbRound = 0.85
GoreRules.HoleCore = 0.42
GoreRules.SlashSpan = 0.94

function GoreRules.Rounded(
	hx: number,
	hy: number,
	hz: number,
	x: number,
	y: number,
	z: number,
	round: number
): (number, number, number, number, number, number)
	local radius = math.min(hx, hy, hz) * math.clamp(round, 0, 1)
	local ix, iy, iz = hx - radius, hy - radius, hz - radius
	local cx, cy, cz = math.clamp(x, -ix, ix), math.clamp(y, -iy, iy), math.clamp(z, -iz, iz)
	local ox, oy, oz = x - cx, y - cy, z - cz
	local length = math.sqrt(ox * ox + oy * oy + oz * oz)
	if length < 1e-4 then
		local rx, ry, rz = math.abs(x) / hx, math.abs(y) / hy, math.abs(z) / hz
		if rx >= ry and rx >= rz then
			local side = if x < 0 then -1 else 1
			return side * hx, y, z, side, 0, 0
		elseif ry >= rz then
			local side = if y < 0 then -1 else 1
			return x, side * hy, z, 0, side, 0
		end
		local side = if z < 0 then -1 else 1
		return x, y, side * hz, 0, 0, side
	end
	local nx, ny, nz = ox / length, oy / length, oz / length
	return cx + nx * radius, cy + ny * radius, cz + nz * radius, nx, ny, nz
end

function GoreRules.HoleSize(power: number): number
	return math.min(0.14 + 0.004 * math.max(power, 0), 0.36)
end

function GoreRules.SlashLength(power: number): number
	return math.min(0.45 + 0.012 * math.max(power, 0), 1.25)
end

function GoreRules.PunchScale(power: number): number
	return math.sqrt(math.max(power, 0)) * 0.2 + 0.35
end

function GoreRules.SprayScale(power: number): number
	return math.clamp(4 + power * 0.15, 4, 13) / 5
end

function GoreRules.Infection(seconds: number): number
	return 0.25 + 0.75 * math.clamp(seconds / 6, 0, 1)
end

function GoreRules.Quantise(scale: number): number
	return math.clamp(math.round(scale * 4), 1, 16)
end

function GoreRules.Jolt(distance: number, radius: number): (number, number)
	local reach = radius * 6
	if reach <= 0 or distance >= reach then
		return 0, 0
	end
	local fade = 1 - distance / reach
	return fade, 3.5 * (radius / 18) * fade
end

function GoreRules.Rumble(distance: number, trauma: number): (number, number)
	local reach = 30 + 90 * trauma
	if trauma <= 0 or distance >= reach then
		return 0, 0
	end
	local felt = math.min(trauma, 1) * (1 - math.max(distance - 10, 0) / (reach - 10))
	return felt, 1.5 * felt
end

function GoreRules.Reddish(r: number, g: number, b: number): boolean
	local high = math.max(r, g, b)
	local low = math.min(r, g, b)
	if high <= 0.12 or (high - low) / high < 0.3 then
		return false
	end
	local delta = high - low
	local hue
	if high == r then
		hue = 60 * (((g - b) / delta) % 6)
	elseif high == g then
		hue = 60 * ((b - r) / delta + 2)
	else
		hue = 60 * ((r - g) / delta + 4)
	end
	return hue < 38 or hue > 338
end

return table.freeze(GoreRules)
