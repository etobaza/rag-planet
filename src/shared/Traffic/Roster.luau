--!strict
--!native
--!optimize 2

local Roads = require("../World/Roads")
local Layout = require("../World/CityLayout")
local Config = require("../Config/Traffic")

local Roster = { Slots = 2 }

export type Car = {
	Id: number,
	Kind: number,
	Mind: number,
	Paint: number,
	Seed: number,
	Pace: number,
	Legs: { Roads.Leg },
	Plans: { Roads.Exit | false },
	Enter: { number },
	Run: { number },
	Hold: { boolean },
	Odo: { number },
	Total: number,
	Period: number,
	Start: number,
	Beat: number,
}
export type Book = {
	Map: Roads.Map,
	Ways: { [number]: { Roads.Exit } },
	Stretches: { [number]: Roads.Leg },
	Joins: { [number]: Roads.Leg },
}
type Hop = { Axis: number, A: number, B: number, Dir: number }

local kinds, minds = Config.Kinds, Config.Minds
local settings = Config.Roster
local beat = Roads.Cycle0

function Roster.New(map: Roads.Map): Book
	return { Map = map, Ways = {}, Stretches = {}, Joins = {} }
end

function Roster.Clear(book: Book)
	table.clear(book.Ways)
	table.clear(book.Stretches)
	table.clear(book.Joins)
end

function Roster.Id(axis: number, a: number, b: number, slot: number): number
	return (((a + 64) * 128 + b + 64) * 2 + axis) * 2 + slot - 1
end

function Roster.Split(id: number): (number, number, number, number)
	local anchor = id // 4
	return id // 2 % 2, anchor // 128 - 64, anchor % 128 - 64, id % 2 + 1
end

local function share(roll: number, list: { any }): number
	for index, item in list do
		roll -= item.Share
		if roll <= 0 then
			return index
		end
	end
	return 1
end

local function key(hop: Hop): number
	return (((hop.A + 64) * 128 + hop.B + 64) * 2 + hop.Axis) * 2 + (if hop.Dir > 0 then 1 else 0)
end

local function ways(book: Book, hop: Hop, lane: number): { Roads.Exit }
	local id = key(hop) * 4 + lane
	local known = book.Ways[id]
	if not known then
		local _, _, i, k = Roads.Ends(hop.Axis, hop.A, hop.B, hop.Dir)
		known = Roads.Exits(book.Map, i, k, hop.Axis, hop.Dir, lane)
		book.Ways[id] = known
	end
	return known
end

local function circuit(
	book: Book,
	home: Hop,
	lane: number,
	seed: number,
	shuffle: number
): ({ Hop }?, { Roads.Exit })
	local origin = key(home)
	local parents: { [number]: Hop } = {}
	local taken: { [number]: Roads.Exit } = { [origin] = home :: any }
	local frontier: { Hop } = { home }
	for _ = 1, settings.Hops do
		local following: { Hop } = {}
		for _, hop in frontier do
			local from = key(hop)
			for _, exit in ways(book, hop, lane) do
				local id = key(exit)
				if id == origin then
					local hops: { Hop }, exits: { Roads.Exit } = {}, { exit }
					local at: Hop? = hop
					while at do
						table.insert(hops, 1, at)
						local step = key(at)
						if step ~= origin then
							table.insert(exits, 1, taken[step])
						end
						at = parents[step]
					end
					return hops, exits
				end
				if
					taken[id]
					or math.abs(exit.A - home.A) > settings.Span
					or math.abs(exit.B - home.B) > settings.Span
					or (shuffle > 0 and Layout.Hash(from * 4 + exit.Turn + 1, seed, 77) < shuffle)
				then
					continue
				end
				taken[id], parents[id] = exit, hop
				table.insert(following, exit)
			end
		end
		if #following == 0 then
			break
		end
		frontier = following
	end
	return nil, {}
end

local function offsetOf(map: Roads.Map, hop: Hop, index: number): number
	return Roads.Lanes(Roads.Class(map, hop.Axis, hop.A, hop.B), hop.Axis, hop.A, hop.B)[index].Offset
end

local function cruise(map: Roads.Map, hop: Hop, lane: number, roll: number): number
	local lanes = Roads.Lanes(Roads.Class(map, hop.Axis, hop.A, hop.B), hop.Axis, hop.A, hop.B)
	local count = 0
	for _, option in lanes do
		count += if option.Dir == hop.Dir and option.Kind == lane then 1 else 0
	end
	local pick = math.floor(roll * count) + 1
	for index, option in lanes do
		if option.Dir == hop.Dir and option.Kind == lane then
			pick -= 1
			if pick == 0 then
				return index
			end
		end
	end
	return 0
end

local function route(
	book: Book,
	hops: { Hop },
	exits: { Roads.Exit },
	lane: number,
	roll: number
): ({ Roads.Leg }?, { Roads.Exit | false })
	local map = book.Map
	local count = #hops
	local lanes, joins = table.create(count, 0), table.create(count, 0)
	for index, hop in hops do
		local turn = exits[index].Turn
		local chosen = if turn == Roads.Straight
			then cruise(map, hop, lane, roll)
			else Roads.Pick(map, hop.Axis, hop.A, hop.B, hop.Dir, lane, turn)
		if chosen == 0 then
			return nil, {}
		end
		lanes[index] = chosen
	end
	local stretches: { Roads.Leg } = table.create(count)
	for index, hop in hops do
		local before = (index - 2) % count + 1
		local from = offsetOf(map, hops[before], lanes[before])
		local into = Roads.Pick(map, hop.Axis, hop.A, hop.B, hop.Dir, lane, exits[before].Turn, from)
		joins[index] = into
		local id = (key(hop) * 8 + lanes[index]) * 8 + into
		local leg = book.Stretches[id]
		if not leg then
			leg = Roads.Stretch(map, hop.Axis, hop.A, hop.B, lanes[index], offsetOf(map, hop, into))
			book.Stretches[id] = leg
		end
		stretches[index] = leg
	end
	local origin = count
	for index, leg in stretches do
		if Roads.Node(map, leg.I, leg.K).Control == Roads.Signal then
			origin = index
			break
		end
	end
	local legs: { Roads.Leg } = table.create(count * 2)
	local plans: { Roads.Exit | false } = table.create(count * 2)
	for step = 1, count do
		local index = (origin + step - 1) % count + 1
		local before = (index - 2) % count + 1
		local exit = exits[before]
		local id = ((key(hops[before]) * 8 + lanes[before]) * 4 + exit.Turn + 1) * 8 + joins[index]
		local leg = book.Joins[id]
		if not leg then
			leg = Roads.Join(map, stretches[before], exit, joins[index])
			book.Joins[id] = leg
		end
		table.insert(legs, leg)
		table.insert(plans, false)
		table.insert(legs, stretches[index])
		table.insert(plans, exits[index])
	end
	return legs, plans
end

local function schedule(map: Roads.Map, car: Car, mind: Config.Mind, speed: number, start: number): number
	local legs, enter, run = car.Legs, car.Enter, car.Run
	local clock = 0
	for index, leg in legs do
		local v = math.max(1, leg.Limit * speed)
		enter[index] = clock
		local travel = leg.Length / v
		run[index] = math.max(travel, 1e-3)
		clock += travel
		if leg.Junction then
			continue
		end
		local node = Roads.Node(map, leg.I, leg.K)
		local hold = 0
		if node.Control == Roads.Sign then
			hold = mind.SignWait + settings.Pause + v / (2 * mind.Brake)
		elseif node.Control == Roads.Signal and index < #legs then
			local arrive = start + clock
			hold = Roads.Clear(node, leg.Axis, arrive)
			local late = if hold == 0 then Roads.Clear(node, leg.Axis, arrive + settings.Margin) else 0
			if late > 0 then
				hold = late + settings.Margin
			end
		end
		car.Hold[index] = hold > 0 or index == #legs
		if hold > 0 then
			clock += math.max(hold, v / (2 * mind.Brake)) + v / (2 * mind.Push)
		end
	end
	return clock
end

local function timed(map: Roads.Map, car: Car, roll: number): boolean
	local legs = car.Legs
	local total = 0
	for index, leg in legs do
		car.Odo[index] = total
		total += leg.Length
	end
	car.Total = total
	local temper = minds[car.Mind]
	local speed = kinds[car.Kind].Speed
	local last = legs[#legs]
	local node = Roads.Node(map, last.I, last.K)
	if node.Control ~= Roads.Signal then
		car.Period = schedule(map, car, temper, speed, 0)
		car.Start = roll * car.Period
		return true
	end
	local dawn = Roads.Dawn(node, last.Axis)
	for try = 0, settings.Eases do
		local pace = 1 - try * settings.Ease
		local lap = schedule(map, car, temper, speed * pace, dawn)
		local wait = Roads.Clear(node, last.Axis, dawn + lap)
		if wait > settings.Pause and Roads.Phase(node, last.Axis, dawn + lap) == Roads.Stop then
			car.Period = math.round((lap + wait) / beat) * beat
			car.Start = dawn + math.floor(roll * car.Period / beat) * beat
			car.Beat, car.Pace = beat, pace
			return true
		end
	end
	return false
end

function Roster.Car(book: Book, id: number): Car?
	local map = book.Map
	local axis, a, b, slot = Roster.Split(id)
	local seed = map.Seed + slot * 17 + axis * 5
	local function roll(salt: number): number
		return Layout.Hash(a, b, seed + salt)
	end
	if math.max(math.abs(a), math.abs(b)) > map.Radius + 1 or roll(201) >= settings.Density then
		return nil
	end
	local class = Roads.Class(map, axis, a, b)
	if class == 0 then
		return nil
	end
	local kind, mind = share(roll(203), kinds), share(roll(205), minds)
	local lane = kinds[kind].Lane
	local flow = Roads.Flow(axis, a, b)
	local home: Hop = { Axis = axis, A = a, B = b, Dir = if slot == 1 then flow else -flow }
	if cruise(map, home, lane, 0) == 0 then
		home.Dir = -home.Dir
		if cruise(map, home, lane, 0) == 0 then
			return nil
		end
	end
	local own = math.floor(roll(209) * 1e6) + 1
	for try = 1, settings.Tries do
		local hops, exits =
			circuit(book, home, lane, own + try * 7919, if try < settings.Tries then settings.Shuffle else 0)
		local legs, plans = nil, {}
		if hops then
			legs, plans = route(book, hops, exits, lane, roll(217))
		end
		if not legs then
			continue
		end
		local car: Car = {
			Id = id,
			Kind = kind,
			Mind = mind,
			Paint = math.floor(roll(207) * #kinds[kind].Paints) + 1,
			Seed = own,
			Pace = 1,
			Legs = legs,
			Plans = plans,
			Enter = table.create(#legs, 0),
			Run = table.create(#legs, 0),
			Hold = table.create(#legs, false),
			Odo = table.create(#legs, 0),
			Total = 0,
			Period = 0,
			Start = 0,
			Beat = settings.Beat,
		}
		if timed(map, car, roll(219)) then
			return car
		end
	end
	return nil
end

function Roster.Where(car: Car, now: number): (number, number, boolean)
	local lap = (now - car.Start) % car.Period
	local enter = car.Enter
	local low, high = 1, #enter
	while low < high do
		local middle = (low + high + 1) // 2
		if enter[middle] <= lap then
			low = middle
		else
			high = middle - 1
		end
	end
	local within = (lap - enter[low]) / car.Run[low]
	return low, car.Legs[low].Length * math.min(1, within), within < 1
end

function Roster.Lag(car: Car, index: number, s: number, now: number): number
	local at, along = Roster.Where(car, now)
	local total = car.Total
	return (car.Odo[at] + along - car.Odo[index] - s + total / 2) % total - total / 2
end

function Roster.Due(car: Car, index: number, now: number): number
	local period = car.Period
	local leave = if index < #car.Legs then car.Enter[index + 1] else period
	return (leave - (now - car.Start) + period / 2) % period - period / 2
end

return Roster
