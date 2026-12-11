--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Heat = require(ReplicatedStorage.Law.Heat)
local Sightline = require(script.Parent.Parent.Parent.Utils.Sightline)
local Gear = require(script.Parent.Gear)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Unit = Types.Unit

local Squad = {}
local flat = Vector3.new(1, 0, 1)

local function rootOf(model: Model): BasePart?
	local part = model:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

function Squad.Position(unit: Unit): Vector3?
	local root = rootOf(unit.Model)
	return if root then root.Position else nil
end

function Squad.Up(unit: Unit): boolean
	local model = unit.Model
	local mode = model:GetAttribute("Mode")
	return unit.Dead == nil
		and model.Parent ~= nil
		and model:GetAttribute("Awake") ~= false
		and mode ~= "Down"
		and mode ~= "Held"
		and mode ~= "Dead"
end

function Squad.Spawn(
	context: Context,
	spot: Vector3,
	kind: string,
	owner: Player?,
	car: Types.Car?,
	scene: any
): Unit?
	local row = Config.Units[kind]
	if not row then
		return nil
	end
	local order = {
		Target = nil,
		Prey = nil,
		Point = nil,
		Last = nil,
		Board = false,
		Blind = false,
		Hold = false,
		Stroll = false,
		Close = nil,
		Seen = -math.huge,
		Arrived = false,
		Host = context.Host,
		Pose = nil,
		Face = nil,
		Cover = false,
		Bank = nil,
	}
	local model = context.Services.NpcService:Enlist(spot, kind, order, function(body: Model)
		Gear.Dress(body, row)
	end)
	if not model then
		return nil
	end
	local unit: Unit = {
		Model = model,
		Order = order,
		Kind = kind,
		Row = row,
		Owner = owner,
		Grudge = nil,
		GrudgeUntil = 0,
		Car = car,
		Scene = scene,
		Dead = nil,
		Spot = nil,
		SpotAt = 0,
		Lost = nil,
		Leave = nil,
		Victim = nil,
		HideAt = 0,
	}
	context.Units[model] = unit
	if car then
		table.insert(car.Crew, model)
	end
	return unit
end

function Squad.Dismiss(context: Context, unit: Unit)
	context.Units[unit.Model] = nil
	local car = unit.Car
	if car then
		local index = table.find(car.Crew, unit.Model)
		if index then
			table.remove(car.Crew, index)
		end
	end
	if unit.Model.Parent then
		context.Services.NpcService:Remove(unit.Model)
	end
end

function Squad.Hidden(at: Vector3, now: number): boolean
	local rule = Config.Retire
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if not root then
			continue
		end
		local gap = (root.Position - at).Magnitude
		if
			gap < rule.Near
			or (gap < rule.Sight and Sightline.Clear(root.Position, at + Vector3.yAxis * 2, now))
		then
			return false
		end
	end
	return true
end

function Squad.Draft(unit: Unit, player: Player)
	local order = unit.Order
	unit.Owner, unit.Leave, unit.Scene, unit.Lost, unit.Victim = player, nil, nil, nil, nil
	order.Prey, order.Hold, order.Close, order.Stroll = nil, false, nil, false
	order.Pose, order.Face, order.Cover, order.Bank = nil, nil, false, nil
end

function Squad.Count(context: Context, owner: Player?): number
	local total = 0
	for _, unit in context.Units do
		if unit.Dead == nil and (owner == nil or unit.Owner == owner) then
			total += 1
		end
	end
	return total
end

local function withdraw(unit: Unit)
	local order = unit.Order
	local at = Squad.Position(unit)
	if order.Board or not at then
		return
	end
	local from = order.Last
	local away = if from then (at - from) * flat else Vector3.zero
	local heading = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	for turn = 0, 5 do
		local angle = (turn % 2 * 2 - 1) * math.ceil(turn / 2) * math.rad(50)
		local point = at + CFrame.Angles(0, angle, 0):VectorToWorldSpace(heading) * 70
		if not Sightline.Inside(point) then
			order.Point, order.Stroll = point, true
			return
		end
	end
end

Squad.Withdraw = withdraw

function Squad.Release(context: Context, player: Player, now: number)
	for _, unit in context.Units do
		if unit.Owner == player then
			local order = unit.Order
			unit.Owner, unit.Lost = nil, nil
			order.Target, order.Blind, order.Hold, order.Close, order.Bank = nil, false, false, nil, nil
			unit.Leave = now + Config.Recall + 6
			if unit.Dead == nil then
				withdraw(unit)
			end
		end
		if unit.Grudge == player then
			unit.Grudge = nil
		end
	end
end

local function pursue(context: Context, unit: Unit, wanted: Types.Wanted, now: number)
	local order = unit.Order
	local searching = wanted.Heat.Search == Heat.Search
	order.Target, order.Prey, order.Blind = wanted.Player, nil, searching
	order.Hold = wanted.Yield
	order.Close = if wanted.Yield and unit.Row.Arrests then Config.Arrest.Reach - 3 else nil
	local last = wanted.Last
	order.Last = last
	if searching and last then
		if now >= unit.SpotAt then
			unit.SpotAt = now + context.Random:NextNumber(6, 10)
			unit.Spot = last
				+ Vector3.new(context.Random:NextNumber(-45, 45), 0, context.Random:NextNumber(-45, 45))
		end
		order.Point = unit.Spot
	else
		order.Point = last
	end
	local position, target = Squad.Position(unit), wanted.At
	local far = position ~= nil
		and target ~= nil
		and ((position - target) * flat).Magnitude > Config.Leash
		and now - order.Seen > 6
		and unit.Model:GetAttribute("Riding") == nil
	if not far then
		unit.Lost = nil
	elseif not unit.Lost then
		unit.Lost = now
	elseif now - unit.Lost > 4 and not order.Board then
		Squad.Dismiss(context, unit)
	end
end

local function retired(unit: Unit, now: number): boolean
	local leave = unit.Leave
	if not leave or unit.Car ~= nil then
		return false
	end
	local order = unit.Order
	local due = now >= leave or (order.Board and order.Arrived)
	if not due or now < unit.HideAt then
		return now >= leave + Config.Retire.Cap
	end
	unit.HideAt = now + Config.Retire.Check
	local at = Squad.Position(unit)
	return now >= leave + Config.Retire.Cap or at == nil or Squad.Hidden(at, now)
end

function Squad.Step(context: Context, now: number)
	for model, unit in context.Units do
		if not model.Parent then
			Squad.Dismiss(context, unit)
			continue
		end
		if unit.Dead then
			if now - unit.Dead > Config.Bodies then
				Squad.Dismiss(context, unit)
			end
			continue
		end
		local order = unit.Order
		local owner = unit.Owner
		local wanted = owner and context.Wanted[owner]
		local grudge = unit.Grudge
		if wanted and wanted.Heat.Stars > 0 and not order.Board then
			pursue(context, unit, wanted, now)
		elseif grudge and now < unit.GrudgeUntil and grudge.Parent == Players then
			order.Target, order.Prey, order.Blind = grudge, nil, false
		else
			unit.Grudge = nil
			order.Target = nil
			if owner and not (wanted and wanted.Heat.Stars > 0) then
				unit.Owner, unit.Lost = nil, nil
				if unit.Scene == nil and unit.Leave == nil then
					unit.Leave = now + Config.Recall + 6
					withdraw(unit)
				end
			end
			if retired(unit, now) then
				Squad.Dismiss(context, unit)
			end
		end
	end
end

function Squad.Feud(context: Context)
	local wanted = context.Wanted
	for _, unit in context.Units do
		local order = unit.Order
		if unit.Dead or order.Board or order.Target ~= nil then
			continue
		end
		local at = Squad.Position(unit)
		if not at then
			continue
		end
		local faction = unit.Row.Faction
		if Config.Lawful[faction] then
			for player, record in wanted do
				local seen = record.At
				if record.Heat.Stars > 0 and seen and (seen - at).Magnitude < Config.Sight then
					Squad.Draft(unit, player)
					break
				end
			end
			if unit.Owner then
				continue
			end
		end
		local hostile = Config.Hostile[faction]
		local best: Model?, gap = nil, Config.Sight
		for _, other in context.Units do
			if other ~= unit and hostile[other.Row.Faction] and Squad.Up(other) then
				local position = Squad.Position(other)
				local distance = if position then (position - at).Magnitude else math.huge
				if distance < gap then
					best, gap = other.Model, distance
				end
			end
		end
		local victim = unit.Victim
		order.Prey = best or (if victim and victim.Parent then victim else nil)
	end
end

return Squad
