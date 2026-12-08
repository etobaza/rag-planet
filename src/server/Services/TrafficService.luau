--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Lifecycle = require(ReplicatedStorage.Lifecycle)
local Config = require(ReplicatedStorage.Config.Traffic)
local Planet = require(ReplicatedStorage.Config.Planet)
local Packets = require(ReplicatedStorage.Packets)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Slots = require(ReplicatedStorage.Traffic.Slots)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Roads = require(ReplicatedStorage.World.Roads)
local Roster = require(ReplicatedStorage.Traffic.Roster)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Solids = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Solids)
local ModelLibrary = require(script.Parent.Parent.Utils.ModelLibrary)

type Lot = { Names: { string }, Spots: { number }, Origin: CFrame }
type Real = { Model: Model, Owner: Player, At: number, Id: number }

local TrafficService: Lifecycle.System & { [string]: any } = {
	Name = "TrafficService",
	Taken = Signal.new(),
	Crashed = Signal.new(),
}
local services: { [string]: any } = {}
local connections: { any } = {}
local limits = {
	Take = RateLimit.new(3, 2),
	Park = RateLimit.new(3, 2),
	Crash = RateLimit.new(4, 2),
	Hit = RateLimit.new(4, 2),
}
local struck: { [Model]: number } = {}
local s, cell, limit = Planet.SurfaceScale, Planet.Cell, Planet.CityRadius
local road = Planet.RenderHeight - 0.15 * s
local kinds, minds = Config.Kinds, Config.Minds
local map = Roads.New(Planet.Cities[1].Seed, limit, cell)
local lots: { [number]: Lot } = {}
local stored = 0
local reals: { Real } = {}
local cars: { [number]: Roster.Car | false } = {}
local book = Roster.New(map)
local listedCount = 0
local worker: thread? = nil
local taken, parkedOut, wrecked = 0, 0, 0
local sweeper: thread? = nil

local function whole(value: any, low: number, high: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= low and value <= high
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function walker(player: Player): BasePart?
	if player:GetAttribute("Walking") ~= true or services.VehicleService:Occupied(player) then
		return nil
	end
	return rootOf(player)
end

local function forget(real: Real)
	local index = table.find(reals, real)
	if index then
		table.remove(reals, index)
	end
end

local function removed(model: Model)
	for _, real in reals do
		if real.Model == model then
			forget(real)
			break
		end
	end
	model:SetAttribute("TrafficId", nil)
	model:SetAttribute("TrafficOwner", nil)
	model:SetAttribute("Traffic", nil)
end

local function room(player: Player): boolean
	local mine = 0
	for index = #reals, 1, -1 do
		if not reals[index].Model.Parent then
			table.remove(reals, index)
		end
	end
	for _, real in reals do
		mine += if real.Owner == player then 1 else 0
	end
	for _, real in table.clone(reals) do
		local full = #reals >= Config.Real.Limit
		if not full and mine < Config.Real.PerPlayer then
			break
		end
		if full or real.Owner == player then
			services.VehicleService:Remove(real.Model)
			if not real.Model.Parent then
				forget(real)
				mine -= if real.Owner == player then 1 else 0
			end
		end
	end
	return #reals < Config.Real.Limit and mine < Config.Real.PerPlayer
end

local function driver(frame: CFrame, mind: number)
	local temper = minds[mind] or minds[1]
	local door = (frame * CFrame.new(-Config.Driver.Door, 0.4, 0)).Position
	local model = services.CityFolkService:Adopt(door)
	if not model then
		return
	end
	local npcs = services.NpcService
	npcs:Say(model, "Crash", true)
	if temper.Fights > 0.5 then
		npcs:Watch(model, frame.Position, Config.Driver.Flee)
	else
		npcs:Scare(model, frame.Position, Config.Driver.Flee)
	end
end

local function hand(player: Player, kind: string, frame: CFrame, paint: Color3, id: number): Model?
	local model = services.VehicleService:Spawn(kind, frame, paint, Config.Real.Limit)
	if not model then
		return nil
	end
	table.insert(reals, { Model = model, Owner = player, At = os.clock(), Id = id })
	if id >= 0 then
		model:SetAttribute("TrafficId", id)
	end
	services.VehicleService:Seat(model, player)
	return model
end

local function refuse(what: string, why: string)
	local folder = ReplicatedStorage:FindFirstChild("TrafficModels")
	if folder then
		folder:SetAttribute("Refused", `{what} {why}`)
	end
end

local function listed(id: any, position: Vector3): Roster.Car?
	if not whole(id, 0, 65535) then
		return nil
	end
	for _, real in reals do
		if real.Id == id and real.Model.Parent then
			return nil
		end
	end
	local seen = cars[id]
	local car: Roster.Car? = nil
	if seen == nil then
		if listedCount >= 256 then
			table.clear(cars)
			Roster.Clear(book)
			listedCount = 0
		end
		car = Roster.Car(book, id)
		cars[id] = if car then car else false
		listedCount += 1
	elseif seen then
		car = seen :: Roster.Car
	end
	if not car then
		return nil
	end
	local index, at = Roster.Where(car, workspace:GetServerTimeNow())
	local x, z = Roads.Point(car.Legs[index], at)
	if (x - position.X / s) ^ 2 + (z - position.Z / s) ^ 2 > Config.Take.Drift ^ 2 then
		return nil
	end
	return car
end

local function take(player: Player, id: any, position: any, yaw: any): boolean
	if
		not limits.Take:Allow(player)
		or typeof(position) ~= "Vector3"
		or type(yaw) ~= "number"
		or yaw ~= yaw
		or math.abs(yaw) > 7
		or position ~= position
	then
		return false
	end
	local car = listed(id, position)
	local body = walker(player)
	if not car or not body then
		refuse("Take", if car then "Body" else "Car")
		return false
	end
	local row = kinds[car.Kind]
	local gap = (body.Position - position) * Vector3.new(1, 0, 1)
	if
		gap.Magnitude > Config.Take.Reach + Config.Take.Slack
		or math.abs(position.Y - road) > 4
		or Site.Inside(position, 10)
	then
		refuse("Take", "Reach")
		return false
	end
	local leg, at = Roads.Nearest(map, position.X / s, position.Z / s, row.Lane)
	if not leg then
		return false
	end
	local x, z = Roads.Point(leg, at)
	if (x - position.X / s) ^ 2 + (z - position.Z / s) ^ 2 > Config.Take.Lane ^ 2 or not room(player) then
		refuse("Take", "Lane")
		return false
	end
	local frame = CFrame.new(position.X, road + 0.1, position.Z) * CFrame.Angles(0, yaw, 0)
	local rgb = row.Paints[car.Paint]
	if not hand(player, row.Model, frame, Color3.fromRGB(rgb[1], rgb[2], rgb[3]), car.Id) then
		refuse("Take", "Spawn")
		return false
	end
	taken += 1
	driver(frame, car.Mind)
	TrafficService.Taken:Fire(player, position)
	return true
end

local function wound(player: Player, npc: Model, rider: boolean)
	local combat = services.CombatService
	local fighter = combat:Fighter(player)
	local tool = fighter and fighter.Tool
	local part = npc:FindFirstChild(if rider then "UpperTorso" else "Head")
	local body = rootOf(player)
	if not tool or tool.Damage <= 0 or not part or not part:IsA("BasePart") or not body then
		return
	end
	local away = part.Position - body.Position
	local direction = if away.Magnitude > 0.1 then away.Unit else Vector3.yAxis
	combat.Hits.Apply(
		combat:Context(),
		part,
		tool.Kind,
		tool.Damage,
		part.Position,
		direction,
		tool.Impulse,
		player,
		false,
		tool
	)
end

local function react(
	player: Player,
	npc: Model,
	velocity: Vector3,
	thrown: boolean,
	hurt: boolean,
	rider: boolean
)
	local torso = npc:FindFirstChild("UpperTorso")
	if not npc.Parent or not torso or not torso:IsA("BasePart") then
		return
	end
	if thrown then
		local npcs = services.NpcService
		npcs:Throw(npc, 3)
		npcs:Ragdoll(npc, 3)
		npcs:Push(npc, torso, (velocity * 0.5 + Vector3.yAxis * 14) * 14, player)
	end
	if hurt and player.Parent then
		wound(player, npc, rider)
	end
end

local function crash(player: Player, id: any, position: any, yaw: any, velocity: any, token: any, harm: any)
	if
		not limits.Crash:Allow(player)
		or not whole(token, 0, 65535)
		or not whole(harm, 0, 3)
		or typeof(position) ~= "Vector3"
		or typeof(velocity) ~= "Vector3"
		or type(yaw) ~= "number"
		or yaw ~= yaw
		or math.abs(yaw) > 7
		or position ~= position
		or velocity ~= velocity
	then
		return
	end
	local car = listed(id, position)
	local ride = services.VehicleService:Occupied(player)
	local body = if ride then ride.PrimaryPart elseif harm > 0 then rootOf(player) else nil
	if not car or not body or player:GetAttribute("Walking") ~= true then
		refuse("Crash", if car then "Body" else "Car")
		return
	end
	local row = kinds[car.Kind]
	local gap = (body.Position - position) * Vector3.new(1, 0, 1)
	local range = if harm > 0 then Config.Ram.Shot else Config.Ram.Range
	if
		gap.Magnitude > range + body.AssemblyLinearVelocity.Magnitude * 0.6
		or math.abs(position.Y - road) > 8
		or velocity.Magnitude > 220
		or Site.Inside(position, 10)
	then
		return
	end
	local leg, at = Roads.Nearest(map, position.X / s, position.Z / s, row.Lane)
	if not leg then
		return
	end
	local x, z = Roads.Point(leg, at)
	if (x - position.X / s) ^ 2 + (z - position.Z / s) ^ 2 > 144 or not room(player) then
		return
	end
	local frame = CFrame.new(position.X, road + 0.1, position.Z) * CFrame.Angles(0, yaw, 0)
	local rgb = row.Paints[car.Paint]
	local vehicles = services.VehicleService
	local model = vehicles:Spawn(row.Model, frame, Color3.fromRGB(rgb[1], rgb[2], rgb[3]), Config.Real.Limit)
	if not model then
		return
	end
	table.insert(reals, { Model = model, Owner = player, At = os.clock(), Id = car.Id })
	model:SetAttribute("TrafficId", car.Id)
	model:SetAttribute("TrafficOwner", player.UserId)
	model:SetAttribute("Traffic", token)
	vehicles:Lend(model, player, Config.Ram.Lend)
	local side = if row.Rider then Config.Driver.Dismount else Config.Driver.Door
	local npc = services.CityFolkService:Adopt((frame * CFrame.new(-side, 0.4, 0)).Position)
	if npc then
		services.NpcService:Say(npc, "Crash", true)
		local thrown = if harm > 0 then harm == 3 else velocity.Magnitude > Config.Ram.Eject
		if not thrown then
			services.NpcService:Scare(npc, frame.Position, Config.Driver.Flee)
		end
		if thrown or harm >= 2 then
			task.delay(Config.Driver.Ready, react, player, npc, velocity, thrown, harm >= 2, row.Rider)
		end
	end
	wrecked += 1
	TrafficService.Crashed:Fire(player, position, harm)
end

local function hit(player: Player, id: any, target: any, speed: any)
	if
		not limits.Hit:Allow(player)
		or type(speed) ~= "number"
		or speed ~= speed
		or typeof(target) ~= "Instance"
	then
		return
	end
	local npc = services.NpcService:Find(target)
	local part = npc and npc.PrimaryPart
	local body = rootOf(player)
	local now = os.clock()
	if not npc or not part or not body or now - (struck[npc] or 0) < Config.Knock.Gap then
		return
	end
	local position = part.Position
	local car = listed(id, position)
	if
		not car
		or (body.Position - position).Magnitude > Config.ObstacleReach * s
		or math.abs(position.Y - road) > 14
	then
		return
	end
	local row = kinds[car.Kind]
	local east, south = position.X / s, position.Z / s
	local leg, at = Roads.Nearest(map, east, south, row.Lane)
	if not leg then
		return
	end
	local x, z, hx, hz = Roads.Point(leg, at)
	if (x - east) ^ 2 + (z - south) ^ 2 > (row.Width / 2 + 1) ^ 2 then
		return
	end
	local impact = math.min(speed, leg.Limit * row.Speed * Config.FleePace) * s
	local by = services.NpcService:Culprit(npc, Config.Knock.Credit)
	if services.VehicleService:Strike(npc, row.Model, Vector3.new(hx, 0, hz), impact, by) then
		struck[npc] = now
	end
end

local function sweep()
	while true do
		task.wait(5)
		local now = os.clock()
		for npc, at in struck do
			if now - at > 5 or not npc.Parent then
				struck[npc] = nil
			end
		end
		for index = #reals, 1, -1 do
			local real = reals[index]
			if not real.Model.Parent then
				table.remove(reals, index)
			elseif real.Model:GetAttribute("Traffic") ~= nil and now - real.At > Config.Ram.Keep then
				services.VehicleService:Remove(real.Model, true)
			end
		end
	end
end

local function lot(x: number, z: number): Lot
	local id = (x + limit + 1) * 1024 + z + limit + 1
	local known = lots[id]
	if known then
		return known
	end
	if stored >= 48 then
		table.clear(lots)
		stored = 0
	end
	local made: Lot = { Names = {}, Spots = {}, Origin = Solids.Origin(x, z) }
	Solids.Spots(Layout.Describe(x, z, Planet.Cities[1].Seed, limit, cell), made.Names, made.Spots)
	lots[id] = made
	stored += 1
	return made
end

local function park(player: Player, x: any, z: any, index: any): boolean
	if
		not limits.Park:Allow(player)
		or not whole(x, -limit, limit)
		or not whole(z, -limit, limit)
		or not whole(index, 1, 511)
	then
		return false
	end
	local body = walker(player)
	local found = lot(x, z)
	local name = found.Names[index]
	local props = services.StreetPropService
	if not body or not name or not Slots.Car(name) or props:Down(x, z, index) then
		return false
	end
	local frame = Slots.Frame(Solids.Anchor(found.Origin, name, found.Spots, index * 5 - 4))
	local gap = (body.Position - frame.Position) * Vector3.new(1, 0, 1)
	if gap.Magnitude > Config.Parked.Reach + 12 or not room(player) then
		return false
	end
	local origin = CFrame.new(frame.X, road + 0.1, frame.Z) * frame.Rotation
	props:Hide(x, z, index, Config.Parked.Seconds)
	if not hand(player, "Car", origin, Slots.Paint(name) :: Color3, -1) then
		props:Restore(x, z, index)
		return false
	end
	parkedOut += 1
	return true
end

local function showpieces()
	local folder = Instance.new("Folder")
	folder.Name = "TrafficModels"
	folder.Parent = ReplicatedStorage
	for _, kind in kinds do
		local name = `{kind.Model}Lod`
		task.spawn(function()
			local source = ModelLibrary.Get(`Vehicles/{name}`)
			if source and folder.Parent then
				local copy = source:Clone()
				copy.Name = name
				copy:SetAttribute("Ready", true)
				copy.Parent = folder
			end
		end)
	end
	local pending: { [string]: boolean } = {}
	for _, kind in kinds do
		pending[kind.Model] = true
	end
	for _ = 1, 90 do
		for name in pending do
			local model = services.VehicleService:Showpiece(name)
			if model then
				model:SetAttribute("Ready", true)
				model.Parent = folder
				pending[name] = nil
			end
		end
		if not next(pending) then
			break
		end
		task.wait(2)
	end
end

function TrafficService.Stats(_self: any): { [string]: number }
	return { Real = #reals, Taken = taken, Parked = parkedOut, Wrecked = wrecked }
end

function TrafficService.Init(_self: any, registry: { [string]: any })
	services = registry
end

function TrafficService.Start(_self: any)
	Packets.TrafficTake.OnServerInvoke = take
	Packets.TrafficPark.OnServerInvoke = park
	table.insert(connections, Packets.TrafficCrash.OnServerEvent:Connect(crash))
	table.insert(connections, Packets.TrafficHit.OnServerEvent:Connect(hit))
	table.insert(connections, services.VehicleService.Removed:Connect(removed))
	sweeper = task.spawn(sweep)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			limits.Take:Remove(player)
			limits.Park:Remove(player)
			limits.Crash:Remove(player)
			limits.Hit:Remove(player)
		end)
	)
	worker = task.spawn(showpieces)
end

function TrafficService.Destroy(_self: any)
	Packets.TrafficTake.OnServerInvoke = nil
	Packets.TrafficPark.OnServerInvoke = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if worker and coroutine.status(worker) ~= "dead" then
		task.cancel(worker)
	end
	worker = nil
	if sweeper and coroutine.status(sweeper) ~= "dead" then
		task.cancel(sweeper)
	end
	sweeper = nil
	local folder = ReplicatedStorage:FindFirstChild("TrafficModels")
	if folder then
		folder:Destroy()
	end
	table.clear(reals)
	table.clear(struck)
	table.clear(cars)
	Roster.Clear(book)
	listedCount = 0
	table.clear(lots)
end

return TrafficService
