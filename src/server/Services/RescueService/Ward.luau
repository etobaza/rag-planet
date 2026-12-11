--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Rescue)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Triage = require(ReplicatedStorage.Rescue.Triage)
local Hospital = require(ReplicatedStorage.World.Hospital)
local Crew = require(script.Parent.Crew)
local Scene = require(script.Parent.Scene)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Job = Types.Job
type Site = Hospital.Site

local Ward = {}
local tune = Config.Hospital
local flat = Vector3.new(1, 0, 1)

local function gap(a: Vector3, b: Vector3): number
	return ((a - b) * flat).Magnitude
end

local function root(model: Model?): BasePart?
	local part = model and model.Parent and model.PrimaryPart
	return if part and part.Parent then part else nil
end

local function near(position: Vector3, reach: number): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local body = character and character.PrimaryPart
		if body and gap(body.Position, position) <= reach then
			return true
		end
	end
	return false
end

local function outside(door: CFrame, offset: number): Vector3
	return door.Position + door.LookVector * 3 + door.RightVector * offset
end

local function hide(model: Model): { [BasePart]: { boolean } }
	local solid = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			solid[part] = { part.CanCollide, part.CanQuery, part.CanTouch }
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	return solid
end

local function show(solid: { [BasePart]: { boolean } })
	for part, flags in solid do
		if part.Parent then
			part.CanCollide, part.CanQuery, part.CanTouch = flags[1], flags[2], flags[3]
		end
	end
end

local function welcome(context: Context, model: Model, by: Player?, before: number)
	local services = context.Services
	local npcs = services.NpcService
	model:SetAttribute("Despawn", nil)
	npcs:Say(model, "Discharged", true)
	npcs:Emote(model, "Wave", 2)
	if by and by.Parent == Players then
		services.ProgressService:Rescue(by, model, before)
	end
end

function Ward.Admit(context: Context, model: Model, site: Site, by: Player?, before: number)
	local npcs = context.Services.NpcService
	local accident = Scene.Of(context, model)
	if accident then
		Scene.End(context, accident, "Crew")
	end
	for _, attribute in { "Busy", "Waiting", "Alert", "Accident" } do
		model:SetAttribute(attribute, nil)
	end
	local fresh = npcs:Respawn(model)
	if not fresh then
		return
	end
	local spots = site.Wait
	if not npcs:Relocate(fresh, spots[#context.Admitted % #spots + 1].Position) then
		welcome(context, fresh, by, before)
		return
	end
	fresh:SetAttribute("Despawn", true)
	fresh:SetAttribute("Busy", "Admitted")
	fresh:SetAttribute("Waiting", true)
	fresh:SetAttribute("Admitted", true)
	table.insert(context.Admitted, {
		Model = fresh,
		At = os.clock(),
		Door = site.Door,
		By = by,
		Before = before,
		Solid = hide(fresh),
	})
end

local function discharge(context: Context, index: number)
	local patient = table.remove(context.Admitted, index) :: Types.Patient
	local model = patient.Model
	if not model.Parent then
		return
	end
	show(patient.Solid)
	for _, attribute in { "Busy", "Waiting", "Admitted" } do
		model:SetAttribute(attribute, nil)
	end
	context.Services.NpcService:Relocate(model, outside(patient.Door, context.Random:NextNumber(-3, 3)))
	welcome(context, model, patient.By, patient.Before)
end

local function tendable(context: Context, model: Model): boolean
	return model:GetAttribute("City") == true
		and model:GetAttribute("Medic") == nil
		and model:GetAttribute("Law") == nil
		and model:GetAttribute("Admitted") == nil
		and model:GetAttribute("Riding") == nil
		and model:GetAttribute("Mode") ~= "Held"
		and context.Claimed[model] == nil
		and not context.Tended[model]
end

local function free(context: Context, job: Job)
	local patient = job.Patient
	job.Patient = nil
	if patient then
		context.Tended[patient] = nil
		if patient.Parent then
			patient:SetAttribute("Waiting", nil)
			patient:SetAttribute("Busy", nil)
		end
	end
end

local function hire(context: Context, site: Site): { Model }
	local staff = {}
	for index = 1, tune.Staff do
		local home = outside(site.Door, (index - (tune.Staff + 1) / 2) * 4)
		local nurse = Crew.Hire(context, home, true)
		if nurse then
			table.insert(staff, nurse)
			context.Jobs[nurse] = {
				Patient = nil,
				At = 0,
				Rounds = 0,
				Dosed = false,
				Home = home,
				Face = home + site.Door.LookVector,
			}
		end
	end
	return staff
end

local function dismiss(context: Context, staff: { Model })
	local npcs = context.Services.NpcService
	for _, nurse in staff do
		local job = context.Jobs[nurse]
		if job then
			free(context, job)
			context.Jobs[nurse] = nil
		end
		if nurse.Parent then
			nurse:SetAttribute("Despawn", true)
			task.delay(1, function()
				if nurse.Parent then
					npcs:Remove(nurse)
				end
			end)
		end
	end
end

local function assign(context: Context, site: Site, staff: { Model })
	local idle = false
	for _, nurse in staff do
		local job = context.Jobs[nurse]
		idle = idle or (job ~= nil and not job.Patient)
	end
	if not idle then
		return
	end
	local npcs = context.Services.NpcService
	for _, model in npcs:Each() do
		local part = root(model)
		local body = part
			and gap(part.Position, site.Center) <= site.Reach
			and tendable(context, model)
			and npcs:Body(model)
		if not part or not body or Body.Trouble(body) == 0 then
			continue
		end
		local best, distance = nil, math.huge
		for _, nurse in staff do
			local job = context.Jobs[nurse]
			local spot = root(nurse)
			if job and spot and not job.Patient and gap(spot.Position, part.Position) < distance then
				best, distance = job, gap(spot.Position, part.Position)
			end
		end
		if not best then
			return
		end
		best.Patient, best.Rounds, best.Dosed, best.At = model, 0, false, 0
		context.Tended[model] = model
		model:SetAttribute("Waiting", true)
		model:SetAttribute("Busy", "Rescue")
	end
end

local function work(context: Context, site: Site, nurse: Model, job: Job, now: number)
	local npcs = context.Services.NpcService
	local patient = job.Patient
	local spot = root(patient)
	local body = patient and npcs:Body(patient)
	local own = root(nurse)
	if not patient or not spot or not body or not own then
		free(context, job)
		npcs:Direct(nurse, job.Home, Config.Crew.Walk, job.Face, nil, nil)
		return
	end
	if gap(own.Position, spot.Position) > Config.Crew.Reach + 1.5 then
		npcs:Direct(nurse, spot.Position, Config.Crew.Run, spot.Position, nil, nil)
		return
	end
	if now - job.At < Config.Crew.Treat then
		return
	end
	job.At = now
	local key, part, pose = Triage.Next(body, job.Dosed)
	if key and job.Rounds < Config.Crew.Rounds then
		job.Rounds += 1
		job.Dosed = job.Dosed or key == "Adrenaline"
		local limb = if part then patient:FindFirstChild(part) else nil
		npcs:Treat(patient, key, if limb and limb:IsA("BasePart") then limb else nil, nil)
		npcs:Direct(nurse, nil, nil, spot.Position, pose, nil)
		return
	end
	free(context, job)
	local accident = Scene.Of(context, patient)
	if body.Alive and Body.Trouble(body) == 0 and accident then
		Scene.End(context, accident, "Crew")
	elseif body.Alive and Body.Trouble(body) == 0 then
		npcs:Say(patient, "Thanks", true)
	elseif body.Alive or Body.Revivable(body) then
		npcs:Direct(nurse, nil, nil, spot.Position, nil, "Lift")
		Ward.Admit(context, patient, site, nil, 0)
	end
end

local function delivered(context: Context, site: Site)
	local npcs = context.Services.NpcService
	local services = context.Services
	for model, player in context.Held do
		local part = root(model)
		if not part or model:GetAttribute("Mode") ~= "Held" then
			context.Held[model] = nil
			continue
		end
		if gap(part.Position, site.Door.Position) > tune.Door then
			continue
		end
		local before = services.ProgressService:Trouble(model)
		if before <= 0 then
			continue
		end
		context.Held[model] = nil
		npcs:Release(model, player)
		services.ProgressService:Feat(player, Config.Feat, 1)
		if npcs.Remember then
			npcs:Remember(model, player, "Rescued", 2)
		end
		local staff = context.Staff[site]
		local nurse = staff and staff[1]
		if nurse and nurse.Parent then
			npcs:Say(nurse, "Handover", true)
		end
		Ward.Admit(context, model, site, player, before)
	end
end

function Ward.Step(context: Context, now: number)
	for index = #context.Admitted, 1, -1 do
		local patient = context.Admitted[index]
		if not patient.Model.Parent then
			table.remove(context.Admitted, index)
		elseif now - patient.At >= tune.Stay then
			discharge(context, index)
		end
	end
	for _, site in Hospital.Sites do
		local staff = context.Staff[site]
		local woken = near(site.Center, tune.Wake)
		if woken and not staff then
			staff = hire(context, site)
			context.Staff[site] = staff
		elseif staff and not near(site.Center, tune.Wake + 40) then
			dismiss(context, staff)
			context.Staff[site] = nil
			continue
		end
		if not staff then
			continue
		end
		delivered(context, site)
		assign(context, site, staff)
		for _, nurse in staff do
			local job = context.Jobs[nurse]
			if job and nurse.Parent then
				work(context, site, nurse, job, now)
			end
		end
	end
end

function Ward.Clear(context: Context)
	for site, staff in context.Staff do
		dismiss(context, staff)
		context.Staff[site] = nil
	end
	for _, patient in context.Admitted do
		local model = patient.Model
		show(patient.Solid)
		if model.Parent then
			for _, attribute in { "Busy", "Waiting", "Admitted", "Despawn" } do
				model:SetAttribute(attribute, nil)
			end
		end
	end
	table.clear(context.Admitted)
end

return Ward
