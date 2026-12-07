--!strict

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Toss = require(ReplicatedStorage.Sandbox.Toss)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Packets = require(ReplicatedStorage.Packets)
local Cruising = require(ReplicatedStorage.Utils.Cruising)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local TowerBetween = require(ReplicatedStorage.Utils.TowerBetween)
local Footpaths = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Footpaths)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local Arcs = require(script.Arcs)
local Floor = require(script.Floor)
local Routes = require(script.Routes)
local Strikes = require(script.Strikes)

type Spot = { Position: Vector3, Paths: Footpaths.Paths, Node: Footpaths.Node }
type Folk = {
	Model: Model,
	Walker: Routes.Walker,
	Leaving: boolean,
	Rested: number?,
	Own: boolean,
	Heir: Player?,
	HeirAt: number,
	Spot: Vector3,
}
type Pick = { Entry: Folk, Gap: number, At: Vector3 }
type Ask = { Player: Player, Spot: Spot, Heading: Vector3, Look: Vector3, Reach: number, Urgent: boolean }
type Anchor = {
	Player: Player,
	Position: Vector3,
	Ahead: Vector3,
	Cruising: boolean,
	Look: Vector3?,
	Near: number,
	Far: number,
	Open: number,
}
type Trace = { Position: Vector3, Cruising: boolean, Arrived: number }

local CityFolkService = { Name = "CityFolkService", Landed = Signal.new() }
local services: { [string]: any } = {}
local connections: { RBXScriptConnection } = {}
local folk: { [Model]: Folk } = {}
local strays: { [Model]: number } = {}
local anchors: { Anchor } = {}
local traces: { [Player]: Trace } = {}
local queue: { Anchor } = {}
local taken: { Vector3 } = {}
local random = Random.new()
local promoteLimit = RateLimit.new(6, 2)
local strikeLimit = RateLimit.new(Config.StrikeRate + 2, 1)
local buriedAt, castAt = 0, 0
local promoted: { [Player]: number } = {}
local arcs = Arcs.New()
local floor: Floor.Floor? = nil
local context: Arcs.Context? = nil
local routes: Routes.Context? = nil
local tickAt, floorAt, watchAt, refreshAt, spawnAt = 0, 0, 0, 0, 0
local level = Vector3.new(1, 0, 1)
local seed, limit, cell = Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local roomParams = OverlapParams.new()
roomParams.FilterType = Enum.RaycastFilterType.Include

local function torso(model: Model): BasePart?
	local found = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
	return if found and found:IsA("BasePart") then found else nil
end

local function nearest(position: Vector3): (number, Player?)
	local best, owner = math.huge, nil
	for _, anchor in anchors do
		local gap = Vector2.new(anchor.Position.X - position.X, anchor.Position.Z - position.Z).Magnitude
		if gap < best then
			best, owner = gap, anchor.Player
		end
	end
	return best, owner
end

local function kept(position: Vector3): number
	local best = math.huge
	for _, anchor in anchors do
		local offset, lead = (position - anchor.Position) * level, (anchor.Ahead - anchor.Position) * level
		local along = math.clamp(offset:Dot(lead) / math.max(lead:Dot(lead), 1e-3), 0, 1)
		best = math.min(best, (offset - lead * along).Magnitude)
	end
	return best
end

local function home(entry: Folk): any
	local router = routes :: Routes.Context
	return {
		Leg = function(at: Vector3, blocked: boolean)
			return Routes.Leg(router, entry.Walker, at, workspace:GetServerTimeNow(), blocked)
		end,
		Away = function(at: Vector3, threat: Vector3?)
			return Routes.Away(router, entry.Walker, at, threat)
		end,
		Owner = function(at: Vector3, current: Player?): Player?
			local gap, player = nearest(at)
			if gap > Config.OwnerReach then
				return nil
			end
			for _, anchor in anchors do
				if anchor.Player == current then
					local flat = Vector2.new(anchor.Position.X - at.X, anchor.Position.Z - at.Z)
					local held = flat.Magnitude
					return if held <= Config.OwnerReach and held < gap + Config.OwnerSwitch
						then current
						else player
				end
			end
			return player
		end,
	}
end

local function adopt(
	model: Model,
	paths: Footpaths.Paths,
	node: Footpaths.Node,
	bound: boolean,
	own: boolean?
): Folk
	model:SetAttribute("City", true)
	local entry: Folk = {
		Model = model,
		Walker = Routes.Walker(routes :: Routes.Context, paths, node, bound),
		Leaving = false,
		Rested = nil,
		Own = own == true,
		Heir = nil,
		HeirAt = 0,
		Spot = Vector3.zero,
	}
	folk[model] = entry
	services.NpcService:Home(model, home(entry))
	return entry
end

local function discard(entry: Folk)
	folk[entry.Model] = nil
	services.NpcService:Remove(entry.Model)
end

local function reuse(entry: Folk, spot: Spot, heir: Player?): boolean
	entry.Model:SetAttribute("Heir", if heir then heir.UserId else nil)
	if not services.NpcService:Relocate(entry.Model, spot.Position) then
		discard(entry)
		return false
	end
	entry.Walker = Routes.Walker(routes :: Routes.Context, spot.Paths, spot.Node, true)
	entry.Leaving, entry.Rested = false, nil
	services.NpcService:Home(entry.Model, home(entry))
	return true
end

local function bring(spot: Spot, heir: Player?): Folk?
	for _, entry in folk do
		if entry.Rested and reuse(entry, spot, heir) then
			return entry
		end
	end
	local model = services.NpcService:Spawn(spot.Position, nil, true)
	return if model then adopt(model, spot.Paths, spot.Node, true) else nil
end

local function leave(entry: Folk)
	entry.Leaving, entry.Rested = true, nil
	local model = entry.Model
	model:SetAttribute("Despawn", true)
	task.delay(Config.Fade + 0.05, function()
		if folk[model] ~= entry or not entry.Leaving then
			return
		elseif not services.NpcService:Pristine(model) then
			discard(entry)
		else
			entry.Rested = os.clock()
		end
	end)
end

local function unseen(position: Vector3, viewer: Player?, look: Vector3?): boolean
	for _, anchor in anchors do
		local offset = (position - anchor.Position) * level
		local gap = offset.Magnitude
		if gap > Config.Sight then
			continue
		elseif gap < Config.SightClose then
			return false
		end
		local behind = look ~= nil and anchor.Player == viewer and offset:Dot(look) < gap * Config.SightBack
		if not behind and not TowerBetween(anchor.Position + Vector3.yAxis * 2, position + Vector3.yAxis) then
			return false
		end
	end
	return true
end

local function fallen(model: Model): boolean
	local mode = model:GetAttribute("Mode")
	return mode == "Dead" or mode == "Down"
end

local function bury(viewer: Player?, look: Vector3?): boolean
	local clock = os.clock()
	if clock - buriedAt < Config.CorpseGap then
		return false
	end
	for model, entry in folk do
		local body = torso(model)
		if
			body
			and not entry.Own
			and not entry.Leaving
			and fallen(model)
			and not Arcs.Busy(arcs, model)
			and nearest(body.Position) > Config.CorpseFar
			and unseen(body.Position, viewer, look)
		then
			buriedAt = clock
			discard(entry)
			return true
		end
	end
	return false
end

local function fading(): boolean
	for _, entry in folk do
		if entry.Rested then
			return false
		end
	end
	for _, entry in folk do
		if entry.Leaving then
			return true
		end
	end
	return false
end

local function fill()
	if #queue == 0 or fading() then
		return
	end
	local anchor = table.remove(queue, 1) :: Anchor
	local others: { Vector3 } = {}
	for _, other in anchors do
		if other.Player ~= anchor.Player and not other.Cruising then
			table.insert(others, other.Position)
		end
	end
	local position, paths, node = Routes.Spot(routes :: Routes.Context, {
		At = anchor.Ahead,
		Eye = anchor.Position,
		Look = anchor.Look,
		Near = anchor.Near,
		Far = anchor.Far,
		Open = anchor.Open,
		Others = others,
		Taken = taken,
	})
	if not position or not paths or not node then
		return
	end
	if bring({ Position = position, Paths = paths, Node = node }) then
		table.insert(taken, position)
	end
end

local function arrived(player: Player, root: BasePart, cruising: boolean): boolean
	local clock, position = os.clock(), root.Position
	local trace = traces[player]
	local stride = Config.ArriveJump + root.AssemblyLinearVelocity.Magnitude
	local jumped = not trace
		or (not cruising and not trace.Cruising and (position - trace.Position).Magnitude > stride)
	local since = if jumped then clock elseif trace then trace.Arrived else clock
	traces[player] = { Position = position, Cruising = cruising, Arrived = since }
	return clock - since < Config.ArriveSeconds
end

local function anchorOf(player: Player, root: BasePart): Anchor
	local cruising = Cruising(player, root)
	local velocity = root.AssemblyLinearVelocity
	local drift = velocity * level
	local fall = (root.Position.Y - Planet.RenderHeight) / math.max(-velocity.Y, 1)
	local landing = cruising and fall < Config.LandSeconds and drift.Magnitude < Config.FlySpeed
	local afoot = not cruising
		and drift.Magnitude > Config.StrollSpeed
		and drift.Magnitude < Config.DriveSpeed
	local heading = if afoot then drift.Unit else nil
	drift *= if landing then fall else Config.SpawnLead
	if drift.Magnitude > Config.Keep then
		drift = drift.Unit * Config.Keep
	end
	local fresh = arrived(player, root, cruising)
	return {
		Player = player,
		Position = root.Position,
		Ahead = root.Position + drift,
		Cruising = cruising and not landing,
		Look = if fresh then root.CFrame.LookVector else heading,
		Near = if fresh then Config.ArriveNear elseif landing then Config.LandNear else Config.SpawnNear,
		Far = if fresh then Config.ArriveFar else Config.SpawnFar,
		Open = if fresh then Config.ArriveNear else Config.SpawnOpen,
	}
end

local function anchorsNow()
	table.clear(anchors)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and player:GetAttribute("Walking") == true then
			table.insert(anchors, anchorOf(player, root))
		else
			traces[player] = nil
		end
	end
end

local function ground(now: number)
	local land = floor :: Floor.Floor
	local expiry = now + Config.Linger
	for _, anchor in anchors do
		if anchor.Cruising then
			continue
		end
		local x, z = Floor.Cell(anchor.Position)
		for dx = -1, 1 do
			for dz = -1, 1 do
				Floor.Want(land, x + dx, z + dz, expiry)
			end
		end
		Floor.Around(land, anchor.Ahead, expiry)
	end
	for model in strays do
		if not model.Parent then
			strays[model] = nil
		end
	end
	for _, model in services.NpcService:Each() do
		local body = torso(model)
		if not body or body.Anchored then
			continue
		end
		local position = body.Position
		if Site.Inside(position, 6) then
			strays[model] = nil
			continue
		end
		Floor.Around(land, position, expiry)
		Floor.Furnish(land, position, Config.Reach, expiry)
		if folk[model] or model:GetAttribute("Mode") == "Held" or nearest(position) <= Config.Keep then
			strays[model] = nil
		elseif not strays[model] then
			strays[model] = now
		elseif now - strays[model] > Config.StraySeconds then
			strays[model] = nil
			services.NpcService:Remove(model)
		end
	end
end

local function survey(clock: number): ({ [Player]: number }, { Folk }, { Folk })
	local counts: { [Player]: number } = {}
	local bodies: { [Player]: number } = {}
	local spare: { Folk } = {}
	local idle: { Folk } = {}
	table.clear(taken)
	for model, entry in folk do
		local body = torso(model)
		if not model.Parent or not body then
			folk[model] = nil
			continue
		end
		if entry.Heir and clock - entry.HeirAt > Config.HeirSeconds then
			entry.Heir = nil
			model:SetAttribute("Heir", nil)
		end
		local _, owner = nearest(body.Position)
		if entry.Leaving then
			local rested = entry.Rested
			if rested and clock - rested > Config.RestSeconds then
				discard(entry)
			elseif rested then
				table.insert(idle, entry)
			end
			continue
		elseif
			kept(body.Position) > Config.Keep
			and not body.Anchored
			and model:GetAttribute("Mode") ~= "Held"
		then
			leave(entry)
			continue
		end
		if owner and (bodies[owner] or 0) < Config.Bodies and fallen(model) then
			bodies[owner] = (bodies[owner] or 0) + 1
		elseif owner then
			counts[owner] = (counts[owner] or 0) + 1
		end
		table.insert(taken, body.Position)
		table.insert(spare, entry)
	end
	return counts, spare, idle
end

local function share(): number
	local city, crowd = 0, 0
	for _ in folk do
		city += 1
	end
	for _, anchor in anchors do
		if not anchor.Cruising then
			crowd += 1
		end
	end
	local slots = Sandbox.NpcLimit - Config.Reserve - (services.NpcService:Count() - city)
	return math.clamp(slots // math.max(crowd, 1), 1, Config.PerPlayer)
end

local function yield(counts: { [Player]: number }, spare: { Folk }, quota: number)
	local starved = false
	for _, anchor in anchors do
		starved = starved or (not anchor.Cruising and (counts[anchor.Player] or 0) * 2 < quota)
	end
	if not starved then
		return
	end
	local farthest: Folk?, best = nil, 0
	for _, entry in spare do
		local body = torso(entry.Model)
		if body and not body.Anchored and entry.Model:GetAttribute("Mode") ~= "Held" then
			local gap, owner = nearest(body.Position)
			local over = owner and (counts[owner] or 0) > quota
			if over and gap > best and unseen(body.Position) then
				farthest, best = entry, gap
			end
		end
	end
	if farthest then
		leave(farthest)
	end
end

local function populate()
	local clock = os.clock()
	local counts, spare, idle = survey(clock)
	table.clear(queue)
	local headroom = Sandbox.NpcLimit - Config.Reserve - services.NpcService:Count() + #idle
	if headroom < #idle then
		for index = math.max(headroom, 0) + 1, #idle do
			discard(idle[index])
		end
	end
	if headroom < 0 then
		table.sort(spare, function(a, b)
			local first, second = torso(a.Model), torso(b.Model)
			return nearest(if first then first.Position else Vector3.zero)
				> nearest(if second then second.Position else Vector3.zero)
		end)
		local over = -headroom
		for _, entry in spare do
			local body = torso(entry.Model)
			if over > 0 and body and not body.Anchored and not entry.Own and unseen(body.Position) then
				over -= 1
				leave(entry)
			end
		end
		return
	end
	local quota = share()
	if headroom == 0 and not bury() then
		yield(counts, spare, quota)
	end
	for _, anchor in anchors do
		local count = counts[anchor.Player] or 0
		local fresh = clock - (promoted[anchor.Player] or -math.huge) < 8
		local full = count >= quota or (fresh and count >= quota * 0.75)
		if anchor.Cruising or full then
			continue
		end
		for _ = 1, math.min(quota - count, if count < quota / 2 then 4 else 2) do
			if #queue < headroom then
				table.insert(queue, anchor)
			end
		end
	end
	table.sort(queue, function(a, b)
		return (counts[a.Player] or 0) < (counts[b.Player] or 0)
	end)
end

local function watch(now: number)
	local land, toss = floor :: Floor.Floor, context :: Arcs.Context
	for _, model in services.NpcService:Each() do
		local body = torso(model)
		if not body or body.Anchored or model:GetAttribute("Mode") == "Held" or Arcs.Busy(arcs, model) then
			continue
		end
		local velocity, position = body.AssemblyLinearVelocity, body.Position
		local outside = not Site.Inside(position, 4)
		local x, z = Floor.Cell(position)
		local stranded = outside and not Floor.Ready(land, x, z)
		if velocity.Magnitude <= Config.ArcSpeed and not stranded then
			continue
		end
		local motion: Toss.Motion = {
			Frame = body.CFrame,
			Velocity = velocity,
			Fall = Sandbox.Gravity,
			Spin = Vector3.zero,
			Start = now,
		}
		if not outside and Arcs.Trace(arcs, toss, motion, 0).Kind == "Park" then
			continue
		end
		Arcs.Launch(arcs, toss, model, velocity, now)
	end
end

local function heartbeat()
	local land = floor
	if not land then
		return
	end
	local now = workspace:GetServerTimeNow()
	debug.profilebegin("Sandbox CityFolk arcs")
	Arcs.Step(arcs, context :: Arcs.Context, now)
	debug.profileend()
	if now >= watchAt then
		watchAt = now + 0.2
		debug.profilebegin("Sandbox CityFolk watch")
		watch(now)
		debug.profileend()
	end
	if now >= tickAt then
		tickAt = now + Config.Tick
		debug.profilebegin("Sandbox CityFolk populate")
		anchorsNow()
		ground(now)
		populate()
		debug.profileend()
	end
	if now >= spawnAt and #queue > 0 then
		spawnAt = now + Config.SpawnGap
		debug.profilebegin("Sandbox CityFolk spawn")
		fill()
		debug.profileend()
	end
	if now >= floorAt then
		floorAt = now + (if land.Pending then 0.1 else 0.25)
		local refresh = now >= refreshAt
		if refresh then
			refreshAt = now + 1
		end
		debug.profilebegin("Sandbox CityFolk floor")
		Floor.Step(land, now, kept, refresh)
		debug.profileend()
		local root = land.Root
		if root:GetAttribute("Live") ~= land.Live then
			root:SetAttribute("Live", land.Live)
			root:SetAttribute("Made", land.Made)
		end
	end
end

local function census(player: Player, spot: Vector3, room: number): (number, boolean)
	local mine, bodies, crowded = 0, 0, false
	for model, entry in folk do
		local body = torso(model)
		if not body or entry.Leaving then
			continue
		end
		crowded = crowded or ((body.Position - spot) * level).Magnitude < room
		local _, owner = nearest(body.Position)
		if owner == player and bodies < Config.Bodies and fallen(model) then
			bodies += 1
		elseif owner == player then
			mine += 1
		end
	end
	return mine, crowded
end

local function recast(ask: Ask): Folk?
	local close = math.min(ask.Reach, Config.Gather)
	local picks: { Pick } = {}
	for model, entry in folk do
		local body = torso(model)
		if not body or entry.Leaving or entry.Heir then
			continue
		end
		local gap, owner = nearest(body.Position)
		if gap > close and (ask.Urgent or owner == ask.Player) then
			table.insert(picks, { Entry = entry, Gap = gap, At = body.Position })
		end
	end
	table.sort(picks, function(a, b)
		return a.Gap > b.Gap
	end)
	for _, pick in picks do
		local entry = pick.Entry
		if services.NpcService:Pristine(entry.Model) and unseen(pick.At, ask.Player, ask.Look) then
			return if reuse(entry, ask.Spot, ask.Player) then entry else nil
		end
	end
	return nil
end

local function admit(ask: Ask): Folk?
	local urgent = ask.Urgent
	local mine, crowded = census(ask.Player, ask.Spot.Position, if urgent then 0 else Config.Elbow)
	if crowded then
		return nil
	end
	local reserve = if urgent then Config.StrikeReserve else Config.Reserve
	local quota = share() + (if urgent then Config.StrikeExtra else 0)
	local full = services.NpcService:Count() >= Sandbox.NpcLimit - reserve
	local entry = if urgent or mine >= quota then recast(ask) else nil
	local clock, free = os.clock(), mine < quota
	if
		not entry
		and clock >= castAt
		and ((free and not full) or ((free or urgent) and bury(ask.Player, ask.Look)))
	then
		castAt = clock + Config.CastGap
		entry = bring(ask.Spot, ask.Player)
	end
	if not entry then
		return nil
	end
	local model = entry.Model
	model:PivotTo(CFrame.lookAlong(model:GetPivot().Position, ask.Heading))
	model:SetAttribute("Heir", ask.Player.UserId)
	entry.Heir, entry.HeirAt, entry.Spot = ask.Player, os.clock(), ask.Spot.Position
	promoted[ask.Player] = os.clock()
	return entry
end

local function bearing(yaw: any): Vector3?
	return if type(yaw) == "number"
			and yaw == yaw
			and math.abs(yaw) < 10
		then Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		else nil
end

local function read(player: Player, position: any, heading: any, look: any, urgent: boolean): Ask?
	local router = routes
	local facing, view = bearing(heading), bearing(look)
	local character = player.Character
	local root = character and character.PrimaryPart
	if
		not router
		or not facing
		or not view
		or not root
		or typeof(position) ~= "Vector3"
		or position ~= position
		or player:GetAttribute("Walking") ~= true
		or Cruising(player, root)
		or Site.Inside(position, Config.Margin)
	then
		return nil
	end
	local reach = ((root.Position - position) * level).Magnitude
	if reach > Config.Promote + (if urgent then Config.StrikeReach else 40) then
		return nil
	end
	local paths, node = Routes.Join(router, position, facing)
	if not paths or not node then
		return nil
	end
	return {
		Player = player,
		Spot = { Position = position, Paths = paths, Node = node },
		Heading = facing,
		Look = view,
		Reach = reach,
		Urgent = urgent,
	}
end

local function number(entry: Folk?): number
	local id = entry and entry.Model:GetAttribute("Npc")
	return if type(id) == "number" then id else 0
end

local function heir(player: Player, position: Vector3): Folk?
	for _, entry in folk do
		if entry.Heir == player and (entry.Spot - position).Magnitude < 1 then
			return entry
		end
	end
	return nil
end

local function promote(player: Player, position: any, heading: any, look: any): number
	if not promoteLimit:Allow(player) then
		return 0
	end
	local ask = read(player, position, heading, look, false)
	return number(ask and admit(ask))
end

local function strike(
	player: Player,
	position: any,
	heading: any,
	look: any,
	cause: any,
	limb: any,
	count: any,
	point: any,
	direction: any
): number
	local blow = Strikes.Read(cause, limb, count, point, direction)
	if not blow or not strikeLimit:Allow(player) or typeof(position) ~= "Vector3" then
		return 0
	end
	local entry = heir(player, position)
	local ask = if entry then nil else read(player, position, heading, look, true)
	while ask and not entry and player.Parent do
		local waiting = os.clock() < castAt
		entry = admit(ask)
		if entry or not waiting then
			break
		end
		task.wait()
		entry = heir(player, position)
	end
	if entry then
		Strikes.Land(services, player, entry.Model, blow)
	end
	return number(entry)
end

function CityFolkService.Init(_self: any, registry: { [string]: any })
	services = registry
end

function CityFolkService.Start(_self: any)
	if not PhysicsService:IsCollisionGroupRegistered(Floor.Group) then
		PhysicsService:RegisterCollisionGroup(Floor.Group)
	end
	PhysicsService:CollisionGroupSetCollidable(Floor.Group, Floor.Group, false)
	for _, name in { "VehicleBody", "VehicleWheel", "VehicleRider" } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
		PhysicsService:CollisionGroupSetCollidable(Floor.Group, name, false)
	end
	if PhysicsService:IsCollisionGroupRegistered("Pilots") then
		PhysicsService:CollisionGroupSetCollidable(Floor.Group, "Pilots", false)
		PhysicsService:CollisionGroupSetCollidable(Floor.Group, Ragdoll.CrawlGroup, false)
	end
	local land = Floor.New(Folders.Get("CityFloor"), function(x: number, z: number)
		return services.FlightService:Ruin(1, x, z)
	end)
	floor = land
	groundParams.FilterDescendantsInstances = { land.Root }
	roomParams.FilterDescendantsInstances = { land.Root }
	context = {
		Floor = land,
		Npc = services.NpcService,
		Fx = services.FxService,
		Landed = function(model: Model, kind: string, point: Vector3)
			CityFolkService.Landed:Fire(model, kind, point)
		end,
	}
	routes = {
		Book = Footpaths.Book(function(x: number, z: number)
			return Layout.Describe(x, z, seed, limit, cell)
		end, true, 160),
		Ready = function(x: number, z: number)
			return Floor.Ready(land, x, z)
		end,
		Near = function(position: Vector3)
			return (nearest(position))
		end,
		Kept = kept,
		Random = random,
	}
	table.insert(connections, RunService.Heartbeat:Connect(heartbeat))
	table.insert(
		connections,
		services.NpcService.Respawned:Connect(function(old: Model, fresh: Model)
			local entry = folk[old]
			if entry then
				folk[old], folk[fresh] = nil, entry
				entry.Model = fresh
				services.NpcService:Home(fresh, home(entry))
				if entry.Leaving then
					leave(entry)
				end
			end
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			for index = #anchors, 1, -1 do
				if anchors[index].Player == player then
					table.remove(anchors, index)
				end
			end
			for index = #queue, 1, -1 do
				if queue[index].Player == player then
					table.remove(queue, index)
				end
			end
			traces[player] = nil
			promoteLimit:Remove(player)
			strikeLimit:Remove(player)
			promoted[player] = nil
		end)
	)
	Packets.FolkPromote.OnServerInvoke = promote
	Packets.FolkStrike.OnServerInvoke = strike
end

function CityFolkService.Destroy(_self: any)
	Packets.FolkPromote.OnServerInvoke = nil
	Packets.FolkStrike.OnServerInvoke = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	Arcs.Clear(arcs)
	if floor then
		Floor.Clear(floor)
		floor.Root:Destroy()
		floor = nil
	end
	table.clear(folk)
	table.clear(strays)
	table.clear(anchors)
	table.clear(traces)
	table.clear(queue)
	Strikes.Clear()
end

function CityFolkService.Blast(
	_self: any,
	center: Vector3,
	radius: number,
	kind: number,
	damage: number,
	impulse: number,
	by: Player?,
	cap: number?
)
	Strikes.Blast(center, radius, kind, damage, impulse, by, cap)
end

function CityFolkService.Launch(_self: any, model: Model, velocity: Vector3): boolean
	local toss = context
	if not toss or services.NpcService:Find(model) ~= model then
		return false
	end
	return Arcs.Launch(arcs, toss, model, velocity, workspace:GetServerTimeNow())
end

function CityFolkService.Adopt(self: any, position: Vector3): Model?
	local router = routes
	if not router then
		return nil
	end
	self:Pocket(position, Config.PocketSeconds)
	local paths, node = Routes.Locate(router, position)
	if not paths or not node then
		return nil
	end
	local model = services.NpcService:Spawn(position, nil, true)
	if not model then
		return nil
	end
	adopt(model, paths, node, false, true)
	return model
end

function CityFolkService.Ground(self: any, point: Vector3): Vector3?
	local router = routes
	if not router or not floor then
		return nil
	end
	self:Pocket(point, Config.PocketSeconds)
	local hit = workspace:Raycast(point + Vector3.yAxis * 3, Vector3.yAxis * -9, groundParams)
	if not hit or hit.Normal.Y < 0.6 then
		return nil
	end
	local spot = hit.Position
	local room =
		workspace:GetPartBoundsInBox(CFrame.new(spot + Vector3.yAxis * 3.2), Config.SummonRoom, roomParams)
	local paths, node = Routes.Locate(router, spot)
	if #room > 0 or not paths or not node then
		return nil
	end
	local street = Routes.World(paths, node.X, node.Y, node.Z)
	return if math.abs(street.Y - spot.Y) <= Config.SummonStep then spot else nil
end

function CityFolkService.Summon(_self: any, spot: Vector3, by: Player): Model?
	local router = routes
	if not router then
		return nil
	end
	local paths, node = Routes.Locate(router, spot)
	if not paths or not node then
		return nil
	end
	local model = services.NpcService:Spawn(spot, by)
	if model then
		adopt(model, paths, node, false, true)
	end
	return model
end

function CityFolkService.Pocket(_self: any, position: Vector3, seconds: number?)
	local land = floor
	if not land then
		return
	end
	local expiry = workspace:GetServerTimeNow() + (seconds or Config.PocketSeconds)
	local x, z = Floor.Cell(position)
	Floor.Now(land, x, z, expiry)
	Floor.Around(land, position, expiry)
	Floor.Furnish(land, position, Config.Reach, expiry)
end

function CityFolkService.Floored(_self: any, position: Vector3): boolean
	local land = floor
	if not land then
		return false
	end
	local x, z = Floor.Cell(position)
	return Site.Inside(position, 0) or Floor.Ready(land, x, z)
end

function CityFolkService.Stats(_self: any): { [string]: number }
	local land = floor
	local cells, props, city = 0, 0, 0
	if land then
		for _ in land.Blocks do
			cells += 1
		end
		for _ in land.Props do
			props += 1
		end
	end
	for _ in folk do
		city += 1
	end
	return {
		Cells = cells,
		Props = props,
		Parts = if land then land.Made else 0,
		Live = if land then land.Live else 0,
		Short = if land then land.Short else 0,
		Folk = city,
		Arcs = #arcs.List,
	}
end

return CityFolkService
