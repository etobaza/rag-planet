--!strict

local GoreRules = {}

GoreRules.PoolMax = 5.5
GoreRules.PoolGrowSeconds = 2.6
GoreRules.PoolStart = 0.25
GoreRules.PoolEvery = 1.8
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
	return math.min(0.4 + 0.08 * math.max(bleed, 0), 1)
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
