--!strict

local Seeded = {}

local tau = math.pi * 2

local function imul(a: number, b: number): number
	local high, low = bit32.rshift(a, 16), bit32.band(a, 0xFFFF)
	return bit32.band(low * b + bit32.lshift(bit32.band(high * b, 0xFFFF), 16), 0xFFFFFFFF)
end

local function avalanche(value: number): number
	value = bit32.bxor(value, bit32.rshift(value, 16))
	value = imul(value, 0x7FEB352D)
	value = bit32.bxor(value, bit32.rshift(value, 15))
	value = imul(value, 0x846CA68B)
	return bit32.bxor(value, bit32.rshift(value, 16))
end

function Seeded.Mix(seed: number, index: number, channel: number): number
	local value =
		bit32.bxor(bit32.band(seed, 0xFFFFFFFF), imul(bit32.band(index + 1, 0xFFFFFFFF), 0x9E3779B1))
	value = bit32.bxor(avalanche(value), imul(bit32.band(channel + 1, 0xFFFFFFFF), 0x85EBCA77))
	return avalanche(value)
end

function Seeded.Unit(seed: number, index: number, channel: number): number
	return Seeded.Mix(seed, index, channel) / 4294967296
end

function Seeded.Range(seed: number, index: number, channel: number, low: number, high: number): number
	return low + (high - low) * Seeded.Unit(seed, index, channel)
end

function Seeded.Int(seed: number, index: number, channel: number, low: number, high: number): number
	return low + math.floor(Seeded.Unit(seed, index, channel) * (high - low + 1))
end

function Seeded.Sign(seed: number, index: number, channel: number): number
	return if Seeded.Unit(seed, index, channel) < 0.5 then -1 else 1
end

function Seeded.Disc(seed: number, index: number, channel: number, radius: number): (number, number)
	local distance = radius * math.sqrt(Seeded.Unit(seed, index, channel))
	local angle = tau * Seeded.Unit(seed, index, channel + 1)
	return math.cos(angle) * distance, math.sin(angle) * distance
end

function Seeded.Times(seed: number, count: number, from: number, to: number, channel: number): { number }
	local times = table.create(count)
	local slot = (to - from) / math.max(count, 1)
	for index = 1, count do
		times[index] = from + slot * (index - 1 + 0.1 + 0.8 * Seeded.Unit(seed, index, channel))
	end
	return times
end

function Seeded.Wander(seed: number, t: number, radius: number, pace: number): (number, number)
	local x, z = 0, 0
	for layer = 0, 2 do
		local weight = if layer == 0 then 0.55 elseif layer == 1 then 0.3 else 0.15
		local speed = pace * (0.6 + layer * 0.55) * Seeded.Range(seed, layer, 41, 0.7, 1.3)
		x += weight * math.sin(t * speed + tau * Seeded.Unit(seed, layer, 42))
		z += weight * math.cos(
			t * speed * Seeded.Range(seed, layer, 43, 0.8, 1.2) + tau * Seeded.Unit(seed, layer, 44)
		)
	end
	return x * radius, z * radius
end

function Seeded.Phase(t: number, from: number, length: number): number
	if length <= 0 then
		return if t >= from then 1 else 0
	end
	return math.clamp((t - from) / length, 0, 1)
end

function Seeded.Smooth(x: number): number
	local clamped = math.clamp(x, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

function Seeded.Envelope(t: number, rise: number, hold: number, fall: number): number
	if t <= 0 then
		return 0
	elseif t < rise then
		return Seeded.Smooth(t / rise)
	elseif t < rise + hold then
		return 1
	elseif fall <= 0 then
		return 0
	end
	return 1 - Seeded.Smooth((t - rise - hold) / fall)
end

function Seeded.Crossed(previous: number, current: number, at: number): boolean
	return previous < at and at <= current
end

function Seeded.Day(serverTime: number): number
	return math.floor(serverTime / 86400)
end

function Seeded.Slot(serverTime: number, length: number): (number, number)
	local slot = math.floor(serverTime / length)
	return slot, serverTime / length - slot
end

return table.freeze(Seeded)
