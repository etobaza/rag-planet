--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Cruising = require(ReplicatedStorage.Utils.Cruising)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Gear = require(script.Parent.Gear)
local Motor = require(script.Parent.Motor)
local Squad = require(script.Parent.Squad)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Unit = Types.Unit
type Car = Types.Car
type Scene = {
	Name: string,
	Player: Player,
	At: Vector3,
	Until: number,
	Since: number,
	Stage: number,
	Done: boolean,
	Cars: { Car },
	Dropped: ((unit: Unit, car: Car) -> ())?,
	Arrived: ((car: Car) -> ())?,
	Fallen: ((unit: Unit, by: Player?) -> ())?,
	Step: ((now: number) -> ())?,
}
type Loot = { Model: Model, At: Vector3, Until: number }

local Scenes = {}
local spec = Config.Scenes
local flat = Vector3.new(1, 0, 1)
local active: Scene? = nil
local nextAt = 0
local turn = 0
local loot: { Loot } = {}
local index: { [string]: number } = {}
for position, name in spec.Order do
	index[name] = position
end
index.Bounty = #spec.Order + 1

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function eligible(context: Context, player: Player): Vector3?
	local root = rootOf(player)
	local wanted = context.Wanted[player]
	if
		not root
		or player:GetAttribute("Walking") ~= true
		or (wanted and wanted.Heat.Stars > 0)
		or Cruising(player, root)
		or Site.Inside(root.Position, 40)
		or math.abs(root.Position.Y - Motor.Road) > 25
	then
		return nil
	end
	local progress = context.Services.ProgressService
	if progress and progress:Setting(player, "Wanted") == false then
		return nil
	end
	return root.Position
end

Scenes.Eligible = eligible

local function room(context: Context, seats: number): boolean
	local _, waiting = Motor.Count(context, nil)
	return Squad.Count(context, nil) + waiting + seats <= Config.UnitLimit
		and #context.Cars + 2 <= Config.CarLimit
end

local function scene(name: string, player: Player, at: Vector3, now: number, seconds: number): Scene
	return {
		Name = name,
		Player = player,
		At = at,
		Until = now + seconds,
		Since = now,
		Stage = 0,
		Done = false,
		Cars = {},
		Dropped = nil,
		Arrived = nil,
		Fallen = nil,
		Step = nil,
	}
end

local function send(context: Context, entry: Scene, name: string, target: Vector3, from: Vector3?): Car?
	local car = Motor.Send(context, name, target, nil, entry, from)
	if car then
		table.insert(entry.Cars, car)
	end
	return car
end

local function victim(context: Context, at: Vector3): Model?
	local best: Model?, gap = nil, spec.Far
	for _, model in context.Services.NpcService:Each() do
		local mode = model:GetAttribute("Mode")
		if
			context.Units[model]
			or model:GetAttribute("Alive") == false
			or mode == "Down"
			or mode == "Held"
		then
			continue
		end
		local position = model:GetPivot().Position
		local distance = ((position - at) * flat).Magnitude
		if distance > 22 and distance < gap and not Site.Inside(position, 10) then
			best, gap = model, distance
		end
	end
	return best
end

local function flee(context: Context, unit: Unit, from: Vector3, now: number)
	local position = Squad.Position(unit)
	local away = if position then (position - from) * flat else Vector3.xAxis
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	local order = unit.Order
	unit.Victim, order.Prey = nil, nil
	order.Point = (position or from) + away * 140
	unit.Leave = now + 12
	context.Services.NpcService:Say(unit.Model, "ThugFlee", true)
end

local starts: { [string]: (context: Context, player: Player, at: Vector3, now: number) -> Scene? } = {}

function starts.Mugging(context: Context, player: Player, at: Vector3, now: number): Scene?
	local mark = victim(context, at)
	if not mark or not room(context, 1) then
		return nil
	end
	local where = mark:GetPivot().Position
	local side = (where - at) * flat
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	local spot = Vector3.new(where.X, where.Y - 2.8, where.Z) + side * 12
	if not context.Services.CityFolkService:Floored(spot) then
		return nil
	end
	local thug = Squad.Spawn(context, spot, "Thug", nil, nil, nil)
	if not thug then
		return nil
	end
	local entry = scene("Mugging", player, where, now, 28)
	thug.Scene, thug.Victim = entry, mark
	context.Services.NpcService:Say(mark, "Mugged", true)
	entry.Fallen = function()
		entry.Done = true
	end
	entry.Step = function(clock: number)
		local mode = mark:GetAttribute("Mode")
		local over = not mark.Parent or mode == "Down" or mode == "Dead" or clock >= entry.Until - 1
		if over and thug.Dead == nil and thug.Leave == nil then
			flee(context, thug, where, clock)
			entry.Done = true
		end
	end
	return entry
end

function starts.Shootout(context: Context, player: Player, at: Vector3, now: number): Scene?
	if not room(context, 5) then
		return nil
	end
	local entry = scene("Shootout", player, at, now, 70)
	if not send(context, entry, "Gang", at, nil) then
		return nil
	end
	entry.Step = function(clock: number)
		if entry.Stage == 0 and clock - entry.Since > 4 then
			entry.Stage = 1
			send(context, entry, "Patrol", at, nil)
		end
	end
	return entry
end

function starts.Heist(context: Context, player: Player, at: Vector3, now: number): Scene?
	if not room(context, 5) then
		return nil
	end
	local entry = scene("Heist", player, at, now, 55)
	local getaway = send(context, entry, "Getaway", at, nil)
	if not getaway then
		return nil
	end
	local stopped = 0
	entry.Arrived = function(car: Car)
		if car == getaway then
			stopped = os.clock()
		end
	end
	entry.Dropped = function(unit: Unit, car: Car)
		if car ~= getaway or unit.Kind ~= "Robber" then
			return
		end
		local heading = car.Heading
		local right = Vector3.new(-heading.Z, 0, heading.X)
		unit.Order.Point = car.At + right * 30 + heading * context.Random:NextNumber(-8, 8)
	end
	entry.Fallen = function(unit: Unit)
		local position = Squad.Position(unit)
		if unit.Kind ~= "Robber" or not position or #loot >= 3 then
			return
		end
		local ground = Vector3.new(position.X, Motor.Road + 0.6, position.Z)
		local model = Gear.Prop("LootBag", CFrame.new(ground), context.Folder)
		if model then
			model:SetAttribute("Loot", true)
			table.insert(loot, { Model = model, At = ground, Until = os.clock() + Config.Loot.Seconds })
		end
	end
	entry.Step = function(clock: number)
		if entry.Stage == 0 and stopped > 0 and clock - stopped > 5 then
			entry.Stage = 1
			send(context, entry, "Patrol", getaway.At, nil)
		elseif entry.Stage == 1 and clock - stopped > 16 then
			entry.Stage = 2
			Motor.Leave(context, getaway, clock)
		end
	end
	return entry
end

function starts.Chase(context: Context, player: Player, at: Vector3, now: number): Scene?
	local from = Motor.Origin(context, at, Config.SpawnNear, Config.SpawnFar)
	if not from or not room(context, 0) then
		return nil
	end
	local beyond = at + (at - from) * flat
	local entry = scene("Chase", player, at, now, 40)
	local runner = send(context, entry, "Getaway", beyond, from)
	if not runner then
		return nil
	end
	runner.Leave = true
	entry.Arrived = function(car: Car)
		car.Leave = true
		car.Since = os.clock() - 9
	end
	entry.Step = function(clock: number)
		if entry.Stage == 0 and clock - entry.Since > 2 then
			entry.Stage = 1
			local chaser = send(context, entry, "Patrol", beyond, from)
			if chaser then
				chaser.Leave = true
			end
		end
	end
	return entry
end

function starts.Patrol(context: Context, player: Player, at: Vector3, now: number): Scene?
	if not room(context, 2) then
		return nil
	end
	local entry = scene("Patrol", player, at, now, 75)
	local cruiser = send(context, entry, "Beat", at, nil)
	if not cruiser then
		return nil
	end
	local walkers: { Unit } = {}
	entry.Dropped = function(unit: Unit)
		unit.Order.Stroll = true
		table.insert(walkers, unit)
	end
	entry.Step = function(clock: number)
		if clock - entry.Stage < 9 then
			return
		end
		entry.Stage = clock
		for _, unit in walkers do
			if unit.Dead == nil and unit.Owner == nil then
				unit.Order.Point = cruiser.At
					+ Vector3.new(context.Random:NextNumber(-45, 45), 0, context.Random:NextNumber(-45, 45))
			end
		end
	end
	return entry
end

function starts.Bounty(context: Context, player: Player, at: Vector3, now: number): Scene?
	if not room(context, 3) then
		return nil
	end
	local entry = scene("Bounty", player, at, now, 90)
	if not send(context, entry, "Hunters", at, nil) then
		return nil
	end
	entry.Dropped = function(unit: Unit)
		unit.Grudge, unit.GrudgeUntil = player, os.clock() + 90
	end
	context.Notice(player, Config.Notices.Bounty, 0, 0)
	return entry
end

local function finish(context: Context, entry: Scene, now: number)
	for _, unit in context.Units do
		if unit.Scene == entry then
			unit.Scene = nil
			if unit.Owner == nil and unit.Dead == nil then
				unit.Leave = unit.Leave or now + Config.Recall + 6
				unit.Grudge = nil
			end
		end
	end
	for _, car in entry.Cars do
		car.Scene = nil
		local pursuing: Player? = nil
		for _, model in car.Crew do
			local unit = context.Units[model]
			pursuing = pursuing or (unit and unit.Owner)
		end
		if pursuing then
			car.Owner = pursuing
		else
			Motor.Leave(context, car, now)
		end
	end
end

local function pickups(context: Context, now: number)
	for position = #loot, 1, -1 do
		local bag = loot[position]
		local taker: Player? = nil
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root and (root.Position - bag.At).Magnitude < Config.Loot.Reach then
				taker = player
				break
			end
		end
		if taker then
			context.Notice(taker, Config.Notices.Loot, 0, 0)
			context.Crime(taker, "Loot", bag.At, false)
		end
		if taker or now >= bag.Until then
			bag.Model:Destroy()
			table.remove(loot, position)
		end
	end
end

function Scenes.Start(context: Context, player: Player, name: string, now: number): boolean
	local at = eligible(context, player)
	local start = starts[name]
	if active or not at or not start then
		return false
	end
	local entry = start(context, player, at, now)
	if not entry then
		return false
	end
	active = entry
	context.Notice(player, Config.Notices.Scene, index[name], 0)
	return true
end

function Scenes.Step(context: Context, now: number)
	pickups(context, now)
	local entry = active
	if entry then
		if entry.Step and not entry.Done then
			entry.Step(now)
		end
		if entry.Done or now >= entry.Until or entry.Player.Parent ~= Players then
			finish(context, entry, now)
			active = nil
			nextAt = now + context.Random:NextNumber(spec.Gap[1], spec.Gap[2])
		end
		return
	end
	if nextAt == 0 then
		nextAt = now + spec.First
	end
	for player, wanted in context.Wanted do
		local due = wanted.Kills >= spec.Bounty.Kills and wanted.Heat.Stars == 0 and now >= wanted.BountyAt
		if due and Scenes.Start(context, player, "Bounty", now) then
			wanted.Kills, wanted.BountyAt = 0, now + spec.Bounty.Gap
			return
		end
	end
	if now < nextAt then
		return
	end
	nextAt = now + 10
	local players = Players:GetPlayers()
	if #players == 0 then
		return
	end
	local player = players[context.Random:NextInteger(1, #players)]
	turn = turn % #spec.Order + 1
	Scenes.Start(context, player, spec.Order[turn], now)
end

function Scenes.Clear(_context: Context)
	active = nil
	nextAt = 0
	for _, bag in loot do
		bag.Model:Destroy()
	end
	table.clear(loot)
end

return Scenes
