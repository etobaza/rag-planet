--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CityLayout = require(ReplicatedStorage.World.CityLayout)
local Config = require(ReplicatedStorage.Config.Law)
local Planet = require(ReplicatedStorage.Config.Planet)
local Heat = require(ReplicatedStorage.Law.Heat)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Roads = require(ReplicatedStorage.World.Roads)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Sightline = require(script.Parent.Parent.Parent.Utils.Sightline)
local Gear = require(script.Parent.Gear)
local Squad = require(script.Parent.Squad)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Car = Types.Car
type Unit = Types.Unit

local Motor = {}
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell)
local scale = Planet.SurfaceScale
local road = Planet.RenderHeight - 0.15 * scale
local flat = Vector3.new(1, 0, 1)
local chase = Config.Chase
local hunt = Config.Hunt
local byModel: { [Model]: Car } = {}
local marks = { "Law", "Lights", "Siren", "Cruise", "Hunt", "Role", "Launch", "LaunchAt", "Duty" }
local nextId = 0

Motor.Road = road

local function clear(x: number, z: number): boolean
	local spot = Vector3.new(x, road, z)
	if Site.Inside(spot, 30) then
		return false
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and ((root.Position - spot) * flat).Magnitude < Config.SpawnNear * 0.6 then
			return false
		end
	end
	return true
end

function Motor.Origin(
	context: Context,
	target: Vector3,
	near: number,
	far: number,
	toward: Vector3?
): Vector3?
	local cell = map.Cell
	local ti, tk = Pursuit.Node(map, target.X / scale, target.Z / scale)
	if not ti or not tk then
		return nil
	end
	local options: { Vector3 } = {}
	for di = -2, 2 do
		for dk = -2, 2 do
			local i, k = ti + di, tk + dk
			local ni, nk = Pursuit.Node(map, (i + 0.5) * cell, (k + 0.5) * cell, 0)
			if ni ~= i or nk ~= k then
				continue
			end
			local x, z = (i + 0.5) * cell * scale, (k + 0.5) * cell * scale
			local gap = math.sqrt((x - target.X) ^ 2 + (z - target.Z) ^ 2)
			if gap >= near and gap <= far and clear(x, z) then
				local ahead = if toward
					then ((x - target.X) * toward.X + (z - target.Z) * toward.Z) / gap
					else 0
				table.insert(options, Vector3.new(x, gap - ahead * hunt.Bias, z))
			end
		end
	end
	if #options == 0 then
		return nil
	end
	table.sort(options, function(a: Vector3, b: Vector3): boolean
		return a.Y < b.Y
	end)
	local pick = options[context.Random:NextInteger(1, math.min(3, #options))]
	return Vector3.new(pick.X, road, pick.Z)
end

function Motor.Ahead(at: Vector3, toward: Vector3, near: number, far: number): (Vector3?, Vector3?, number?)
	local cell = map.Cell
	local di = if math.abs(toward.X) >= math.abs(toward.Z) then math.sign(toward.X) else 0
	local dk = if di == 0 then math.sign(toward.Z) else 0
	local i, k = Pursuit.Node(map, at.X / scale, at.Z / scale, 1)
	if not i or not k then
		return nil
	end
	for _ = 1, 3 do
		local class = if di ~= 0
			then Roads.Class(map, 0, if di > 0 then i + 1 else i, k)
			else Roads.Class(map, 1, i, if dk > 0 then k + 1 else k)
		if class <= 0 then
			return nil
		end
		local x, z = (i + 0.5 + di * 0.5) * cell * scale, (k + 0.5 + dk * 0.5) * cell * scale
		local gap = (x - at.X) * toward.X + (z - at.Z) * toward.Z
		if gap > far then
			return nil
		elseif gap >= near and clear(x, z) then
			return Vector3.new(x, road, z), Vector3.new(di, 0, dk), CityLayout.Half[class + 1] * scale
		end
		i, k = i + di, k + dk
	end
	return nil
end

local function route(from: Vector3, target: Vector3, short: number): Pursuit.Path?
	local points = Pursuit.Route(
		map,
		from.X / scale,
		from.Z / scale,
		target.X / scale,
		target.Z / scale,
		Config.RouteNodes
	)
	if not points or #points < 4 then
		return nil
	end
	points = Pursuit.Round(Pursuit.Shorten(points, short / scale), 7)
	for index, value in points do
		points[index] = value * scale
	end
	local path = Pursuit.Path(points)
	return if path.Length >= 30 then path else nil
end

local function approach(context: Context, from: Vector3, target: Vector3, skip: Car?): Pursuit.Path?
	local best: Pursuit.Path? = nil
	for try = 0, 3 do
		local path = route(from, target, Config.StopShort + try * Config.Spacing)
		if not path then
			break
		end
		best = path
		local points = path.Points
		local x, z = points[#points - 1], points[#points]
		local taken = false
		for _, car in context.Cars do
			local other = car.Path.Points
			if
				car ~= skip
				and car.State ~= "Flee"
				and (other[#other - 1] - x) ^ 2 + (other[#other] - z) ^ 2 < Config.Spacing ^ 2
			then
				taken = true
				break
			end
		end
		if not taken then
			break
		end
	end
	return best
end

local function enter(path: Pursuit.Path, target: Vector3, far: number): Pursuit.Path?
	for along = 0, path.Length - 40, 16 do
		local x, z = Pursuit.Sample(path, along)
		if (x - target.X) ^ 2 + (z - target.Z) ^ 2 <= far * far then
			return if along == 0 then path else Pursuit.Tail(path, along)
		end
	end
	return nil
end

local function sense(car: Car)
	local frame = car.Chassis.CFrame
	local look = frame.LookVector * flat
	car.At = Vector3.new(frame.X, road, frame.Z)
	if look.Magnitude > 0.1 then
		car.Heading = look.Unit
	end
	car.Speed = (car.Chassis.AssemblyLinearVelocity * flat).Magnitude
end

local function drive(car: Car, path: Pursuit.Path, goal: Vector3?, state: string, now: number)
	car.Path, car.Goal, car.Travelled = path, goal, 0
	car.Mark, car.MarkAt, car.RouteAt = 0, now, now + chase.Reroute
	car.State, car.Since, car.Parked = state, now, false
	car.Bail, car.Boxed = nil, nil
	car.Model:SetAttribute("Hunt", nil)
	car.Model:SetAttribute("Cruise", car.Row.Speed)
	car.Model:SetAttribute("Path", Pursuit.Encode(path.Points, 1))
end

local function quarry(context: Context, car: Car): Types.Wanted?
	local owner = car.Owner
	local wanted = owner and context.Wanted[owner]
	return if wanted
			and wanted.Heat.Stars > 0
			and wanted.Mode == 1
			and not wanted.Sea
			and wanted.At
		then wanted
		else nil
end

function Motor.Known(wanted: Types.Wanted): Vector3?
	local live = wanted.Mode == 1 and wanted.Heat.Search ~= Heat.Search
	return if live then wanted.At or wanted.Last else wanted.Last or wanted.At
end

local function chart(car: Car, wanted: Types.Wanted, target: Vector3)
	local path = route(car.At, target + wanted.Velocity * flat * hunt.Lead, 0) or route(car.At, target, 0)
	car.Goal = target
	if path then
		car.Path = path
		car.Model:SetAttribute("Path", Pursuit.Encode(path.Points, 1))
	end
end

local function pursue(context: Context, car: Car, wanted: Types.Wanted, now: number)
	local taken: { [number]: boolean } = {}
	for _, other in context.Cars do
		if other ~= car and other.Owner == car.Owner and other.State == "Hunt" then
			taken[other.Role] = true
		end
	end
	car.Role = 1
	for role = 1, 4 do
		if not taken[role] then
			car.Role = role
			break
		end
	end
	car.State, car.Since, car.Parked = "Hunt", now, false
	car.Bail, car.Boxed = nil, nil
	car.MarkAt, car.RouteAt = now, now + hunt.Reroute
	local model = car.Model
	model:SetAttribute("Cruise", car.Row.Speed)
	model:SetAttribute("Role", car.Role)
	model:SetAttribute("Hunt", wanted.Player.UserId)
	chart(car, wanted, Motor.Known(wanted) or car.At)
end

local function forget(context: Context, car: Car)
	local index = table.find(context.Cars, car)
	if index then
		table.remove(context.Cars, index)
	end
	byModel[car.Model] = nil
	for _, list in { car.Crew, car.Riders } do
		for _, model in list do
			local unit = context.Units[model]
			if unit then
				unit.Car = nil
			end
		end
	end
	for _, name in marks do
		car.Model:SetAttribute(name, nil)
	end
end

local function remove(context: Context, car: Car)
	local riders = table.clone(car.Riders)
	forget(context, car)
	for _, model in riders do
		local unit = context.Units[model]
		if unit then
			Squad.Dismiss(context, unit)
		end
	end
	for _, model in car.Cargo do
		if model.Parent then
			context.Services.NpcService:Remove(model)
		end
	end
	table.clear(car.Cargo)
	local vehicles = context.Services.VehicleService
	vehicles:Release(car.Model)
	vehicles:Remove(car.Model, true)
end

local function fill(context: Context, car: Car)
	local vehicles = context.Services.VehicleService
	while #car.Seats > 0 do
		local unit = Squad.Spawn(
			context,
			car.Chassis.Position + Vector3.yAxis * 3,
			car.Seats[1],
			car.Owner,
			nil,
			car.Scene
		)
		if not unit then
			return
		end
		if not vehicles:Board(car.Model, unit.Model, car.Driver == nil) then
			Squad.Dismiss(context, unit)
			return
		end
		table.remove(car.Seats, 1)
		unit.Car = car
		table.insert(car.Riders, unit.Model)
		car.Driver = car.Driver or unit.Model
	end
end

local function riders(context: Context, car: Car)
	for index = #car.Riders, 1, -1 do
		local model = car.Riders[index]
		local unit = context.Units[model]
		if unit and not unit.Dead and model:GetAttribute("Riding") ~= nil then
			continue
		end
		table.remove(car.Riders, index)
		if car.Driver == model then
			car.Driver = nil
		end
		if unit and not unit.Dead then
			table.insert(car.Crew, model)
		end
	end
end

local function create(
	context: Context,
	name: string,
	at: CFrame,
	path: Pursuit.Path,
	owner: Player?,
	scene: any,
	state: string
): Car?
	local boat = Config.Marine.Fleet[name]
	local row = Config.Fleet[name] or boat
	if not row or #context.Cars >= Config.CarLimit then
		return nil
	end
	local paint = Color3.fromRGB(row.Paint[1], row.Paint[2], row.Paint[3])
	local model = context.Services.VehicleService:Spawn(row.Model, at, paint, Config.CarLimit)
	local chassis = model and model.PrimaryPart
	if not model or not chassis then
		return nil
	end
	nextId += 1
	local now = os.clock()
	local car: Car = {
		Id = nextId,
		Name = name,
		Row = row,
		Model = model,
		Chassis = chassis,
		Size = if boat then model:GetExtentsSize() else Gear.Size(row.Model),
		Path = path,
		Goal = nil,
		Travelled = 0,
		Mark = 0,
		MarkAt = now,
		RouteAt = now,
		HoldAt = 0,
		Lost = nil,
		Parked = false,
		State = state,
		Since = now,
		At = Vector3.new(at.X, road, at.Z),
		Heading = at.LookVector,
		Speed = 0,
		Seats = table.clone(row.Crew),
		Riders = {},
		Driver = nil,
		Crew = {},
		Owner = owner,
		Scene = scene,
		DropAt = 0,
		Lawful = Config.Lawful[Config.Units[row.Crew[1]].Faction] == true,
		Leave = false,
		Role = 1,
		Bail = nil,
		Boxed = nil,
		Sees = false,
		SightAt = 0,
		Block = nil,
		Cargo = {},
		Duty = nil,
		Boat = boat ~= nil,
	}
	model:SetAttribute("Law", name)
	model:SetAttribute("Lights", row.Lights)
	model:SetAttribute("Siren", row.Siren)
	byModel[model] = car
	table.insert(context.Cars, car)
	return car
end

Motor.Create, Motor.Fill, Motor.Riders, Motor.Remove = create, fill, riders, remove

local function berth(x: number, z: number, heading: Vector3): CFrame
	local right = Vector3.new(-heading.Z, 0, heading.X)
	return CFrame.lookAlong(Vector3.new(x, road + 0.1, z) + right * chase.Lane, heading)
end

function Motor.Send(
	context: Context,
	name: string,
	target: Vector3,
	owner: Player?,
	scene: any,
	from: Vector3?,
	toward: Vector3?
): Car?
	local wanted = if owner and not scene then context.Wanted[owner] else nil
	local fleeing = wanted ~= nil and wanted.Mode == 1 and not wanted.Sea
	local rear = wanted ~= nil and fleeing and toward ~= nil and toward:Dot(wanted.Velocity) < 0
	local ring = if rear then hunt.Tail elseif fleeing then hunt.Ring else nil
	local near = if ring then ring[1] else Config.SpawnNear
	local far = if ring then ring[2] else Config.SpawnFar
	local start = from
		or Motor.Origin(context, target, near, far, toward)
		or Motor.Origin(context, target, near * 0.7, far, toward)
	local outer = start == nil
	start = start or Motor.Origin(context, target, far, far * 2, toward)
	local path = if not start
		then nil
		elseif fleeing then route(start, target, 0)
		else approach(context, start, target, nil)
	if path and outer then
		path = enter(path, target, far - 10)
	end
	if not path then
		return nil
	end
	local x, z, hx, hz = Pursuit.Sample(path, 0)
	local car = create(context, name, berth(x, z, Vector3.new(hx, 0, hz)), path, owner, scene, "Drive")
	if not car then
		return nil
	end
	fill(context, car)
	if not car.Driver or not context.Services.VehicleService:Chauffeur(car.Model, owner) then
		remove(context, car)
		return nil
	end
	drive(car, path, target, "Drive", os.clock())
	if wanted and fleeing then
		pursue(context, car, wanted, os.clock())
		local drift = wanted.Velocity * flat
		if (x - target.X) * drift.X + (z - target.Z) * drift.Z < 0 then
			car.Model:SetAttribute(
				"Launch",
				math.min(drift.Magnitude * hunt.Launch, car.Row.Speed * hunt.Boost)
			)
			car.Model:SetAttribute("LaunchAt", workspace:GetServerTimeNow())
			context.Services.VehicleService:Ease(car.Model, hunt.Fresh)
		end
	end
	return car
end

function Motor.Park(context: Context, name: string, at: Vector3, heading: Vector3, scene: any): Car?
	local path = Pursuit.Path({ at.X - heading.X * 2, at.Z - heading.Z * 2, at.X, at.Z })
	local car = create(context, name, berth(at.X, at.Z, heading), path, nil, scene, "Stop")
	if car then
		car.Parked = true
		context.Services.VehicleService:Idle(car.Model)
	end
	return car
end

function Motor.Block(
	context: Context,
	name: string,
	owner: Player,
	at: Vector3,
	heading: Vector3,
	hold: number
): Car?
	local path = Pursuit.Path({ at.X - heading.X * 2, at.Z - heading.Z * 2, at.X, at.Z })
	local frame = CFrame.lookAlong(Vector3.new(at.X, road + 0.1, at.Z), heading)
	local car = create(context, name, frame, path, owner, nil, "Stop")
	if car then
		car.Parked, car.Block = true, hold
		for index = #car.Seats, hunt.Block.Crew + 1, -1 do
			car.Seats[index] = nil
		end
		fill(context, car)
		context.Services.VehicleService:Idle(car.Model)
	end
	return car
end

local function door(car: Car, index: number): Vector3
	local heading = car.Heading
	local right = Vector3.new(-heading.Z, 0, heading.X)
	local side = if index % 2 == 0 then 1 else -1
	return car.At
		+ right * side * (car.Size.X / 2 + 3)
		+ heading * ((index // 2 % 2) * 4 - 2)
		+ Vector3.yAxis * 0.3
end

local function halt(context: Context, car: Car, now: number)
	car.State, car.Since = "Stop", now
	car.DropAt = now + 0.4
	car.Bail, car.Boxed = nil, nil
	car.Model:SetAttribute("Hunt", nil)
	car.Model:SetAttribute("Path", nil)
	context.Services.CityFolkService:Pocket(car.At, 60)
	local scene = car.Scene
	if scene and scene.Arrived then
		scene.Arrived(car)
	end
end

local function drop(context: Context, car: Car, now: number)
	local riding, waiting = #car.Riders, #car.Seats
	if riding + waiting == 0 or now < car.DropAt or car.Leave then
		return
	end
	local folk = context.Services.CityFolkService
	local spot = door(car, riding + waiting)
	if not folk:Floored(spot) then
		folk:Pocket(spot, 30)
		car.DropAt = now + 0.5
		return
	end
	local unit: Unit? = nil
	if riding > 0 then
		local model = table.remove(car.Riders) :: Model
		if car.Driver == model then
			car.Driver = nil
		end
		unit = context.Units[model]
		if unit then
			context.Services.VehicleService:Alight(car.Model, model, spot, car.Heading)
			table.insert(car.Crew, model)
		end
	else
		unit = Squad.Spawn(context, spot, car.Seats[waiting], car.Owner, car, car.Scene)
		if not unit then
			car.DropAt = now + 3
			return
		end
		car.Seats[waiting] = nil
	end
	car.DropAt = now + 0.45
	local scene = car.Scene
	if unit and scene and scene.Dropped then
		scene.Dropped(unit, car)
	end
end

local function crewOut(context: Context, car: Car): (number, boolean)
	local living, seeing = 0, false
	local now = os.clock()
	for index = #car.Crew, 1, -1 do
		local unit = context.Units[car.Crew[index]]
		if not unit or unit.Dead then
			table.remove(car.Crew, index)
		else
			living += 1
			seeing = seeing or now - unit.Order.Seen < 5
		end
	end
	return living, seeing
end

local function recall(context: Context, car: Car, now: number)
	car.State, car.Since = "Recall", now
	for index, model in car.Crew do
		local unit = context.Units[model]
		if unit and Squad.Up(unit) then
			local order = unit.Order
			order.Board, order.Arrived, order.Point = true, false, door(car, index)
		end
	end
end

local function pursued(context: Context, car: Car): Vector3?
	local owner = car.Owner
	local wanted = owner and context.Wanted[owner]
	return if wanted and wanted.Heat.Stars > 0 then Motor.Known(wanted) else nil
end

local function depart(context: Context, car: Car, now: number)
	local vehicles = context.Services.VehicleService
	for _, model in car.Crew do
		local unit = context.Units[model]
		if unit then
			unit.Order.Board, unit.Car = false, nil
		end
	end
	table.clear(car.Crew)
	fill(context, car)
	local first = car.Riders[1]
	if not car.Driver and first and vehicles:Board(car.Model, first, true) then
		car.Driver = first
	end
	if not car.Driver then
		remove(context, car)
		return
	end
	local target = pursued(context, car)
	if target and not car.Leave then
		local wanted = quarry(context, car)
		if wanted then
			if vehicles:Chauffeur(car.Model, car.Owner) then
				pursue(context, car, wanted, now)
				return
			end
		else
			local path = approach(context, car.At, target, car)
			if path and vehicles:Chauffeur(car.Model, car.Owner) then
				drive(car, path, target, "Drive", now)
				return
			end
		end
	end
	local away = Motor.Origin(context, car.At, Config.SpawnNear, Config.SpawnFar * 2)
	local path = if away then route(car.At, away, 0) else nil
	if path and vehicles:Chauffeur(car.Model, nil) then
		car.Leave = true
		drive(car, path, nil, "Flee", now)
	else
		remove(context, car)
	end
end

function Motor.Leave(context: Context, car: Car, now: number)
	if car.State == "Wreck" or car.Leave then
		return
	end
	car.Leave, car.Owner = true, nil
	if car.Boat then
		return
	elseif car.State == "Drive" or car.State == "Hunt" then
		depart(context, car, now)
	else
		car.Since = math.min(car.Since, now - 8)
	end
end

function Motor.Relieve(context: Context, owner: Player, fleet: { string }, now: number): boolean
	for _, car in context.Cars do
		if
			car.Owner == owner
			and car.State == "Stop"
			and not car.Leave
			and #car.Seats + #car.Riders + #car.Crew > 0
			and not table.find(fleet, car.Name)
		then
			Motor.Leave(context, car, now)
			return true
		end
	end
	return false
end

function Motor.Mark(car: Car, duty: string?, lights: boolean, siren: boolean)
	car.Duty = duty
	local model = car.Model
	model:SetAttribute("Duty", duty)
	model:SetAttribute("Lights", lights and car.Row.Lights)
	model:SetAttribute("Siren", if siren then car.Row.Siren else nil)
end

function Motor.Holdable(at: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if
			root
			and player:GetAttribute("Walking") == true
			and (root.Position - at).Magnitude < Config.Trouble.Reach
		then
			return true
		end
	end
	return false
end

function Motor.Cruise(context: Context, name: string, from: Vector3, to: Vector3, scene: any): Car?
	local path = route(from, to, 0)
	if not path then
		return nil
	end
	local x, z, hx, hz = Pursuit.Sample(path, 0)
	local car = create(context, name, berth(x, z, Vector3.new(hx, 0, hz)), path, nil, scene, "Flee")
	if not car then
		return nil
	end
	fill(context, car)
	if not car.Driver or not context.Services.VehicleService:Chauffeur(car.Model, nil) then
		remove(context, car)
		return nil
	end
	car.Leave = true
	drive(car, path, nil, "Flee", os.clock())
	car.Model:SetAttribute("Cruise", car.Row.Speed * Config.Patrol.Cruise)
	return car
end

function Motor.Stow(context: Context, car: Car, model: Model): boolean
	if car.State == "Wreck" or not context.Services.VehicleService:Board(car.Model, model, false) then
		return false
	end
	table.insert(car.Cargo, model)
	return true
end

function Motor.Draft(context: Context, car: Car, player: Player, now: number)
	car.Owner, car.Scene, car.Leave = player, nil, false
	Motor.Mark(car, nil, true, true)
	for _, list in { car.Crew, car.Riders } do
		for _, model in list do
			local unit = context.Units[model]
			if unit and unit.Dead == nil then
				Squad.Draft(unit, player)
			end
		end
	end
	if car.Boat or (car.State ~= "Drive" and car.State ~= "Flee") then
		return
	end
	local target = pursued(context, car)
	local path = if target then approach(context, car.At, target, car) else nil
	if path then
		drive(car, path, target, "Drive", now)
		car.Model:SetAttribute("Cruise", car.Row.Speed)
	end
end

local function board(context: Context, car: Car, now: number)
	local vehicles = context.Services.VehicleService
	local waiting = 0
	for index = #car.Crew, 1, -1 do
		local model = car.Crew[index]
		local unit = context.Units[model]
		if not unit or unit.Dead then
			table.remove(car.Crew, index)
			continue
		end
		local position = Squad.Position(unit)
		local close = position ~= nil and ((position - car.At) * flat).Magnitude < 9
		if unit.Order.Arrived or close then
			table.remove(car.Crew, index)
			unit.Order.Board, unit.Order.Arrived = false, false
			if vehicles:Board(car.Model, model, car.Driver == nil) then
				table.insert(car.Riders, model)
				car.Driver = car.Driver or model
			else
				unit.Car = nil
				table.insert(car.Seats, unit.Kind)
				Squad.Dismiss(context, unit)
			end
		elseif Squad.Up(unit) then
			waiting += 1
		end
	end
	if waiting == 0 or now - car.Since > Config.Recall then
		depart(context, car, now)
	end
end

local function reroute(context: Context, car: Car, now: number)
	car.RouteAt = now + chase.Reroute
	local target, goal = pursued(context, car), car.Goal
	if not target or not goal or ((target - goal) * flat).Magnitude < chase.Shift then
		return
	end
	local path = approach(context, car.At, target, car)
	if path then
		drive(car, path, target, "Drive", now)
	end
end

local function held(context: Context, car: Car, now: number, strict: boolean): boolean
	if now >= car.HoldAt then
		car.HoldAt = now + 0.5
		if context.Services.VehicleService:Chauffeur(car.Model, car.Owner) then
			car.Lost = nil
		else
			car.Lost = car.Lost or now
		end
	end
	if car.Lost and (strict or now - car.Lost > chase.Lost) then
		local owner = car.Owner
		local wanted = owner and context.Wanted[owner]
		if not strict and wanted and wanted.Mode == 2 then
			halt(context, car, now)
		else
			remove(context, car)
		end
		return false
	end
	return true
end

local function chasing(context: Context, car: Car, now: number)
	local burning = car.Model:GetAttribute("Stage") == 3
	if not car.Driver or burning then
		halt(context, car, now)
		car.DropAt = if burning then now else car.DropAt
		return
	end
	if not held(context, car, now, false) then
		return
	end
	local target = pursued(context, car)
	if not target then
		halt(context, car, now)
		return
	end
	local gap = ((target - car.At) * flat).Magnitude
	local wanted = quarry(context, car)
	if not wanted then
		local since = car.Bail or now
		car.Bail = since
		if now - since < hunt.Exit then
			return
		end
		local path = if gap > Config.StopShort + 25 then approach(context, car.At, target, car) else nil
		if path then
			drive(car, path, target, "Drive", now)
		else
			halt(context, car, now)
		end
		return
	end
	car.Bail = nil
	local pinned = (wanted.Velocity * flat).Magnitude < hunt.Slow and gap < hunt.Box
	if pinned then
		local since = car.Boxed or now
		car.Boxed = since
		if now - since > hunt.Hold and car.Speed < 4 then
			halt(context, car, now)
			return
		end
	else
		car.Boxed = nil
	end
	if car.Speed > 3 or pinned then
		car.MarkAt = now
	elseif now - car.MarkAt > chase.Stall then
		halt(context, car, now)
		return
	end
	if now >= car.RouteAt then
		car.RouteAt = now + hunt.Reroute
		local goal = car.Goal
		if gap > hunt.Direct * 0.5 and (not goal or ((target - goal) * flat).Magnitude > hunt.Shift) then
			chart(car, wanted, target)
		end
	end
end

local function moving(context: Context, car: Car, now: number)
	local burning = car.Model:GetAttribute("Stage") == 3
	if not car.Driver or burning then
		halt(context, car, now)
		car.DropAt = if burning then now else car.DropAt
		return
	end
	local fleeing = car.State == "Flee"
	if not held(context, car, now, fleeing) then
		return
	end
	local wanted = quarry(context, car)
	if wanted and not fleeing then
		pursue(context, car, wanted, now)
		return
	end
	car.Travelled = Pursuit.Locate(car.Path, car.At.X, car.At.Z, car.Travelled)
	if car.Travelled > car.Mark + 4 then
		car.Mark, car.MarkAt = car.Travelled, now
	end
	local left = car.Path.Length - car.Travelled
	local arrived = left <= chase.Arrive + 3 or (left < chase.Arrive * 4 and car.Speed < 2)
	if arrived or now - car.MarkAt > chase.Stall then
		if fleeing then
			remove(context, car)
		else
			halt(context, car, now)
		end
	elseif not fleeing and now >= car.RouteAt then
		reroute(context, car, now)
	end
end

local function parked(context: Context, car: Car, now: number)
	if not car.Parked and (car.Speed < 1.5 or now - car.Since > chase.Rest) then
		car.Parked = true
		context.Services.VehicleService:Idle(car.Model)
	end
	local target = pursued(context, car)
	local far = if target then ((target - car.At) * flat).Magnitude else 0
	local hold = car.Block
	if hold then
		if target and now < hold and far > hunt.Block.Pass then
			return
		end
		car.Block, car.Since = nil, now - hunt.Exit
	end
	local fled = far > hunt.Recall and quarry(context, car) ~= nil
	if not fled then
		drop(context, car, now)
	end
	local living, seeing = crewOut(context, car)
	local idle = now - car.Since
	local aboard = #car.Seats + #car.Riders
	local remount = target ~= nil
		and living > 0
		and (fled or (aboard == 0 and not seeing and far > Config.Remount))
	if idle > (if fled then hunt.Exit else 8) and (car.Leave or remount) then
		recall(context, car, now)
	elseif fled and living == 0 and car.Driver and idle > hunt.Exit then
		depart(context, car, now)
	elseif aboard == 0 and living == 0 and idle > Config.Bodies then
		remove(context, car)
	end
end

function Motor.Step(context: Context, now: number)
	for index = #context.Cars, 1, -1 do
		local car = context.Cars[index]
		if car.Boat then
			continue
		end
		sense(car)
		riders(context, car)
		local state = car.State
		if state == "Hunt" then
			chasing(context, car, now)
		elseif state == "Drive" or state == "Flee" then
			moving(context, car, now)
		elseif state == "Stop" then
			parked(context, car, now)
		elseif state == "Recall" then
			board(context, car, now)
		elseif state == "Wreck" and now - car.Since > Config.Wreck then
			remove(context, car)
		end
	end
end

function Motor.Wrecked(context: Context, model: Model, by: Player?)
	local car = byModel[model]
	if not car or car.State == "Wreck" then
		return
	end
	car.State, car.Since = "Wreck", os.clock()
	table.clear(car.Seats)
	if not by then
		return
	elseif car.Lawful then
		context.Crime(by, "LawWreck", car.At, true)
	else
		context.Notice(by, Config.Notices.Hero, 0, 0)
	end
end

function Motor.Struck(context: Context, model: Model, by: Player?)
	local car = byModel[model]
	if car and by and car.Lawful and car.State ~= "Wreck" then
		context.Crime(by, "LawAssault", car.At, true)
	end
end

function Motor.Stolen(context: Context, model: Model, player: Player)
	local car = byModel[model]
	if not car then
		return
	end
	local vehicles = context.Services.VehicleService
	for _, rider in table.clone(car.Riders) do
		vehicles:Alight(model, rider, nil, nil)
	end
	for _, prisoner in car.Cargo do
		vehicles:Alight(model, prisoner, nil, nil)
		prisoner:SetAttribute("Cuffed", nil)
	end
	table.clear(car.Cargo)
	if car.Lawful then
		context.Crime(player, "CarTheft", car.At, true)
	end
	forget(context, car)
	vehicles:Release(model)
end

function Motor.Gone(context: Context, model: Model)
	local car = byModel[model]
	if car then
		forget(context, car)
	end
end

function Motor.Sees(context: Context, owner: Player, target: Vector3, now: number): boolean
	for _, car in context.Cars do
		if car.Owner ~= owner or not car.Driver or car.State == "Wreck" then
			continue
		end
		if now >= car.SightAt then
			car.SightAt = now + 0.5
			car.Sees = ((target - car.At) * flat).Magnitude < Config.Sight
				and Sightline.Clear(car.At + Vector3.yAxis * (car.Size.Y + 1.5), target, now)
		end
		if car.Sees then
			return true
		end
	end
	return false
end

function Motor.Near(context: Context, owner: Player, at: Vector3, reach: number): boolean
	for _, car in context.Cars do
		if
			car.Owner == owner
			and car.Lawful
			and car.State ~= "Wreck"
			and not car.Leave
			and ((car.At - at) * flat).Magnitude < reach
		then
			return true
		end
	end
	return false
end

function Motor.Count(context: Context, owner: Player?): (number, number, number)
	local cars, seats, posted = 0, 0, 0
	for _, car in context.Cars do
		if car.Boat or car.State == "Wreck" or car.Leave or (owner ~= nil and car.Owner ~= owner) then
			continue
		end
		if car.Block then
			posted += #car.Riders
			continue
		end
		local spent = car.State == "Stop" and #car.Seats + #car.Riders + #car.Crew == 0
		if not spent then
			cars += 1
			seats += #car.Seats
		end
	end
	return cars, seats, posted
end

function Motor.Clear(context: Context)
	for index = #context.Cars, 1, -1 do
		remove(context, context.Cars[index])
	end
end

return Motor
