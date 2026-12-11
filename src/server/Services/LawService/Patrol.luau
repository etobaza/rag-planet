--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Planet = require(ReplicatedStorage.Config.Planet)
local Roads = require(ReplicatedStorage.World.Roads)
local Triage = require(ReplicatedStorage.Law.Triage)
local Motor = require(script.Parent.Motor)
local Scenes = require(script.Parent.Scenes)
local Squad = require(script.Parent.Squad)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Car = Types.Car
type Unit = Types.Unit
type Beat = {
	Kind: string,
	Player: Player,
	Car: Car?,
	Units: { Unit },
	Since: number,
	Until: number,
	Points: { number }?,
	Leg: number,
	Spawn: Vector3?,
	Done: boolean,
	Dropped: ((unit: Unit, car: Car) -> ())?,
	Arrived: ((car: Car) -> ())?,
}

local Patrol = {}
local spec = Config.Patrol
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell)
local scale = Planet.SurfaceScale
local flat = Vector3.new(1, 0, 1)
local beats: { Beat } = {}
local turn, rolls = 0, 0
local nextAt = 0

local function room(context: Context, seats: number): boolean
	local _, waiting = Motor.Count(context, nil)
	local used = 0
	for _, beat in beats do
		used += #beat.Units + (if beat.Car then #beat.Car.Seats + #beat.Car.Riders else 0)
	end
	return used + seats <= spec.Units
		and Squad.Count(context, nil) + waiting + seats <= Config.UnitLimit - Config.Trouble.Reserve
		and #context.Cars + 1 <= Config.CarLimit - 2
end

local function beat(context: Context, kind: string, player: Player, now: number): Beat
	return {
		Kind = kind,
		Player = player,
		Car = nil,
		Units = {},
		Since = now,
		Until = now + context.Random:NextNumber(spec.Stay[1], spec.Stay[2]),
		Points = nil,
		Leg = 1,
		Spawn = nil,
		Done = false,
		Dropped = nil,
		Arrived = nil,
	}
end

local function cruise(context: Context, entry: Beat, at: Vector3): boolean
	local from = Motor.Origin(context, at, Config.SpawnNear, Config.SpawnFar)
	if not from then
		return false
	end
	local car = Motor.Cruise(context, "Patrol", from, at + (at - from) * flat, entry)
	if not car then
		return false
	end
	Motor.Mark(car, "Patrol", false, false)
	entry.Car = car
	entry.Until = entry.Since + 90
	return true
end

local function stop(context: Context, entry: Beat, at: Vector3): boolean
	local street = Triage.Street(map, at.X, at.Z, scale)
	if not street then
		return false
	end
	local ahead = if street.Share < 0.5 then 1 else -1
	local lane = Vector3.new(street.AlongX, 0, street.AlongZ) * ahead * street.Length * 0.35
	local car = Motor.Send(context, "Beat", Vector3.new(street.X, Motor.Road, street.Z) + lane, nil, entry)
	if not car then
		return false
	end
	Motor.Mark(car, "Patrol", false, false)
	entry.Car = car
	entry.Dropped = function(unit: Unit)
		unit.Order.Stroll = true
		table.insert(entry.Units, unit)
	end
	entry.Arrived = function()
		entry.Until = math.max(entry.Until, os.clock() + spec.Stay[1])
	end
	return true
end

local function walk(context: Context, entry: Beat, at: Vector3): boolean
	local street = Triage.Street(map, at.X, at.Z, scale)
	if not street then
		return false
	end
	local first = if context.Random:NextNumber() < 0.5 then 1 else -1
	for _, toward in { first, -first } do
		local points = Triage.Beat(street, toward)
		if not points then
			return false
		end
		local spot = Vector3.new(points[1], Planet.RenderHeight, points[2])
		if Squad.Hidden(spot, os.clock()) then
			entry.Points, entry.Spawn = points, spot
			entry.Until = entry.Since + 150
			context.Services.CityFolkService:Pocket(spot, 60)
			return true
		end
	end
	return false
end

local starts: { [string]: (context: Context, entry: Beat, at: Vector3) -> boolean } = {
	Cruise = cruise,
	Stop = stop,
	Beat = walk,
}

local function muster(context: Context, entry: Beat)
	local spot = entry.Spawn
	local folk = context.Services.CityFolkService
	if not spot or not folk:Floored(spot) then
		return
	end
	entry.Spawn = nil
	if not Squad.Hidden(spot, os.clock()) then
		entry.Done = true
		return
	end
	local ground = folk:Ground(spot) or spot
	for index = 1, 2 do
		local unit = Squad.Spawn(context, ground + Vector3.new(index * 1.5, 0, 0), "Beat", nil, nil, entry)
		if unit then
			unit.Order.Stroll = true
			table.insert(entry.Units, unit)
		end
	end
	if #entry.Units == 0 then
		entry.Done = true
	end
end

local function stroll(entry: Beat, now: number)
	local points = entry.Points
	if not points or #entry.Units == 0 then
		return
	end
	local index = entry.Leg * 2 - 1
	local x, z = points[index], points[index + 1]
	if not x or not z then
		entry.Done = true
		return
	end
	local nextX, nextZ = points[index + 2] or x, points[index + 3] or z
	local away = Vector3.new(nextX - x, 0, nextZ - z)
	local side = if away.Magnitude > 0.1
		then Vector3.new(-away.Z, 0, away.X).Unit * spec.Beat.Side
		else Vector3.zero
	local reached = false
	for slot, unit in entry.Units do
		local at = Squad.Position(unit)
		local point = Vector3.new(x, if at then at.Y else Motor.Road, z) + side * (slot * 2 - 3)
		unit.Order.Point, unit.Order.Stroll = point, true
		reached = reached or (at ~= nil and ((at - point) * flat).Magnitude < spec.Beat.Next)
	end
	if reached then
		entry.Leg += 1
		entry.Until = math.max(entry.Until, now + 30)
	end
end

local function finish(context: Context, entry: Beat, now: number)
	entry.Done = true
	for _, unit in entry.Units do
		if unit.Scene == entry then
			unit.Scene = nil
			if unit.Owner == nil and unit.Dead == nil and unit.Car == nil then
				unit.Leave = unit.Leave or now
				if entry.Kind ~= "Beat" then
					Squad.Withdraw(unit)
				end
			end
		end
	end
	local car = entry.Car
	if car and car.Scene == entry then
		car.Scene = nil
		Motor.Leave(context, car, now)
	end
end

local function drafted(context: Context, entry: Beat, now: number): boolean
	for index = #entry.Units, 1, -1 do
		local unit = entry.Units[index]
		if unit.Dead ~= nil or unit.Owner ~= nil or not context.Units[unit.Model] then
			table.remove(entry.Units, index)
		end
	end
	local car = entry.Car
	if not car or car.Scene ~= entry or not table.find(context.Cars, car) then
		entry.Car = nil
		return entry.Kind ~= "Beat" and #entry.Units == 0
	end
	for _, list in { car.Crew, car.Riders } do
		for _, model in list do
			local unit = context.Units[model]
			local owner = unit and unit.Owner
			if owner then
				Motor.Draft(context, car, owner, now)
				entry.Car = nil
				return #entry.Units == 0
			end
		end
	end
	return false
end

local function eligible(context: Context): (Player?, Vector3?)
	local players = Players:GetPlayers()
	for _ = 1, #players do
		turn = turn % #players + 1
		local player = players[turn]
		local at = Scenes.Eligible(context, player)
		if at and Motor.Holdable(at) then
			return player, at
		end
	end
	return nil, nil
end

local function schedule(context: Context, now: number)
	if nextAt == 0 then
		nextAt = now + spec.First
	end
	if now < nextAt then
		return
	end
	rolls += 1
	local kind, gap = Triage.Patrol(spec.Seed, rolls)
	nextAt = now + gap
	local player, at = eligible(context)
	if not player or not at or #beats >= spec.Limit or not room(context, 2) then
		return
	end
	local entry = beat(context, kind, player, now)
	if starts[kind](context, entry, at) then
		table.insert(beats, entry)
	end
end

function Patrol.Step(context: Context, now: number)
	for index = #beats, 1, -1 do
		local entry = beats[index]
		if entry.Spawn then
			muster(context, entry)
		end
		stroll(entry, now)
		if drafted(context, entry, now) then
			entry.Done = true
		end
		if entry.Done or now >= entry.Until or entry.Player.Parent ~= Players then
			finish(context, entry, now)
			table.remove(beats, index)
		end
	end
	schedule(context, now)
end

function Patrol.Start(context: Context, player: Player, kind: string, now: number): boolean
	local start = starts[kind]
	local at = Scenes.Eligible(context, player)
	if not start or not at or #beats >= spec.Limit or not room(context, 2) then
		return false
	end
	local entry = beat(context, kind, player, now)
	if not start(context, entry, at) then
		return false
	end
	table.insert(beats, entry)
	return true
end

function Patrol.Divert(record: any, at: Vector3, now: number): { Unit }
	for index, entry in beats do
		local lead = entry.Units[1]
		local position = lead and Squad.Position(lead)
		if
			entry.Kind == "Beat"
			and position
			and ((position - at) * flat).Magnitude < Config.Trouble.Divert
		then
			table.remove(beats, index)
			for _, unit in entry.Units do
				unit.Scene, unit.Order.Stroll, unit.Order.Point = record, false, at
			end
			entry.Done = true
			entry.Until = now
			return entry.Units
		end
	end
	return {}
end

function Patrol.Draft(context: Context, player: Player, at: Vector3, now: number): boolean
	local best: Beat?, gap = nil, Config.Trouble.Divert * 2
	for _, entry in beats do
		local car = entry.Car
		local distance = if car then ((car.At - at) * flat).Magnitude else math.huge
		if car and distance < gap and not car.Leave then
			best, gap = entry, distance
		end
	end
	local car = best and best.Car
	if not best or not car then
		return false
	end
	best.Car = nil
	Motor.Draft(context, car, player, now)
	return true
end

function Patrol.Count(): number
	return #beats
end

function Patrol.Clear()
	table.clear(beats)
	nextAt = 0
end

return Patrol
