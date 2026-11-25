--!strict

local Engine = {}

function Engine.Gear(speed: number, top: number, gears: number): (number, number)
	if gears <= 0 or top <= 0 then
		return 0, 0
	end
	local ratio = math.clamp(math.abs(speed) / top, 0, 0.9999)
	local scaled = ratio * gears
	local gear = math.floor(scaled) + 1
	return gear, scaled - (gear - 1)
end

function Engine.Pitch(
	speed: number,
	top: number,
	gears: number,
	low: number,
	high: number,
	load: number
): number
	if gears <= 0 then
		return low
	end
	local gear, fraction = Engine.Gear(speed, top, gears)
	local base = low + (gear - 1) * (high - low) * 0.12
	local pitch = base + (high - base) * fraction
	return pitch + math.clamp(load, 0, 1) * 0.06
end

function Engine.Ease(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

function Engine.Turn(current: number, target: number, rate: number, dt: number): number
	local delta = (target - current + 180) % 360 - 180
	return current + math.clamp(delta, -rate * dt, rate * dt)
end

function Engine.Aim(x: number, y: number, z: number, low: number, high: number): (number, number)
	local yaw = math.deg(math.atan2(-x, -z))
	local flat = math.sqrt(x * x + z * z)
	local pitch = math.clamp(math.deg(math.atan2(y, math.max(flat, 0.001))), low, high)
	return yaw, pitch
end

return Engine
