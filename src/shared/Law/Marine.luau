--!strict

local Config = require("../Config/Law")

export type Water = (x: number, z: number) -> boolean

local Marine = {}
local spec = Config.Marine

function Marine.Clear(fromX: number, fromZ: number, toX: number, toZ: number, water: Water): boolean
	local length = math.sqrt((toX - fromX) ^ 2 + (toZ - fromZ) ^ 2)
	local count = math.max(1, math.ceil(length / spec.Step))
	for index = 0, count do
		local share = index / count
		if not water(fromX + (toX - fromX) * share, fromZ + (toZ - fromZ) * share) then
			return false
		end
	end
	return true
end

function Marine.Berths(
	x: number,
	z: number,
	headX: number,
	headZ: number,
	ahead: boolean,
	water: Water
): { number }
	local size = math.sqrt(headX * headX + headZ * headZ)
	local hx, hz = if size > 0.01 then headX / size else 0, if size > 0.01 then headZ / size else 1
	if not ahead then
		hx, hz = -hx, -hz
	end
	local found: { number } = {}
	local near, far = spec.Ring[1], spec.Ring[2]
	for try = 0, spec.Tries - 1 do
		local turn = math.ceil(try / 2) * (if try % 2 == 0 then 1 else -1) * math.rad(15)
		local radius = near + (far - near) * ((try * 0.618) % 1)
		local c, s = math.cos(turn), math.sin(turn)
		local px = x + (hx * c - hz * s) * radius
		local pz = z + (hx * s + hz * c) * radius
		local short = 1 - spec.Moor / radius
		if water(px, pz) and Marine.Clear(px, pz, px + (x - px) * short, pz + (z - pz) * short, water) then
			table.insert(found, px)
			table.insert(found, pz)
		end
	end
	return found
end

function Marine.Boxed(gaps: { number }, speed: number): boolean
	if speed >= spec.Slow then
		return false
	end
	local close = 0
	for _, gap in gaps do
		if gap <= spec.Box then
			close += 1
		end
	end
	return close > 0 and close >= math.min(2, #gaps)
end

function Marine.Behind(
	x: number,
	z: number,
	quarryX: number,
	quarryZ: number,
	vx: number,
	vz: number
): boolean
	local rule = spec.Relay
	local speed = math.sqrt(vx * vx + vz * vz)
	if speed < rule.Speed then
		return false
	end
	return ((x - quarryX) * vx + (z - quarryZ) * vz) / speed < -rule.Behind
end

function Marine.Bank(fromX: number, fromZ: number, toX: number, toZ: number, water: Water): (number?, number?)
	local length = math.sqrt((toX - fromX) ^ 2 + (toZ - fromZ) ^ 2)
	if length < 0.01 or water(fromX, fromZ) then
		return nil, nil
	end
	local count = math.max(1, math.ceil(length / 4))
	for index = 1, count do
		local share = index / count
		if water(fromX + (toX - fromX) * share, fromZ + (toZ - fromZ) * share) then
			local back = math.max(length * (index - 1) / count - spec.Bank, 0) / length
			return fromX + (toX - fromX) * back, fromZ + (toZ - fromZ) * back
		end
	end
	return nil, nil
end

function Marine.Landing(
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	water: Water
): (number?, number?, number?, number?)
	local wx, wz = Marine.Shore(fromX, fromZ, toX, toZ, water)
	local length = math.sqrt((toX - fromX) ^ 2 + (toZ - fromZ) ^ 2)
	if not wx or not wz or length < 0.01 then
		return nil, nil, nil, nil
	end
	local ux, uz = (toX - fromX) / length, (toZ - fromZ) / length
	return wx, wz, wx + ux * spec.Land, wz + uz * spec.Land
end

local function course(): typeof(Config.Chase)
	local copy = table.clone(Config.Chase)
	local over = spec.Course
	copy.Look, copy.LookTime, copy.LookMax, copy.Lane = over.Look, over.LookTime, over.LookMax, over.Lane
	copy.Turn, copy.Corner, copy.Brake, copy.Arrive = over.Turn, over.Corner, over.Brake, over.Arrive
	return table.freeze(copy)
end

local function hunt(): typeof(Config.Hunt)
	local copy = table.clone(Config.Hunt)
	local over = spec.Hunt
	copy.Direct, copy.Lead, copy.Near, copy.Close = over.Direct, over.Lead, over.Near, over.Close
	copy.Touch, copy.Ease, copy.Side, copy.Rear = over.Touch, over.Ease, over.Side, over.Rear
	copy.Ahead, copy.Along, copy.Swing, copy.Turn = over.Ahead, over.Along, over.Swing, over.Turn
	copy.Box, copy.Slow = spec.Box, spec.Slow
	return table.freeze(copy)
end

local function yield(): typeof(Config.Yield)
	local copy = table.clone(Config.Yield)
	local over = spec.Yield
	copy.Reach, copy.Time, copy.Gap, copy.Tight, copy.Brake =
		over.Reach, over.Time, over.Gap, over.Tight, over.Brake
	copy.Margin, copy.Ease, copy.Room, copy.Crawl, copy.Settle =
		over.Margin, over.Ease, over.Room, over.Crawl, over.Settle
	return table.freeze(copy)
end

Marine.Course = course()
Marine.Yield = yield()
Marine.Hunt = hunt()

function Marine.Shore(
	fromX: number,
	fromZ: number,
	toX: number,
	toZ: number,
	water: Water
): (number?, number?)
	local length = math.sqrt((toX - fromX) ^ 2 + (toZ - fromZ) ^ 2)
	local count = math.max(1, math.ceil(length / 4))
	local lastX, lastZ = nil :: number?, nil :: number?
	for index = 0, count do
		local share = index / count
		local px, pz = fromX + (toX - fromX) * share, fromZ + (toZ - fromZ) * share
		if not water(px, pz) then
			return lastX, lastZ
		end
		lastX, lastZ = px, pz
	end
	return nil, nil
end

return table.freeze(Marine)
