--!strict

local Space = require("../src/server/Services/NpcService/Space")

type Walker = { X: number, Z: number, Speed: number, Goal: number, Pace: number, Id: number }

local tick, speed, body = 0.1, 4.8, 2.2

local function fail(message: string)
	error(`[defect] NpcService/Space.luau: {message}`, 0)
end

local function walker(id: number, x: number, z: number, goal: number, pace: number): Walker
	return { X = x, Z = z, Speed = pace, Goal = goal, Pace = 1, Id = id }
end

local function step(one: Walker, other: Walker): (number, number, number)
	local way, across = one.Goal - one.X, -one.Z
	local gap = math.sqrt(way * way + across * across)
	if one.Speed == 0 or gap < 1 then
		return 0, 0, 1
	end
	local ax, az = way / gap, across / gap
	local dx, dz = other.X - one.X, other.Z - one.Z
	local front, side = dx * ax + dz * az, -dx * az + dz * ax
	local heading = if other.Goal > other.X then 1 else -1
	local along = other.Speed * other.Pace * heading * ax > speed * 0.4
	local pace = if Space.Trails(front, side, along, other.Id < one.Id, one.Pace < 0.9) then Space.Slow else 1
	local pass = Space.Pass(front, side, along)
	if pass then
		local reach = math.max(front, 2)
		local px, pz = ax * reach - az * pass, az * reach + ax * pass
		local far = math.sqrt(px * px + pz * pz)
		ax, az = px / far, pz / far
	end
	return ax * one.Speed * pace * tick, az * one.Speed * pace * tick, pace
end

local function run(one: Walker, other: Walker, seconds: number): number
	local nearest = math.huge
	for _ = 1, seconds / tick do
		local x, z, pace = step(one, other)
		local ox, oz, opace = step(other, one)
		one.X, one.Z, one.Pace = one.X + x, one.Z + z, pace
		other.X, other.Z, other.Pace = other.X + ox, other.Z + oz, opace
		nearest = math.min(nearest, math.sqrt((one.X - other.X) ^ 2 + (one.Z - other.Z) ^ 2))
	end
	return nearest
end

for start = 0, 4 do
	local first, second = walker(1, start * 0.5, 0, 400, speed), walker(2, 0, 0, 400, speed)
	run(first, second, 8)
	local gap = first.X - second.X
	if gap < Space.Near then
		fail(`two people walking the same way {start * 0.5} studs apart are {gap} studs apart after 8 s`)
	elseif gap > Space.Clear + 1 then
		fail(`a person following another drops {gap} studs behind`)
	elseif first.X < start * 0.5 + speed * 7.9 then
		fail("the person in front slows down for the one behind")
	end
end

for offset = -10, 10 do
	local side = offset * 0.3
	local standing = run(walker(1, 0, 0, 30, speed), walker(2, 12, side, 12, 0), 8)
	if standing < body then
		fail(`a person passes {standing} studs from one standing {side} studs to the side`)
	end
	local mover, oncoming = walker(1, 0, 0, 30, speed), walker(2, 30, side, 0, speed)
	local meeting = run(mover, oncoming, 8)
	if meeting < body then
		fail(`two people who meet {side} studs apart pass {meeting} studs apart`)
	elseif mover.X < 28 or oncoming.X > 2 then
		fail(`two people who meet {side} studs apart do not get past each other`)
	end
end

for id = 1, 20 do
	for tenths = 0, Space.Personal * 10 do
		local x, z = math.cos(id) * tenths / 10, math.sin(id) * tenths / 10
		local dx, dz = Space.Step(x, z, id)
		local gap = math.sqrt((x + dx) ^ 2 + (z + dz) ^ 2)
		if not (gap > Space.Personal - 0.1 and gap < Space.Personal + 0.5) then
			fail(`someone standing {tenths / 10} studs from another steps to {gap} studs away`)
		end
	end
end

print("space: people walking together spread out, pass and make room")
