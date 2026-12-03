--!strict

local Roads = require("../src/shared/World/Roads")
local Fleet = require("../src/shared/Traffic/Fleet")
local Roster = require("../src/shared/Traffic/Roster")
local Config = require("../src/shared/Config/Traffic")

local map = Roads.New(11, 48, 96)
local fleet = Fleet.New(map)
local now, dt = 1000, 1 / 30

local function fail(message: string)
	error(`[defect] Traffic/Fleet.luau: {message}`, 0)
end

local shares = 0
for _, mind in Config.Minds do
	shares += mind.Share
end
assert(math.abs(shares - 1) < 1e-6, "Mind shares add up to one")
shares = 0
for _, kind in Config.Kinds do
	shares += kind.Share
end
assert(math.abs(shares - 1) < 1e-6, "Kind shares add up to one")

local book = Roster.New(map)
local count = 0
for a = -9, 9 do
	for b = -9, 9 do
		for axis = 0, 1 do
			for slot = 1, Roster.Slots do
				local car = Roster.Car(book, Roster.Id(axis, a, b, slot))
				local agent = if car then Fleet.Add(fleet, car, now) else nil
				if agent then
					local clear = true
					for _ = 1, 3 do
						local other = Fleet.Crowded(fleet, agent, Config.Scan.Gap)
						clear = other == nil
						if not other or not Fleet.Back(fleet, agent, Config.Scan.Gap, other.V) then
							break
						end
					end
					if clear then
						count += 1
					else
						Fleet.Remove(fleet, agent)
					end
				end
			end
		end
	end
end
assert(count > 100, "The test district carries traffic")

local idle: { [Fleet.Agent]: number } = {}
local overlaps, ran, travelled = 0, 0, 0
for frame = 1, 30 * 240 do
	now += dt
	for index = #fleet.Agents, 1, -1 do
		local agent = fleet.Agents[index]
		if now >= agent.Next then
			agent.Next = now + Config.ThinkNear
			Fleet.Think(fleet, agent, now)
		end
		local leg, before = agent.Leg, agent.S
		local node = Roads.Node(map, leg.I, leg.K)
		local held = not leg.Junction
			and node.Control == Roads.Signal
			and Roads.Phase(node, leg.Axis, now) == Roads.Stop
			and before < leg.Length - 8
		Fleet.Move(fleet, agent, dt)
		if agent.X ~= agent.X or agent.V ~= agent.V or agent.V < 0 then
			fail("an agent has an invalid position or speed")
		end
		if agent.V > 14 * 1.5 * 1.6 * 1.6 then
			fail(`an agent drives at {agent.V} m/s`)
		end
		if held and agent.Leg ~= leg and agent.Mood == Fleet.Cruise and before < leg.Length - 8 then
			ran += 1
		end
		travelled += agent.V * dt
		idle[agent] = if agent.V > 0.3 then 0 else (idle[agent] or 0) + dt
		if agent.Mood == Fleet.Gone then
			idle[agent] = nil
			Fleet.Remove(fleet, agent)
		end
	end
	if frame % 30 == 0 then
		for _, agent in fleet.Agents do
			Fleet.Near(fleet, agent.X, agent.Z, 2, function(other)
				if other ~= agent and other.Kind == 1 and agent.Kind == 1 then
					overlaps += 1
				end
			end)
		end
	end
end

local stuck = 0
for _, seconds in idle do
	stuck += if seconds > 75 then 1 else 0
end
if stuck > 2 then
	fail(`{stuck} agents stood still for over 75 s`)
end
if overlaps > 6 then
	fail(`cars overlapped {overlaps} times`)
end
if ran > 0 then
	fail(`{ran} agents ran a red light`)
end
if travelled / count < 400 then
	fail(`traffic only averaged {travelled / count} m in four minutes`)
end

local victim = fleet.Agents[1]
local wrecked = Fleet.Blast(fleet, victim.X, victim.Z, 6, now)
assert(#wrecked >= 1 and victim.Mood == Fleet.Wreck, "A blast wrecks the agents inside it")
local other = fleet.Agents[#fleet.Agents]
Fleet.Hazard(fleet, other.X, other.Z, 30, now + 5, now)
Fleet.Think(fleet, other, now + 0.1)
assert(other.Mood == Fleet.Flee or other.Mood == Fleet.Halt, "A hazard makes a driver flee or stop")
print(`fleet: {count} agents, {math.floor(travelled / count)} m each, {overlaps} overlaps, {stuck} stuck`)
