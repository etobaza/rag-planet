--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Config.StreetProps)
local Packets = require(ReplicatedStorage.Packets)
local PropHits = require(ReplicatedStorage.World.PropHits)
local Ledger = require(ReplicatedStorage.World.PropLedger)
local Planet = require(ReplicatedStorage.Config.Planet)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Slots = require(ReplicatedStorage.Traffic.Slots)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local book = require(script.Parent.Parent.Utils.StreetLedger)
local Fields = require(script.Fields)
local Movers = require(script.Movers)

local StreetPropService = { Name = "StreetPropService", Knocked = Signal.new() }
local services: { [string]: any } = {}
local connections: { any } = {}
local syncLimit = RateLimit.new(2, 10)
local hitLimit = RateLimit.new(Config.ClaimRate, 1)
local apart = { "VehicleBody", "VehicleWheel", "VehicleRider", "CityFloor" }
local downs: { Ledger.Record } = {}
local ups: { number } = {}
local scratch: { number } = {}
local movers: Movers.Context? = nil
local warming: thread? = nil
local board: Folder? = nil
local queued = false
local fastAt, bodyAt, restoreAt = 0, 0, 0
local flat = Vector3.new(1, 0, 1)

local function flush()
	queued = false
	if board then
		board:SetAttribute("Down", book.Count)
		if #downs > 0 then
			board:SetAttribute("Last", downs[#downs].Id)
		end
	end
	if #downs > 0 then
		Packets.StreetProps:Fire(Ledger.Down, Ledger.WriteDown(downs))
		table.clear(downs)
	end
	if #ups > 0 then
		Packets.StreetProps:Fire(Ledger.Up, Ledger.WriteIds(ups))
		table.clear(ups)
	end
end

local function queue()
	if not queued then
		queued = true
		task.defer(flush)
	end
end

local function raise(id: number)
	if Ledger.Clear(book, id) then
		table.insert(ups, id)
		queue()
	end
end

local function lower(id: number, velocity: Vector3, silent: boolean, seconds: number): boolean
	if Ledger.Has(book, id) then
		return false
	end
	while book.Count >= Config.Limit do
		local oldest = Ledger.Oldest(book)
		if not oldest then
			break
		end
		raise(oldest)
	end
	Ledger.Set(book, id, os.clock() + seconds, silent)
	table.insert(downs, { Id = id, Silent = silent, X = velocity.X, Y = velocity.Y, Z = velocity.Z })
	queue()
	return true
end

local function knock(field: Fields.Field, index: number, velocity: Vector3, power: number): boolean
	if Fields.Class(field, index).Tough * Config.Lenient > power then
		return false
	end
	return lower(Ledger.Id(field.X, field.Z, index), velocity, false, Config.Restore)
end

local function sweep(
	from: Vector3,
	to: Vector3,
	half: number,
	velocity: Vector3,
	weight: number,
	low: number?
)
	local power = (velocity * flat).Magnitude * weight
	if power < Config.Classes.Loose.Tough * Config.Lenient then
		return
	end
	Fields.Sweep(from, to, half, function(field, index)
		if not low or Fields.Top(field, index) >= low then
			knock(field, index, velocity, power)
		end
	end)
end

local function walking(): { Vector3 }
	local list: { Vector3 } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and player:GetAttribute("Walking") == true then
			table.insert(list, root.Position)
		end
	end
	return list
end

local function restore(now: number)
	table.clear(scratch)
	Ledger.Due(book, now, scratch)
	if #scratch == 0 then
		return
	end
	local watchers = walking()
	for _, id in scratch do
		local x, z, index = Ledger.Split(id)
		local field = Fields.Get(x, z)
		local seen = false
		if field and index <= field.Count and not book.Silent[id] then
			local at = Fields.World(field, index)
			for _, position in watchers do
				seen = seen or ((position - at) * flat).Magnitude < Config.RestoreClear
			end
		end
		if seen then
			book.Expires[id] = now + Config.RestoreRetry
		else
			raise(id)
		end
	end
end

local function heartbeat(dt: number)
	local context = movers
	if not context then
		return
	end
	fastAt += dt
	bodyAt += dt
	restoreAt += dt
	if fastAt >= Config.Poll then
		debug.profilebegin("Street props movers")
		Movers.Fast(context, math.min(fastAt, 1))
		debug.profileend()
		fastAt = 0
	end
	if bodyAt >= Config.BodyPoll then
		bodyAt = 0
		debug.profilebegin("Street props bodies")
		Movers.Bodies(context)
		debug.profileend()
	end
	if restoreAt >= 1 then
		restoreAt = 0
		restore(os.clock())
	end
end

local function finite(value: Vector3): boolean
	return value == value and value.Magnitude < 1e4
end

local function claim(player: Player, id: number, velocity: Vector3)
	local context = movers
	if
		not context
		or not hitLimit:Allow(player)
		or typeof(id) ~= "number"
		or typeof(velocity) ~= "Vector3"
	then
		return
	end
	if id % 1 ~= 0 or id < 0 or id >= 0x80000000 or not finite(velocity) or Ledger.Has(book, id) then
		return
	end
	local x, z, index = Ledger.Split(id)
	local field = if Ledger.Valid(x, z, index) then Fields.Get(x, z) else nil
	local position, seen, long, weight = Movers.Player(context, player)
	if not field or index > field.Count or not position then
		return
	end
	local speed = PropHits.Granted((velocity * flat).Magnitude, seen)
	local gap = ((Fields.World(field, index) - position) * flat).Magnitude
	local tough = Fields.Class(field, index).Tough
	if
		gap > PropHits.Lead(speed, long) + Config.ClaimReach
		or not PropHits.Falls(tough, speed, weight, Config.Lenient)
	then
		return
	end
	local level = velocity * flat
	if lower(id, if level.Magnitude > speed then level.Unit * speed else level, false, Config.Restore) then
		StreetPropService.Knocked:Fire(player, position, 1)
	end
end

local function groups()
	local own = Config.Group
	if not PhysicsService:IsCollisionGroupRegistered(own) then
		PhysicsService:RegisterCollisionGroup(own)
	end
	for _, name in apart do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
		PhysicsService:CollisionGroupSetCollidable(own, name, false)
	end
end

local function sync(player: Player): buffer
	if not syncLimit:Allow(player) then
		return buffer.create(0)
	end
	local ids: { number } = {}
	for id in book.Expires do
		table.insert(ids, id)
	end
	return Ledger.WriteIds(ids, book)
end

function StreetPropService.Strike(
	_self: any,
	point: Vector3,
	radius: number,
	velocity: Vector3,
	by: Player?,
	weight: number?
): number
	local power = velocity.Magnitude * (weight or Config.Weights.Car)
	local count = 0
	Fields.Circle(point, radius, function(field, index)
		if knock(field, index, velocity, power) then
			count += 1
		end
	end)
	if by and count > 0 then
		StreetPropService.Knocked:Fire(by, point, count)
	end
	return count
end

function StreetPropService.Blast(_self: any, center: Vector3, radius: number, by: Player?): number
	local count = 0
	Fields.Circle(center, radius, function(field, index)
		local away = (Fields.World(field, index) - center) * flat
		local share = 1 - math.min(1, away.Magnitude / radius)
		local out = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		local launch = out * (35 + 70 * share) + Vector3.yAxis * 30 * share
		if knock(field, index, launch, Config.BlastPower * share) then
			count += 1
		end
	end)
	if by and count > 0 then
		StreetPropService.Knocked:Fire(by, center, count)
	end
	return count
end

local function up(field: Fields.Field, index: number): boolean
	return not Ledger.Has(book, Ledger.Id(field.X, field.Z, index))
end

local function solid(field: Fields.Field, index: number): boolean
	local tough = Fields.Class(field, index).Tough
	return tough >= Config.Classes.Pole.Tough and tough < math.huge and up(field, index)
end

function StreetPropService.Shot(
	_self: any,
	by: Player,
	origin: Vector3,
	direction: Vector3,
	tool: { Range: number, Damage: number, Kind: number, Family: string }
): boolean
	local field, index, reach = Fields.Ray(origin, direction, tool.Range, up)
	if not field then
		return false
	elseif Slots.Car(field.Names[index]) then
		services.TrafficService:Shoot(by, field.X, field.Z, index, origin, direction * reach, tool)
		return true
	elseif tool.Family ~= "Gun" then
		return false
	end
	local power = math.min(tool.Damage * Config.ShotPower, Config.ShotLimit)
	return knock(field, index, direction * power * 0.6, power)
end

function StreetPropService.Cast(_self: any, from: Vector3, step: Vector3): number?
	local length = step.Magnitude
	if length < 0.01 or math.min(from.Y, from.Y + step.Y) > Planet.RenderHeight + Config.Tallest then
		return nil
	end
	local field, _, reach = Fields.Ray(from, step / length, length, solid)
	return if field then reach / length else nil
end

function StreetPropService.Cars(
	_self: any,
	center: Vector3,
	radius: number,
	visit: (x: number, z: number, index: number, position: Vector3) -> ()
)
	Fields.Circle(center, radius, function(field, index)
		if Slots.Car(field.Names[index]) and up(field, index) then
			visit(field.X, field.Z, index, Fields.World(field, index))
		end
	end)
end

function StreetPropService.Hide(_self: any, x: number, z: number, index: number, seconds: number)
	if Ledger.Valid(x, z, index) then
		local id = Ledger.Id(x, z, index)
		if not lower(id, Vector3.zero, true, seconds) then
			book.Expires[id] = os.clock() + seconds
		end
	end
end

function StreetPropService.Restore(_self: any, x: number, z: number, index: number)
	if Ledger.Valid(x, z, index) then
		raise(Ledger.Id(x, z, index))
	end
end

function StreetPropService.Down(_self: any, x: number, z: number, index: number): boolean
	return Ledger.Valid(x, z, index) and Ledger.Has(book, Ledger.Id(x, z, index))
end

function StreetPropService.Stats(_self: any): { [string]: number }
	return { Down = book.Count, Cells = Fields.Stored }
end

function StreetPropService.Init(_self: any, registry: { [string]: any })
	services = registry
end

function StreetPropService.Start(self: any)
	movers = {
		Services = services,
		Vehicles = Folders.Get("Vehicles"),
		Last = {},
		Peak = {},
		Seen = {},
		Trail = {},
		Sweep = sweep,
	}
	board = Folders.Get("StreetProps")
	groups()
	table.insert(connections, Packets.StreetPropHit.OnServerEvent:Connect(claim))
	Packets.StreetPropSync.OnServerInvoke = sync
	warming = task.spawn(Fields.Warm)
	table.insert(connections, RunService.Heartbeat:Connect(heartbeat))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			syncLimit:Remove(player)
			hitLimit:Remove(player)
		end)
	)
	local folk = services.CityFolkService
	if folk then
		table.insert(
			connections,
			folk.Landed:Connect(function(_model: Model, kind: string, point: Vector3)
				if kind == "Ground" then
					self:Strike(point, 5, Vector3.new(0, -70, 0), nil, Config.Weights.Body)
				end
			end)
		)
	end
end

function StreetPropService.Destroy(_self: any)
	Packets.StreetPropSync.OnServerInvoke = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	movers = nil
	board = nil
	if warming and coroutine.status(warming) ~= "dead" then
		task.cancel(warming)
	end
	warming = nil
	Ledger.Reset(book)
	Fields.Clear()
end

return StreetPropService
