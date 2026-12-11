--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Rescue)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Kit = require(ReplicatedStorage.Rescue.Kit)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Triage = require(ReplicatedStorage.Rescue.Triage)
local Gear = require(script.Parent.Gear)
local Scene = require(script.Parent.Scene)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Run = Types.Run

local Crew = {}
local tune = Config.Crew
local flat = Vector3.new(1, 0, 1)
local van = Kit[Config.Vehicle]
local cot = Kit[Config.Gear.Stretcher]
local doors = van.Doors :: { Vector3 }
local hips = cot.Hips :: Vector3
local footGrip = cot.GripFoot :: Vector3
local headGrip = cot.GripHead :: Vector3
local tail = van.Center.Z + van.Size.Z / 2 + 2
local span = (footGrip - headGrip).Magnitude + tune.Hold * 2
local supine = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))

local function root(model: Model?): BasePart?
	local part = model and model.Parent and model.PrimaryPart
	return if part and part.Parent then part else nil
end

local function gap(a: Vector3, b: Vector3): number
	return ((a - b) * flat).Magnitude
end

function Crew.Living(context: Context, run: Run): { Model }
	local npcs = context.Services.NpcService
	local list = {}
	for _, model in run.Crew do
		local body = model.Parent and npcs:Body(model)
		if body and body.Alive then
			table.insert(list, model)
		end
	end
	return list
end

local function base(car: Model): CFrame
	local chassis = car.PrimaryPart :: BasePart
	local row = Vehicles.Rows[car.Name]
	return chassis.CFrame * CFrame.new(0, -(if row then row.Chassis[4] else 0), 0)
end

function Crew.Rear(car: Model): (Vector3, Vector3)
	local frame = base(car)
	return (frame * CFrame.new(0, 0, tail)).Position, frame.LookVector
end

function Crew.Side(car: Model, index: number): (Vector3, Vector3)
	local frame = base(car)
	local door = doors[math.min(index, #doors)]
	local spot = frame * CFrame.new(door + Vector3.zAxis * math.max(index - #doors, 0) * 2.5)
	return spot.Position, frame.RightVector * (if door.X < 0 then -1 else 1)
end

function Crew.Hire(context: Context, spot: Vector3, staff: boolean): Model?
	local names = if staff then Config.Gear.Staff else Config.Gear.Crew
	local title = if staff then Config.Titles.Staff else Config.Titles.Crew
	return context.Services.NpcService:Hire(spot, title, function(model: Model)
		Gear.Dress(model, names)
	end)
end

function Crew.Claim(context: Context, run: Run, model: Model)
	context.Claimed[model] = run
	model:SetAttribute("Waiting", true)
	model:SetAttribute("Busy", "Rescue")
end

function Crew.Free(context: Context, run: Run, model: Model)
	if context.Claimed[model] == run then
		context.Claimed[model] = nil
	end
	run.Done[model] = true
	if model.Parent then
		model:SetAttribute("Waiting", nil)
		model:SetAttribute("Busy", nil)
	end
end

local function direct(
	context: Context,
	model: Model,
	goal: Vector3?,
	speed: number?,
	face: Vector3?,
	pose: string?
)
	context.Services.NpcService:Direct(model, goal, speed, face, pose, nil)
end

local function say(context: Context, model: Model?, key: string)
	if model and model.Parent then
		context.Services.NpcService:Say(model, key, true)
	end
end

local function nearPlayer(position: Vector3, reach: number): Player?
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local body = character and character.PrimaryPart
		if body and gap(body.Position, position) <= reach then
			return player
		end
	end
	return nil
end

local function pickPatient(context: Context, run: Run): Model?
	local npcs = context.Services.NpcService
	local list: { Triage.Patient } = {}
	for _, model in run.Patients do
		local body = not run.Done[model] and model.Parent and npcs:Body(model)
		if body then
			table.insert(list, {
				Model = model,
				Trouble = Body.Trouble(body),
				Heart = body.HeartStopped,
				Conscious = body.Conscious,
				Oxygen = body.Oxygen,
				Blood = body.Blood,
			})
		elseif not run.Done[model] then
			Crew.Free(context, run, model)
		end
	end
	local first = Triage.Order(list)[1] or list[1]
	return if first then first.Model else nil
end

local function dropStretcher(run: Run)
	local stretcher = run.Stretcher
	if stretcher then
		run.Stretcher = nil
		if stretcher.Weld then
			stretcher.Weld:Destroy()
		end
		stretcher.Carrier:Destroy()
	end
end

local function makeStretcher(context: Context, run: Run, at: Vector3, look: Vector3, holder: BasePart)
	local carrier = Instance.new("Part")
	carrier.Name = "Stretcher"
	carrier.Size = Vector3.new(1, 0.2, 1)
	carrier.Transparency = 1
	carrier.Anchored = true
	carrier.CanCollide = false
	carrier.CanQuery = false
	carrier.CanTouch = false
	carrier.CFrame = CFrame.lookAlong(at, look)
	carrier.Parent = context.Folder
	local prop = Gear.Prop(Config.Gear.Stretcher, carrier.CFrame, carrier)
	if prop then
		for _, part in prop:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = carrier
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	run.Stretcher =
		{ Carrier = carrier :: BasePart, Prop = prop, Weld = nil, Drop = holder.Position.Y - at.Y }
end

local function lift(context: Context, run: Run, patient: Model): boolean
	local stretcher = run.Stretcher
	local body = root(patient)
	if not stretcher or not body then
		return false
	end
	context.Services.NpcService:Ragdoll(patient, 1)
	patient:SetAttribute("Busy", "Stretcher")
	local torso = patient:FindFirstChild("UpperTorso")
	local back = (if torso and torso:IsA("BasePart") then torso.Size.Z else body.Size.Z) / 2
	patient:PivotTo(stretcher.Carrier.CFrame * CFrame.new(hips + Vector3.yAxis * back) * supine)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = stretcher.Carrier
	weld.Part1 = body
	weld.Parent = stretcher.Carrier
	stretcher.Weld = weld
	return true
end

local function settle(run: Run, patient: Model, fixed: boolean, context: Context)
	local accident = Scene.Of(context, patient)
	Crew.Free(context, run, patient)
	if fixed and accident then
		Scene.End(context, accident, "Crew")
	elseif fixed then
		say(context, patient, "Thanks")
	end
	run.Patient, run.Step = nil, "Next"
end

local function load(context: Context, run: Run, patient: Model)
	local car = run.Car
	dropStretcher(run)
	if car and context.Services.VehicleService:Board(car, patient, false) then
		table.insert(run.Aboard, patient)
		run.Done[patient] = true
		patient:SetAttribute("Busy", "Rescue")
		local accident = Scene.Of(context, patient)
		if accident then
			Scene.End(context, accident, "Crew")
		end
	else
		Crew.Free(context, run, patient)
	end
	run.Patient, run.Step = nil, "Next"
end

local function approach(context: Context, run: Run, crew: { Model }, spot: Vector3, now: number)
	local arrived = false
	for index, model in crew do
		local side = if index == 1 then -2.2 else 2.2
		local goal = spot + Vector3.new(side, 0, if index == 1 then 0 else 1)
		direct(context, model, goal, tune.Run, spot, nil)
		local body = root(model)
		arrived = arrived or (body ~= nil and gap(body.Position, spot) <= tune.Reach + 2.5)
	end
	if not arrived then
		return
	end
	run.Step, run.StepAt = "Treat", now
	local player = nearPlayer(spot, 7)
	local patient = run.Patient
	if player and patient and context.Aid[patient] == player then
		say(context, crew[1], "Handover")
	elseif player then
		say(context, crew[1], "MakeWay")
	else
		say(context, crew[1], "Assess")
	end
end

local function transport(context: Context, run: Run, crew: { Model }, patient: Model, now: number)
	local car = run.Car
	if not car or not car.Parent then
		settle(run, patient, false, context)
		return
	end
	local rear, look = Crew.Rear(car)
	local carrier = crew[#crew]
	local body = root(carrier)
	local spot = root(patient)
	if run.Step == "Fetch" then
		direct(context, carrier, rear, tune.Run, rear + look * -4, nil)
		if body and gap(body.Position, rear) <= tune.Reach + 1 then
			makeStretcher(context, run, rear - look * (footGrip.Z + tune.Hold), -look, body)
			run.Step = "Bring"
		end
	elseif run.Step == "Bring" and spot then
		direct(context, carrier, spot.Position, tune.Walk, spot.Position, nil)
		if body and gap(body.Position, spot.Position) <= tune.Reach + 1.5 then
			run.Step, run.StepAt = "Lift", now
			for _, model in crew do
				direct(context, model, nil, nil, spot.Position, "Kneel")
			end
			say(context, crew[1], "Lift")
		end
	elseif run.Step == "Lift" and now - run.StepAt >= tune.Lift then
		if lift(context, run, patient) then
			run.Step = "Wheel"
		else
			settle(run, patient, false, context)
		end
	elseif run.Step == "Wheel" then
		local tailGoal = rear - look * span
		for _, model in crew do
			direct(context, model, if model == carrier then tailGoal else rear, tune.Walk, nil, nil)
		end
		if body and gap(body.Position, tailGoal) <= tune.Reach + 1.5 then
			load(context, run, patient)
		end
	end
end

local function treat(context: Context, run: Run, crew: { Model }, patient: Model, now: number)
	local npcs = context.Services.NpcService
	local body = npcs:Body(patient)
	local spot = root(patient)
	if not body or not spot then
		Crew.Free(context, run, patient)
		run.Patient, run.Step = nil, "Next"
		return
	end
	if now - run.StepAt < tune.Treat then
		return
	end
	run.StepAt = now
	local key, part, pose = Triage.Next(body, run.Dosed)
	if key and run.Rounds < tune.Rounds then
		run.Rounds += 1
		run.Dosed = run.Dosed or key == "Adrenaline"
		local limb = if part then patient:FindFirstChild(part) else nil
		npcs:Treat(patient, key, if limb and limb:IsA("BasePart") then limb else nil, nil)
		for index, model in crew do
			direct(context, model, nil, nil, spot.Position, if index == 1 then pose else "Kneel")
		end
		return
	end
	if body.Alive and body.Conscious and Body.Trouble(body) == 0 then
		settle(run, patient, true, context)
	elseif run.Car and (body.Alive or Body.Revivable(body)) then
		run.Step = "Fetch"
	else
		for _, model in crew do
			direct(context, model, nil, nil, spot.Position, if body.Alive then "" else "Mourn")
		end
		settle(run, patient, false, context)
	end
end

local function current(context: Context, run: Run): Model?
	local patient = run.Patient
	if patient and not run.Done[patient] and patient.Parent then
		return patient
	end
	dropStretcher(run)
	local picked = pickPatient(context, run)
	run.Patient, run.Step, run.Rounds, run.Dosed = picked, "Approach", 0, false
	return picked
end

function Crew.Step(context: Context, run: Run, now: number)
	local crew = Crew.Living(context, run)
	local patient = if #crew > 0 then current(context, run) else nil
	if not patient then
		return
	end
	local spot = root(patient)
	if not spot then
		Crew.Free(context, run, patient)
		run.Patient = nil
		return
	end
	if run.Step == "Approach" then
		approach(context, run, crew, spot.Position, now)
	elseif run.Step == "Treat" then
		treat(context, run, crew, patient, now)
	else
		transport(context, run, crew, patient, now)
	end
end

function Crew.Frame(context: Context, run: Run)
	local stretcher = run.Stretcher
	if not stretcher or (run.Step ~= "Bring" and run.Step ~= "Wheel") then
		return
	end
	local crew = Crew.Living(context, run)
	local back, front = root(crew[#crew]), root(crew[1])
	if not back then
		return
	end
	local along = back.CFrame.LookVector * flat
	if run.Step == "Wheel" and front and front ~= back then
		local between = (front.Position - back.Position) * flat
		along = if between.Magnitude > 2 then between else along
	end
	if along.Magnitude < 0.1 then
		return
	end
	local ground = back.Position - Vector3.yAxis * stretcher.Drop
	stretcher.Carrier.CFrame = CFrame.lookAlong(ground + along.Unit * (footGrip.Z + tune.Hold), along.Unit)
end

function Crew.Drop(run: Run)
	dropStretcher(run)
end

function Crew.Dismiss(context: Context, run: Run)
	local npcs = context.Services.NpcService
	dropStretcher(run)
	for _, model in run.Crew do
		if model.Parent then
			model:SetAttribute("Despawn", true)
			task.delay(1, function()
				if model.Parent then
					npcs:Remove(model)
				end
			end)
		end
	end
	table.clear(run.Crew)
end

return Crew
