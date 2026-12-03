--!strict
--!native
--!optimize 2

local Roads = require("../World/Roads")
local Layout = require("../World/CityLayout")
local Config = require("../Config/Traffic")
local Roster = require("./Roster")

local Fleet = { Cruise = 0, Flee = 1, Halt = 2, Wreck = 3, Gone = 4 }

export type Agent = {
	Id: number,
	Kind: number,
	Paint: number,
	Mind: number,
	Seed: number,
	Pace: number,
	Car: Roster.Car,
	Index: number,
	Lag: number,
	Shift: number,
	Leg: Roads.Leg,
	Plan: Roads.Exit?,
	S: number,
	V: number,
	A: number,
	Bar: number,
	X: number,
	Z: number,
	HX: number,
	HZ: number,
	Sway: number,
	Lean: number,
	Slip: number,
	Mood: number,
	Until: number,
	Stopped: number,
	Waited: number,
	Horn: number,
	Honk: boolean,
	Bail: boolean,
	Node: number,
	NodeAt: number,
	Next: number,
	Thought: number,
	Cell: number,
	Turns: number,
	Stamp: number,
	Spin: number,
}
export type Fleet = {
	Map: Roads.Map,
	Agents: { Agent },
	Cells: { [number]: { Agent } },
	Tokens: { [number]: Agent },
	Claims: { [number]: number },
	Obstacles: { number },
	Hazards: { number },
	Closed: ((axis: number, a: number, b: number) -> boolean)?,
}

local kinds, minds = Config.Kinds, Config.Minds
local bucket = Config.Bucket

function Fleet.New(map: Roads.Map): Fleet
	return {
		Map = map,
		Agents = {},
		Cells = {},
		Tokens = {},
		Claims = {},
		Obstacles = {},
		Hazards = {},
		Closed = nil,
	}
end

local function cellOf(x: number, z: number): number
	return (math.floor(x / bucket + 0.5) + 2048) * 4096 + math.floor(z / bucket + 0.5) + 2048
end

local function nodeKey(i: number, k: number): number
	return (i + 512) * 1024 + k + 512
end

local function settle(fleet: Fleet, agent: Agent)
	local id = cellOf(agent.X, agent.Z)
	if id == agent.Cell then
		return
	end
	local old = fleet.Cells[agent.Cell]
	if old then
		local at = table.find(old, agent)
		if at then
			old[at] = old[#old]
			old[#old] = nil
		end
		if #old == 0 then
			fleet.Cells[agent.Cell] = nil
		end
	end
	local list = fleet.Cells[id]
	if not list then
		list = {}
		fleet.Cells[id] = list
	end
	table.insert(list, agent)
	agent.Cell = id
end

local function release(fleet: Fleet, agent: Agent)
	if agent.Node ~= 0 then
		if fleet.Tokens[agent.Node] == agent then
			fleet.Tokens[agent.Node] = nil
		end
		agent.Node = 0
	end
end

local function advance(fleet: Fleet, agent: Agent)
	local car = agent.Car
	if agent.Leg.Junction then
		release(fleet, agent)
		agent.Waited = 0
	end
	local index = agent.Index % #car.Legs + 1
	agent.Index, agent.Leg, agent.Plan = index, car.Legs[index], car.Plans[index] or nil
	agent.Turns += 1
end

local function place(agent: Agent)
	local x, z, hx, hz = Roads.Point(agent.Leg, agent.S)
	local sway, slip = agent.Sway, agent.Slip
	agent.X, agent.Z = x - hz * sway, z + hx * sway
	if slip ~= 0 then
		local size = math.sqrt(1 + slip * slip)
		hx, hz = (hx - hz * slip) / size, (hz + hx * slip) / size
	end
	agent.HX, agent.HZ = hx, hz
end

function Fleet.Add(fleet: Fleet, car: Roster.Car, now: number): Agent
	local index, s, moving = Roster.Where(car, now)
	local leg = car.Legs[index]
	local pace = if moving then leg.Length / car.Run[index] else 0
	if not leg.Junction then
		local bar = math.max(0, leg.Length - kinds[car.Kind].Length / 2 - 0.3)
		s = math.min(s, bar)
		local node = Roads.Node(fleet.Map, leg.I, leg.K)
		if car.Hold[index] or Roads.Phase(node, leg.Axis, now) ~= Roads.Go then
			pace = math.min(pace, math.sqrt(2 * minds[car.Mind].Brake * (bar - s)))
		end
	end
	local agent: Agent = {
		Id = car.Id,
		Kind = car.Kind,
		Paint = car.Paint,
		Mind = car.Mind,
		Seed = car.Seed,
		Pace = car.Pace,
		Car = car,
		Index = index,
		Lag = 0,
		Shift = 0,
		Leg = leg,
		Plan = car.Plans[index] or nil,
		S = s,
		V = pace,
		A = 0,
		Bar = math.huge,
		X = 0,
		Z = 0,
		HX = 1,
		HZ = 0,
		Sway = 0,
		Lean = 0,
		Slip = 0,
		Mood = Fleet.Cruise,
		Until = 0,
		Stopped = 0,
		Waited = 0,
		Horn = now + 2,
		Honk = false,
		Bail = false,
		Node = 0,
		NodeAt = 0,
		Next = now + Layout.Hash(car.Seed, 5, 43) * Config.ThinkNear,
		Thought = now,
		Cell = -1,
		Turns = 0,
		Stamp = 0,
		Spin = 0,
	}
	place(agent)
	settle(fleet, agent)
	table.insert(fleet.Agents, agent)
	return agent
end

function Fleet.Back(fleet: Fleet, agent: Agent, metres: number, speed: number): boolean
	if agent.S < metres then
		return false
	end
	agent.S -= metres
	agent.V = math.min(agent.V, speed)
	place(agent)
	settle(fleet, agent)
	return true
end

function Fleet.Remove(fleet: Fleet, agent: Agent)
	release(fleet, agent)
	local list = fleet.Cells[agent.Cell]
	if list then
		local at = table.find(list, agent)
		if at then
			list[at] = list[#list]
			list[#list] = nil
		end
		if #list == 0 then
			fleet.Cells[agent.Cell] = nil
		end
	end
	local index = table.find(fleet.Agents, agent)
	if index then
		fleet.Agents[index] = fleet.Agents[#fleet.Agents]
		fleet.Agents[#fleet.Agents] = nil
	end
	agent.Mood, agent.Cell = Fleet.Gone, -1
end

local function aside(leg: Roads.Leg, s: number): number
	if leg.Shift == 0 or s >= leg.Merge then
		return leg.Offset
	end
	local m = math.max(s, 0) / leg.Merge
	return leg.Offset + leg.Shift * (1 - m * m * (3 - 2 * m))
end

local function merges(lane: Roads.Leg, sway: number, wide: number, other: Agent): boolean?
	local theirs = other.Leg
	if
		lane.Junction
		or theirs.Junction
		or theirs.Axis ~= lane.Axis
		or theirs.A ~= lane.A
		or theirs.B ~= lane.B
		or theirs.Dir ~= lane.Dir
	then
		return nil
	end
	local at = other.S
	local apart = aside(lane, at) - aside(theirs, at) + (sway - other.Sway) * Roads.Side(lane.Axis, lane.Dir)
	local near = wide + kinds[other.Kind].Width / 2
	local final = lane.Offset - theirs.Offset
	return math.abs(apart) <= near or math.abs(final) <= near or apart * final <= 0
end

local function clash(mine: Roads.Leg, theirs: Roads.Leg, from: number, room: number): boolean
	local u = from / theirs.Length
	local v = 1 - u
	local x = v * v * theirs.X0 + 2 * v * u * theirs.CX + u * u * theirs.X1
	local z = v * v * theirs.Z0 + 2 * v * u * theirs.CZ + u * u * theirs.Z1
	if
		math.max(mine.X0, mine.X1) + room < math.min(x, theirs.X1)
		or math.min(mine.X0, mine.X1) - room > math.max(x, theirs.X1)
		or math.max(mine.Z0, mine.Z1) + room < math.min(z, theirs.Z1)
		or math.min(mine.Z0, mine.Z1) - room > math.max(z, theirs.Z1)
	then
		return false
	end
	local count = math.max(1, math.ceil((theirs.Length - from) / 4))
	local steps = math.max(1, math.ceil(mine.Length / 4))
	local near = room * room
	for a = 0, count do
		u = (from + (theirs.Length - from) * a / count) / theirs.Length
		v = 1 - u
		x = v * v * theirs.X0 + 2 * v * u * theirs.CX + u * u * theirs.X1
		z = v * v * theirs.Z0 + 2 * v * u * theirs.CZ + u * u * theirs.Z1
		for b = 0, steps do
			local s = b / steps
			local t = 1 - s
			local dx = t * t * mine.X0 + 2 * t * s * mine.CX + s * s * mine.X1 - x
			local dz = t * t * mine.Z0 + 2 * t * s * mine.CZ + s * s * mine.Z1 - z
			if dx * dx + dz * dz < near then
				return true
			end
		end
	end
	return false
end

local function entered(leg: Roads.Leg): (number, number)
	if leg.Turn == Roads.Straight then
		return leg.Axis, leg.Dir
	end
	return 1 - leg.Axis, (if leg.Axis == 1 then leg.Dir else -leg.Dir) * leg.Turn
end

local function meets(agent: Agent, other: Agent): boolean
	local mine, theirs = agent.Leg, other.Leg
	if not mine.Junction or not theirs.Junction or theirs.I ~= mine.I or theirs.K ~= mine.K then
		return false
	end
	local axis, dir = entered(mine)
	local came, way = entered(theirs)
	if came == axis and way == dir then
		return false
	end
	local size = kinds[other.Kind]
	local room = (kinds[agent.Kind].Width + size.Width) / 2 + 0.6
	return clash(mine, theirs, math.max(0, other.S - size.Length / 2), room)
end

function Fleet.Busy(fleet: Fleet, x: number, z: number, gap: number): boolean
	local near = gap * gap
	for dx = -1, 1 do
		for dz = -1, 1 do
			local list = fleet.Cells[cellOf(x + dx * bucket, z + dz * bucket)]
			if list then
				for _, other in list do
					if (other.X - x) ^ 2 + (other.Z - z) ^ 2 < near then
						return true
					end
				end
			end
		end
	end
	return false
end

function Fleet.Crowded(fleet: Fleet, agent: Agent, gap: number): Agent?
	local x, z, hx, hz = agent.X, agent.Z, agent.HX, agent.HZ
	for dx = -1, 1 do
		for dz = -1, 1 do
			local list = fleet.Cells[cellOf(x + dx * bucket, z + dz * bucket)]
			if list then
				for _, other in list do
					local ox, oz = other.X - x, other.Z - z
					local ahead = ox * hx + oz * hz
					local back, front = agent, other
					if ahead < 0 then
						back, front = other, agent
					end
					local room = gap
					if back.V > front.V then
						room += (back.V - front.V) * Config.ThinkFar + (back.V * back.V - front.V * front.V) / (2 * minds[back.Mind].Brake)
					end
					local close = math.abs(ahead) < room
						and (
							(math.abs(oz * hx - ox * hz) < 2.2 and other.HX * hx + other.HZ * hz > 0.5)
							or merges(back.Leg, back.Sway, kinds[back.Kind].Width / 2 + 0.25, front)
						)
					if other ~= agent and (close or meets(agent, other)) then
						return other
					end
				end
			end
		end
	end
	return nil
end

function Fleet.Near(
	fleet: Fleet,
	x: number,
	z: number,
	reach: number,
	visit: (agent: Agent, gap: number) -> ()
)
	local span = math.ceil(reach / bucket)
	local near = reach * reach
	for dx = -span, span do
		for dz = -span, span do
			local list = fleet.Cells[cellOf(x + dx * bucket, z + dz * bucket)]
			if list then
				for _, other in list do
					local gap = (other.X - x) ^ 2 + (other.Z - z) ^ 2
					if gap < near then
						visit(other, math.sqrt(gap))
					end
				end
			end
		end
	end
end

function Fleet.Closest(fleet: Fleet, x: number, z: number, reach: number, into: { Agent }): number
	local span = math.ceil(reach / bucket)
	local near = reach * reach
	local count = 0
	for dx = -span, span do
		for dz = -span, span do
			local list = fleet.Cells[cellOf(x + dx * bucket, z + dz * bucket)]
			if list then
				for _, other in list do
					if (other.X - x) ^ 2 + (other.Z - z) ^ 2 < near then
						count += 1
						into[count] = other
					end
				end
			end
		end
	end
	for index = #into, count + 1, -1 do
		into[index] = nil
	end
	return count
end

function Fleet.Move(fleet: Fleet, agent: Agent, dt: number)
	if agent.Mood == Fleet.Gone then
		return
	end
	local v = math.max(0, agent.V + agent.A * dt)
	local s = agent.S + v * dt
	local leg = agent.Leg
	if s > agent.Bar and agent.S <= agent.Bar and not leg.Junction then
		s, v = agent.Bar, 0
	end
	while s >= leg.Length do
		s -= leg.Length
		advance(fleet, agent)
		leg = agent.Leg
		agent.Bar = math.huge
	end
	local run = v * dt
	agent.S, agent.V = s, v
	local lean = agent.Lean - agent.Sway
	if lean ~= 0 or agent.Slip ~= 0 then
		local steep = if v < 4 then Config.Steer.Slow else Config.Steer.Fast
		local want = math.clamp(lean * Config.Steer.Gain, -steep, steep)
		local turn = Config.Steer.Rate * run
		local slip = agent.Slip + math.clamp(want - agent.Slip, -turn, turn)
		local shift = slip * run
		if math.abs(lean) < 0.02 and math.abs(slip) < 0.02 then
			agent.Sway, slip = agent.Lean, 0
		elseif (lean > 0) == (shift > 0) and math.abs(shift) > math.abs(lean) then
			agent.Sway = agent.Lean
		else
			agent.Sway += shift
		end
		agent.Slip = slip
	end
	place(agent)
	settle(fleet, agent)
end

local function follow(mind: Config.Mind, v: number, gap: number, rate: number): number
	local want = mind.Gap + math.max(0, v * mind.Headway + v * rate / (2 * math.sqrt(mind.Push * mind.Brake)))
	local ratio = want / math.max(gap, 0.3)
	return -mind.Push * ratio * ratio
end

local function lead(fleet: Fleet, agent: Agent, look: number): (number, number)
	local x, z, hx, hz = agent.X, agent.Z, agent.HX, agent.HZ
	local kind = kinds[agent.Kind]
	local half, wide = kind.Length / 2, kind.Width / 2 + 0.25
	local best, rate = math.huge, 0
	local first, second, third = -1, -1, -1
	local boxed = agent.Leg.Junction and agent.Stopped > Config.Cross.Stuck
	local leg, legs = agent.Leg, agent.Car.Legs
	local onward = legs[agent.Index % #legs + 1]
	local lane, from = leg, agent.S
	if leg.Junction then
		lane, from = onward, agent.S - leg.Length
	end
	for step = 0, 3 do
		local far = if step < 2 then step * 5 else look * (step - 1) / 2
		local id = cellOf(x + hx * far, z + hz * far)
		if id == first or id == second or id == third then
			continue
		end
		first, second, third = id, first, second
		local list = fleet.Cells[id]
		if not list then
			continue
		end
		for _, other in list do
			if other == agent then
				continue
			end
			local route = math.huge
			if other.Leg == leg then
				route = other.S - agent.S
			elseif other.Leg == onward then
				route = leg.Length - agent.S + other.S
			else
				local merging = merges(lane, agent.Sway, wide, other)
				if merging ~= nil then
					local at = other.S
					if not merging or at < from or (at == from and other.Id > agent.Id) then
						continue
					end
					route = math.max(at - from, 1e-3)
				end
			end
			if route > 0 and route < look + 6 then
				local space = route - half - kinds[other.Kind].Length / 2
				if space < best then
					best, rate = space, agent.V - other.V
				end
				continue
			end
			local dx, dz = other.X - x, other.Z - z
			local ahead = dx * hx + dz * hz
			if ahead <= 0 or ahead > look + 6 then
				continue
			end
			local facing = other.HX * hx + other.HZ * hz
			if boxed and math.abs(facing) < 0.8 then
				continue
			end
			local size = kinds[other.Kind]
			local side = math.abs(dz * hx - dx * hz)
			local reach = if math.abs(facing) > 0.6 then size.Width / 2 else size.Length / 2
			if side > wide + reach or (facing < -0.5 and side > 1) then
				continue
			end
			local slow = other.V < 0.6 and agent.V < 0.6 and agent.Id < other.Id
			if slow and (math.abs(facing) < 0.5 or ahead < (half + size.Length / 2) * 0.6) then
				continue
			end
			local gap = ahead - half - (if math.abs(facing) > 0.6 then size.Length / 2 else size.Width / 2)
			if gap < best then
				best, rate = gap, agent.V - math.max(0, other.V * facing)
			end
		end
	end
	return best, rate
end

local function blocked(fleet: Fleet, agent: Agent, look: number, care: number): (number, number, number)
	local list = fleet.Obstacles
	local x, z, hx, hz = agent.X, agent.Z, agent.HX, agent.HZ
	local kind = kinds[agent.Kind]
	local half, wide = kind.Length / 2, kind.Width / 2 + care
	local best, rate, lateral = math.huge, 0, 0
	local far = (look + 14) * (look + 14)
	for at = 1, #list, 5 do
		local radius = list[at + 2]
		if (list[at] - x) ^ 2 + (list[at + 1] - z) ^ 2 > far then
			continue
		end
		for ahead = 0, 1 do
			local dx = list[at] + list[at + 3] * ahead * 0.9 - x
			local dz = list[at + 1] + list[at + 4] * ahead * 0.9 - z
			local front = dx * hx + dz * hz
			if front <= -radius or front > look + radius then
				continue
			end
			local side = dz * hx - dx * hz
			if math.abs(side) > wide + radius then
				continue
			end
			local gap = front - half - radius
			if gap < best then
				best, lateral = gap, side
				rate = agent.V - math.max(0, list[at + 3] * hx + list[at + 4] * hz)
			end
		end
	end
	return best, rate, lateral
end

local function alarm(fleet: Fleet, agent: Agent, now: number): (boolean, number, number)
	local list = fleet.Hazards
	for at = 1, #list, 4 do
		if list[at + 3] > now then
			local dx, dz = list[at] - agent.X, list[at + 1] - agent.Z
			local radius = list[at + 2]
			if dx * dx + dz * dz < radius * radius then
				return true, dz * agent.HX - dx * agent.HZ, dx * agent.HX + dz * agent.HZ
			end
		end
	end
	return false, 0, 0
end

local function free(fleet: Fleet, agent: Agent, id: number, across: number, now: number): boolean
	local holder = fleet.Tokens[across]
	if
		holder
		and holder ~= agent
		and holder.Node == across
		and holder.Mood < Fleet.Wreck
		and now - holder.NodeAt < Config.Cross.Hold
	then
		if agent.Waited > Config.Cross.Fair then
			fleet.Claims[id] = now
		end
		return false
	end
	local claimed = fleet.Claims[across]
	if claimed and now - claimed < Config.Cross.Claim and agent.Waited <= Config.Cross.Fair then
		return false
	end
	fleet.Claims[id] = nil
	fleet.Tokens[id] = agent
	agent.Node, agent.NodeAt = id, now
	return true
end

local function jammed(fleet: Fleet, agent: Agent, node: Roads.Node, plan: Roads.Exit): boolean
	local map = fleet.Map
	local lanes = Roads.Lanes(Roads.Class(map, plan.Axis, plan.A, plan.B), plan.Axis, plan.A, plan.B)
	local index = Roads.Pick(
		map,
		plan.Axis,
		plan.A,
		plan.B,
		plan.Dir,
		kinds[agent.Kind].Lane,
		plan.Turn,
		agent.Leg.Offset
	)
	local option = lanes[index]
	if not option then
		return false
	end
	local out = plan.Dir * (node.Reach[plan.Axis + 1] + 4)
	local x, z = (node.I + 0.5) * map.Cell, (node.K + 0.5) * map.Cell
	if plan.Axis == 0 then
		x, z = x + out, z + option.Offset
	else
		x, z = x + option.Offset, z + out
	end
	for dx = -1, 1 do
		for dz = -1, 1 do
			local list = fleet.Cells[cellOf(x + dx * bucket, z + dz * bucket)]
			if list then
				for _, other in list do
					if other ~= agent and other.V < 1.2 and (other.X - x) ^ 2 + (other.Z - z) ^ 2 < 36 then
						return true
					end
				end
			end
		end
	end
	return false
end

local function crossed(fleet: Fleet, agent: Agent, node: Roads.Node, turn: number): boolean
	local leg, legs = agent.Leg, agent.Car.Legs
	local axis, dir = leg.Axis, leg.Dir
	local onward = legs[agent.Index % #legs + 1]
	local kind, cross = kinds[agent.Kind], Config.Cross
	local wide = kind.Width / 2 + 0.6
	local waved = agent.Waited > cross.Wave
	local soft = leg.Length - agent.S - kind.Length / 2 > agent.V * agent.V / (2 * minds[agent.Mind].Brake)
	local cell = fleet.Map.Cell
	local x, z = (node.I + 0.5) * cell, (node.K + 0.5) * cell
	for dx = -1, 1 do
		for dz = -1, 1 do
			local list = fleet.Cells[cellOf(x + dx * bucket, z + dz * bucket)]
			if not list then
				continue
			end
			for _, other in list do
				local theirs = other.Leg
				if
					other == agent
					or theirs.I ~= node.I
					or theirs.K ~= node.K
					or other.Mood >= Fleet.Wreck
				then
					continue
				end
				local size = kinds[other.Kind]
				if theirs.Junction then
					local came, way = entered(theirs)
					local from = math.max(0, other.S - size.Length / 2)
					if
						(came ~= axis or way ~= dir) and clash(onward, theirs, from, wide + size.Width / 2)
					then
						return true
					end
				elseif theirs.Axis == axis and theirs.Dir == -dir then
					local plan = other.Plan
					local reach = size.Length / 2 + 2.5
					local going = other.Bar == math.huge
					if turn == Roads.Left then
						reach = if waved and not going then 0 else math.max(reach, other.V * cross.Yield)
					elseif not ((going and other.V > 0.5) or (soft and other.Waited > cross.Wave)) then
						reach = 0
					end
					if plan and plan.Turn + turn == Roads.Left and theirs.Length - other.S < reach then
						return true
					end
				end
			end
		end
	end
	return false
end

local function gate(
	fleet: Fleet,
	agent: Agent,
	mind: Config.Mind,
	look: number,
	now: number,
	dt: number
): boolean
	local leg, plan = agent.Leg, agent.Plan
	if not plan then
		return true
	end
	local node = Roads.Node(fleet.Map, leg.I, leg.K)
	local closed = fleet.Closed
	if closed and agent.Mood ~= Fleet.Flee and closed(plan.Axis, plan.A, plan.B) then
		return true
	end
	local left = leg.Length - agent.S
	local calm = node.Control ~= Roads.Free and agent.Mood == Fleet.Cruise
	if calm and left < 16 and jammed(fleet, agent, node, plan) then
		return true
	end
	if node.Control == Roads.Signal then
		local phase = Roads.Phase(node, leg.Axis, now)
		if agent.Mood == Fleet.Flee then
			return false
		elseif phase == Roads.Stop then
			return true
		end
		local car = agent.Car
		local held = car.Hold[agent.Index]
			and Roster.Due(car, agent.Index, now + agent.Shift)
				> left / math.max(agent.V, 4) + leg.Limit / (2 * mind.Push)
		if phase == Roads.Slow and not held then
			local dash = left / math.max(agent.V, 1) / mind.Amber
			held = not (dash < 3 and Roads.Phase(node, leg.Axis, now + dash) == Roads.Slow)
		end
		if held and left - kinds[agent.Kind].Length / 2 > agent.V * agent.V / Config.MaxBrake then
			return true
		end
	elseif node.Control == Roads.Sign then
		local id = nodeKey(leg.I, leg.K) * 2 + leg.Axis
		if agent.Node ~= id then
			if agent.V >= 0.5 or left >= kinds[agent.Kind].Length / 2 + 2.5 then
				return true
			end
			agent.Waited += dt
			if agent.Waited < mind.SignWait or not free(fleet, agent, id, id + 1 - 2 * leg.Axis, now) then
				return true
			end
		end
		if calm and crossed(fleet, agent, node, plan.Turn) then
			agent.NodeAt = now
			return true
		end
		return false
	end
	local busy = calm and left < look and crossed(fleet, agent, node, plan.Turn)
	if busy and plan.Turn == Roads.Left and agent.V < 0.5 and left < kinds[agent.Kind].Length / 2 + 2.5 then
		agent.Waited += dt
	end
	return busy
end

local function react(agent: Agent, mind: Config.Mind, side: number, front: number, now: number)
	if agent.Mood ~= Fleet.Cruise then
		return
	end
	agent.Lean = if side > 0 then -1.3 else 1.3
	if mind.Flees and front < 6 then
		agent.Mood, agent.Until = Fleet.Flee, now + Config.HazardSeconds
	else
		agent.Mood, agent.Until = Fleet.Halt, now + Config.HazardSeconds * 1.4
		agent.Bail = Layout.Hash(agent.Seed, agent.Turns, 53) < mind.Bails
	end
	agent.Honk = true
	agent.Horn = now + 2
end

function Fleet.Think(fleet: Fleet, agent: Agent, now: number)
	local mood = agent.Mood
	local dt = math.clamp(now - agent.Thought, 0, 1)
	agent.Thought = now
	if mood >= Fleet.Wreck then
		agent.A = -Config.MaxBrake
		if mood == Fleet.Wreck and now >= agent.Until then
			agent.Mood = Fleet.Gone
		end
		return
	end
	local mind, kind = minds[agent.Mind], kinds[agent.Kind]
	local leg = agent.Leg
	local v = agent.V
	if mood ~= Fleet.Cruise and now >= agent.Until then
		agent.Mood, agent.Lean, mood = Fleet.Cruise, 0, Fleet.Cruise
	end
	local alarmed, side, front = alarm(fleet, agent, now)
	if alarmed then
		react(agent, mind, side, front, now)
		mood = agent.Mood
	end
	if mood == Fleet.Halt then
		agent.A, agent.Bar = -Config.MaxBrake, math.huge
		return
	end
	local limit = leg.Limit * agent.Pace * kind.Speed
	if mood == Fleet.Flee then
		limit *= Config.FleePace
	else
		local car, catch = agent.Car, Config.Catch
		local lag = Roster.Lag(car, agent.Index, agent.S, now + agent.Shift)
		local slack = math.min(catch.Slack * car.Beat / car.Period, 0.45) * car.Total
		if math.abs(lag) > slack then
			agent.Shift -= math.sign(lag) * car.Beat
			lag = Roster.Lag(car, agent.Index, agent.S, now + agent.Shift)
		end
		agent.Lag = lag
		local late = lag / math.max(leg.Limit, 4)
		limit *= math.clamp(1 + late * catch.Gain, catch.Low, catch.High + catch.Keen * mind.Pace)
	end
	if mind.Sway > 0 and mood == Fleet.Cruise then
		agent.Lean = mind.Sway * math.sin(now * 0.7 + agent.Seed)
	end
	local push = mind.Push * (if mood == Fleet.Flee then 1.6 else 1)
	local accel = push * (1 - (v / limit) ^ 4)
	local look = 12 + v * 2.6
	local gap, rate = lead(fleet, agent, look)
	local stuck = false
	if gap < look then
		accel = math.min(accel, push + follow(mind, v, gap, rate))
		stuck = gap < mind.Gap + 1.5
	end
	if #fleet.Obstacles > 0 then
		local care = if mind.Flees then 0.35 else 0.9
		local space, closing, lateral = blocked(fleet, agent, look, care)
		if space < look then
			accel = math.min(accel, push + follow(mind, v, space, closing))
			if space < mind.Gap + 2 and v < 0.6 then
				stuck = true
				if agent.Stopped > mind.Patience then
					agent.Lean = math.clamp(if lateral > 0 then lateral - 4.2 else lateral + 4.2, -3.4, 3.4)
				end
			end
		elseif mood == Fleet.Cruise and mind.Sway == 0 and agent.Lean ~= 0 and agent.Stopped == 0 then
			agent.Lean = 0
		end
	end
	agent.Bar = math.huge
	if not leg.Junction and gate(fleet, agent, mind, look, now, dt) then
		local bar = math.max(0, leg.Length - kind.Length / 2 - 0.3)
		agent.Bar = bar
		accel = math.min(accel, push + follow(mind, v, math.max(0, bar - agent.S) + mind.Gap, v))
	end
	if stuck and v < 0.5 then
		agent.Stopped += dt
		if agent.Stopped > mind.Horn and now >= agent.Horn then
			agent.Honk = true
			agent.Horn = now + mind.Horn + 1.5 + Layout.Hash(agent.Seed, math.floor(now), 59) * 3
		end
	elseif v > 1 then
		agent.Stopped = 0
	end
	agent.A = math.clamp(accel, -Config.MaxBrake, push)
end

Fleet.Ahead = lead

function Fleet.Hazard(fleet: Fleet, x: number, z: number, radius: number, expires: number, now: number)
	local list = fleet.Hazards
	for at = #list - 3, 1, -4 do
		if list[at + 3] <= now then
			table.move(list, at + 4, #list, at)
			for _ = 1, 4 do
				table.remove(list)
			end
		end
	end
	if #list >= 48 then
		return
	end
	table.move({ x, z, radius, expires }, 1, 4, #list + 1, list)
end

function Fleet.Crash(agent: Agent, now: number, seconds: number)
	if agent.Mood >= Fleet.Wreck then
		return
	end
	agent.Mood, agent.Until = Fleet.Wreck, now + seconds
	agent.A, agent.Bar = -Config.MaxBrake, math.huge
	agent.Bail = true
end

function Fleet.Blast(fleet: Fleet, x: number, z: number, radius: number, now: number): { Agent }
	local hit: { Agent } = {}
	Fleet.Near(fleet, x, z, radius, function(agent)
		if agent.Mood < Fleet.Wreck then
			Fleet.Crash(agent, now, Config.WreckSeconds)
			table.insert(hit, agent)
		end
	end)
	return hit
end

return Fleet
