--!strict
--!native
--!optimize 2

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Traffic)
local Planet = require(ReplicatedStorage.Config.Planet)
local Roads = require(ReplicatedStorage.World.Roads)
local Fleet = require(ReplicatedStorage.Traffic.Fleet)
local Roster = require(ReplicatedStorage.Traffic.Roster)

export type State = {
	Fleet: Fleet.Fleet,
	Map: Roads.Map,
	Book: Roster.Book,
	Cars: { [number]: Roster.Car | false },
	Stored: number,
	Live: { [number]: Fleet.Agent },
	Retired: { [number]: number },
	Ids: { number },
	At: number,
	Window: number,
	Reach: number,
	Cursor: number,
	Owed: number,
	Honked: { Fleet.Agent },
	Bailed: { Fleet.Agent },
	Leaving: { Fleet.Agent },
}

local Host = {}
local cell = Planet.Cell
local minds = Config.Minds
local scan = Config.Scan

function Host.New(): State
	local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, cell)
	return {
		Fleet = Fleet.New(map),
		Map = map,
		Book = Roster.New(map),
		Cars = {},
		Stored = 0,
		Live = {},
		Retired = {},
		Ids = {},
		At = 0,
		Window = -1,
		Reach = 0,
		Cursor = 0,
		Owed = 0,
		Honked = {},
		Bailed = {},
		Leaving = {},
	}
end

function Host.Car(state: State, id: number): Roster.Car?
	local known = state.Cars[id]
	if known == nil then
		if state.Stored >= scan.Keep then
			table.clear(state.Cars)
			Roster.Clear(state.Book)
			state.Stored = 0
		end
		local made = Roster.Car(state.Book, id)
		state.Cars[id] = if made then made else false
		state.Stored += 1
		return made
	end
	return if known then known :: Roster.Car else nil
end

local function window(state: State, east: number, south: number, reach: number)
	local i, k, span = math.floor(east / cell), math.floor(south / cell), math.ceil(reach / cell)
	local key = ((i + 512) * 1024 + k + 512) * 64 + span
	if key == state.Window then
		return
	end
	state.Window = key
	local ids = state.Ids
	table.clear(ids)
	local limit = state.Map.Radius + 1
	span += Config.Roster.Span
	for a = math.max(-limit, i - span), math.min(limit, i + span + 1) do
		for b = math.max(-limit, k - span), math.min(limit, k + span + 1) do
			for slot = 1, Roster.Slots do
				table.insert(ids, Roster.Id(0, a, b, slot))
				table.insert(ids, Roster.Id(1, a, b, slot))
			end
		end
	end
end

function Host.Fill(
	state: State,
	east: number,
	south: number,
	reach: number,
	now: number,
	clock: number,
	hidden: (x: number, z: number) -> boolean,
	bind: (agent: Fleet.Agent) -> boolean
)
	window(state, east, south, reach)
	local ids, fleet, live, retired = state.Ids, state.Fleet, state.Live, state.Retired
	local count = #ids
	local made, limit = 0, reach * reach
	local deadline = os.clock() + scan.Slice
	for pass = 1, math.min(count, scan.PerPass) do
		state.At = state.At % count + 1
		local id = ids[state.At]
		local car = if live[id] then nil else Host.Car(state, id)
		if not car then
			continue
		end
		local index, s = Roster.Where(car, now)
		local x, z = Roads.Point(car.Legs[index], s)
		local expires = retired[id]
		if (x - east) ^ 2 + (z - south) ^ 2 > limit then
			if expires and expires <= now then
				retired[id] = nil
			end
		elseif not expires or (expires <= now and hidden(x, z)) then
			retired[id] = nil
			local agent = Fleet.Add(fleet, car, now)
			agent.Stamp = clock
			local clear = true
			for _ = 1, 3 do
				local other = Fleet.Crowded(fleet, agent, scan.Gap)
				clear = other == nil
				if not other or not Fleet.Back(fleet, agent, scan.Gap, other.V) then
					break
				end
			end
			if not clear or not bind(agent) then
				Fleet.Remove(fleet, agent)
				if clear then
					state.At -= 1
					break
				end
				continue
			end
			live[id] = agent
			made += 1
		end
		if made >= scan.Made or (pass % 16 == 0 and os.clock() > deadline) then
			break
		end
	end
end

function Host.Drop(state: State, agent: Fleet.Agent, seconds: number?, now: number)
	if state.Live[agent.Id] == agent then
		state.Live[agent.Id] = nil
	end
	if seconds then
		state.Retired[agent.Id] = math.max(state.Retired[agent.Id] or 0, now + seconds)
	end
	Fleet.Remove(state.Fleet, agent)
end

function Host.Retire(state: State, id: number, seconds: number, now: number): Fleet.Agent?
	state.Retired[id] = math.max(state.Retired[id] or 0, now + seconds)
	return state.Live[id]
end

function Host.Step(state: State, dt: number, now: number, clock: number, east: number, south: number)
	local fleet = state.Fleet
	local agents = fleet.Agents
	local count = #agents
	local honked, bailed = state.Honked, state.Bailed
	if count == 0 then
		return
	end
	state.Owed = math.min(count, state.Owed + count * dt / Config.SimNear)
	local due = math.floor(state.Owed)
	state.Owed -= due
	local near = Config.NearMetres * Config.NearMetres
	local cursor = state.Cursor
	for _ = 1, due do
		cursor = cursor % count + 1
		local agent = agents[cursor]
		if agent.Mood == Fleet.Gone then
			continue
		end
		local far = (agent.X - east) ^ 2 + (agent.Z - south) ^ 2 > near
		local since = clock - agent.Stamp
		if far and since < Config.SimFar then
			continue
		end
		if now >= agent.Next then
			agent.Next = now
				+ (if far then Config.ThinkFar else math.max(Config.ThinkNear, minds[agent.Mind].React))
			Fleet.Think(fleet, agent, now)
			if agent.Honk then
				agent.Honk = false
				table.insert(honked, agent)
			end
			if agent.Bail then
				agent.Bail = false
				table.insert(bailed, agent)
			end
			if agent.Mood == Fleet.Gone then
				table.insert(state.Leaving, agent)
				continue
			end
		end
		agent.Stamp = clock
		if agent.V > 0 or agent.A > 0 or agent.Sway ~= agent.Lean then
			local hx, hz = agent.HX, agent.HZ
			local step = math.min(since, 0.5)
			Fleet.Move(fleet, agent, step)
			agent.Spin = (hx * agent.HZ - hz * agent.HX) / math.max(step, 1e-3)
			if agent.Mood == Fleet.Gone then
				table.insert(state.Leaving, agent)
			end
		else
			agent.Spin = 0
		end
	end
	state.Cursor = cursor
end

function Host.Prune(state: State, east: number, south: number, reach: number)
	local limit = reach * reach
	for _, agent in state.Fleet.Agents do
		if agent.Mood ~= Fleet.Gone and (agent.X - east) ^ 2 + (agent.Z - south) ^ 2 > limit then
			agent.Mood = Fleet.Gone
			table.insert(state.Leaving, agent)
		end
	end
end

return Host
