--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Rescue)
local Planet = require(ReplicatedStorage.Config.Planet)
local Pursuit = require(ReplicatedStorage.Law.Pursuit)
local Accidents = require(ReplicatedStorage.Rescue.Accidents)
local Roads = require(ReplicatedStorage.World.Roads)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Accident = Types.Accident

local Scene = {}
local tune = Config.Scene
local pick = Config.Pick
local flat = Vector3.new(1, 0, 1)
local map = Roads.New(Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell)
local scale = Planet.SurfaceScale

local function root(model: Model): BasePart?
	local part = model.PrimaryPart
	return if part and part.Parent then part else nil
end

local function crowded(context: Context, position: Vector3, gap: number): boolean
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local body = character and character.PrimaryPart
		if body and ((body.Position - position) * flat).Magnitude < gap then
			return true
		end
	end
	for _, accident in context.Accidents do
		if ((accident.Spot - position) * flat).Magnitude < tune.Range then
			return true
		end
	end
	return false
end

local function usable(model: Model): boolean
	return model:GetAttribute("City") == true
		and model:GetAttribute("Law") == nil
		and model:GetAttribute("Medic") == nil
		and model:GetAttribute("Accident") == nil
		and model:GetAttribute("Waiting") == nil
end

local function crossing(position: Vector3): Vector3?
	local i, k = Pursuit.Node(map, position.X / scale, position.Z / scale)
	if not i or not k then
		return nil
	end
	local node = Vector3.new((i + 0.5) * map.Cell * scale, position.Y, (k + 0.5) * map.Cell * scale)
	local offset = (node - position) * flat
	if offset.Magnitude > pick.Road or offset.Magnitude < 4 then
		return nil
	end
	return node + offset.Unit * math.min(offset.Magnitude, 30)
end

function Scene.Find(context: Context, body: BasePart, only: string?): (Model?, Accidents.Kind?)
	local npcs = context.Services.NpcService
	local at, look = body.Position, body.CFrame.LookVector * flat
	local best: Model?, score, spots = nil, math.huge, {}
	for _, model in npcs:Each() do
		local part = root(model)
		if not part or not usable(model) then
			continue
		end
		local offset = (part.Position - at) * flat
		local gap = offset.Magnitude
		if gap < pick.Near or gap > pick.Far or not npcs:Pristine(model) then
			continue
		end
		local ahead = if gap > 0 then offset.Unit:Dot(look) else 0
		local value = gap - ahead * 25
		if ahead < pick.Ahead and only == nil then
			value += 40
		end
		if value < score and not crowded(context, part.Position, pick.Clear) then
			local seated = model:GetAttribute("State") == "Bench"
			best, score = model, value
			spots =
				{ Bench = seated, Walk = not seated, Road = not seated and crossing(part.Position) ~= nil }
		end
	end
	if not best then
		return nil, nil
	end
	if only then
		local entry = Accidents.ByName[only]
		return best, entry
	end
	return best, Accidents.Pick(context.Random:NextNumber(), spots)
end

local function say(context: Context, model: Model, key: string)
	if key ~= "" then
		context.Services.NpcService:Say(model, key, true)
	end
end

local function gather(context: Context, accident: Accident)
	local npcs = context.Services.NpcService
	local spot = accident.Spot
	local found: { { Model: Model, Gap: number } } = {}
	for _, model in npcs:Each() do
		local part = root(model)
		if part and model ~= accident.Model and usable(model) and npcs:Pristine(model) then
			local gap = ((part.Position - spot) * flat).Magnitude
			if gap <= tune.Range then
				table.insert(found, { Model = model, Gap = gap })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.Gap < b.Gap
	end)
	for index = 1, math.min(tune.Watchers, #found) do
		local model = found[index].Model
		local angle = (index / tune.Watchers + context.Random:NextNumber() * 0.1) * math.pi * 2
		local ring = spot + Vector3.new(math.cos(angle), 0, math.sin(angle)) * tune.Gather
		table.insert(accident.Watchers, model)
		npcs:Errand(model, ring, function(ok: boolean)
			if ok and accident.Phase == "Down" then
				npcs:Watch(model, spot, tune.Life)
			end
		end, 2.5)
		if index == 1 then
			say(context, model, "OhNo")
		elseif index == 2 then
			npcs:Emote(model, "Point", 2, function(): Vector3?
				return spot
			end)
		end
	end
	npcs:Stimulus("Help", spot, tune.Range)
end

local function watchers(context: Context, accident: Accident, pose: string, line: string, seconds: number)
	local npcs = context.Services.NpcService
	for index, model in accident.Watchers do
		if model.Parent then
			npcs:Watch(model, accident.Spot, 0)
			npcs:Emote(model, pose, seconds)
			if index <= 2 then
				task.delay(index * 0.6, say, context, model, line)
			end
		end
	end
end

local function call(context: Context, accident: Accident)
	accident.Called = true
	local npcs = context.Services.NpcService
	for _, model in accident.Watchers do
		if model.Parent and npcs:Pristine(model) then
			npcs:Emote(model, "HoldItem", 7, function(): Vector3?
				return accident.Spot
			end)
			say(context, model, "Ambulance")
			return
		end
	end
end

function Scene.Start(context: Context, model: Model, kind: Accidents.Kind, player: Player): Accident?
	local part = root(model)
	if not part then
		return nil
	end
	local npcs = context.Services.NpcService
	context.Serial += 1
	local now = os.clock()
	local grace = tune.Grace
	local accident: Accident = {
		Id = context.Serial,
		Model = model,
		Case = Accidents.Case(kind, if context.Random:NextNumber() < 0.5 then "Left" else "Right"),
		Player = player,
		Spot = part.Position,
		Phase = "Lead",
		At = now,
		CryAt = now,
		Grace = grace[1] + (grace[2] - grace[1]) * context.Random:NextNumber(),
		Called = false,
		Watchers = {},
		Helper = nil,
		Bystander = false,
		Wrong = 0,
		Held = false,
		Ending = nil,
	}
	table.insert(context.Accidents, accident)
	if kind.Spot == "Road" then
		local far = crossing(part.Position)
		if not far then
			accident.Phase = "Over"
			return nil
		end
		model:SetAttribute("Accident", "Crossing")
		npcs:Errand(model, far, function()
			if accident.Phase == "Lead" then
				accident.Phase = "Over"
			end
		end, 3)
		return accident
	end
	model:SetAttribute("Busy", "Accident")
	if kind.Lead ~= "" then
		npcs:Emote(model, kind.Lead, math.max(kind.LeadSeconds, 0.5))
	end
	say(context, model, kind.Line)
	if kind.Comedy then
		npcs:Ragdoll(model, 2)
	end
	return accident
end

local function release(context: Context, accident: Accident)
	local model = accident.Model
	local npcs = context.Services.NpcService
	if accident.Held then
		accident.Held = false
		npcs:Hold(model, nil)
	end
	model:SetAttribute("Accident", nil)
	model:SetAttribute("Alert", nil)
	if not context.Claimed[model] then
		model:SetAttribute("Busy", nil)
		model:SetAttribute("Waiting", nil)
	end
	for _, watcher in accident.Watchers do
		if watcher.Parent then
			npcs:Watch(watcher, accident.Spot, 0)
		end
	end
end

local function reward(context: Context, accident: Accident, player: Player)
	local services = context.Services
	local npcs = services.NpcService
	if accident.Wrong == 0 then
		services.ProgressService:Feat(player, Config.Feat, 1)
	end
	if npcs.Remember then
		npcs:Remember(accident.Model, player, "Rescued", if accident.Wrong == 0 then 2 else 1)
	end
end

function Scene.End(context: Context, accident: Accident, ending: string)
	if accident.Phase == "Over" then
		return
	end
	accident.Phase, accident.Ending = "Over", ending
	release(context, accident)
	local model, kind = accident.Model, accident.Case.Kind
	local npcs = context.Services.NpcService
	local helper = accident.Helper
	if ending == "Player" and helper then
		say(context, model, if accident.Wrong == 0 then "Lifesaver" else "Thanks")
		npcs:Emote(model, "Wave", 2)
		watchers(context, accident, "Clap", "Cheer", 3)
		reward(context, accident, helper)
	elseif ending == "Bystander" then
		say(context, model, "Thanks")
		watchers(context, accident, "Clap", "Relief", 2.5)
	elseif ending == "Crew" then
		local body = npcs:Body(model)
		if body and body.Conscious then
			say(context, model, "Thanks")
		end
		watchers(context, accident, "Clap", "Relief", 2.5)
	elseif ending == "Comedy" then
		watchers(context, accident, "Laugh", "Laugh", 2)
	elseif ending == "Self" and kind.Spot ~= "Road" then
		say(context, model, "Relief")
	elseif ending == "Lost" then
		watchers(context, accident, "Mourn", "Witness", 4)
	end
end

local function lead(context: Context, accident: Accident, now: number)
	local kind = accident.Case.Kind
	if kind.Spot == "Road" then
		local body = context.Services.NpcService:Body(accident.Model)
		if body and not body.Conscious then
			accident.Case = Accidents.Case(Accidents.ByName.Struck, accident.Case.Side)
			accident.Phase, accident.At = "Down", now
			accident.Model:SetAttribute("Waiting", true)
			accident.Model:SetAttribute("Alert", true)
			gather(context, accident)
		elseif now - accident.At > tune.Crossing then
			Scene.End(context, accident, "Self")
		end
		return
	end
	if now - accident.At < kind.LeadSeconds then
		return
	end
	local npcs = context.Services.NpcService
	local body = npcs:Body(accident.Model)
	if not body then
		Scene.End(context, accident, "Gone")
		return
	end
	accident.Phase, accident.At, accident.CryAt = "Down", now, now
	Accidents.Stage(body, accident.Case, now)
	if kind.Comedy then
		watchers(context, accident, "Laugh", "Laugh", 2)
		return
	end
	local part = root(accident.Model)
	accident.Spot = if part then part.Position else accident.Spot
	accident.Model:SetAttribute("Waiting", true)
	accident.Model:SetAttribute("Accident", kind.Name)
	accident.Model:SetAttribute("Alert", true)
	if kind.Hold ~= "" then
		accident.Held = npcs:Hold(accident.Model, kind.Hold)
	end
	if kind.Name == "Scald" or kind.Name == "Shock" then
		npcs:Incident(accident.Spot, 8, 20)
	end
	gather(context, accident)
end

local function down(context: Context, accident: Accident, now: number, dt: number)
	local npcs = context.Services.NpcService
	local model = accident.Model
	local body = npcs:Body(model)
	if not body or not model.Parent then
		Scene.End(context, accident, "Gone")
		return
	end
	local case, kind = accident.Case, accident.Case.Kind
	if kind.Comedy then
		if now - accident.At >= tune.Comedy then
			Scene.End(context, accident, "Comedy")
		end
		return
	end
	Accidents.Step(body, case, dt)
	if Accidents.Fixed(body, case) then
		local ending = if accident.Helper
			then "Player"
			elseif accident.Bystander then "Bystander"
			elseif context.Claimed[model] then "Crew"
			else "Self"
		Scene.End(context, accident, ending)
		return
	elseif Accidents.Settled(body, case) then
		Scene.End(context, accident, if context.Claimed[model] then "Crew" else "Self")
		return
	elseif not body.Alive then
		Scene.End(context, accident, "Lost")
		return
	elseif now - accident.At > tune.Life then
		Scene.End(context, accident, "Self")
		return
	end
	if accident.Held and (case.Fainted or not body.Conscious) then
		accident.Held = false
		npcs:Hold(model, nil)
	end
	if body.Conscious and kind.Cry ~= "" and now - accident.CryAt >= tune.Cry then
		accident.CryAt = now
		say(context, model, kind.Cry)
	end
	if not accident.Called and now - accident.At >= tune.Call then
		call(context, accident)
	end
	if now - accident.At >= accident.Grace and not context.Claimed[model] then
		model:SetAttribute("Waiting", nil)
	end
end

function Scene.Step(context: Context, now: number, dt: number)
	for index = #context.Accidents, 1, -1 do
		local accident = context.Accidents[index]
		if accident.Phase == "Lead" then
			lead(context, accident, now)
		elseif accident.Phase == "Down" then
			down(context, accident, now, dt)
		end
		if accident.Phase == "Over" then
			table.remove(context.Accidents, index)
		end
	end
end

function Scene.Of(context: Context, model: Model): Accident?
	for _, accident in context.Accidents do
		if accident.Model == model and accident.Phase == "Down" then
			return accident
		end
	end
	return nil
end

function Scene.Aid(context: Context, model: Model, key: string, by: Player?)
	local accident = Scene.Of(context, model)
	if not accident then
		return
	end
	local cured = Accidents.Cure(accident.Case, key)
	if not by then
		accident.Bystander = accident.Bystander or (cured and not context.Claimed[model])
		return
	end
	if cured then
		accident.Helper = by
		return
	end
	accident.Wrong += 1
	local watcher = accident.Watchers[context.Random:NextInteger(1, math.max(#accident.Watchers, 1))]
	if watcher and watcher.Parent then
		say(context, watcher, "WrongAid")
	end
end

function Scene.Talked(context: Context, model: Model, player: Player, name: string)
	local accident = Scene.Of(context, model)
	if accident and accident.Case.Kind.Calm and name == "Calm" and not accident.Case.Calmed then
		accident.Case.Calmed = true
		accident.Helper = player
		if accident.Held then
			accident.Held = false
			context.Services.NpcService:Hold(model, nil)
		end
	end
end

function Scene.Clear(context: Context)
	for _, accident in context.Accidents do
		Scene.End(context, accident, "Gone")
	end
	table.clear(context.Accidents)
end

return Scene
