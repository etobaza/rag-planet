--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anatomy = require(ReplicatedStorage.Sandbox.Anatomy)
local Book = require(ReplicatedStorage.Progress.Book)
local Progress = require(ReplicatedStorage.Config.Progress)
local Stunts = require(script.Parent.Stunts)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Flight = Types.Flight

local Flights = {}
local config = Progress.Flight
local landings: { [string]: string } = { Splat = "Splat", Smash = "SmashThrough" }
local limp: { [any]: boolean } = { Down = true, Dead = true, Frozen = true }
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude

local function torsoOf(model: Model): BasePart?
	local part = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function clearance(model: Model, torso: BasePart, reach: number): number?
	ground.FilterDescendantsInstances = { model.Parent or model }
	local hit = workspace:Raycast(torso.Position, Vector3.new(0, -reach, 0), ground)
	return if hit then hit.Distance else nil
end

local function fractures(context: Context, model: Model): number
	local body = context.Services.NpcService:Body(model)
	if not body then
		return 0
	end
	local count = 0
	for part, damage in body.Bones do
		local segment = Anatomy.Get(part)
		if segment and damage >= segment.Bone then
			count += 1
		end
	end
	return count
end

local function witnesses(context: Context, subject: Model, point: Vector3): number
	local count = 0
	for _, model in context.Services.NpcService:Each() do
		local root = model:FindFirstChild("HumanoidRootPart")
		if
			model == subject
			or model:GetAttribute("Awake") ~= true
			or not root
			or not root:IsA("BasePart")
		then
			continue
		end
		local offset = point - root.Position
		local distance = offset.Magnitude
		if
			distance > 0.1
			and distance <= config.Witness
			and root.CFrame.LookVector:Dot(offset / distance) >= config.Facing
		then
			count += 1
		end
	end
	return count
end

local function find(context: Context, model: Model): (Flight?, number)
	for index, flight in context.Flights do
		if flight.Model == model then
			return flight, index
		end
	end
	return nil, 0
end

local function remove(context: Context, index: number)
	local list = context.Flights
	list[index] = list[#list]
	list[#list] = nil
end

local function airborne(flight: Flight): boolean
	return clearance(flight.Model, flight.Torso, config.Juggle) == nil
end

local function juggle(flight: Flight, player: Player, now: number)
	flight.JuggleAt = now
	flight.Juggles += 1
	flight.By = player
end

local function finish(context: Context, flight: Flight)
	local player = flight.By
	if not player.Parent then
		return
	end
	local model = flight.Model
	local present = model.Parent ~= nil
	local far, top = math.round(flight.Far), math.round(flight.Top)
	if far >= config.Distance then
		local bonus = {
			Witnesses = witnesses(context, model, flight.Last),
			Model = if present then model else nil,
		}
		Stunts.Report(context, player, "Fling" .. flight.Source, far, bonus)
	end
	if flight.Source ~= "Tool" and far >= config.Throw then
		Stunts.Report(context, player, "Throw", 1, nil)
	elseif flight.Tool == "Bat" and far >= config.HomeRun then
		Stunts.Report(context, player, "HomeRun", 1, nil)
	end
	if top >= config.Height then
		Stunts.Report(context, player, "Height", top, nil)
	end
	if flight.Tool == "PushGun" and top > 0 then
		Stunts.Report(context, player, "PushLaunch", top, nil)
	end
	local breaks = if present then fractures(context, model) - flight.Breaks else 0
	if breaks > 0 then
		Stunts.Report(context, player, "Bones", breaks, nil)
	end
	if flight.Juggles >= 2 then
		Stunts.Report(context, player, "Juggle", flight.Juggles, nil)
	end
end

local function sample(context: Context, flight: Flight, dt: number)
	local torso = flight.Torso
	local at = torso.Position
	flight.Last = at
	flight.Top = math.max(flight.Top, at.Y - flight.Start.Y)
	flight.Far = math.max(flight.Far, ((at - flight.Start) * Vector3.new(1, 0, 1)).Magnitude)
	flight.Still = if torso.AssemblyLinearVelocity.Magnitude < config.Settle then flight.Still + dt else 0
	local hazard = flight.Model:GetAttribute("Hazard")
	if type(hazard) == "string" and hazard ~= flight.Hazard then
		flight.Hazard = hazard
		local kind = Progress.HazardStunts[hazard]
		if kind then
			Stunts.Report(context, flight.By, kind, 1, nil)
		end
	end
end

function Flights.Launch(context: Context, player: Player, model: Model, source: string, tool: string?)
	local now = os.clock()
	context.Launches[model] = { By = player, At = now }
	local flight, index = find(context, model)
	if flight then
		if now - flight.JuggleAt < config.JuggleGap then
			return
		end
		if airborne(flight) then
			juggle(flight, player, now)
			flight.Source, flight.Tool = source, tool
			return
		end
		remove(context, index)
		finish(context, flight)
	end
	local torso = torsoOf(model)
	if not torso or not limp[model:GetAttribute("Mode")] or #context.Flights >= config.Limit then
		return
	end
	local hazard = model:GetAttribute("Hazard")
	table.insert(context.Flights, {
		Model = model,
		Torso = torso,
		By = player,
		Source = source,
		Tool = tool,
		Start = torso.Position,
		Last = torso.Position,
		Top = 0,
		Far = 0,
		Still = 0,
		Born = now,
		Breaks = fractures(context, model),
		Juggles = 0,
		JuggleAt = now,
		Hazard = if type(hazard) == "string" then hazard else nil,
	})
end

function Flights.Hit(context: Context, model: Model, player: Player)
	local now = os.clock()
	local flight = find(context, model)
	if flight and now - flight.JuggleAt >= config.JuggleGap and airborne(flight) then
		juggle(flight, player, now)
	end
end

function Flights.Grab(context: Context, player: Player, model: Model)
	local flight, index = find(context, model)
	if flight then
		remove(context, index)
		if flight.Juggles >= 2 then
			Stunts.Report(context, flight.By, "Juggle", flight.Juggles, nil)
		end
	end
	local torso = torsoOf(model)
	local fall = if torso then torso.AssemblyLinearVelocity.Y else 0
	if not torso or fall > -config.Catch then
		return
	end
	local height = clearance(model, torso, 1000)
	if not height or height < config.CatchHeight then
		return
	end
	Stunts.Report(context, player, "Catch", 1, nil)
	Stunts.Report(context, player, "CatchScore", math.round(height), {
		Late = Book.Impact(height, fall, workspace.Gravity),
		Model = model,
		Witnesses = witnesses(context, model, torso.Position),
	})
end

function Flights.Landed(context: Context, model: Model, kind: string)
	local stunt = landings[kind]
	local launch = context.Launches[model]
	if stunt and launch and os.clock() - launch.At <= config.Credit then
		Stunts.Report(context, launch.By, stunt, 1, nil)
	end
end

function Flights.Step(context: Context, dt: number)
	debug.profilebegin("Sandbox Progress flights")
	local now = os.clock()
	local list = context.Flights
	for index = #list, 1, -1 do
		local flight = list[index]
		local model = flight.Model
		local gone = model.Parent == nil or flight.Torso.Parent ~= model
		local mode = model:GetAttribute("Mode")
		local held = not gone and mode == "Held"
		if not gone and not held then
			sample(context, flight, dt)
		end
		local age = now - flight.Born
		local risen = not gone and not held and not limp[mode]
		if
			gone
			or held
			or risen
			or age > config.Seconds
			or (flight.Still >= config.Still and age >= config.MinAge)
		then
			remove(context, index)
			if not held then
				finish(context, flight)
			end
		end
	end
	debug.profileend()
end

return Flights
