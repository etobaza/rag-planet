--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Rescue)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Dispatch = require(ReplicatedStorage.Rescue.Dispatch)
local Triage = require(ReplicatedStorage.Rescue.Triage)
local Hospital = require(ReplicatedStorage.World.Hospital)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Crew = require(script.Parent.Crew)
local Route = require(script.Parent.Route)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Run = Types.Run

local Fleet = {}
local tune = Config.Dispatch
local flat = Vector3.new(1, 0, 1)

local function root(model: Model?): BasePart?
	local part = model and model.Parent and model.PrimaryPart
	return if part and part.Parent then part else nil
end

local function nearest(position: Vector3, reach: number): Player?
	local best, gap = nil, reach
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local body = character and character.PrimaryPart
		if body then
			local distance = Route.Gap(body.Position, position)
			if distance < gap then
				best, gap = player, distance
			end
		end
	end
	return best
end

local function hot(scene: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local stars = player:GetAttribute("Stars")
		local character = player.Character
		local body = character and character.PrimaryPart
		if
			type(stars) == "number"
			and stars > 0
			and body
			and Route.Gap(body.Position, scene) <= tune.HotRange
		then
			return true
		end
	end
	return false
end

local function eligible(context: Context, model: Model): boolean
	return model:GetAttribute("City") == true
		and model:GetAttribute("Law") == nil
		and model:GetAttribute("Medic") == nil
		and model:GetAttribute("Admitted") == nil
		and model:GetAttribute("Riding") == nil
		and model:GetAttribute("Mode") ~= "Held"
		and context.Claimed[model] == nil
		and not context.Tended[model]
end

local function owned(context: Context, player: Player): number
	local count = 0
	for _, run in context.Runs do
		if run.Player == player then
			count += 1
		end
	end
	return count
end

local function drive(run: Run, path: Pursuit.Path)
	local car = run.Car
	if not car then
		return
	end
	run.Path, run.Goal, run.Lost = path, Route.End(path), 0
	car:SetAttribute("Cruise", tune.Cruise)
	car:SetAttribute("Path", Route.Encode(path))
end

local function halt(context: Context, run: Run)
	local car = run.Car
	run.Path, run.Goal = nil, nil
	if car and car.Parent then
		car:SetAttribute("Path", nil)
		local body = root(car)
		if body then
			context.Services.CityFolkService:Pocket(body.Position, 60)
		end
	end
end

local function hire(context: Context, run: Run, spot: Vector3, driver: boolean)
	local medic = Crew.Hire(context, spot, false)
	if not medic then
		return
	end
	table.insert(run.Crew, medic)
	local car = run.Car
	if car then
		context.Services.VehicleService:Board(car, medic, driver)
	end
end

local function spawnCar(context: Context, run: Run): boolean
	if not Vehicles.Rows[Config.Vehicle] then
		return false
	end
	local origin = Route.Origin(run.Scene, tune.Near, tune.Far, context.Random)
	local planned = origin and Route.Plan(origin, run.Scene, tune.Berth)
	local path = planned and Route.Within(planned, Vehicles.CoastReach - 40)
	if not path then
		return false
	end
	local at = Route.Start(path)
	local car = context.Services.VehicleService:Spawn(Config.Vehicle, at, nil, tune.Global)
	if not car then
		return false
	end
	run.Car = car
	car:SetAttribute("Rescue", true)
	car:SetAttribute("Lights", true)
	car:SetAttribute("Siren", "Wail")
	context.Services.CityFolkService:Pocket(at.Position, 30)
	hire(context, run, at.Position, true)
	hire(context, run, at.Position, false)
	drive(run, path)
	return true
end

local function spawnFoot(context: Context, run: Run)
	local spot = Route.Origin(run.Scene, 60, 160, context.Random) or run.Scene + Vector3.new(40, 0, 0)
	local folk = context.Services.CityFolkService
	local ground = folk:Ground(spot) or spot
	for _ = 1, 2 do
		local medic = Crew.Hire(context, ground, false)
		if medic then
			table.insert(run.Crew, medic)
		end
	end
	run.State = "Foot"
end

function Fleet.Send(context: Context, patients: { Model }, player: Player, scene: Vector3): Run
	context.Serial += 1
	local now = os.clock()
	local run: Run = {
		Id = context.Serial,
		State = "Drive",
		Player = player,
		Scene = scene,
		Car = nil,
		Crew = {},
		Patients = patients,
		Aboard = {},
		Done = {},
		Born = now,
		Path = nil,
		Goal = nil,
		Step = "Next",
		StepAt = now,
		Rounds = 0,
		Dosed = false,
		Boarding = 0,
		Patient = nil,
		Stretcher = nil,
		Site = nil,
		Trouble = nil,
		Stolen = false,
		Said = {},
		Lost = 0,
	}
	for _, model in patients do
		Crew.Claim(context, run, model)
	end
	table.insert(context.Runs, run)
	if not spawnCar(context, run) then
		spawnFoot(context, run)
	end
	local law = context.Services.LawService
	if law and law.Trouble then
		run.Trouble = law:Trouble("Accident", scene, nil, #patients)
	end
	return run
end

function Fleet.Scan(context: Context, now: number)
	local npcs = context.Services.NpcService
	local ready: { Model } = {}
	local points: { Vector3 } = {}
	for model in context.Seen do
		if not model.Parent then
			context.Seen[model] = nil
		end
	end
	for _, model in npcs:Each() do
		local body = npcs:Body(model)
		local part = body and Body.Trouble(body) > 0 and eligible(context, model) and root(model)
		if not body or not part then
			context.Seen[model] = nil
			continue
		end
		local seen = context.Seen[model]
		if not seen then
			context.Seen[model] = now
		elseif now - seen >= tune.Delay and nearest(part.Position, tune.Reach) then
			table.insert(ready, model)
			table.insert(points, part.Position)
		end
	end
	for _, group in Triage.Group(points, tune.Scene) do
		local centre = points[group[1]]
		local player = nearest(centre, tune.Reach)
		if not player then
			continue
		end
		local have = 0
		for _, run in context.Runs do
			if Route.Gap(run.Scene, centre) <= tune.Scene then
				have += 1
			end
		end
		local list: { Triage.Patient } = {}
		for _, index in group do
			local model = ready[index]
			local body = npcs:Body(model)
			if body then
				table.insert(list, {
					Model = model,
					Trouble = Body.Trouble(body),
					Heart = body.HeartStopped,
					Conscious = body.Conscious,
					Oxygen = body.Oxygen,
					Blood = body.Blood,
				})
			end
		end
		local ranked = Triage.Order(list)
		local need = Triage.Fleet(#ranked, have, owned(context, player), #context.Runs)
		for slot = 1, need do
			local patients: { Model } = {}
			for index = (slot - 1) * tune.Patients + 1, math.min(slot * tune.Patients, #ranked) do
				table.insert(patients, ranked[index].Model)
				context.Seen[ranked[index].Model] = nil
			end
			if #patients > 0 then
				Fleet.Send(context, patients, player, centre)
			end
		end
	end
end

local function waiting(context: Context, run: Run): number
	local count = 0
	for _, model in run.Patients do
		if not run.Done[model] then
			if model.Parent and context.Claimed[model] == run then
				count += 1
			else
				run.Done[model] = true
			end
		end
	end
	return count
end

local function facts(context: Context, run: Run, now: number): Dispatch.Facts
	local result = Dispatch.Facts()
	local car = run.Car
	local body = root(car)
	local goal = run.Goal
	result.Hot = hot(run.Scene)
	result.Waiting = waiting(context, run)
	result.Aboard = #run.Aboard
	result.Stolen = run.Stolen or (run.State ~= "Foot" and not body)
	result.Expired = now - run.Born > tune.Life
	local ended = false
	if body and goal then
		local still = (body.AssemblyLinearVelocity * flat).Magnitude < 6
		local close = Route.Gap(body.Position, goal)
		result.Arrived = still and (close <= 28 or not run.Path or now - run.Born > tune.Stuck)
		result.Docked = run.Site ~= nil and still and close <= 12
		ended = run.Site == nil and close <= 20
	end
	result.Gone = ended or run.Lost >= 4 or (body ~= nil and not nearest(body.Position, tune.Reach))
	return result
end

local function alight(context: Context, run: Run, model: Model, index: number)
	local car = run.Car
	if car and car.Parent and model.Parent then
		local spot, look = Crew.Side(car, index)
		context.Services.VehicleService:Alight(car, model, spot, look)
	end
end

local function taken(context: Context, run: Run, spot: Vector3): boolean
	for _, other in context.Runs do
		local body = if other ~= run then root(other.Car) else nil
		local goal = other.Goal
		if body and (Route.Gap(body.Position, spot) < 10 or (goal and Route.Gap(goal, spot) < 4)) then
			return true
		end
	end
	return false
end

local function hospitalPath(context: Context, run: Run, from: Vector3): Pursuit.Path?
	local site, distance = Hospital.Nearest(run.Scene)
	if distance > tune.Hospital then
		return nil
	end
	local curb = site.Curb.Road.Position
	local path = Route.Plan(from, curb, 0)
	if not path then
		return nil
	end
	local bays = site.Bays
	local bay = bays[#bays].Position
	for index = #bays, 1, -1 do
		if not taken(context, run, bays[index].Position) then
			bay = bays[index].Position
			break
		end
	end
	local extra = { curb }
	table.move(site.Curb.Path, 1, #site.Curb.Path, 2, extra)
	table.insert(extra, bay)
	run.Site = site
	return Route.Extend(path, extra)
end

local function exitPath(context: Context, site: Hospital.Site, from: Vector3): Pursuit.Path
	local exit = site.Exit.Road.Position
	local away = Route.Origin(exit, tune.Near, tune.Far, context.Random)
	local rest = away and Route.Plan(exit, away, 0)
	local lead = { from }
	table.move(site.Exit.Path, 1, #site.Exit.Path, 2, lead)
	if not rest then
		table.insert(lead, exit)
	end
	return Route.Lead(lead, rest)
end

local function depart(context: Context, run: Run)
	local body = root(run.Car)
	if not body then
		return
	end
	local from = body.Position
	local site = run.Site
	local path = if #run.Aboard > 0 then hospitalPath(context, run, from) else nil
	if not path then
		run.Site = nil
		if site and Route.Gap(from, site.Center) <= site.Reach then
			path = exitPath(context, site, from)
		else
			local away = Route.Origin(from, tune.Near, tune.Far, context.Random)
			path = away and Route.Plan(from, away, 0)
		end
	end
	if path then
		drive(run, path)
	end
	local law = context.Services.LawService
	if run.Trouble and law and law.Settle then
		law:Settle(run.Trouble)
		run.Trouble = nil
	end
end

local function board(context: Context, run: Run, now: number): boolean
	local car = run.Car
	if not car or not car.Parent then
		return true
	end
	local vehicles = context.Services.VehicleService
	local ready = true
	for index, model in Crew.Living(context, run) do
		if model:GetAttribute("Riding") ~= nil then
			continue
		end
		local spot = Crew.Side(car, index)
		local body = root(model)
		if (body and Route.Gap(body.Position, spot) <= 5) or now - run.Boarding > 10 then
			vehicles:Board(car, model, index == 1)
		else
			context.Services.NpcService:Direct(model, spot, Config.Crew.Run, nil, nil, nil)
			ready = false
		end
	end
	return ready
end

local function enter(context: Context, run: Run, state: Dispatch.State, now: number)
	local previous = run.State
	run.State = state
	if state == "Hold" or state == "Work" then
		halt(context, run)
		if state == "Work" then
			for index, model in run.Crew do
				alight(context, run, model, index)
			end
		end
	elseif state == "Drive" and previous == "Hold" then
		local body = root(run.Car)
		local path = body and Route.Plan(body.Position, run.Scene, tune.Berth)
		if path then
			drive(run, path)
		else
			run.Goal = run.Scene
		end
	elseif state == "Leave" then
		Crew.Drop(run)
		run.Boarding, run.Path = now, nil
		if previous == "Drive" or previous == "Hold" then
			depart(context, run)
		end
	elseif state == "Cover" then
		Crew.Drop(run)
		run.Step = "Approach"
		local car = run.Car
		for index, model in Crew.Living(context, run) do
			local spot = if car and car.Parent then Crew.Side(car, index) else nil
			context.Services.NpcService:Direct(model, spot, Config.Crew.Run, nil, nil, nil)
		end
	elseif state == "Unload" then
		halt(context, run)
	elseif state == "Foot" then
		local car = run.Car
		for index, model in run.Crew do
			alight(context, run, model, index)
		end
		for index, model in run.Aboard do
			alight(context, run, model, index + 2)
			context.Claimed[model] = run
			run.Done[model] = nil
		end
		table.clear(run.Aboard)
		if car and car.Parent then
			context.Services.VehicleService:Release(car)
			context.Services.VehicleService:Remove(car, true)
		end
		run.Car = nil
	end
end

local function unload(context: Context, run: Run, admit: (Model, any) -> ())
	local site = run.Site
	if not site then
		return
	end
	local door: CFrame = site.Door
	for index = #run.Aboard, 1, -1 do
		local model = run.Aboard[index]
		table.remove(run.Aboard, index)
		local spot = door.Position + door.LookVector * 3 + door.RightVector * (index * 2 - 3)
		local car = run.Car
		if car and car.Parent and model.Parent then
			context.Services.VehicleService:Alight(car, model, spot, -door.LookVector)
		end
		context.Claimed[model] = nil
		if model.Parent then
			admit(model, site)
		end
	end
end

function Fleet.Finish(context: Context, run: Run)
	local npcs = context.Services.NpcService
	local car = run.Car
	for _, model in run.Aboard do
		if car and car.Parent and model.Parent then
			context.Services.VehicleService:Alight(car, model, nil, nil)
		end
		context.Claimed[model] = nil
		if model.Parent then
			model:SetAttribute("Busy", nil)
			model:SetAttribute("Waiting", nil)
			npcs:Respawn(model)
		end
	end
	table.clear(run.Aboard)
	for _, model in run.Patients do
		if context.Claimed[model] == run then
			Crew.Free(context, run, model)
		end
	end
	Crew.Dismiss(context, run)
	if car and car.Parent then
		context.Services.VehicleService:Release(car)
		context.Services.VehicleService:Remove(car, true)
	end
	run.Car = nil
	local law = context.Services.LawService
	if run.Trouble and law and law.Settle then
		law:Settle(run.Trouble)
	end
	run.State = "Done"
end

local function transit(context: Context, run: Run)
	local npcs = context.Services.NpcService
	for _, model in run.Aboard do
		local body = npcs:Body(model)
		if not body then
			continue
		end
		local key, part = Triage.Next(body, true)
		if key then
			local limb = if part then model:FindFirstChild(part) else nil
			npcs:Treat(model, key, if limb and limb:IsA("BasePart") then limb else nil, nil)
		end
	end
end

function Fleet.Step(context: Context, run: Run, now: number, admit: (Model, any) -> ())
	if run.Player.Parent ~= Players then
		local next = nearest(run.Scene, tune.Reach)
		if next then
			run.Player = next
		end
	end
	local car = run.Car
	if car and car.Parent and Dispatch.Driving(run.State) then
		if context.Services.VehicleService:Chauffeur(car, run.Player) then
			run.Lost = 0
		else
			run.Lost += tune.Step
		end
	end
	if run.State == "Leave" and not run.Path then
		if board(context, run, now) then
			depart(context, run)
		end
	elseif run.State == "Leave" and now - run.StepAt >= Config.Crew.Treat then
		run.StepAt = now
		transit(context, run)
	elseif run.State == "Unload" then
		unload(context, run, admit)
	end
	local state: Dispatch.State = Dispatch.Next(run.State, facts(context, run, now))
	if state ~= run.State then
		enter(context, run, state, now)
	end
	if run.State == "Done" then
		Fleet.Finish(context, run)
	end
end

function Fleet.Stolen(context: Context, model: Model)
	for _, run in context.Runs do
		if run.Car == model then
			run.Stolen = true
		end
	end
end

return Fleet
