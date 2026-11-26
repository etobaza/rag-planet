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
local Footpaths = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Footpaths)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local Arcs = require(script.Arcs)
local Floor = require(script.Floor)
local Routes = require(script.Routes)

type Folk = { Model: Model, Walker: Routes.Walker, Leaving: boolean }
type Anchor = { Player: Player, Position: Vector3 }

local CityFolkService = { Name = "CityFolkService", Landed = Signal.new() }
local services: { [string]: any } = {}
local connections: { RBXScriptConnection } = {}
local folk: { [Model]: Folk } = {}
local strays: { [Model]: number } = {}
local anchors: { Anchor } = {}
local random = Random.new()
local arcs = Arcs.New()
local floor: Floor.Floor? = nil
local context: Arcs.Context? = nil
local routes: Routes.Context? = nil
local tickAt, floorAt, watchAt, refreshAt = 0, 0, 0, 0
local seed, limit, cell = Planet.Cities[1].Seed, Planet.CityRadius, Planet.Cell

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

local function home(entry: Folk): any
	local router = routes :: Routes.Context
	return {
		Leg = function(at: Vector3)
			return Routes.Leg(router, entry.Walker, at, workspace:GetServerTimeNow())
		end,
		Away = function(at: Vector3, threat: Vector3?)
			return Routes.Away(router, entry.Walker, at, threat)
		end,
		Owner = function(at: Vector3)
			local gap, player = nearest(at)
			return if gap <= Config.OwnerReach then player else nil
		end,
	}
end

local function leave(entry: Folk)
	entry.Leaving = true
	local model = entry.Model
	model:SetAttribute("Despawn", true)
	task.delay(Config.Fade + 0.05, function()
		if folk[model] == entry then
			folk[model] = nil
			services.NpcService:Remove(model)
		end
	end)
end

local function spawn(anchor: Anchor, taken: { Vector3 }): boolean
	local paths, node = Routes.Spot(routes :: Routes.Context, anchor.Position, taken)
	if not paths or not node then
		return false
	end
	local position = Routes.World(paths, node.X, node.Y, node.Z)
	local model = services.NpcService:Spawn(position, nil, true)
	if not model then
		return false
	end
	model:SetAttribute("City", true)
	local entry: Folk = { Model = model, Walker = Routes.Walker(paths, node), Leaving = false }
	folk[model] = entry
	services.NpcService:Home(model, home(entry))
	table.insert(taken, position)
	return true
end

local function anchorsNow()
	table.clear(anchors)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and player:GetAttribute("Walking") == true then
			table.insert(anchors, { Player = player, Position = root.Position })
		end
	end
end

local function ground(now: number)
	local land = floor :: Floor.Floor
	local expiry = now + Config.Linger
	for _, anchor in anchors do
		local x, z = Floor.Cell(anchor.Position)
		for dx = -1, 1 do
			for dz = -1, 1 do
				Floor.Want(land, x + dx, z + dz, expiry)
			end
		end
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

local function populate()
	local counts: { [Player]: number } = {}
	local taken: { Vector3 } = {}
	local spare: { Folk } = {}
	for model, entry in folk do
		local body = torso(model)
		if not model.Parent or not body then
			folk[model] = nil
			continue
		elseif entry.Leaving then
			continue
		end
		local gap, owner = nearest(body.Position)
		if gap > Config.Keep and not body.Anchored and model:GetAttribute("Mode") ~= "Held" then
			leave(entry)
			continue
		end
		if owner then
			counts[owner] = (counts[owner] or 0) + 1
		end
		table.insert(taken, body.Position)
		table.insert(spare, entry)
	end
	local headroom = Sandbox.NpcLimit - Config.Reserve - services.NpcService:Count()
	if headroom < 0 then
		table.sort(spare, function(a, b)
			local first, second = torso(a.Model), torso(b.Model)
			return nearest(if first then first.Position else Vector3.zero)
				> nearest(if second then second.Position else Vector3.zero)
		end)
		for index = 1, math.min(-headroom, #spare) do
			leave(spare[index])
		end
		return
	end
	for _, anchor in anchors do
		local count = counts[anchor.Player] or 0
		local wanted = math.min(headroom, if count < Config.PerPlayer / 2 then 2 else 1)
		if count >= Config.PerPlayer or wanted <= 0 then
			continue
		end
		for _ = 1, wanted do
			if spawn(anchor, taken) then
				headroom -= 1
			end
		end
	end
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
	if now >= floorAt then
		floorAt = now + 0.25
		local refresh = now >= refreshAt
		if refresh then
			refreshAt = now + 1
		end
		debug.profilebegin("Sandbox CityFolk floor")
		Floor.Step(land, now, 1, refresh)
		debug.profileend()
		local root = land.Root
		if root:GetAttribute("Live") ~= land.Live then
			root:SetAttribute("Live", land.Live)
			root:SetAttribute("Made", land.Made)
		end
	end
end

function CityFolkService.Init(_self: any, registry: { [string]: any })
	services = registry
end

function CityFolkService.Start(_self: any)
	if not PhysicsService:IsCollisionGroupRegistered(Floor.Group) then
		PhysicsService:RegisterCollisionGroup(Floor.Group)
	end
	PhysicsService:CollisionGroupSetCollidable(Floor.Group, Floor.Group, false)
	if PhysicsService:IsCollisionGroupRegistered("Pilots") then
		PhysicsService:CollisionGroupSetCollidable(Floor.Group, "Pilots", false)
		PhysicsService:CollisionGroupSetCollidable(Floor.Group, Ragdoll.CrawlGroup, false)
	end
	local land = Floor.New(Folders.Get("CityFloor"), function(x: number, z: number)
		return services.FlightService:Ruin(1, x, z)
	end)
	floor = land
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
		end)
	)
end

function CityFolkService.Destroy(_self: any)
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
end

function CityFolkService.Launch(_self: any, model: Model, velocity: Vector3): boolean
	local toss = context
	if not toss or services.NpcService:Find(model) ~= model then
		return false
	end
	return Arcs.Launch(arcs, toss, model, velocity, workspace:GetServerTimeNow())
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
