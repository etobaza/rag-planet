--!strict

local Config = require("../src/shared/Config/Law")
local Marine = require("../src/shared/Law/Marine")
local Yield = require("../src/shared/Law/Yield")

type Kit = {
	Tune: Yield.Tuning,
	Look: number,
	Turn: number,
	Sense: number,
	Back: number,
	Crawl: number,
	Long: number,
	Wide: number,
	Brake: number,
	Accel: number,
	Lock: number,
	Base: number,
	Lane: number,
}

local road: Kit = {
	Tune = Config.Yield,
	Look = Config.Chase.Look,
	Turn = Config.Chase.Turn,
	Sense = Config.Chase.Sense,
	Back = Config.Chase.Back,
	Crawl = Config.Yield.Crawl,
	Long = 9.4,
	Wide = 4.25,
	Brake = 44,
	Accel = 16,
	Lock = 35,
	Base = 9,
	Lane = Config.Chase.Lane,
}
local sea: Kit = {
	Tune = Marine.Yield,
	Look = Marine.Course.Look,
	Turn = Marine.Course.Turn,
	Sense = Marine.Course.Sense,
	Back = Marine.Course.Back,
	Crawl = Marine.Yield.Crawl,
	Long = 12.5,
	Wide = 4.4,
	Brake = 14,
	Accel = 12,
	Lock = 30,
	Base = 22,
	Lane = 40,
}
local tune = road.Tune
local long, wide = road.Long, road.Wide

local function fail(message: string)
	error(`[defect] Law/Yield.luau: {message}`, 0)
end

local function other(key: string, x: number, z: number, hx: number, hz: number, speed: number): Yield.Other
	local made = Yield.Other()
	made.Key, made.X, made.Z, made.HeadX, made.HeadZ = key, x, z, hx, hz
	made.VelocityX, made.VelocityZ, made.Long, made.Wide = hx * speed, hz * speed, long, wide
	return made
end

local function mind(): Yield.Mind
	return {
		Waited = 0,
		Pass = 0,
		PassUntil = 0,
		BackUntil = 0,
		BackSteer = nil,
		Around = nil,
		AroundX = 0,
		AroundZ = 0,
		AlongX = 0,
		AlongZ = 1,
		Berth = 0,
		Depth = 0,
	}
end

local function read(list: { Yield.Other }, speed: number, pass: number?, quarry: string?): Yield.Reading
	local into, view, state = Yield.Reading(), Yield.View(), mind()
	view.Key, view.Quarry, view.HeadX, view.HeadZ = "me", quarry, 0, -1
	view.Speed, view.Want, view.Long, view.Wide, view.Gap = speed, 40, long, wide, tune.Gap
	if pass then
		state.Pass, state.Around = pass, list[1].Key
	end
	Yield.Read(into, view, state, list, #list, tune)
	return into
end

local free = read({}, 30)
if free.Cap ~= math.huge or free.Push ~= 0 or free.Back or free.Rear then
	fail("an empty road limits the driver")
end

local far = read({ other("a", 0, -40, 0, -1, 0) }, 30)
local close = read({ other("a", 0, -30, 0, -1, 0) }, 30)
local nose = read({ other("a", 0, -(2 * long + tune.Gap - 0.5), 0, -1, 0) }, 30)
if not (far.Cap < 30 and close.Cap < far.Cap and nose.Cap == 0) then
	fail(`a parked vehicle ahead does not slow to a stop ({far.Cap}, {close.Cap}, {nose.Cap})`)
end
if not (far.Still and far.Halted) or far.Side ~= -1 or far.Push ~= 0 or far.Key ~= "a" then
	fail("a parked vehicle dead ahead is not a standing blocker passed on the left")
end

local leader = read({ other("a", 0, -45, 0, -1, 30) }, 30)
if leader.Cap < 30 or leader.Still then
	fail("a leader at a fair speed is not simply followed")
end
local crawler = read({ other("a", 0, -45, 0, -1, 10) }, 30)
if not crawler.Still or crawler.Halted then
	fail("a crawling leader is not worth passing")
end

local lane = read({ other("a", 2 * wide + 2 * tune.Margin + 0.5, -30, 0, -1, 0) }, 30)
if lane.Cap ~= math.huge then
	fail("a vehicle parked in the next lane slows the driver")
end
local squeeze = read({ other("a", 2 * wide + 0.5, -45, 0, -1, 0) }, 30)
local dead = read({ other("a", 0, -45, 0, -1, 0) }, 30)
if not (squeeze.Cap > dead.Cap and squeeze.Cap < math.huge) then
	fail("a tight squeeze past a parked vehicle is not taken slowly")
end

if read({ other("me", 0, -22, 0, -1, 0) }, 30).Cap ~= math.huge then
	fail("the driver yields to itself")
end
local prey = read({ other("prey", 0, -22, 0, -1, 0) }, 30, nil, "prey")
local rammed = read({ other("prey", 0, -(2 * long - 0.5), 0, -1, 0) }, 30, nil, "prey")
local buried = read({ other("prey", 1, -(2 * long - 4), 0, -1, 0) }, 30, nil, "prey")
if prey.Cap ~= math.huge or rammed.Back or not buried.Back then
	fail("the chased vehicle is not rammed freely and backed out of only when inside it")
end

local above = other("a", 0, -22, 0, -1, 0)
above.Y = tune.Level + 1
if read({ above }, 30).Cap ~= math.huge then
	fail("a vehicle on another level slows the driver")
end

local left = read({ other("a", -5, -40, 0, 1, 20) }, 20)
local right = read({ other("a", 5, -40, 0, 1, 20) }, 20)
if not (left.Push > 0 and right.Push < 0) then
	fail(`an oncoming vehicle is not steered away from ({left.Push}, {right.Push})`)
end

local fromRight = read({ other("a", 26, -26, -1, 0, 20) }, 20)
local fromLeft = read({ other("a", -26, -26, 1, 0, 20) }, 20)
if not (fromRight.Cap < 20 and fromLeft.Cap == math.huge) then
	fail(`right of way at a crossing is not one sided ({fromRight.Cap}, {fromLeft.Cap})`)
end

local within = read({ other("a", 1, -12, 0, -1, 0) }, 5)
local behind = read({ other("a", 1, 12, 0, -1, 0) }, 5)
if not within.Back or within.Cap ~= 0 or behind.Back or behind.Cap ~= math.huge then
	fail("only the vehicle behind backs out of an overlap")
end

local tail = read({ other("a", 0, 2 * long + 3, 0, -1, 0) }, 0)
if not tail.Rear or read({ other("a", 0, 2 * long + tune.Gap + 3, 0, -1, 0) }, 0).Rear then
	fail("a vehicle close behind is not reported")
end

local waiting = read({ other("a", 0, -(2 * long + 4), 0, -1, 0) }, 0)
local passing = read({ other("a", 0, -(2 * long + 4), 0, -1, 0) }, 0, -1)
if waiting.Cap ~= 0 or passing.Cap <= 0 or not passing.Seen then
	fail("a pass does not let the driver close up on the blocker it tracks")
end

do
	local state = mind()
	state.Pass, state.AroundX, state.AroundZ, state.AlongX, state.AlongZ = -1, 2, -50, 0, -1
	state.Berth, state.Depth = 8, 18
	local x, z = Yield.Aim(state, tune)
	if math.abs(x - (2 - 8 - tune.Margin)) > 1e-6 or math.abs(z + 68) > 1e-6 then
		fail(`a pass does not aim beside and beyond the blocker ({x}, {z})`)
	end
	if Yield.Shift(state, 0, 0, 0, -1, 6, tune) ~= 2 - 8 - tune.Margin - 6 then
		fail("a pass does not shift the lane clear of the blocker")
	end
	state.AroundX = 30
	if Yield.Shift(state, 0, 0, 0, -1, 6, tune) ~= 0 then
		fail("a pass pulls the driver towards a blocker that is already clear")
	end
end

type Car = Yield.Mind & {
	Key: string,
	X: number,
	Z: number,
	Hx: number,
	Hz: number,
	Speed: number,
	FromX: number,
	FromZ: number,
	DirX: number,
	DirZ: number,
	Cruise: number,
	Driven: boolean,
	Patience: number,
	Wheel: number,
	Read: Yield.Reading,
	View: Yield.View,
}

local function car(
	key: string,
	x: number,
	z: number,
	dx: number,
	dz: number,
	cruise: number,
	driven: boolean
): Car
	local made: any = mind()
	made.Key, made.X, made.Z, made.Hx, made.Hz = key, x, z, dx, dz
	made.Speed, made.FromX, made.FromZ, made.DirX, made.DirZ = if driven then cruise else 0, x, z, dx, dz
	made.Cruise, made.Driven, made.Patience, made.Wheel = cruise, driven, tune.Patience, 0
	made.Read, made.View = Yield.Reading(), Yield.View()
	return made
end

local function apart(kit: Kit, a: Car, b: Car): boolean
	local dx, dz = b.X - a.X, b.Z - a.Z
	for _, axis in { { a.Hx, a.Hz }, { -a.Hz, a.Hx }, { b.Hx, b.Hz }, { -b.Hz, b.Hx } } do
		local ax, az = axis[1], axis[2]
		local reach = math.abs(a.Hx * ax + a.Hz * az) * kit.Long
			+ math.abs(-a.Hz * ax + a.Hx * az) * kit.Wide
			+ math.abs(b.Hx * ax + b.Hz * az) * kit.Long
			+ math.abs(-b.Hz * ax + b.Hx * az) * kit.Wide
		if math.abs(dx * ax + dz * az) > reach then
			return true
		end
	end
	return false
end

local function sense(kit: Kit, cars: { Car }, now: number)
	local list = {}
	for index, each in cars do
		local made = Yield.Other()
		made.Key, made.X, made.Z, made.HeadX, made.HeadZ = each.Key, each.X, each.Z, each.Hx, each.Hz
		made.VelocityX, made.VelocityZ = each.Hx * each.Speed, each.Hz * each.Speed
		made.Long, made.Wide = kit.Long, kit.Wide
		list[index] = made
	end
	for _, each in cars do
		if each.Driven then
			local view = each.View
			view.Key, view.X, view.Z, view.HeadX, view.HeadZ = each.Key, each.X, each.Z, each.Hx, each.Hz
			view.Speed, view.Want, view.Long, view.Wide = each.Speed, each.Cruise, kit.Long, kit.Wide
			view.Gap = if each.Patience <= kit.Tune.Hurry then kit.Tune.Tight else kit.Tune.Gap
			Yield.Passing(each, view, now)
			Yield.Read(each.Read, view, each, list, #list, kit.Tune)
			Yield.Decide(each, each.Read, view, each.Patience, now, kit.Sense, kit.Back, kit.Tune)
		end
	end
end

local function drive(kit: Kit, each: Car, now: number, dt: number)
	local readout = each.Read
	local along = (each.X - each.FromX) * each.DirX + (each.Z - each.FromZ) * each.DirZ + kit.Look
	local shift = Yield.Shift(each, each.FromX, each.FromZ, each.DirX, each.DirZ, 0, kit.Tune)
	local dx = each.FromX + each.DirX * along - each.DirZ * shift - each.X
	local dz = each.FromZ + each.DirZ * along + each.DirX * shift - each.Z
	local angle = math.atan2(dz * each.Hx - dx * each.Hz, dx * each.Hx + dz * each.Hz)
	local steer = math.clamp(math.clamp(angle / math.rad(kit.Turn), -1, 1) + readout.Push, -1, 1)
	local limit = if each.Pass ~= 0
			and readout.Halted
			and readout.Gap < kit.Tune.Room * 2
		then math.min(readout.Cap, kit.Crawl)
		else readout.Cap
	local goal = math.min(each.Cruise, limit)
	if now < each.BackUntil and not readout.Rear then
		goal, steer = -10, each.BackSteer or -steer
	elseif goal < 1 then
		goal = 0
	end
	each.Speed += math.clamp(goal - each.Speed, -kit.Brake * dt, kit.Accel * dt)
	each.Wheel += math.clamp(steer - each.Wheel, -3 * dt, 3 * dt)
	local lock = math.rad(kit.Lock) / (1 + math.abs(each.Speed) / 30)
	local turn = each.Speed * math.tan(each.Wheel * lock) / kit.Base * dt
	local hx, hz = each.Hx, each.Hz
	each.Hx = hx * math.cos(turn) - hz * math.sin(turn)
	each.Hz = hz * math.cos(turn) + hx * math.sin(turn)
	each.X += each.Hx * each.Speed * dt
	each.Z += each.Hz * each.Speed * dt
end

local function run(kit: Kit, name: string, cars: { Car }, seconds: number, done: () -> boolean)
	local dt = 1 / 60
	local now, senseAt = 0, 0
	while now < seconds do
		if now >= senseAt then
			senseAt = now + kit.Sense
			sense(kit, cars, now)
		end
		for _, each in cars do
			if each.Driven then
				drive(kit, each, now, dt)
			end
		end
		for index = 1, #cars do
			for second = index + 1, #cars do
				if not apart(kit, cars[index], cars[second]) then
					fail(`{name}: {cars[index].Key} and {cars[second].Key} touch at {now}s`)
				end
			end
		end
		now += dt
		if done() then
			return
		end
	end
	local where = ""
	for _, each in cars do
		where ..= ` {each.Key}=({math.round(each.X)}, {math.round(each.Z)})`
	end
	fail(`{name}: not through after {seconds}s:{where}`)
end

for _, cruise in { 20, 40, 60 } do
	local parked = car("parked", 0, -120, 0, -1, 0, false)
	local driver = car("driver", 0, 0, 0, -1, cruise, true)
	run(road, `parked in lane at {cruise}`, { parked, driver }, 40, function()
		return driver.Z < -170 and math.abs(driver.X) < 3
	end)
end

do
	local parked = car("parked", 0, -(2 * long + tune.Gap), 0, -1, 0, false)
	local driver = car("driver", 0, 0, 0, -1, 30, true)
	driver.Speed = 0
	run(road, "parked at the bumper", { parked, driver }, 40, function()
		return driver.Z < -80 and math.abs(driver.X) < 3
	end)
end

for _, cruise in { 20, 45 } do
	local north = car("north", 0, 0, 0, -1, cruise, true)
	local south = car("south", 0, -200, 0, 1, cruise, true)
	run(road, `head on at {cruise}`, { north, south }, 60, function()
		return north.Z < -220 and south.Z > 20
	end)
end

for _, offset in { -40, -25, -10, 0, 10, 25, 40 } do
	for _, from in { -1, 1 } do
		local north = car("north", 0, 0, 0, -1, 35, true)
		local cross = car("cross", 100 * from, -100 + offset, -from, 0, 35, true)
		run(road, `crossing from {from} offset {offset}`, { north, cross }, 40, function()
			return north.Z < -160 and cross.X * from < -60
		end)
	end
end

do
	local lead = car("lead", 0, -60, 0, -1, 30, true)
	local chaser = car("chaser", 0, 0, 0, -1, 45, true)
	local third = car("third", 0, 40, 0, -1, 45, true)
	local elapsed = 0
	run(road, "convoy", { lead, chaser, third }, 20, function()
		elapsed += 1 / 60
		return elapsed > 15
	end)
	if not (lead.Z < chaser.Z and chaser.Z < third.Z) then
		fail("a convoy changes order behind a leader at a fair speed")
	end
	if chaser.Z - lead.Z > 2 * long + 40 then
		fail("a faster vehicle does not close up behind its leader")
	end
end

for _, patience in { tune.Patience, tune.Hurry } do
	local slow = car("slow", 0, -70, 0, -1, 14, true)
	local driver = car("driver", 0, 0, 0, -1, 50, true)
	driver.Patience = patience
	run(road, `slow leader with patience {patience}`, { slow, driver }, 40, function()
		return driver.Z < slow.Z - 60 and math.abs(driver.X) < 3
	end)
end

do
	local first = car("first", 0, -90, 0, -1, 0, false)
	local second = car("second", 0, 0, 0, -1, 35, true)
	local third = car("third", 0, 40, 0, -1, 35, true)
	run(road, "two behind a parked vehicle", { first, second, third }, 60, function()
		return second.Z < -140 and third.Z < -140
	end)
end

do
	local north = car("north", 0, 0, 0, -1, 40, true)
	local south = car("south", -2 * road.Lane, -300, 0, 1, 40, true)
	local slowest = math.huge
	run(road, "oncoming in the other lane", { north, south }, 20, function()
		slowest = math.min(slowest, north.Speed, south.Speed)
		return north.Z < -300
	end)
	if slowest < 38 then
		fail(`traffic in the other lane slows the driver to {slowest}`)
	end
end

for _, angle in { 30, 60, 90, 135 } do
	local turn = math.rad(angle)
	local parked = car("parked", 1, -120, math.sin(turn), -math.cos(turn), 0, false)
	local driver = car("driver", 0, 0, 0, -1, 35, true)
	run(road, `parked askew by {angle}`, { parked, driver }, 60, function()
		return driver.Z < -180 and math.abs(driver.X) < 3
	end)
end

do
	local first = car("first", 0, -100, 0, -1, 0, false)
	local second = car("second", 0.5, -140, 0, -1, 0, false)
	local driver = car("driver", 0, 0, 0, -1, 40, true)
	run(road, "two parked in a row", { first, second, driver }, 60, function()
		return driver.Z < -200 and math.abs(driver.X) < 3
	end)
end

for _, cruise in { 40, 80 } do
	local moored = car("moored", 0, -260, 1, 0, 0, false)
	local boat = car("boat", 0, 0, 0, -1, cruise, true)
	run(sea, `boat round a moored boat at {cruise}`, { moored, boat }, 60, function()
		return boat.Z < -330
	end)
end

do
	local north = car("north", 0, 0, 0, -1, 70, true)
	local south = car("south", 0, -500, 0, 1, 70, true)
	run(sea, "boats head on", { north, south }, 80, function()
		return north.Z < -540 and south.Z > 40
	end)
end

do
	local lead = car("lead", 0, -120, 0, -1, 40, true)
	local chaser = car("chaser", 0, 0, 0, -1, 80, true)
	local elapsed = 0
	run(sea, "boats in line", { lead, chaser }, 30, function()
		elapsed += 1 / 60
		return elapsed > 25
	end)
end
