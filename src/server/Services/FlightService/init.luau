--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Geodesy = require(ReplicatedStorage.World.Geodesy)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Focus = require(script.Focus)
local Impacts = require(script.Impacts)
local Neighbors = require(script.Neighbors)
local Standins = require(script.Standins)
local Types = require(script.Types)

type Pilot = Types.Pilot
local FlightService = { Name = "FlightService" }
local pilots: { [Player]: Pilot } = {}
local ruins = Impacts.New()
local inputLimit = RateLimit.new(20, 1)
local actionLimit = RateLimit.new(5, 1)
local services: { [string]: any } = {}
local trove: typeof(Trove.new())? = nil
local originalAutoLoads = true
local crowd = "Pilots"

local function render(state: Flight.State): (number, Vector3)
	local city, east, south = Flight.District(state)
	local scale = Planet.SurfaceScale
	return city, Vector3.new(east * scale, Planet.RenderHeight + state.Altitude * scale, south * scale)
end

local function shock(
	player: Player,
	pilot: Pilot,
	state: Flight.State,
	strength: number,
	force: number
): boolean
	if not Impacts.Shock(state, ruins, strength) then
		return false
	end
	pilot.ShockAt = os.clock() + Planet.ShockCooldown
	local city, center = render(state)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if pilot.Walking and root and root:IsA("BasePart") then
		center = root.Position
	end
	if city == 1 then
		local t = math.clamp(force, 0, 1)
		services.NpcService:Shockwave(center, 60 + 60 * t, 40 + 70 * t, player)
	end
	return true
end

local function embody(player: Player)
	local pilot = pilots[player]
	if not pilot or player.Character then
		return
	end
	local _, east, south = Flight.District(pilot.State)
	local scale = Planet.SurfaceScale
	local at = Vector3.new(
		east * scale,
		Planet.RenderHeight + math.min(pilot.State.Altitude, Planet.WalkCeiling) * scale,
		south * scale
	)
	pcall(player.RequestStreamAroundAsync, player, at, 6)
	if pilots[player] ~= pilot or player.Character then
		return
	end
	local ok = pcall(player.LoadCharacterAsync, player)
	local character = player.Character
	if not ok or not character then
		task.delay(2, embody, player)
		return
	end
	character:PivotTo(CFrame.lookAlong(at, Vector3.zAxis))
end

local function respawn(player: Player)
	local pilot = pilots[player]
	if not pilot then
		return
	end
	pilot.State = Flight.Spawn(player.UserId)
	pilot.Walking, pilot.Course, pilot.ManualTumble = true, 0, false
	player:SetAttribute("Walking", true)
	embody(player)
end

local function dressed(player: Player, character: Model)
	local function group(item: Instance)
		if item:IsA("BasePart") then
			item.CollisionGroup = crowd
		end
	end
	for _, item in character:GetDescendants() do
		group(item)
	end
	character.DescendantAdded:Connect(group)
	character.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.Died:Once(function()
			task.wait(2)
			if player.Character == character then
				character:Destroy()
				player.Character = nil
				respawn(player)
			end
		end)
	end
end

local function loaded(player: Player)
	pilots[player] = {
		State = Flight.Spawn(player.UserId),
		Input = Vector3.zero,
		Boost = false,
		BoostTime = 0,
		ManualTumble = false,
		Recover = false,
		Course = 0,
		LastInput = 0,
		Ready = false,
		ShockAt = 0,
		Walking = true,
		Focus = Focus.New(),
	}
	player:SetAttribute("Walking", true)
end

local function releasing(player: Player)
	Impacts.Leave(ruins, player)
	local pilot = pilots[player]
	if pilot then
		Focus.Release(player, pilot.Focus)
	end
	Neighbors.Forget(player)
	Standins.Forget(player)
	pilots[player] = nil
	inputLimit:Remove(player)
	actionLimit:Remove(player)
end

local function input(player: Player, direction: Vector3, boost: boolean, recover: boolean)
	if not inputLimit:Allow(player) then
		return
	end
	local pilot = pilots[player]
	if
		not pilot
		or not services.DataService:GetData(player)
		or typeof(direction) ~= "Vector3"
		or typeof(boost) ~= "boolean"
		or typeof(recover) ~= "boolean"
	then
		return
	end
	local length = direction.Magnitude
	if not (length <= 1.002) then
		return
	end
	if not pilot.Ready then
		pilot.Ready = true
		Impacts.Subscribe(ruins, player, pilot.State)
		task.spawn(embody, player)
	end
	pilot.Input, pilot.Boost, pilot.LastInput = direction / math.max(1, length), boost, os.clock()
	pilot.Recover = recover
	if not boost or length < 0.05 then
		pilot.BoostTime = 0
	end
	if length > 0.05 then
		pilot.Course = 0
	end
end

local function action(player: Player, id: number)
	if not actionLimit:Allow(player) then
		return
	end
	local pilot = pilots[player]
	if not pilot or not services.DataService:GetData(player) or typeof(id) ~= "number" or id % 1 ~= 0 then
		return
	end
	if id == Flight.WalkAction or id == Flight.FlyAction then
		local character = player.Character
		if
			character
			and (
				character:GetAttribute("RocketRiding") == true
				or character:GetAttribute("ElevatorRiding") == true
			)
		then
			return
		end
		if id == Flight.FlyAction then
			services.VehicleService:Eject(player)
		end
		local _, _, _, distance = Flight.District(pilot.State)
		local grounded = pilot.State.Altitude < Planet.WalkCeiling and distance < Planet.WalkRange
		pilot.Walking = id == Flight.WalkAction and pilot.Ready and grounded
		pilot.Course, pilot.ManualTumble, pilot.State.Tumble = 0, false, 0
		pilot.State.Velocity = Vector3.zero
		player:SetAttribute("Walking", pilot.Walking)
	elseif id == Flight.ShockAction then
		if os.clock() >= pilot.ShockAt and pilot.Ready then
			shock(player, pilot, pilot.State, 1, 1)
		end
	elseif pilot.Walking then
		return
	elseif id == Flight.TumbleAction then
		pilot.Course = 0
		pilot.ManualTumble = pilot.State.Tumble <= 0
		pilot.State.Tumble = if pilot.ManualTumble then 1 else 0
	elseif id >= 0 and id <= Flight.Destinations then
		pilot.Course = id
		if id > 0 then
			pilot.ManualTumble, pilot.State.Tumble = false, 0
		end
	end
end

local function velocity(pilot: Pilot, dt: number): Vector3
	local state = pilot.State
	local accelerating = pilot.Boost
		and pilot.Input.Magnitude > 0.05
		and pilot.Course == 0
		and state.Tumble <= 0
	pilot.BoostTime = if accelerating then math.min(pilot.BoostTime + dt, Planet.BoostRampSeconds * 8) else 0
	if state.Tumble > 0 then
		if pilot.ManualTumble and not pilot.Recover then
			state.Tumble = 1
		else
			state.Tumble = math.max(0, state.Tumble - dt * (if pilot.Recover then Planet.RecoveryRate else 1))
			if state.Tumble == 0 then
				pilot.ManualTumble = false
			end
		end
		local atmosphere = math.clamp(1 - state.Altitude / 95000, 0, 1)
		local gravity = 18 * (Planet.Radius / (Planet.Radius + state.Altitude)) ^ 2
		return state.Velocity * math.exp(-dt * 0.018 * atmosphere) - Vector3.yAxis * (gravity * dt)
	end
	if pilot.Course == 0 then
		return Flight.Thrust(state, pilot.Input, pilot.Boost, pilot.BoostTime, dt)
	end
	local target, arrived = Flight.Course(state, pilot.Course)
	if arrived then
		pilot.Course = 0
	end
	return state.Velocity:Lerp(target, 1 - math.exp(-7 * dt))
end

local function walk(player: Player, pilot: Pilot, dt: number)
	local state = pilot.State
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local _, east, south = Flight.District(state)
	local scale = Planet.SurfaceScale
	local goal = Vector3.new(root.Position.X, root.Position.Y - Planet.RenderHeight, root.Position.Z) / scale
	local delta = goal - Vector3.new(east, state.Altitude, south)
	local limit = Planet.BoostSpeed * dt
	if delta.Magnitude > limit then
		delta = delta.Unit * limit
	end
	state.Velocity = delta / dt
	state.Latitude, state.Longitude =
		Geodesy.Offset(state.Latitude, state.Longitude, delta.X, -delta.Z, Planet.Radius)
	state.Altitude = math.clamp(state.Altitude + delta.Y, Planet.SeaFloor, Planet.WalkCeiling)
end

local function step(player: Player, pilot: Pilot, dt: number)
	local state = pilot.State
	state.Velocity = velocity(pilot, dt)
	local hit, crushed = Impacts.Sweep(state, dt, ruins)
	if hit then
		pilot.Course = 0
		if crushed == 0 then
			Flight.Advance(state, state.Velocity, math.max(0, dt * hit - 0.002))
			state.Velocity = state.Velocity * -0.16 + Vector3.yAxis * 5
			return
		end
		if state.Velocity.Magnitude > Planet.BoostSpeed * 0.65 and os.clock() >= pilot.ShockAt then
			local contact = table.clone(state)
			Flight.Advance(contact, state.Velocity, dt * hit)
			shock(player, pilot, contact, 0.74, state.Velocity.Magnitude / Planet.BoostSpeed)
		end
	end
	local nextAltitude = state.Altitude + state.Velocity.Y * dt
	Flight.Advance(state, state.Velocity, dt)
	if crushed > 0 then
		state.Velocity *= Planet.ImpactRetention ^ crushed
	end
	if nextAltitude > Planet.MaxAltitude then
		state.Velocity *= Vector3.new(1, 0, 1)
	end
	if nextAltitude < state.Altitude then
		if state.Velocity.Y < -Planet.ImpactSpeed then
			if
				os.clock() >= pilot.ShockAt
				and shock(player, pilot, state, 0.8, -state.Velocity.Y / Planet.BoostSpeed)
			then
				services.ProgressService:Stunt(player, "HeroLanding", 1)
			end
			state.Tumble = 1.3
			state.Velocity *= Vector3.new(0.98, -0.22, 0.98)
		else
			state.Velocity *= Vector3.new(1, 0, 1)
		end
	end
end

function FlightService.Init(_self: any, registry: { [string]: any })
	services = registry
	trove = Trove.new()
	PhysicsService:RegisterCollisionGroup(crowd)
	PhysicsService:CollisionGroupSetCollidable(crowd, crowd, false)
end

function FlightService.Start(_self: any)
	local cleanup = assert(trove, "FlightService.Init must run first")
	originalAutoLoads = Players.CharacterAutoLoads
	Players.CharacterAutoLoads = false
	services.DataService.PlayerLoaded:Connect(loaded)
	services.DataService.PlayerReleasing:Connect(releasing)
	cleanup:Add(Packets.FlightInput.OnServerEvent:Connect(input))
	cleanup:Add(Packets.FlightAction.OnServerEvent:Connect(action))
	cleanup:Add(Players.PlayerRemoving:Connect(releasing))
	local function joined(player: Player)
		cleanup:Add(player.CharacterAdded:Connect(function(character)
			dressed(player, character)
		end))
	end
	cleanup:Add(Players.PlayerAdded:Connect(joined))
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	local accumulator, publish, expiry, peers = 0, 0, 0, 0
	cleanup:Add(RunService.Heartbeat:Connect(function(dt: number)
		accumulator = math.min(accumulator + dt, Planet.PhysicsStep * 15)
		publish += dt
		peers += dt
		expiry += dt
		local steps = math.floor(accumulator / Planet.PhysicsStep)
		accumulator -= steps * Planet.PhysicsStep
		for player, pilot in pilots do
			if os.clock() - pilot.LastInput > 0.85 then
				pilot.Input = Vector3.zero
				pilot.Boost = false
				pilot.Recover = false
			end
			for _ = 1, steps do
				if pilot.Walking then
					walk(player, pilot, Planet.PhysicsStep)
				else
					step(player, pilot, Planet.PhysicsStep)
				end
			end
			if pilot.Ready then
				local _, at = render(pilot.State)
				Focus.Step(
					player,
					pilot.Focus,
					at,
					pilot.State.Velocity,
					pilot.Walking,
					dt,
					Standins.Content,
					Standins.Pending(player)
				)
			else
				Focus.Follow(player, pilot.Focus)
			end
			if pilot.Ready and publish >= Planet.SnapshotStep then
				local s = pilot.State
				Impacts.Subscribe(ruins, player, s)
				Packets.FlightState:FireClient(
					player,
					s.Latitude,
					s.Longitude,
					s.Altitude,
					s.Velocity,
					s.Tumble,
					if pilot.Walking then Flight.WalkCourse else pilot.Course,
					workspace:GetServerTimeNow() - accumulator,
					pilot.BoostTime
				)
			end
		end
		Impacts.Flush(ruins)
		Standins.Step(dt, pilots)
		if peers >= Planet.PeerInterval then
			peers %= Planet.PeerInterval
			Neighbors.Publish(pilots)
		end
		if publish >= Planet.SnapshotStep then
			publish %= Planet.SnapshotStep
		end
		if expiry >= 1 then
			expiry = 0
			Impacts.Expire(ruins, workspace:GetServerTimeNow())
		end
	end))
end

function FlightService.Destroy(_self: any)
	if trove then
		trove:Destroy()
	end
	Players.CharacterAutoLoads = originalAutoLoads
	table.clear(pilots)
	ruins = Impacts.New()
end

function FlightService.Pilots(_self: any): { { Position: Vector3, Velocity: Vector3 } }
	local list = {}
	for _, pilot in pilots do
		if pilot.Ready and not pilot.Walking then
			local city, position = render(pilot.State)
			if city == 1 then
				table.insert(
					list,
					{ Position = position, Velocity = pilot.State.Velocity * Planet.SurfaceScale }
				)
			end
		end
	end
	return list
end

function FlightService.Ruin(_self: any, city: number, x: number, z: number)
	local radius = Planet.CityRadius
	local wreck = ruins.Cities[city].Wrecks[(x + radius) * (2 * radius + 1) + z + radius]
	return if wreck and wreck.Expires > workspace:GetServerTimeNow() then wreck else nil
end

return FlightService
