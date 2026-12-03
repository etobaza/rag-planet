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

export type Layer = { Rpm: number, Role: "Idle" | "On" | "Off" }

function Engine.Rpm(
	speed: number,
	top: number,
	gears: number,
	idle: number,
	redline: number,
	load: number
): number
	local push = math.clamp(load, 0, 1)
	local share: number
	if gears <= 0 then
		share = math.max(math.clamp(math.abs(speed) / top, 0, 1), push * 0.55)
	else
		local gear, fraction = Engine.Gear(speed, top, gears)
		local start = if gear == 1 then 0 else 0.45
		share = start + (0.92 - start) * fraction
		if math.abs(speed) < 1 then
			share = push * 0.3
		end
	end
	return idle + (redline - idle) * math.clamp(share + push * 0.06, 0, 1)
end

function Engine.Mix(rpm: number, load: number, layers: { Layer }): { number }
	local weights: { number } = {}
	local lowest, highest = math.huge, -math.huge
	local idleRpm: number? = nil
	local hasOff = false
	for _, layer in layers do
		if layer.Role == "Idle" then
			idleRpm = layer.Rpm
		elseif layer.Role == "On" then
			lowest, highest = math.min(lowest, layer.Rpm), math.max(highest, layer.Rpm)
		else
			hasOff = true
		end
	end
	local idleShare = 0
	if idleRpm and lowest < math.huge then
		idleShare = math.clamp(1 - (rpm - idleRpm * 1.15) / math.max(lowest - idleRpm * 1.15, 1), 0, 1)
	elseif idleRpm then
		idleShare = 1
	end
	local push = math.clamp(load, 0, 1)
	local onShare = (1 - idleShare) * (if hasOff then push else 0.6 + 0.4 * push)
	local offShare = if hasOff then (1 - idleShare) * (1 - push) else 0
	for index, layer in layers do
		local weight = 0
		if layer.Role == "Idle" then
			weight = idleShare
		elseif layer.Role == "Off" then
			weight = offShare
		else
			local below, above = -math.huge, math.huge
			for _, other in layers do
				if other.Role == "On" and other ~= layer then
					if other.Rpm < layer.Rpm then
						below = math.max(below, other.Rpm)
					else
						above = math.min(above, other.Rpm)
					end
				end
			end
			local rise = if below > -math.huge
				then math.clamp((rpm - below) / (layer.Rpm - below), 0, 1)
				else 1
			local fall = if above < math.huge
				then math.clamp((above - rpm) / (above - layer.Rpm), 0, 1)
				else 1
			weight = onShare * (if rpm < layer.Rpm then rise else fall)
		end
		weights[index] = weight
	end
	return weights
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
