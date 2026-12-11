--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Events = require(ReplicatedStorage.Config.Events)
local Packets = require(ReplicatedStorage.Packets)
local Progress = require(ReplicatedStorage.Config.Progress)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Forces = require(script.Forces)
local Headlines = require(script.Headlines)
local Sites = require(script.Sites)
local Types = require(script.Types)

type Event = Types.Event
type Tally = Types.Tally
type Request = { Def: Events.Event, Owner: Player }

local EventService = { Name = "EventService", Began = Signal.new() }

local handlers: { [string]: Types.Handler } = {}
for _, group: { [string]: Types.Handler } in
	{ require(script.Strikes), require(script.Storms), require(script.Crowds), require(script.Packs) }
do
	for key, handler in group do
		handlers[key] = handler
	end
end

local context: Types.Context = { Services = {}, Random = Random.new() }
local active: { Event } = {}
local queue: { Request } = {}
local connections: { any } = {}
local heartbeat: RBXScriptConnection? = nil
local digest: thread? = nil
local lastStart = -math.huge
local lastTick = -math.huge
local lastShare = -math.huge
local serial = 0
local gravityScale = 1
local baseGravity = Sandbox.Gravity
local requestLimit = RateLimit.new(Events.RequestLimit, 2)
local syncLimit = RateLimit.new(Events.SyncLimit, 10)
local recent: { string } = {}
local stats = { Events = 0, Knockouts = 0, Best = 0, Top = nil :: string? }

local function broadcast(text: string)
	table.insert(recent, 1, text)
	if #recent > 3 then
		table.remove(recent)
	end
	Packets.Headline:Fire(text)
end

local function setGravity(scale: number)
	if math.abs(scale - gravityScale) < 0.005 then
		return
	end
	if gravityScale == 1 then
		baseGravity = workspace.Gravity
	end
	gravityScale = if scale > 0.995 then 1 else scale
	workspace.Gravity = baseGravity * gravityScale
end

local function finish(event: Event)
	local handler = handlers[event.Def.Key]
	if handler and handler.Finish then
		handler.Finish(context, event)
	end
	local def, tally = event.Def, event.Tally
	local score = event.Score
	if score then
		tally.Saved += score
		Forces.Tell(event, score, true)
	end
	tally.Open -= 1
	if tally.Open > 0 then
		return
	end
	local who = string.upper(event.Owner.DisplayName)
	local roll = context.Random:NextNumber()
	if score then
		broadcast(Headlines.Rescue(tally.Saved, def.Tune.Count * #tally.Sites, who, roll))
	else
		local where = if tally.Sites[1].Frame.Lane then "CITY" else "PARK"
		Packets.EventTally:Fire(def.Id, tally.Count, true)
		broadcast(Headlines.Event(def.Key, def.Name, tally.Count, who, roll, where))
	end
	stats.Events += 1
	stats.Knockouts += tally.Count
	if tally.Count > stats.Best then
		stats.Best, stats.Top = tally.Count, who
	end
end

local function nearest(tally: Tally, position: Vector3): (Event, number)
	local best, gap = tally.Sites[1], math.huge
	for _, event in tally.Sites do
		local distance = Sites.Gap(event.Frame.Center, position)
		if distance < gap then
			best, gap = event, distance
		end
	end
	return best, gap
end

local function view(player: Player, tally: Tally): Event?
	local first, current = tally.Sites[1], tally.Viewers[player]
	local handler = handlers[first.Def.Key]
	local certain = player == first.Owner or (handler ~= nil and handler.Gravity ~= nil)
	local spot = Sites.Where(context, player)
	if not spot then
		return current or (if certain then first else nil)
	end
	local best, gap = nearest(tally, spot.Position)
	if current then
		local drift = Sites.Gap(current.Frame.Center, spot.Position) - gap
		return if drift > Events.Switch then best else current
	end
	return if certain or gap <= Events.Sight then best else nil
end

local function share(tally: Tally, now: number)
	local first = tally.Sites[1]
	if now - first.Frame.Start > math.min(first.Def.Length - 1, Events.FastForward) then
		return
	end
	for _, player in Players:GetPlayers() do
		local event = view(player, tally)
		if event and tally.Viewers[player] ~= event then
			local frame = event.Frame
			tally.Viewers[player] = event
			Packets.EventStart:FireClient(
				player,
				event.Def.Id,
				frame.Seed,
				frame.Start,
				frame.Center,
				frame.Heading
			)
		end
	end
end

local function shareAll(now: number)
	for _, event in active do
		if event.Tally.Sites[1] == event then
			share(event.Tally, now)
		end
	end
end

local function launch(request: Request)
	local def = request.Def
	local now = workspace:GetServerTimeNow()
	local places = Sites.Plan(context, request.Owner, def.Radius)
	local tally: Tally = { Sites = {}, Viewers = {}, Open = #places, Knocked = {}, Count = 0, Saved = 0 }
	local handler = handlers[def.Key]
	lastStart = now
	for _, place in places do
		local seed = context.Random:NextInteger(1, 2147483646)
		serial += 1
		local event: Event = {
			Frame = EventPlan.Frame(def, seed, now + Events.Lead, place.Center, place.Heading),
			Def = def,
			Owner = request.Owner,
			Serial = serial,
			Previous = -Events.Lead,
			Store = {},
			Tally = tally,
			Score = nil,
			Spawned = {},
		}
		table.insert(active, event)
		table.insert(tally.Sites, event)
		if handler and handler.Begin then
			handler.Begin(context, event)
		end
		EventService.Began:Fire(def.Key, place.Center, def.Radius, Events.Lead, def.Length)
	end
	share(tally, now)
end

local function gravity(now: number): number
	local scale = 1
	for _, event in active do
		local handler = handlers[event.Def.Key]
		if handler and handler.Gravity then
			scale = math.min(scale, handler.Gravity(event, now - event.Frame.Start))
		end
	end
	return scale
end

local function tick()
	local now = workspace:GetServerTimeNow()
	if #queue > 0 and now - lastStart >= Events.Cooldown then
		launch(table.remove(queue, 1) :: Request)
	end
	if now - lastTick < Events.Tick then
		return
	end
	lastTick = now
	debug.profilebegin("Sandbox Events Tick")
	Forces.Refresh(context)
	if now - lastShare >= 1 then
		lastShare = now
		shareAll(now)
	end
	for index = #active, 1, -1 do
		local event = active[index]
		local t = now - event.Frame.Start
		local handler = handlers[event.Def.Key]
		if t >= 0 and handler then
			debug.profilebegin("Sandbox Events " .. event.Def.Key)
			handler.Step(context, event, math.min(t, event.Def.Length), event.Previous)
			debug.profileend()
			event.Previous = t
		end
		if t >= event.Def.Length then
			table.remove(active, index)
			finish(event)
		end
	end
	setGravity(gravity(now))
	debug.profileend()
	if #active == 0 and #queue == 0 and heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
end

local function wake()
	if not heartbeat then
		heartbeat = RunService.Heartbeat:Connect(tick)
	end
end

local function allowed(player: Player, def: Events.Event): boolean
	local progress = context.Services.ProgressService
	if not progress or not Progress.EventByKey[def.Key] then
		return true
	end
	return progress:UseEvent(player, def.Key)
end

local function request(player: Player, id: number): number
	if not requestLimit:Allow(player) then
		return Events.Results.Limited
	end
	local def = if typeof(id) == "number" then Events.ById[id] else nil
	if not def then
		return Events.Results.Unknown
	end
	local mine = 0
	for _, item in queue do
		if item.Owner == player then
			mine += 1
		end
	end
	if #queue >= Events.Queue or mine >= 3 then
		return Events.Results.Busy
	end
	if not allowed(player, def) then
		return Events.Results.NoCharge
	end
	table.insert(queue, { Def = def, Owner = player })
	local now = workspace:GetServerTimeNow()
	local immediate = #queue == 1 and now - lastStart >= Events.Cooldown
	wake()
	return if immediate then Events.Results.Started else Events.Results.Queued
end

local function sync(player: Player)
	if not syncLimit:Allow(player) then
		return
	end
	for _, event in active do
		event.Tally.Viewers[player] = nil
	end
	shareAll(workspace:GetServerTimeNow())
	for index = #recent, 1, -1 do
		Packets.Headline:FireClient(player, recent[index])
	end
end

local function credit(model: Model, by: Player?)
	if not by then
		return
	end
	local now = workspace:GetServerTimeNow()
	for index = #active, 1, -1 do
		local event = active[index]
		local t, tally = now - event.Frame.Start, event.Tally
		if event.Owner == by and t >= -1 and not tally.Knocked[model] then
			tally.Knocked[model] = true
			tally.Count += 1
			return
		end
	end
end

local function digestLoop()
	while true do
		task.wait(180)
		local text = Headlines.Digest(
			stats.Events,
			stats.Knockouts,
			stats.Top,
			stats.Best,
			context.Random:NextNumber()
		)
		if text then
			broadcast(text)
		end
	end
end

function EventService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
end

function EventService.Start(_self: any)
	Packets.EventRequest.OnServerInvoke = request
	table.insert(connections, Packets.EventSync.OnServerEvent:Connect(sync))
	local npcs = context.Services.NpcService
	table.insert(connections, npcs.Knocked:Connect(credit))
	table.insert(connections, npcs.Killed:Connect(credit))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			requestLimit:Remove(player)
			syncLimit:Remove(player)
			for _, event in active do
				event.Tally.Viewers[player] = nil
			end
			for index = #queue, 1, -1 do
				if queue[index].Owner == player then
					table.remove(queue, index)
				end
			end
		end)
	)
	digest = task.spawn(digestLoop)
end

function EventService.Destroy(_self: any)
	Packets.EventRequest.OnServerInvoke = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if heartbeat then
		heartbeat:Disconnect()
		heartbeat = nil
	end
	if digest and coroutine.status(digest) ~= "dead" then
		task.cancel(digest)
	end
	digest = nil
	table.clear(active)
	table.clear(queue)
	setGravity(1)
end

function EventService.Stats(_self: any): { [string]: any }
	local centers = table.create(#active)
	for _, event in active do
		table.insert(centers, event.Frame.Center)
	end
	return { Sites = #active, Queue = #queue, Centers = centers }
end

function EventService.Active(_self: any): { string }
	local keys = table.create(#active)
	for _, event in active do
		if event.Tally.Sites[1] == event then
			table.insert(keys, event.Def.Key)
		end
	end
	return keys
end

return EventService
