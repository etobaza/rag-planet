--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Config.Rescue)
local Accidents = require(ReplicatedStorage.Rescue.Accidents)
local Pacing = require(ReplicatedStorage.Rescue.Pacing)
local Cruising = require(ReplicatedStorage.Utils.Cruising)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local Crew = require(script.Crew)
local Fleet = require(script.Fleet)
local Gear = require(script.Gear)
local Scene = require(script.Scene)
local Types = require(script.Types)
local Ward = require(script.Ward)

type Context = Types.Context

local RescueService = {
	Name = "RescueService",
}

local services: { [string]: any } = {}
local context: Context
local connections: { RBXScriptConnection } = {}
local thread: thread?
local frame: RBXScriptConnection?
local pacedAt, scannedAt, steppedAt, last = 0, 0, 0, os.clock()

local function body(player: Player): BasePart?
	local character = player.Character
	local part = character and character.PrimaryPart
	return if part and part.Parent then part else nil
end

local function sense(player: Player, part: BasePart): Pacing.Sense
	local fought = context.Fought[player]
	return {
		Enabled = services.ProgressService:Setting(player, "Accidents") ~= false,
		Walking = player:GetAttribute("Walking") == true and services.VehicleService:Occupied(player) == nil,
		Cruising = Cruising(player, part),
		Wanted = (tonumber(player:GetAttribute("Stars")) or 0) > 0,
		Fought = if fought then fought.At else -math.huge,
		Speed = part.AssemblyLinearVelocity.Magnitude,
	}
end

local function pace(now: number)
	for _, player in Players:GetPlayers() do
		local part = body(player)
		if not part then
			continue
		end
		local walker = context.Walkers[player]
		if not walker then
			walker = Pacing.New(now)
			context.Walkers[player] = walker
		end
		local active = #context.Accidents
		if not Pacing.Due(walker, sense(player, part), now, active, context.Random:NextNumber()) then
			continue
		end
		local model, kind = Scene.Find(context, part, nil)
		if model and kind and Scene.Start(context, model, kind, player) then
			Pacing.Fired(walker, now, context.Random:NextNumber())
		end
	end
end

local function admit(model: Model, site: any)
	Ward.Admit(context, model, site, nil, 0)
end

local function stretchers(): boolean
	for _, run in context.Runs do
		if run.Stretcher then
			return true
		end
	end
	return false
end

local function onFrame()
	for _, run in context.Runs do
		Crew.Frame(context, run)
	end
end

local function step(now: number, dt: number)
	if now - pacedAt >= Config.Rest then
		pacedAt = now
		pace(now)
	end
	if #context.Accidents > 0 then
		Scene.Step(context, now, dt)
	end
	if now - scannedAt >= Config.Dispatch.Step then
		scannedAt = now
		Fleet.Scan(context, now)
		Ward.Step(context, now)
	end
	local slow = now - steppedAt >= Config.Dispatch.Step
	if slow then
		steppedAt = now
	end
	for index = #context.Runs, 1, -1 do
		local run = context.Runs[index]
		if slow then
			Fleet.Step(context, run, now, admit)
		end
		if run.State == "Done" then
			table.remove(context.Runs, index)
		elseif run.State == "Work" or run.State == "Foot" then
			Crew.Step(context, run, now)
		end
	end
	local need = stretchers()
	if need and not frame then
		frame = RunService.Heartbeat:Connect(onFrame)
	elseif not need and frame then
		frame:Disconnect()
		frame = nil
	end
end

local function busy(): boolean
	return #context.Accidents > 0 or #context.Runs > 0 or #context.Admitted > 0 or next(context.Tended) ~= nil
end

local function loop()
	while true do
		local now = os.clock()
		local dt = math.min(now - last, 1)
		last = now
		if #Players:GetPlayers() > 0 or busy() then
			step(now, dt)
		end
		task.wait(if busy() then Config.Tick else Config.Rest)
	end
end

local function aided(model: Model, key: string, by: Player?)
	if by then
		context.Aid[model] = by
	end
	Scene.Aid(context, model, key, by)
end

local function saved(model: Model, by: Player?)
	local accident = Scene.Of(context, model)
	if accident and by then
		accident.Helper = by
	end
end

local function struck(_model: Model, by: Player?)
	local part = by and body(by)
	if by and part then
		context.Fought[by] = { At = os.clock(), Position = part.Position }
	end
end

local function grabbed(model: Model, player: Player?)
	if player then
		context.Held[model] = player
	end
end

local function stolen(model: Model, by: Player?)
	if by then
		Fleet.Stolen(context, model)
	end
end

local function removing(player: Player)
	context.Walkers[player] = nil
	context.Fought[player] = nil
	for model, holder in context.Held do
		if holder == player then
			context.Held[model] = nil
		end
	end
	for model, helper in context.Aid do
		if helper == player then
			context.Aid[model] = nil
		end
	end
end

local function connect(signal: any, handler: (...any) -> ())
	if signal then
		table.insert(connections, signal:Connect(handler))
	end
end

function RescueService.Init(_self: any, registry: { [string]: any })
	services = registry
	context = {
		Services = registry,
		Random = Random.new(),
		Accidents = {},
		Runs = {},
		Walkers = {},
		Fought = {},
		Held = {},
		Aid = {},
		Seen = {},
		Claimed = {},
		Admitted = {},
		Staff = {},
		Jobs = {},
		Tended = {},
		Folder = nil,
		Serial = 0,
	}
end

function RescueService.Start(_self: any)
	Gear.Preload()
	context.Folder = Folders.Get("Rescue")
	local npcs = services.NpcService
	connect(npcs.Treated, aided)
	connect(npcs.Saved, saved)
	connect(npcs.Talked, function(model: Model, player: Player, name: string)
		Scene.Talked(context, model, player, name)
	end)
	connect(npcs.Struck, struck)
	connect(npcs.Grabbed, grabbed)
	connect(services.VehicleService.Driven, stolen)
	connect(services.VehicleService.Wrecked, function(model: Model)
		Fleet.Stolen(context, model)
	end)
	table.insert(connections, Players.PlayerRemoving:Connect(removing))
	thread = task.spawn(loop)
end

function RescueService.Destroy(_self: any)
	if thread then
		task.cancel(thread)
		thread = nil
	end
	if frame then
		frame:Disconnect()
		frame = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, run in context.Runs do
		Fleet.Finish(context, run)
	end
	table.clear(context.Runs)
	Scene.Clear(context)
	Ward.Clear(context)
	local folder = context.Folder
	if folder then
		folder:ClearAllChildren()
	end
end

local function firstPlayer(): (Player?, BasePart?)
	for _, player in Players:GetPlayers() do
		local part = body(player)
		if part then
			return player, part
		end
	end
	return nil, nil
end

function RescueService.Force(_self: any, kindName: string?, model: Model?): string
	local player, part = firstPlayer()
	if not player or not part then
		return "no player"
	end
	local kind = if kindName then Accidents.ByName[kindName] else nil
	if kindName and not kind then
		return `unknown kind {kindName}`
	end
	local target = model
	if not target then
		local found, picked = Scene.Find(context, part, kindName)
		target, kind = found, kind or picked
	end
	if not target or not kind then
		return "no dummy"
	end
	local accident = Scene.Start(context, target, kind, player)
	return if accident then `{kind.Name} on {target.Name}` else "start failed"
end

function RescueService.Send(_self: any, model: Model?): string
	local player, part = firstPlayer()
	if not player or not part then
		return "no player"
	end
	local target = model
	if not target then
		local best = math.huge
		for _, candidate in services.NpcService:Each() do
			local state = services.NpcService:Body(candidate)
			local spot = candidate.PrimaryPart
			if
				state
				and spot
				and not context.Claimed[candidate]
				and candidate:GetAttribute("Medic") == nil
			then
				local gap = (spot.Position - part.Position).Magnitude
				local hurt = state.Alive == false or not state.Conscious or state.HeartStopped
				if gap < best and (hurt or gap < 30) then
					target, best = candidate, gap
				end
			end
		end
	end
	local spot = target and target.PrimaryPart
	if not target or not spot then
		return "no dummy"
	end
	local run = Fleet.Send(context, { target }, player, spot.Position)
	return `run {run.Id} {run.State} car={run.Car ~= nil}`
end

function RescueService.Stats(_self: any): { [string]: any }
	local states: { [string]: number } = {}
	local detail = {}
	for _, run in context.Runs do
		states[run.State] = (states[run.State] or 0) + 1
		local car = run.Car and run.Car.PrimaryPart
		local at = if car then `{math.round(car.Position.X)},{math.round(car.Position.Z)}` else "none"
		local site = run.Site
		table.insert(
			detail,
			`{run.Id}:{run.State}:{run.Step} car={at} aboard={#run.Aboard} site={if site
				then site.Name
				else "-"}`
		)
	end
	local staff = 0
	for _, list in context.Staff do
		staff += #list
	end
	local tended = 0
	for _ in context.Tended do
		tended += 1
	end
	local accidents = {}
	for _, accident in context.Accidents do
		table.insert(accidents, `{accident.Case.Kind.Name}:{accident.Phase}:{accident.Model.Name}`)
	end
	local due: { [string]: number } = {}
	for player, walker in context.Walkers do
		due[player.Name] = math.round(walker.Next - os.clock())
	end
	return {
		Accidents = accidents,
		Runs = states,
		Detail = detail,
		Admitted = #context.Admitted,
		Staff = staff,
		Tended = tended,
		Due = due,
	}
end

return RescueService
