--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Book = require(ReplicatedStorage.Progress.Book)
local Daily = require(ReplicatedStorage.Progress.Daily)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Packets = require(ReplicatedStorage.Packets)
local Progress = require(ReplicatedStorage.Config.Progress)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Boards = require(script.Boards)
local Claims = require(script.Claims)
local Deeds = require(script.Deeds)
local Flights = require(script.Flights)
local Loadout = require(script.Loadout)
local Passes = require(script.Passes)
local Rewards = require(script.Rewards)
local Session = require(script.Session)
local Settings = require(script.Settings)
local Shop = require(script.Shop)
local Stunts = require(script.Stunts)
local Types = require(script.Types)

local ProgressService = {
	Name = "ProgressService",
	LoadoutChanged = Signal.new() :: Signal.Signal<(Player, { number })>,
}

local context: Types.Context = {
	Services = {},
	Sessions = {},
	Credits = setmetatable({}, { __mode = "k" }) :: any,
	Rescued = setmetatable({}, { __mode = "k" }) :: any,
	Revived = setmetatable({}, { __mode = "k" }) :: any,
	LoadoutChanged = ProgressService.LoadoutChanged :: any,
	Flights = {},
	Launches = setmetatable({}, { __mode = "k" }) :: any,
	Combos = {},
	Chains = {},
}
local connections: { any } = {}
local limits: { [string]: typeof(RateLimit.new(1, 1)) } = {
	Action = RateLimit.new(8, 2),
	Setting = RateLimit.new(30, 3),
	Scan = RateLimit.new(4, 1),
}
local scanned: { [Player]: { [Model]: boolean } } = {}
local forced: { [string]: number | boolean } = {}
local scheduler: thread? = nil
local refreshAt = 0

local function flush(player: Player)
	local session = context.Sessions[player]
	if not session then
		return
	end
	session.Flushing = false
	local amount = session.Pending
	session.Pending = 0
	if amount <= 0 or not context.Services.DataService:GetData(player) then
		return
	end
	Rewards.AddKos(context, player, if session.Perks.DoubleKos then amount * 2 else amount)
	Stunts.Apply(context, player, "Ko", amount, nil)
end

local function held(player: Player): Tools.Tool?
	local character = player.Character
	local id = character and character:GetAttribute("Tool")
	return if type(id) == "number" then Tools.Get(id) else nil
end

local function credit(model: Model, by: Player?, killed: boolean)
	local session = by and context.Sessions[by]
	if not by or not session then
		return
	end
	if killed then
		Stunts.Apply(context, by, "Kill", 1, nil)
	end
	Deeds.Felled(context, model, by)
	local now = os.clock()
	local last = context.Credits[model]
	if last and now - last < Progress.KoRepeatSeconds then
		return
	end
	context.Credits[model] = now
	session.Pending += 1
	local tool = held(by)
	if tool then
		Stunts.Apply(context, by, "Ko" .. tool.Key, 1, nil)
	end
	if not session.Flushing then
		session.Flushing = true
		task.delay(Progress.KoFlushSeconds, flush, by)
	end
end

local function loaded(player: Player)
	context.Sessions[player] = Session.New(player)
	Loadout.Ensure(context, player)
	Rewards.Reconcile(context, player)
	Session.Roll(context, player)
	Shop.Offers(context, player)
	Passes.Apply(context, player)
	Settings.Title(context, player)
	Session.Schedule(context, player)
	task.spawn(Passes.Load, context, player)
	task.defer(Shop.Arrived, context, player)
end

local function releasing(player: Player, data: any)
	if not context.Sessions[player] then
		return
	end
	flush(player)
	Session.Release(context, player, data)
	Boards.Final(context, player, data)
	Deeds.Forget(context, player)
	context.Sessions[player] = nil
end

local function tick()
	debug.profilebegin("Sandbox Progress tick")
	local now = os.clock()
	for player, session in context.Sessions do
		if now - session.Folded >= Progress.FoldSeconds then
			Session.Fold(context, player)
		end
		local early = (session.FlingDue or session.RecordDue) and now - session.DueAt >= Progress.Boards.Early
		if early or now >= session.PushAt then
			local fling = early and session.FlingDue
			session.PushAt = now + Progress.Boards.Push
			if early then
				session.FlingDue, session.RecordDue, session.DueAt = false, false, now
			end
			task.spawn(Boards.Push, context, player, fling)
		end
	end
	if now >= refreshAt then
		refreshAt = now + Progress.Boards.Refresh
		task.spawn(Boards.Refresh)
	end
	debug.profileend()
end

local function spend(player: Player, key: string): boolean
	local session = context.Sessions[player]
	local dataService = context.Services.DataService
	local events = dataService:GetData(player).Events
	local day = Daily.Day(os.time())
	if Ladder.Unlimited(session.Perks, key) then
		if os.clock() - session.EventAt < Progress.UnlimitedCooldown then
			return false
		end
		session.EventAt = os.clock()
	elseif Daily.Free(day) == key and events.FreeDay ~= day then
		dataService:Set(player, { "Events", "FreeDay" }, day)
	elseif (events.Charges[key] or 0) > 0 then
		local left = events.Charges[key] - 1
		dataService:Set(player, { "Events", "Charges", key }, if left > 0 then left else nil)
	elseif events.Any > 0 then
		dataService:Set(player, { "Events", "Any" }, events.Any - 1)
	else
		return false
	end
	dataService:Set(player, { "Events", "Starts" }, events.Starts + 1)
	return true
end

function ProgressService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
end

local stuntAliases: { [string]: string } = {
	DiveTower = "Dive",
	GyroCage = "Gyro",
	Rocket = "RocketRide",
	Bullseye = "Target",
	ElectricPool = "WaterShock",
	Press = "Crusher",
	StairTower = "TowerDrop",
	Graveyard = "Grave",
	RescueLava = "Rescue",
	RescueQuicksand = "Rescue",
	RescueHoney = "Rescue",
	RescueIce = "Rescue",
	RescueAcid = "Rescue",
	RescueWater = "Rescue",
}

local bestStunts: { [string]: string } = { Height = "Height", Distance = "FlingToy" }

local function listen(services: { [string]: any })
	for _, name in { "PlaygroundService", "VehicleService" } do
		table.insert(
			connections,
			services[name].Stunt:Connect(function(player: Player?, key: string)
				if player then
					Stunts.Apply(context, player, stuntAliases[key] or key, 1, nil)
				end
			end)
		)
	end
	local npcs = services.NpcService
	table.insert(
		connections,
		services.PlaygroundService.Best:Connect(function(player: Player, kind: string, value: number)
			local stunt = bestStunts[kind]
			if stunt then
				Stunts.Report(context, player, stunt, value, nil)
			end
		end)
	)
	table.insert(
		connections,
		npcs.Knocked:Connect(function(model: Model, by: Player?)
			credit(model, by, false)
		end)
	)
	table.insert(
		connections,
		npcs.Killed:Connect(function(model: Model, by: Player?)
			credit(model, by, true)
		end)
	)
	table.insert(
		connections,
		npcs.Struck:Connect(function(model: Model, by: Player, outcome: any, before: { [string]: number })
			Deeds.Struck(context, model, by, outcome, before)
		end)
	)
	table.insert(
		connections,
		npcs.Treated:Connect(function(_model: Model, key: string, by: Player?)
			if by then
				Deeds.Treated(context, by, key)
			end
		end)
	)
	table.insert(
		connections,
		services.CityFolkService.Landed:Connect(function(model: Model, kind: string)
			Flights.Landed(context, model, kind)
		end)
	)
	local elapsed = 0
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			if #context.Flights == 0 then
				elapsed = 0
				return
			end
			elapsed += dt
			if elapsed >= Progress.Flight.Sample then
				Flights.Step(context, elapsed)
				elapsed = 0
			end
		end)
	)
end

function ProgressService.Start(_self: any)
	local services = context.Services
	Boards.Start()
	listen(services)
	services.DataService.PlayerLoaded:Connect(loaded)
	services.DataService.PlayerReleasing:Connect(releasing)
	table.insert(
		connections,
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(
			function(player: Player, id: number, purchased: boolean)
				Passes.Bought(context, player, id, purchased)
			end
		)
	)
	table.insert(
		connections,
		Packets.NpcScan.OnServerEvent:Connect(function(player: Player, model: Instance)
			if not limits.Scan:Allow(player) or typeof(model) ~= "Instance" or not model:IsA("Model") then
				return
			end
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local seen = scanned[player] or setmetatable({}, { __mode = "k" }) :: any
			scanned[player] = seen
			if
				seen[model]
				or not root
				or not root:IsA("BasePart")
				or not context.Services.NpcService:Body(model)
				or (model:GetPivot().Position - root.Position).Magnitude > Progress.ScanReach
			then
				return
			end
			seen[model] = true
			Stunts.Report(context, player, "Scan", 1, nil)
		end)
	)
	table.insert(
		connections,
		Packets.ProgressSetting.OnServerEvent:Connect(function(player: Player, index: number, value: number)
			if limits.Setting:Allow(player) and type(index) == "number" and type(value) == "number" then
				Settings.Set(context, player, index, value)
			end
		end)
	)
	Packets.ProgressAction.OnServerInvoke = function(player: Player, action: number, value: number): number
		if not limits.Action:Allow(player) then
			return Progress.Results.Busy
		end
		return Claims.Handle(context, player, action, value)
	end
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			for _, limit in limits do
				limit:Remove(player)
			end
			scanned[player] = nil
		end)
	)
	scheduler = task.spawn(function()
		while true do
			task.wait(Progress.TickSeconds)
			tick()
		end
	end)
end

function ProgressService.Destroy(_self: any)
	Packets.ProgressAction.OnServerInvoke = nil
	if scheduler then
		task.cancel(scheduler)
		scheduler = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(context.Flights)
	Boards.Stop()
end

function ProgressService.Owns(_self: any, player: Player, id: number): boolean
	return Loadout.Owns(context, player, id)
end

function ProgressService.Loadout(_self: any, player: Player): { number }
	return Loadout.Ids(context, player)
end

function ProgressService.SaveSlot(_self: any, player: Player, slot: number, id: number)
	Loadout.Save(context, player, slot, id)
end

function ProgressService.Stunt(_self: any, player: Player, kind: string, value: number, bonus: Book.Bonus?)
	Stunts.Report(context, player, kind, value, bonus)
end

function ProgressService.Feat(_self: any, player: Player, name: string, chain: number)
	Stunts.Feat(context, player, name, chain)
end

function ProgressService.Thrown(_self: any, player: Player, model: Model)
	if context.Sessions[player] then
		local source = if player:GetAttribute("Walking") == true then "Hands" else "Flight"
		Flights.Launch(context, player, model, source, nil)
	end
end

function ProgressService.Launched(_self: any, player: Player, model: Model, speed: number, tool: string?)
	if speed < Progress.Flight.Launch or not context.Sessions[player] then
		return
	end
	local holding = if tool then nil else held(player)
	Flights.Launch(context, player, model, "Tool", tool or (if holding then holding.Key else nil))
end

function ProgressService.Melee(_self: any, player: Player, tool: Tools.Tool, severed: boolean)
	Deeds.Melee(context, player, tool, severed)
end

function ProgressService.Grabbed(_self: any, player: Player, model: Model)
	if context.Sessions[player] then
		Flights.Grab(context, player, model)
	end
end

function ProgressService.Trouble(_self: any, model: Model): number
	local body = context.Services.NpcService:Body(model)
	return if body then Book.Trouble(body) else 0
end

local function rested(seen: { [Model]: number }, model: Model): boolean
	local now = os.clock()
	local last = seen[model]
	if last and now - last < Progress.RescueRestSeconds then
		return false
	end
	seen[model] = now
	return true
end

function ProgressService.Rescue(_self: any, player: Player, model: Model, before: number)
	local body = context.Services.NpcService:Body(model)
	if not context.Sessions[player] or not body or before <= 0 then
		return
	end
	local after = Book.Trouble(body)
	if before == 2 and after < 2 and rested(context.Revived, model) then
		Stunts.Apply(context, player, "Revive", 1, nil)
	end
	if after == 0 and rested(context.Rescued, model) then
		Stunts.Apply(context, player, "Rescue", 1, nil)
	end
end

function ProgressService.UseEvent(_self: any, player: Player, key: string): boolean
	if not context.Sessions[player] or not context.Services.DataService:GetData(player) then
		return false
	end
	if not Progress.EventByKey[key] then
		return false
	end
	Session.Roll(context, player)
	if not spend(player, key) then
		return false
	end
	Stunts.Apply(context, player, "Event", 1, nil)
	Stunts.Apply(context, player, "Event" .. key, 1, nil)
	return true
end

function ProgressService.Perk(_self: any, player: Player, perk: string): boolean
	local session = context.Sessions[player]
	return session ~= nil and session.Perks[perk] == true
end

function ProgressService.Setting(_self: any, player: Player, name: string): (number | boolean)?
	local value = forced[name]
	if value ~= nil then
		return value
	end
	return Settings.Value(context, player, name)
end

function ProgressService.Force(_self: any, name: string, value: (number | boolean)?)
	if not Progress.SettingByName[name] then
		error(`[ProgressService] Unknown setting {name}`, 2)
	end
	forced[name] = value :: any
end

function ProgressService.Forced(_self: any, name: string): (number | boolean)?
	return forced[name]
end

function ProgressService.Boards(_self: any): { [string]: any }
	return Boards.Data()
end

function ProgressService.Grant(_self: any, player: Player, name: string): boolean
	return Shop.Grant(context, player, name)
end

function ProgressService.AdWatched(_self: any, player: Player, placement: string, key: string?): boolean
	local data = context.Services.DataService:GetData(player)
	if not data or not context.Sessions[player] or data.Kos < Progress.AdMinKos then
		return false
	end
	Session.Roll(context, player)
	local dataService = context.Services.DataService
	if placement == "Trial" and data.Ads.Trials < Progress.AdTrialsPerDay then
		local pick = if key
				and Tools.ByKey[key]
				and not Loadout.Permanent(context, player, key)
			then key
			else Ladder.Strongest({ 1, math.huge }, function(candidate: string): boolean
				return Loadout.Permanent(context, player, candidate)
			end)
		if not pick then
			return false
		end
		dataService:Set(player, { "Ads", "Trials" }, data.Ads.Trials + 1)
		Session.Trial(context, player, pick, Progress.AdTrialSeconds)
		return true
	end
	local event = key and Progress.EventByKey[key]
	if placement == "Event" and event and event.Tier == 1 and data.Ads.Events < Progress.AdEventsPerDay then
		dataService:Set(player, { "Ads", "Events" }, data.Ads.Events + 1)
		Rewards.Charge(context, player, event.Key, 1)
		return true
	end
	return false
end

return ProgressService
