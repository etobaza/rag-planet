--!strict

local Crash = {}

export type Knock = "None" | "Stumble" | "Down"

function Crash.Ram(speed: number, multiplier: number, down: number, stumble: number): (Knock, number)
	local power = math.max(speed, 0) * multiplier
	if power >= down then
		return "Down", power
	elseif power >= stumble then
		return "Stumble", power
	end
	return "None", power
end

function Crash.Damage(change: number, threshold: number, perSpeed: number): number
	return if change > threshold then (change - threshold) * perSpeed else 0
end

function Crash.Stage(health: number, maximum: number, light: number, heavy: number): number
	if health <= 0 then
		return 3
	end
	local damage = 1 - health / maximum
	return if damage >= heavy then 2 elseif damage >= light then 1 else 0
end

function Crash.Panels(health: number, maximum: number, first: number, step: number, count: number): number
	if health <= 0 then
		return count
	end
	local damage = 1 - health / maximum
	if damage < first then
		return 0
	end
	return math.min(count, math.floor((damage - first) / step) + 1)
end

function Crash.Ejects(change: number, threshold: number, factor: number): boolean
	return change >= threshold * factor
end

function Crash.Limit(top: number, slack: number, extra: number): number
	return top * slack + extra
end

function Crash.Aim(current: number, target: number, rate: number, dt: number): number
	local delta = (target - current + 180) % 360 - 180
	return (current + math.clamp(delta, -rate * dt, rate * dt) + 180) % 360 - 180
end

return Crash
