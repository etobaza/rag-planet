--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Planet = require(ReplicatedStorage.Config.Planet)
local Roads = require(ReplicatedStorage.World.Roads)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Triage = require(ReplicatedStorage.Law.Triage)
local Water = require(ReplicatedStorage.World.Water)
local Air = require(script.Parent.Air)
local Marine = require(script.Parent.Marine)
local Motor = require(script.Parent.Motor)
local Patrol = require(script.Parent.Patrol)
local Squad = require(script.Parent.Squad)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Car = Types.Car
type Unit = Types.Unit
type Suspect = {
	Model: Model,
	Stage: string,
	Since: number,
	Refused: number,
	Officer: Unit?,
	Car: Car?,
}
type Record = {
	Id: number,
	Kind: string,
	At: Vector3,
	Severity: number,
	Since: number,
	Until: number,
	Stage: string,
	Suspects: { Suspect },
	Targets: { Model },
	Cars: { Car },
	Units: { Unit },
	Guards: { [Unit]: Triage.Post },
	Posts: { Triage.Post },
	Sent: number,
	SendAt: number,
	SceneAt: number,
	PoseAt: number,
	Settled: boolean,
	Chopper: Types.Chopper?,
	Dropped: ((unit: Unit, car: Car) -> ())?,
	Arrived: ((car: Car) -> ())?,
	Fallen: ((unit: Unit, by: Player?) -> ())?,
}

local Trouble = {}
local spec = Config.Trouble
local kinds = spec.Kinds
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell)
local scale = Planet.SurfaceScale
local flat = Vector3.new(1, 0, 1)
local records: { Record } = {}
local culprits: { [Model]: Suspect } = {}
local finished: { [string]: boolean } = { Aboard = true, Gone = true }
local loose: { [string]: boolean } = { Free = true, Challenged = true, Hostile = true, Downed = true }
local nextId = 0
local scanAt = 0

local function room(context: Context, seats: number): boolean
	local _, waiting = Motor.Count(context, nil)
	return Squad.Count(context, nil) + waiting + seats <= Config.UnitLimit - spec.Reserve
		and #context.Cars + 1 <= Config.CarLimit - 2
end

local function guard(record: Record, unit: Unit)
	local order = unit.Order
	local count = 0
	for _ in record.Guards do
		count += 1
	end
	local post = record.Posts[count + 1]
	if not post then
		order.Point = record.At
		return
	end
	record.Guards[unit] = post
	order.Point = Vector3.new(post.X, record.At.Y, post.Z)
	order.Face = Vector3.new(post.FaceX, 0, post.FaceZ)
end

local function enlist(record: Record, unit: Unit)
	if table.find(record.Units, unit) then
		return
	end
	table.insert(record.Units, unit)
	unit.Scene = record
	local order = unit.Order
	order.Stroll, order.Hold = false, true
	if kinds[record.Kind].Guard then
		guard(record, unit)
	else
		order.Point = record.At
	end
end

local function suspect(context: Context, record: Record, model: Model, now: number)
	if context.Units[model] or not model.Parent then
		return
	end
	local known = culprits[model]
	if known then
		if known.Stage == "Challenged" and model:GetAttribute("Weapon") ~= nil then
			known.Stage, known.Since = "Hostile", now
		elseif known.Stage == "Challenged" then
			known.Refused += 1
		end
		return
	end
	if #record.Suspects >= 4 then
		return
	end
	local entry: Suspect =
		{ Model = model, Stage = "Free", Since = now, Refused = 0, Officer = nil, Car = nil }
	table.insert(record.Suspects, entry)
	culprits[model] = entry
end

local function create(at: Vector3, kind: string, severity: number, now: number): Record
	nextId += 1
	local street = Triage.Street(map, at.X, at.Z, scale)
	local record: Record = {
		Id = nextId,
		Kind = kind,
		At = at,
		Severity = severity,
		Since = now,
		Until = now + kinds[kind].Hold,
		Stage = "Called",
		Suspects = {},
		Targets = {},
		Cars = {},
		Units = {},
		Guards = {},
		Posts = if street then Triage.Posts(street, 4) else {},
		Sent = 0,
		SendAt = now + 1.5,
		SceneAt = 0,
		PoseAt = 0,
		Settled = false,
		Chopper = nil,
		Dropped = nil,
		Arrived = nil,
		Fallen = nil,
	}
	record.Dropped = function(unit: Unit)
		enlist(record, unit)
	end
	record.Arrived = function()
		if record.Stage == "Called" or record.Stage == "Coming" then
			record.Stage, record.SceneAt = "Scene", os.clock()
		end
	end
	record.Fallen = function(unit: Unit)
		for _, entry in record.Suspects do
			if entry.Officer == unit then
				entry.Officer = nil
			end
		end
	end
	return record
end

function Trouble.Report(
	context: Context,
	kind: string,
	at: Vector3,
	culprit: Model?,
	severity: number?,
	now: number
): number?
	if not kinds[kind] or Site.Inside(at, 0) then
		return nil
	end
	local add = math.clamp(math.floor(severity or 1), 1, spec.Cap)
	local open = 0
	for _, record in records do
		if record.Stage == "Clearing" then
			continue
		end
		open += 1
		if ((record.At - at) * flat).Magnitude < spec.Merge then
			record.Kind = Triage.Merge(record.Kind, kind)
			record.Severity = Triage.Join(record.Severity, add)
			record.Until = math.max(record.Until, now + kinds[record.Kind].Hold)
			if culprit and kind ~= "Outbreak" then
				suspect(context, record, culprit, now)
			end
			return record.Id
		end
	end
	if open >= spec.Limit or not Motor.Holdable(at) then
		return nil
	end
	local record = create(at, kind, add, now)
	table.insert(records, record)
	if culprit and kind ~= "Outbreak" then
		suspect(context, record, culprit, now)
	end
	return record.Id
end

local function stand(record: Record, unit: Unit?)
	if not unit then
		return
	end
	local order = unit.Order
	unit.Victim = nil
	order.Prey, order.Hold, order.Close, order.Cover = nil, true, nil, false
	if unit.Scene == record and not order.Face then
		order.Point = record.At
	end
end

local function pick(record: Record, at: Vector3): Unit?
	local best: Unit?, gap = nil, math.huge
	for _, unit in record.Units do
		if not Squad.Up(unit) or unit.Owner ~= nil or unit.Order.Face then
			continue
		end
		local taken = false
		for _, entry in record.Suspects do
			taken = taken or (entry.Officer == unit and not finished[entry.Stage])
		end
		local position = Squad.Position(unit)
		local distance = if position then (position - at).Magnitude else math.huge
		if not taken and distance < gap then
			best, gap = unit, distance
		end
	end
	return best
end

local function yield(context: Context, entry: Suspect, now: number): boolean
	local npcs = context.Services.NpcService
	local model = entry.Model
	if not npcs:Hold(model, "HandsUp") then
		return false
	end
	if npcs.Engage then
		npcs:Engage(model, nil)
	end
	if npcs.Armed and npcs.Drop and npcs:Armed(model) then
		npcs:Drop(model)
	end
	model:SetAttribute("Task", "Arrest")
	npcs:Say(model, "Surrender", true)
	entry.Stage, entry.Since = "Yield", now
	return true
end

local function cuff(context: Context, entry: Suspect, officer: Unit, now: number)
	local npcs = context.Services.NpcService
	local model = entry.Model
	npcs:Hold(model, nil)
	model:SetAttribute("Task", nil)
	model:SetAttribute("Cuffed", "Back")
	npcs:Say(officer.Model, "CopCuff", true)
	entry.Stage, entry.Since = "Cuffed", now
end

local function vehicle(record: Record, at: Vector3): Car?
	local best: Car?, gap = nil, math.huge
	for _, car in record.Cars do
		local distance = ((car.At - at) * flat).Magnitude
		if
			car.State == "Stop"
			and not car.Boat
			and not car.Leave
			and #car.Cargo < spec.Seats
			and distance < gap
		then
			best, gap = car, distance
		end
	end
	return best
end

local function escort(context: Context, record: Record, entry: Suspect, now: number)
	local car = vehicle(record, entry.Model:GetPivot().Position)
	if not car then
		return
	end
	local heading = car.Heading
	local door = car.At + Vector3.new(-heading.Z, 0, heading.X) * (car.Size.X / 2 + 3) + Vector3.yAxis * 0.3
	entry.Stage, entry.Since, entry.Car = "Escort", now, car
	context.Services.NpcService:Errand(entry.Model, door, function(ok: boolean)
		if entry.Stage ~= "Escort" then
			return
		end
		if ok and table.find(context.Cars, car) and Motor.Stow(context, car, entry.Model) then
			entry.Stage = "Aboard"
			stand(record, entry.Officer)
		else
			entry.Stage, entry.Since, entry.Car = "Cuffed", os.clock(), nil
		end
	end, 5)
end

local function engage(record: Record, model: Model)
	for _, unit in record.Units do
		if Squad.Up(unit) and unit.Owner == nil and not unit.Order.Face then
			unit.Victim = model
			unit.Order.Prey, unit.Order.Hold, unit.Order.Close = model, false, nil
		end
	end
end

local function challenge(context: Context, record: Record, entry: Suspect, officer: Unit, now: number)
	local order = officer.Order
	if now - entry.Since < spec.Think then
		return
	end
	local armed = entry.Model:GetAttribute("Weapon") ~= nil
	if Triage.Surrender(record.Kind, armed, entry.Refused, context.Random:NextNumber()) then
		if yield(context, entry, now) then
			return
		end
	end
	entry.Refused += 1
	entry.Since = now
	context.Services.NpcService:Say(officer.Model, "CopHalt", true)
	order.Hold = not (officer.Row.Stuns and not armed and entry.Refused >= 2)
end

local function approach(
	context: Context,
	record: Record,
	entry: Suspect,
	officer: Unit,
	gap: number,
	now: number
)
	local stage = entry.Stage
	local order = officer.Order
	officer.Victim, order.Prey = entry.Model, entry.Model
	order.Cover = (stage == "Free" or stage == "Challenged") and entry.Model:GetAttribute("Weapon") ~= nil
	if stage == "Free" then
		order.Hold, order.Close = true, spec.Challenge * 0.5
		if gap < spec.Challenge then
			context.Services.NpcService:Say(officer.Model, "CopHalt", true)
			entry.Stage, entry.Since = "Challenged", now
		end
	elseif stage == "Challenged" then
		order.Close = spec.Challenge * 0.5
		challenge(context, record, entry, officer, now)
	elseif stage == "Hostile" then
		engage(record, entry.Model)
	elseif stage == "Yield" or stage == "Downed" then
		order.Hold, order.Close = true, spec.Close
		if gap < spec.Close + 3 then
			cuff(context, entry, officer, now)
		end
	elseif stage == "Cuffed" then
		order.Hold, order.Close = true, spec.Close + 1
		if now - entry.Since >= spec.Cuff then
			escort(context, record, entry, now)
		end
	elseif stage == "Escort" and now - entry.Since > 30 then
		entry.Stage, entry.Since, entry.Car = "Cuffed", now, nil
	end
end

local function handle(context: Context, record: Record, entry: Suspect, now: number)
	local model = entry.Model
	local body = context.Services.NpcService:Body(model)
	if not model.Parent or not body or not body.Alive then
		entry.Stage = "Gone"
		stand(record, entry.Officer)
		return
	end
	local at = model:GetPivot().Position
	if loose[entry.Stage] and ((at - record.At) * flat).Magnitude > spec.Escape then
		entry.Stage = "Gone"
		stand(record, entry.Officer)
		return
	end
	local mode = model:GetAttribute("Mode")
	if (mode == "Down" or mode == "Held") and (entry.Stage == "Challenged" or entry.Stage == "Hostile") then
		entry.Stage, entry.Since = "Downed", now
	end
	local officer = entry.Officer
	if officer and (not Squad.Up(officer) or officer.Owner ~= nil or officer.Scene ~= record) then
		officer = nil
	end
	officer = officer or pick(record, at)
	entry.Officer = officer
	local position = officer and Squad.Position(officer)
	if officer and position then
		approach(context, record, entry, officer, (position - at).Magnitude, now)
	end
end

local function hunt(record: Record)
	if #record.Targets == 0 then
		return
	end
	for _, unit in record.Units do
		local victim = unit.Victim
		local busy = victim ~= nil and (culprits[victim] ~= nil or table.find(record.Targets, victim) ~= nil)
		if unit.Order.Face or not Squad.Up(unit) or busy then
			continue
		end
		local at = Squad.Position(unit)
		local best: Model?, gap = nil, math.huge
		for _, model in record.Targets do
			local distance = if at then (model:GetPivot().Position - at).Magnitude else 0
			if distance < gap then
				best, gap = model, distance
			end
		end
		unit.Victim = best
		unit.Order.Prey, unit.Order.Hold, unit.Order.Close = best, false, nil
	end
end

local function poses(context: Context, record: Record, now: number)
	if now < record.PoseAt or next(record.Guards) == nil then
		return
	end
	local wave = spec.Posts.Wave
	record.PoseAt = now + context.Random:NextNumber(wave[1], wave[2])
	for unit, post in record.Guards do
		local order = unit.Order
		if order.Face and Squad.Up(unit) then
			order.Pose = if order.Pose then nil elseif post.Role == "Traffic" then "Point" else "Wave"
			if order.Pose == "Wave" then
				context.Services.NpcService:Say(unit.Model, "CopScene")
			end
		end
	end
end

local function send(context: Context, record: Record, now: number)
	local fleet = Triage.Fleet(record.Kind, record.Severity)
	if now < record.SendAt or record.Sent >= #fleet then
		return
	end
	local row = kinds[record.Kind]
	record.SendAt = now + 4
	if Water.Over(record.At, 0) then
		local name = Config.Marine.Visit
		local boat = if record.Sent == 0 and room(context, #Config.Marine.Fleet[name].Crew)
			then Marine.Visit(context, name, record)
			else nil
		if boat then
			Motor.Mark(boat, "Trouble", true, row.Siren)
			table.insert(record.Cars, boat)
			record.Sent, record.Stage = #fleet, "Coming"
		end
		return
	end
	if record.Sent == 0 and row.Foot then
		local units = Patrol.Divert(record, record.At, now)
		if #units > 0 then
			for _, unit in units do
				enlist(record, unit)
			end
			record.Sent, record.Stage = 1, "Coming"
			return
		end
	end
	local name = fleet[record.Sent + 1]
	if not room(context, #Config.Fleet[name].Crew) then
		return
	end
	local car = Motor.Send(context, name, record.At, nil, record, nil)
	if not car then
		return
	end
	Motor.Mark(car, "Trouble", true, row.Siren)
	table.insert(record.Cars, car)
	record.Sent += 1
	if record.Stage == "Called" then
		record.Stage = "Coming"
	end
end

local function prune(context: Context, record: Record, now: number)
	for index = #record.Units, 1, -1 do
		local unit = record.Units[index]
		if unit.Dead ~= nil or unit.Scene ~= record or not context.Units[unit.Model] then
			table.remove(record.Units, index)
			record.Guards[unit] = nil
		elseif record.Stage == "Coming" then
			local at = Squad.Position(unit)
			if at and ((at - record.At) * flat).Magnitude < 30 then
				record.Stage, record.SceneAt = "Scene", now
			end
		end
	end
	for index = #record.Cars, 1, -1 do
		local car = record.Cars[index]
		local owner: Player? = nil
		for _, list in { car.Crew, car.Riders } do
			for _, model in list do
				local unit = context.Units[model]
				owner = owner or (unit and unit.Owner)
			end
		end
		if owner and car.Scene == record then
			Motor.Draft(context, car, owner, now)
		end
		if car.Scene ~= record or not table.find(context.Cars, car) then
			table.remove(record.Cars, index)
		end
	end
end

local function calmed(record: Record): boolean
	if #record.Targets > 0 then
		return false
	end
	for _, entry in record.Suspects do
		if not finished[entry.Stage] then
			return false
		end
	end
	return true
end

local function release(context: Context, entry: Suspect)
	culprits[entry.Model] = nil
	local model = entry.Model
	if finished[entry.Stage] or not model.Parent then
		return
	end
	if entry.Stage == "Yield" then
		context.Services.NpcService:Hold(model, nil)
	end
	model:SetAttribute("Task", nil)
	model:SetAttribute("Cuffed", nil)
	entry.Stage = "Gone"
end

local function clear(context: Context, record: Record, now: number)
	record.Stage, record.Until = "Clearing", now + spec.Linger
	for _, entry in record.Suspects do
		release(context, entry)
	end
	local speaker: Model? = nil
	for _, unit in context.Units do
		if unit.Scene ~= record then
			continue
		end
		local order = unit.Order
		unit.Scene, unit.Victim = nil, nil
		order.Pose, order.Face, order.Hold, order.Close, order.Prey = nil, nil, false, nil, nil
		order.Cover = false
		if unit.Owner == nil and unit.Dead == nil then
			speaker = speaker or unit.Model
			unit.Leave = unit.Leave or now + Config.Recall + 6
			if not unit.Car then
				Squad.Withdraw(unit)
			end
		end
	end
	if speaker then
		context.Services.NpcService:Say(speaker, "CopClear", true)
	end
	for _, car in record.Cars do
		if car.Scene == record then
			car.Scene = nil
			Motor.Leave(context, car, now)
		end
	end
	table.clear(record.Cars)
	local chopper = record.Chopper
	if chopper and chopper.Owner == nil then
		Air.Leave(chopper)
	end
end

local function over(record: Record, now: number): boolean
	local row = kinds[record.Kind]
	if record.Settled or now >= record.Until then
		return true
	elseif record.Stage == "Called" then
		return now - record.Since > spec.Expire
	end
	return not row.Guard and record.Stage == "Scene" and now - record.SceneAt > spec.Linger and calmed(record)
end

local function scan(context: Context, now: number)
	scanAt = now + spec.Scan
	for _, record in records do
		table.clear(record.Targets)
	end
	for _, model in context.Services.NpcService:Each() do
		local mode = model:GetAttribute("Mode")
		if
			model:GetAttribute("Zombie") ~= true
			or context.Units[model]
			or mode == "Dead"
			or mode == "Down"
		then
			continue
		end
		local at = model:GetPivot().Position
		local home: Record? = nil
		for _, record in records do
			if record.Stage ~= "Clearing" and ((record.At - at) * flat).Magnitude < spec.Merge * 1.5 then
				home = record
				break
			end
		end
		if not home then
			local id = Trouble.Report(context, "Outbreak", at, nil, 1, now)
			for _, record in records do
				home = if record.Id == id then record else home
			end
		end
		if home then
			table.insert(home.Targets, model)
			home.Severity = math.max(home.Severity, math.min(#home.Targets, spec.Cap))
		end
	end
end

local function tick(context: Context, record: Record, now: number)
	prune(context, record, now)
	send(context, record, now)
	if not record.Chopper and Triage.Air(record.Kind, record.Severity) then
		record.Chopper = Air.Watch(context, record.At)
	end
	for _, entry in record.Suspects do
		if not finished[entry.Stage] then
			handle(context, record, entry, now)
		end
	end
	hunt(record)
	poses(context, record, now)
end

function Trouble.Step(context: Context, now: number)
	if now >= scanAt then
		scan(context, now)
	end
	for index = #records, 1, -1 do
		local record = records[index]
		if record.Stage == "Clearing" then
			if now >= record.Until then
				table.remove(records, index)
			end
			continue
		end
		tick(context, record, now)
		if over(record, now) then
			clear(context, record, now)
		end
	end
end

function Trouble.Settle(id: number)
	for _, record in records do
		if record.Id == id then
			record.Settled = true
		end
	end
end

function Trouble.Status(id: number): string?
	for _, record in records do
		if record.Id == id then
			return record.Stage
		end
	end
	return nil
end

function Trouble.Culprit(model: Model): boolean
	local entry = culprits[model]
	return entry ~= nil and loose[entry.Stage] == true
end

function Trouble.Subdue(model: Model, dead: boolean): boolean
	local entry = culprits[model]
	if not entry or not loose[entry.Stage] then
		return false
	end
	entry.Stage, entry.Since = if dead then "Gone" else "Downed", os.clock()
	return true
end

function Trouble.Draft(context: Context, player: Player, at: Vector3, now: number): boolean
	local best: Car?, from: Record?, gap = nil, nil, math.huge
	for _, record in records do
		for _, car in record.Cars do
			local distance = ((car.At - at) * flat).Magnitude
			if
				car.Scene == record
				and not car.Boat
				and not car.Leave
				and car.State ~= "Wreck"
				and distance < gap
			then
				best, from, gap = car, record, distance
			end
		end
	end
	if not best or not from then
		return false
	end
	table.remove(from.Cars, table.find(from.Cars, best) :: number)
	Motor.Draft(context, best, player, now)
	return true
end

function Trouble.Count(): number
	local count = 0
	for _, record in records do
		count += if record.Stage == "Clearing" then 0 else 1
	end
	return count
end

function Trouble.Clear(context: Context)
	for _, record in records do
		for _, entry in record.Suspects do
			release(context, entry)
		end
	end
	table.clear(records)
	table.clear(culprits)
	scanAt = 0
end

return Trouble
