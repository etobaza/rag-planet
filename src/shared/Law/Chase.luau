--!strict

local Pursuit = require("./Pursuit")
local Vehicles = require("../Config/Vehicles")

local hold = Vehicles.Handling.Brakes.Hold

export type Tuning = {
	Look: number,
	LookTime: number,
	LookMax: number,
	Lane: number,
	Turn: number,
	Bend: number,
	Corner: number,
	Brake: number,
	Gain: number,
	Arrive: number,
}

export type Hunt = {
	Lead: number,
	Near: number,
	Close: number,
	Side: number,
	Rear: number,
	Ahead: number,
	Along: number,
	Check: number,
	Slow: number,
	Box: number,
	Swing: number,
	Touch: number,
	Ease: number,
	Flip: number,
	Turn: { Brake: number, Free: number, Lock: number, Throttle: number },
	Flat: { Slow: number, Crawl: number, Push: number },
}

export type Quarry = {
	X: number,
	Z: number,
	VelocityX: number,
	VelocityZ: number,
	HeadX: number,
	HeadZ: number,
}

local Chase = {}

function Chase.Aim(
	path: Pursuit.Path,
	travelled: number,
	speed: number,
	tuning: Tuning,
	shift: number?
): (number, number)
	local look = math.clamp(tuning.Look + math.abs(speed) * tuning.LookTime, tuning.Look, tuning.LookMax)
	local x, z, hx, hz = Pursuit.Sample(path, travelled + look)
	local lane = tuning.Lane + (shift or 0)
	return x - hz * lane, z + hx * lane
end

function Chase.Pace(
	path: Pursuit.Path,
	travelled: number,
	hx: number,
	hz: number,
	angle: number,
	cruise: number,
	tuning: Tuning
): number
	local full = math.rad(tuning.Bend)
	local step = tuning.LookMax / 2
	local pace = cruise * math.clamp(1 - math.abs(angle) / full, tuning.Corner, 1)
	for index = 1, 4 do
		local _, _, ax, az = Pursuit.Sample(path, travelled + step * index)
		local bend = math.acos(math.clamp(hx * ax + hz * az, -1, 1))
		local corner = cruise * math.clamp(1 - bend / full, tuning.Corner, 1)
		pace = math.min(pace, math.sqrt(corner * corner + 2 * tuning.Brake * step * (index - 1)))
	end
	local left = math.max(path.Length - travelled - tuning.Arrive, 0)
	return math.min(pace, math.sqrt(2 * tuning.Brake * left))
end

local function command(pace: number, speed: number, steer: number, tuning: Tuning): (number, number, boolean)
	local gap = pace - speed
	if pace < 1 then
		if math.abs(speed) >= hold then
			return if speed > 0 then -1 else 1, steer, false
		end
		return 0, steer, true
	elseif gap >= 0 then
		return math.clamp(gap * tuning.Gain, 0.15, 1), steer, false
	elseif speed > 2 and gap < -3 then
		return math.clamp(gap * tuning.Gain, -1, 0), steer, false
	end
	return 0, steer, false
end

function Chase.Steer(
	path: Pursuit.Path,
	travelled: number,
	x: number,
	z: number,
	hx: number,
	hz: number,
	speed: number,
	cruise: number,
	tuning: Tuning,
	shift: number?
): (number, number, boolean)
	local tx, tz = Chase.Aim(path, travelled, speed, tuning, shift)
	local dx, dz = tx - x, tz - z
	local angle = math.atan2(dx * -hz + dz * hx, dx * hx + dz * hz)
	local steer = math.clamp(angle / math.rad(tuning.Turn), -1, 1)
	return command(Chase.Pace(path, travelled, hx, hz, angle, cruise, tuning), speed, steer, tuning)
end

function Chase.Toward(
	ax: number,
	az: number,
	x: number,
	z: number,
	hx: number,
	hz: number,
	speed: number,
	pace: number,
	tuning: Tuning
): (number, number, boolean)
	local dx, dz = ax - x, az - z
	local angle = math.atan2(dx * -hz + dz * hx, dx * hx + dz * hz)
	return command(pace, speed, math.clamp(angle / math.rad(tuning.Turn), -1, 1), tuning)
end

function Chase.Slot(
	role: number,
	x: number,
	z: number,
	quarry: Quarry,
	top: number,
	tuning: Tuning,
	hunt: Hunt,
	crippled: boolean?
): (number, number, number)
	local tx, tz, thx, thz = quarry.X, quarry.Z, quarry.HeadX, quarry.HeadZ
	local dx, dz = tx - x, tz - z
	local gap = math.sqrt(dx * dx + dz * dz)
	local pace = math.sqrt(quarry.VelocityX ^ 2 + quarry.VelocityZ ^ 2)
	local rx, rz = -thz, thx
	local along = -(dx * thx + dz * thz)
	local across = -(dx * rx + dz * rz)
	if pace < (if crippled then hunt.Flat.Slow else hunt.Slow) and gap < hunt.Box then
		local back = if role == 1 then -hunt.Rear elseif role == 4 then hunt.Rear else 0
		local side = if role == 2 then -hunt.Side elseif role == 3 then hunt.Side else 0
		if along * back < 0 and math.abs(along) > hunt.Rear * 0.5 then
			back *= -hunt.Flip
		end
		if across * side < 0 and math.abs(across) > hunt.Side * 0.5 then
			side *= -hunt.Flip
		end
		local ax, az = tx + thx * back + rx * side, tz + thz * back + rz * side
		local left = math.sqrt((ax - x) ^ 2 + (az - z) ^ 2)
		return ax, az, math.min(top, math.sqrt(2 * tuning.Brake * math.max(left - tuning.Arrive, 0)))
	end
	local lead = math.clamp(gap / math.max(top, 30), 0, hunt.Lead)
	local ax, az = tx + quarry.VelocityX * lead, tz + quarry.VelocityZ * lead
	local near = gap < hunt.Near
	if role == 2 or role == 3 then
		local side = if role == 2 then -1 else 1
		if along > -hunt.Along and math.abs(across) < hunt.Side * 2 then
			return ax + thx * hunt.Along, az + thz * hunt.Along, math.min(top, pace + hunt.Close * 0.3)
		end
		ax, az = ax + rx * side * hunt.Side, az + rz * side * hunt.Side
		return ax, az, if near then math.min(top, pace + hunt.Close * 1.5) else top
	elseif role == 4 then
		if along > hunt.Ahead * 0.6 and math.abs(across) < hunt.Side * 2 then
			return tx + thx * hunt.Ahead * 2, tz + thz * hunt.Ahead * 2, math.min(top, pace * hunt.Check)
		end
		local side = if across < 0 then -1 else 1
		ax = ax + thx * hunt.Ahead + rx * side * hunt.Side
		az = az + thz * hunt.Ahead + rz * side * hunt.Side
		return ax, az, if near then math.min(top, pace + hunt.Close * 2) else top
	end
	if gap < hunt.Touch then
		return ax,
			az,
			if crippled then math.min(top, pace + hunt.Flat.Push) else math.max(pace - hunt.Ease, 0)
	end
	return ax, az, if near then math.min(top, pace + hunt.Close) else top
end

function Chase.Turn(angle: number, speed: number, hunt: Hunt): (number, number, boolean)
	local turn = hunt.Turn
	local side = if angle < 0 then -1 else 1
	if speed > turn.Brake then
		return -1, side * turn.Lock, false
	end
	return turn.Throttle, side, false
end

function Chase.Hunt(
	role: number,
	x: number,
	z: number,
	hx: number,
	hz: number,
	speed: number,
	quarry: Quarry,
	top: number,
	tuning: Tuning,
	hunt: Hunt,
	crippled: boolean?
): (number, number, boolean)
	local ax, az, pace = Chase.Slot(role, x, z, quarry, top, tuning, hunt, crippled)
	local dx, dz = ax - x, az - z
	local angle = math.atan2(dx * -hz + dz * hx, dx * hx + dz * hz)
	local steer = math.clamp(angle / math.rad(tuning.Turn), -1, 1)
	if math.abs(angle) > hunt.Swing and pace >= 1 then
		return Chase.Turn(angle, speed, hunt)
	end
	local sharp = math.max(math.abs(angle) - math.rad(hunt.Turn.Free), 0)
	pace = math.min(pace, top * math.clamp(1 - sharp / math.rad(tuning.Bend), tuning.Corner, 1))
	return command(pace, speed, steer, tuning)
end

return Chase
