--!strict

local Roads = require("../src/shared/World/Roads")
local Fleet = require("../src/shared/Traffic/Fleet")
local Roster = require("../src/shared/Traffic/Roster")
local Config = require("../src/shared/Config/Traffic")

local map = Roads.New(11, 48, 96)
local book = Roster.New(map)

local function fail(message: string)
	error(`[defect] Traffic/Roster.luau: {message}`, 0)
end

local cars: { Roster.Car } = {}
for a = -9, 9 do
	for b = -9, 9 do
		for axis = 0, 1 do
			for slot = 1, Roster.Slots do
				local id = Roster.Id(axis, a, b, slot)
				local axis2, a2, b2, slot2 = Roster.Split(id)
				assert(axis2 == axis and a2 == a and b2 == b and slot2 == slot, "A car id round-trips")
				local car = Roster.Car(book, id)
				if car then
					table.insert(cars, car)
				end
			end
		end
	end
end
if #cars < 150 then
	fail(`only {#cars} cars live in the test district`)
end

local again = Roster.New(Roads.New(11, 48, 96))
for _, car in cars do
	local legs = car.Legs
	local twin = Roster.Car(again, car.Id)
	if not twin or twin.Period ~= car.Period or twin.Start ~= car.Start or #twin.Legs ~= #legs then
		fail(`car {car.Id} is not the same from a fresh book`)
	end
	for index, leg in legs do
		local following = legs[index % #legs + 1]
		local x1, z1 = Roads.Point(leg, leg.Length)
		local x0, z0 = Roads.Point(following, 0)
		if math.abs(x1 - x0) > 1e-6 or math.abs(z1 - z0) > 1e-6 then
			fail(`car {car.Id} has a gap after leg {index}`)
		end
	end
	if car.Beat == Roads.Cycle0 and car.Period % Roads.Cycle0 ~= 0 then
		fail(`car {car.Id} has a period of {car.Period} s that drifts against the signals`)
	end
	local index, along = Roster.Where(car, 500)
	local later, far = Roster.Where(car, 500 + car.Period * 3)
	if index ~= later or math.abs(along - far) > 1e-3 then
		fail(`car {car.Id} does not repeat its lap`)
	end
	local before = Roster.Where(car, car.Start)
	for step = 1, math.ceil(car.Period * 4) do
		local now = car.Start + step / 4
		local at = Roster.Where(car, now)
		if at ~= before then
			local leg = legs[before]
			local node = Roads.Node(map, leg.I, leg.K)
			local red = Roads.Phase(node, leg.Axis, now) == Roads.Stop
			if not leg.Junction and red and Roads.Phase(node, leg.Axis, now - 0.25) == Roads.Stop then
				fail(`car {car.Id} is scheduled through a red light on leg {before}`)
			end
			before = at
		end
	end
end

local function run(
	east: number,
	south: number,
	reach: number,
	from: number,
	to: number
): { [number]: Fleet.Agent }
	local fleet = Fleet.New(map)
	local live: { [number]: Fleet.Agent } = {}
	local now, dt = from, 0.1
	while now < to do
		for _, car in cars do
			if not live[car.Id] then
				local index, along = Roster.Where(car, now)
				local x, z = Roads.Point(car.Legs[index], along)
				if (x - east) ^ 2 + (z - south) ^ 2 < reach * reach then
					local agent = Fleet.Add(fleet, car, now)
					for _ = 1, 3 do
						local other = Fleet.Crowded(fleet, agent, Config.Scan.Gap)
						if not other or not Fleet.Back(fleet, agent, Config.Scan.Gap, other.V) then
							break
						end
					end
					live[car.Id] = agent
				end
			end
		end
		for _, agent in fleet.Agents do
			if now >= agent.Next then
				agent.Next = now + Config.ThinkNear
				Fleet.Think(fleet, agent, now)
			end
			Fleet.Move(fleet, agent, dt)
		end
		now += dt
	end
	return live
end

local first = run(0, 0, 380, 1000, 1090)
local second = run(180, 90, 380, 1000.037, 1090)
local shared, close, sum = 0, 0, 0
for id, agent in first do
	local other = second[id]
	if other then
		local gap = math.sqrt((agent.X - other.X) ^ 2 + (agent.Z - other.Z) ^ 2)
		shared += 1
		sum += gap
		close += if gap < 8 then 1 else 0
	end
end
if shared < 25 then
	fail(`the two simulations share only {shared} cars`)
end
if close / shared < 0.7 then
	fail(`only {close} of {shared} shared cars agree within 8 m between two simulations`)
end
print(
	`roster: {#cars} cars, {close}/{shared} shared cars within 8 m, mean {math.floor(sum / shared * 10) / 10} m`
)
