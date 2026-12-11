--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Boats = require(ReplicatedStorage.Config.Boats)
local Config = require(ReplicatedStorage.Config.Law)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Sea = require(ReplicatedStorage.Law.Marine)
local Tactics = require(ReplicatedStorage.Law.Tactics)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Water = require(ReplicatedStorage.World.Water)
local Sightline = require(script.Parent.Parent.Parent.Utils.Sightline)
local Motor = require(script.Parent.Motor)
local Squad = require(script.Parent.Squad)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Car = Types.Car
type Unit = Types.Unit
type Wanted = Types.Wanted

local Marine = {}
local spec = Config.Marine
local chase = Config.Chase
local level = Water.Level
local flat = Vector3.new(1, 0, 1)
local random = Random.new()
local banks: { [Unit]: number } = {}
local shots: { [Model]: number } = {}
local lands: { [Car]: Vector3 } = {}
local hideAt: { [Car]: number } = {}
local planAt = 0
local probe = RaycastParams.new()
probe.FilterType = Enum.RaycastFilterType.Exclude
probe.IgnoreWater = true

local function open(margin: number): Sea.Water
	return function(x: number, z: number): boolean
		return Water.Over(Vector3.new(x, level, z), margin)
	end
end

local roomy, close, wet = open(spec.Margin), open(spec.Dock), open(0)

local function sense(car: Car)
	local frame = car.Chassis.CFrame
	local look = frame.LookVector * flat
	car.At = Vector3.new(frame.X, level, frame.Z)
	if look.Magnitude > 0.1 then
		car.Heading = look.Unit
	end
	car.Speed = (car.Chassis.AssemblyLinearVelocity * flat).Magnitude
end

local function steer(car: Car, list: { number }, goal: Vector3, now: number)
	car.Path, car.Goal, car.Travelled = Pursuit.Path(list), goal, 0
	car.Mark, car.MarkAt = 0, now
	car.Model:SetAttribute("Path", Pursuit.Encode(list, 1))
end

local function chart(car: Car, goal: Vector3, now: number)
	local from = car.At
	if ((goal - from) * flat).Magnitude < 10 then
		return
	elseif Sea.Clear(from.X, from.Z, goal.X, goal.Z, close) then
		steer(car, { from.X, from.Z, goal.X, goal.Z }, goal, now)
		return
	elseif now < planAt then
		return
	end
	planAt = now + spec.Plan
	local points = Water.Route(from, goal, nil)
	if not points or #points < 2 then
		return
	end
	local list = table.create(#points * 2)
	for _, point in points do
		table.insert(list, point.X)
		table.insert(list, point.Z)
	end
	steer(car, list, goal, now)
end

local function scrap(context: Context, car: Car)
	hideAt[car], lands[car] = nil, nil
	Motor.Remove(context, car)
end

local function hidden(car: Car, now: number): boolean
	if now < (hideAt[car] or 0) then
		return false
	end
	hideAt[car] = now + Config.Retire.Check
	return Squad.Hidden(car.At, now)
end

local function held(context: Context, car: Car, now: number): boolean
	if now >= car.HoldAt then
		car.HoldAt = now + 0.5
		if context.Services.VehicleService:Chauffeur(car.Model, car.Owner) then
			car.Lost = nil
		else
			car.Lost = car.Lost or now
		end
	end
	local lost = car.Lost
	return lost == nil or now - lost <= chase.Lost
end

local function hunt(context: Context, car: Car, wanted: Wanted, now: number)
	local taken: { [number]: boolean } = {}
	for _, other in context.Cars do
		if other ~= car and other.Boat and other.Owner == car.Owner and other.State == "Hunt" then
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
	car.State, car.Since, car.MarkAt, car.RouteAt, car.Bail = "Hunt", now, now, now, nil
	local model = car.Model
	model:SetAttribute("Cruise", car.Row.Speed)
	model:SetAttribute("Role", car.Role)
	model:SetAttribute("Hunt", wanted.Player.UserId)
end

local function nearest(at: Vector3): Vector3?
	local best: Vector3?, gap = nil, math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		local distance = if root then ((root.Position - at) * flat).Magnitude else math.huge
		if root and distance < gap then
			best, gap = root.Position, distance
		end
	end
	return best
end

local function depart(car: Car, now: number)
	car.Leave, car.Owner, car.Scene = true, nil, nil
	car.State, car.Since = "Leave", now
	lands[car] = nil
	local model = car.Model
	model:SetAttribute("Hunt", nil)
	model:SetAttribute("Role", nil)
	model:SetAttribute("Cruise", car.Row.Speed)
	Motor.Mark(car, car.Duty, false, false)
	local from = nearest(car.At)
	local away = if from then (car.At - from) * flat else car.Heading
	local heading = if away.Magnitude > 1 then away.Unit else car.Heading
	for try = 0, 6 do
		local angle = math.ceil(try / 2) * (if try % 2 == 0 then 1 else -1) * math.rad(35)
		local goal = car.At + CFrame.Angles(0, angle, 0):VectorToWorldSpace(heading) * spec.Leave
		if roomy(goal.X, goal.Z) and Sea.Clear(car.At.X, car.At.Z, goal.X, goal.Z, close) then
			steer(car, { car.At.X, car.At.Z, goal.X, goal.Z }, goal, now)
			return
		end
	end
	model:SetAttribute("Path", nil)
end

local function gunner(context: Context, car: Car, model: Model, now: number): Unit?
	local unit = context.Units[model]
	if model == car.Driver or not unit or unit.Dead or now < (shots[model] or 0) then
		return nil
	end
	local row = unit.Row
	return if row.Melee or row.Stuns or row.Blast > 0 then nil else unit
end

local function deck(context: Context, car: Car, wanted: Wanted, now: number)
	local rule = spec.Fire
	local target = wanted.At
	if wanted.Heat.Stars < rule.Stars or not target or ((target - car.At) * flat).Magnitude > rule.Range then
		return
	end
	for _, model in car.Riders do
		local unit = gunner(context, car, model, now)
		if not unit then
			continue
		end
		shots[model] = now + random:NextNumber(rule.Gap[1], rule.Gap[2])
		local head, hand = model:FindFirstChild("Head"), model:FindFirstChild("RightHand")
		local eye = if head and head:IsA("BasePart") then head.Position else model:GetPivot().Position
		local origin = if hand and hand:IsA("BasePart") then hand.Position else eye
		local gap = (target - origin).Magnitude
		if gap < 1 or not Sightline.Clear(eye, target, now) then
			continue
		end
		local row = unit.Row
		local chance = Tactics.Chance(row.Accuracy, gap, row.Range, wanted.Velocity.Magnitude, 1, rule.Aim)
		local hit = random:NextNumber() < chance
		local miss = Vector3.new(random:NextNumber(-5, 5), random:NextNumber(-1, 3), random:NextNumber(-5, 5))
		local point = if hit then target else target + miss
		local tool = Tools.ByKey[row.Weapon]
		if tool then
			context.Services.FxService:Emit(Wire.Shot, origin, (point - origin).Unit, tool.Id)
		end
		context.Host.Harm(model, wanted.Player, row, origin, hit)
	end
end

local function hunting(context: Context, car: Car, wanted: Wanted, now: number)
	local target = Motor.Known(wanted) or car.At
	local drift = wanted.Velocity * flat
	if Sea.Behind(car.At.X, car.At.Z, target.X, target.Z, drift.X, drift.Z) then
		local since = car.Bail or now
		car.Bail = since
		if now - since > spec.Relay.Seconds and hidden(car, now) then
			wanted.TideAt, wanted.TideAhead = math.min(wanted.TideAt, now + 1), true
			scrap(context, car)
			return
		end
	else
		car.Bail = nil
	end
	if now >= car.RouteAt then
		car.RouteAt = now + spec.Reroute
		local goal = car.Goal
		local gap = ((target - car.At) * flat).Magnitude
		if gap > Sea.Hunt.Direct * 0.5 and (not goal or ((target - goal) * flat).Magnitude > spec.Shift) then
			chart(car, target + drift * spec.Lead, now)
		end
	end
	deck(context, car, wanted, now)
end

local function landers(car: Car): number
	local count = 0
	for _, model in car.Riders do
		count += if model == car.Driver then 0 else 1
	end
	return count
end

local function beach(car: Car, wanted: Wanted, now: number): boolean
	local at = wanted.At
	if wanted.Mode ~= 0 or not at or landers(car) == 0 then
		return false
	end
	local wx, wz, lx, lz = Sea.Landing(car.At.X, car.At.Z, at.X, at.Z, close)
	if not wx or not wz or not lx or not lz or wet(lx, lz) then
		return false
	elseif (at.X - wx) ^ 2 + (at.Z - wz) ^ 2 > spec.Shore ^ 2 then
		return false
	end
	car.State, car.Since, car.MarkAt = "Beach", now, now
	car.Model:SetAttribute("Hunt", nil)
	car.Model:SetAttribute("Role", nil)
	lands[car] = Vector3.new(lx, Motor.Road + 0.3, lz)
	steer(car, { car.At.X, car.At.Z, wx, wz }, Vector3.new(wx, level, wz), now)
	return true
end

local function beaching(car: Car, now: number)
	local goal = car.Goal
	if car.Speed > 3 then
		car.MarkAt = now
	end
	if not goal or ((goal - car.At) * flat).Magnitude < spec.Dock + 6 or now - car.MarkAt > chase.Stall then
		car.State, car.Since, car.DropAt = "Land", now, now
		car.Model:SetAttribute("Path", nil)
	end
end

local function ground(car: Car, at: Vector3): Vector3?
	local sandbox = workspace:FindFirstChild("Sandbox")
	local ignored: { Instance } = { car.Model }
	for _, name in { "Npcs", "Law", "Vehicles" } do
		local folder = sandbox and sandbox:FindFirstChild(name)
		if folder then
			table.insert(ignored, folder)
		end
	end
	probe.FilterDescendantsInstances = ignored
	local hit = workspace:Raycast(at + Vector3.yAxis * 40, Vector3.yAxis * -80, probe)
	return if hit and hit.Normal.Y > 0.6 and hit.Position.Y > level then hit.Position else nil
end

local function landing(context: Context, car: Car, now: number)
	local spot = lands[car]
	if not spot or landers(car) == 0 or now - car.Since > chase.Stall * 2 then
		depart(car, now)
		return
	elseif now < car.DropAt then
		return
	end
	local folk = context.Services.CityFolkService
	car.DropAt = now + 0.45
	if not folk:Floored(spot) then
		folk:Pocket(spot, 30)
		return
	end
	local shift = Vector3.new(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3))
	local foot = ground(car, spot + shift)
	if not foot then
		return
	end
	for index = #car.Riders, 1, -1 do
		local model = car.Riders[index]
		if model ~= car.Driver then
			table.remove(car.Riders, index)
			context.Services.VehicleService:Alight(car.Model, model, foot, car.Heading)
			local unit = context.Units[model]
			if unit then
				unit.Car = nil
			end
			return
		end
	end
end

local function sailing(car: Car, now: number)
	local goal = car.Goal
	if car.Speed > 3 then
		car.MarkAt = now
	end
	if goal and ((goal - car.At) * flat).Magnitude > spec.Moor and now - car.MarkAt < chase.Stall then
		return
	end
	car.State, car.Since = "Stop", now
	car.Model:SetAttribute("Path", nil)
	local scene = car.Scene
	if scene and scene.Arrived then
		scene.Arrived(car)
	end
	if not scene then
		depart(car, now)
	end
end

local function owned(context: Context, car: Car, wanted: Wanted, now: number)
	if wanted.Sea then
		if car.State ~= "Hunt" then
			hunt(context, car, wanted, now)
		end
		hunting(context, car, wanted, now)
	elseif car.State == "Beach" then
		beaching(car, now)
	elseif not beach(car, wanted, now) then
		depart(car, now)
	end
end

local function settle(context: Context, car: Car, now: number): boolean
	local state = car.State
	if state == "Wreck" or state == "Adrift" then
		if now - car.Since > Config.Wreck or (state == "Adrift" and hidden(car, now)) then
			scrap(context, car)
		end
		return true
	elseif not car.Driver or car.Model:GetAttribute("Stage") == 3 then
		car.State, car.Since = "Adrift", now
		car.Model:SetAttribute("Path", nil)
		car.Model:SetAttribute("Hunt", nil)
		return true
	elseif car.Leave and state ~= "Leave" then
		depart(car, now)
		return true
	elseif state == "Leave" then
		local goal = car.Goal
		local done = goal ~= nil and ((goal - car.At) * flat).Magnitude < spec.Moor
		if not held(context, car, now) or done or now - car.Since > Config.Retire.Cap or hidden(car, now) then
			scrap(context, car)
		end
		return true
	elseif state == "Land" then
		landing(context, car, now)
		return true
	end
	return false
end

local function step(context: Context, car: Car, now: number)
	if settle(context, car, now) then
		return
	end
	local state: string = car.State
	if state ~= "Stop" and not held(context, car, now) then
		scrap(context, car)
		return
	end
	local owner = car.Owner
	local wanted = if owner then context.Wanted[owner] else nil
	if wanted and wanted.Heat.Stars > 0 then
		owned(context, car, wanted, now)
	elseif owner then
		depart(car, now)
	elseif state == "Sail" then
		sailing(car, now)
	end
end

local function cover(context: Context, now: number)
	for unit in banks do
		if context.Units[unit.Model] ~= unit then
			banks[unit] = nil
		end
	end
	for model in shots do
		if not context.Units[model] then
			shots[model] = nil
		end
	end
	local folk = context.Services.CityFolkService
	for _, unit in context.Units do
		local order = unit.Order
		local owner = unit.Owner
		local wanted = if owner then context.Wanted[owner] else nil
		local target = if wanted and wanted.Sea then wanted.At else nil
		if not target or unit.Dead or unit.Model:GetAttribute("Riding") ~= nil then
			order.Bank = nil
			continue
		elseif now < (banks[unit] or 0) then
			continue
		end
		banks[unit] = now + 1
		local at = Squad.Position(unit)
		if not at then
			continue
		end
		local bx, bz = Sea.Bank(at.X, at.Z, target.X, target.Z, wet)
		local spot = if bx and bz then Vector3.new(bx, at.Y, bz) else at
		if not folk:Floored(spot) then
			folk:Pocket(spot, 30)
			spot = order.Bank or at
		end
		order.Bank = spot
	end
end

function Marine.Afloat(model: Model?): boolean
	local kind = if model then model:GetAttribute("Kind") else nil
	local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
	return row ~= nil and row.Hull ~= nil
end

function Marine.Quay(context: Context, target: Vector3): Vector3?
	return Motor.Origin(context, target, 0, spec.Quay, nil)
end

function Marine.Send(
	context: Context,
	name: string,
	target: Vector3,
	owner: Player?,
	scene: any,
	ahead: boolean,
	drift: Vector3
): Car?
	local row = spec.Fleet[name]
	local vehicle = if row then Vehicles.Rows[row.Model] else nil
	local hull = if vehicle and vehicle.Hull then Boats.Hulls[vehicle.Hull] else nil
	if not row or not hull then
		return nil
	end
	local heading = if drift.Magnitude > 1 then drift.Unit else Vector3.zAxis
	local side = ahead
	local berths = Sea.Berths(target.X, target.Z, heading.X, heading.Z, side, roomy)
	if #berths == 0 then
		side = not ahead
		berths = Sea.Berths(target.X, target.Z, heading.X, heading.Z, side, roomy)
	end
	if #berths == 0 then
		return nil
	end
	local pick = random:NextInteger(1, #berths // 2) * 2 - 1
	local x, z = berths[pick], berths[pick + 1]
	local face = Vector3.new(target.X - x, 0, target.Z - z)
	local keel = Vector3.new(x, level - (hull.Draft + 0.3), z)
	local frame = CFrame.lookAlong(keel, if face.Magnitude > 1 then face.Unit else heading)
	local list = { x, z, target.X, target.Z }
	local car = Motor.Create(context, name, frame, Pursuit.Path(list), owner, scene, "Sail")
	if not car then
		return nil
	end
	sense(car)
	Motor.Fill(context, car)
	if not car.Driver or not context.Services.VehicleService:Chauffeur(car.Model, owner) then
		Motor.Remove(context, car)
		return nil
	end
	local now = os.clock()
	steer(car, list, target, now)
	car.RouteAt = now + spec.Reroute
	car.Model:SetAttribute("Cruise", row.Speed)
	local wanted = if owner then context.Wanted[owner] else nil
	if wanted and wanted.Sea then
		hunt(context, car, wanted, now)
		if not side and drift.Magnitude > 20 then
			car.Model:SetAttribute("Launch", math.min(drift.Magnitude * Config.Hunt.Launch, row.Speed))
			car.Model:SetAttribute("LaunchAt", workspace:GetServerTimeNow())
			context.Services.VehicleService:Ease(car.Model, Config.Hunt.Fresh)
		end
	end
	return car
end

function Marine.Visit(context: Context, name: string, record: any): Car?
	return Marine.Send(context, name, record.At, nil, record, true, Vector3.zero)
end

function Marine.Dispatch(context: Context, wanted: Wanted, target: Vector3, now: number)
	local tide = spec.Tides[wanted.Heat.Stars]
	if not tide or now < wanted.TideAt then
		return
	end
	local player = wanted.Player
	local count = 0
	for _, car in context.Cars do
		if car.Boat and car.Owner == player and not car.Leave and car.State ~= "Wreck" then
			count += 1
		end
	end
	local name = tide.Fleet[math.min(count + 1, #tide.Fleet)]
	local crew = #spec.Fleet[name].Crew
	if
		count >= tide.Boats
		or #context.Cars >= Config.CarLimit
		or Squad.Count(context, nil) + crew > Config.UnitLimit
	then
		wanted.TideAt = now + 1
		return
	end
	local drift = wanted.Velocity * flat
	local ahead = wanted.TideAhead or drift.Magnitude < 20 or random:NextNumber() < spec.Front
	local car = Marine.Send(context, name, target, player, nil, ahead, drift)
	wanted.TideAt = now + (if car then tide.Gap else 1)
	if car then
		wanted.TideAhead = false
	end
end

function Marine.Pinned(context: Context, wanted: Wanted): boolean
	local at = wanted.At
	if not at then
		return false
	end
	local gaps: { number } = {}
	for _, car in context.Cars do
		if car.Boat and car.Owner == wanted.Player and car.State == "Hunt" and car.Driver then
			table.insert(gaps, ((car.At - at) * flat).Magnitude)
		end
	end
	return Sea.Boxed(gaps, (wanted.Velocity * flat).Magnitude)
end

function Marine.Count(context: Context): number
	local count = 0
	for _, car in context.Cars do
		count += if car.Boat then 1 else 0
	end
	return count
end

function Marine.Step(context: Context, now: number)
	for index = #context.Cars, 1, -1 do
		local car = context.Cars[index]
		if car.Boat then
			sense(car)
			Motor.Riders(context, car)
			step(context, car, now)
		end
	end
	cover(context, now)
end

function Marine.Clear()
	table.clear(banks)
	table.clear(shots)
	table.clear(lands)
	table.clear(hideAt)
	planAt = 0
end

return Marine
