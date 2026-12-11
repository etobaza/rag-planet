--!strict

export type Mode = "Coast" | "Push" | "Brake" | "Hold"

local Handling = {}

function Handling.Gear(speed: number, top: number, gears: number): (number, number)
	if gears <= 0 or top <= 0 then
		return 0, 0
	end
	local scaled = math.clamp(math.abs(speed) / top, 0, 0.9999) * gears
	local gear = math.floor(scaled) + 1
	return gear, scaled - (gear - 1)
end

function Handling.Thrust(share: number, throttle: number, knee: number, over: number): number
	local size = math.abs(share)
	local power = if size > knee then knee / size else 1
	return throttle * power - knee * size * size / (over * over * over)
end

function Handling.Coast(share: number, floor: number): number
	return floor + (1 - floor) * share * share
end

function Handling.Pedal(amount: number, curve: number): number
	return math.clamp(math.abs(amount), 0, 1) ^ curve
end

function Handling.Shape(value: number, dead: number, curve: number): number
	local size = math.abs(value)
	if size <= dead then
		return 0
	end
	local shaped = math.min((size - dead) / (1 - dead), 1) ^ curve
	return if value < 0 then -shaped else shaped
end

function Handling.Lock(speed: number, limit: number, base: number, grip: number): number
	local squared = speed * speed
	if squared * math.tan(limit) <= grip * base then
		return limit
	end
	return math.atan(grip * base / squared)
end

function Handling.Budget(sideways: number, grip: number, floor: number): number
	local left = grip * grip - sideways * sideways
	return math.max(if left > 0 then math.sqrt(left) else 0, grip * floor)
end

function Handling.Mode(
	throttle: number,
	speed: number,
	pause: number,
	dt: number,
	creep: number,
	engage: number
): (Mode, number)
	if math.abs(throttle) < 0.05 then
		return "Coast", engage
	end
	local along = if throttle > 0 then speed else -speed
	if along < -creep then
		return "Brake", 0
	end
	if pause < engage and along <= creep then
		return "Hold", pause + dt
	end
	return "Push", engage
end

function Handling.Lead(along: number, spin: number, step: number, top: number): number
	return math.min(top, math.ceil((math.max(along, 0) + spin) / step) * step)
end

function Handling.Gain(rate: number, dt: number): number
	return if dt > 0 then math.min(rate, 0.6 / dt) else rate
end

function Handling.Over(yaw: number, target: number, band: number): number
	if target >= 0 then
		return math.max(0, yaw - target - band) + math.min(0, yaw + band)
	end
	return math.min(0, yaw - target + band) + math.max(0, yaw - band)
end

function Handling.Counter(
	sideways: number,
	forward: number,
	share: number,
	dead: number,
	limit: number
): number
	if forward <= 0 then
		return 0
	end
	local slip = math.atan2(sideways, forward)
	local size = math.min(math.max(math.abs(slip) - dead, 0) * share, limit)
	return if slip < 0 then -size else size
end

function Handling.Load(share: number, weight: number, lever: number, transfer: number): number
	return math.max(share * weight + lever * transfer, 0)
end

function Handling.Flat(load: number, share: number, roll: number, rise: number): number
	return load * (roll + rise * math.min(math.abs(share), 1.2))
end

function Handling.Lean(sideways: number, grip: number, limit: number): number
	return limit * math.clamp(sideways / grip, -1, 1)
end

return Handling
