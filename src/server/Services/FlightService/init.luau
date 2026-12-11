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
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Feats = require(script.Feats)
local Focus = require(script.Focus)
local Impacts = require(script.Impacts)
local Neighbors = require(script.Neighbors)
local Standins = require(script.Standins)
local Types = require(script.Types)

type Pilot = Types.Pilot
local FlightService = { Name = "FlightService", Wrecked = Signal.new() }
local pilots: { [Player]: Pilot } = {}
local ruins = Impacts.New()
local inputLimit = RateLimit.new(20, 1)
local actionLimit = RateLimit.new(5, 1)
local services: { [string]: any } = {}
local trove: typeof(Trove.new())? = nil
local originalAutoLoads = true
local crowd = "Pilots"
local razed, razedAt = 0, 0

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
	local done, share = Impacts.Shock(state, ruins, strength)
	if not done then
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
		if share > 0 then
			FlightService.Wrecked:Fire(player, center, share)
		end
	end
	return true
end

local function ground(position: Vector3): Vector3
	return (position - Vector3.yAxis * Planet.RenderHeight) / Planet.SurfaceScale
end

local function smashed(player: Player, state: Flight.State, share: number)
	local city, center = render(state)
	if city == 1 and share > 0 then
		FlightService.Wrecked:Fire(player, center, share)
	end
end

local function mark(player: Player, pilot: Pilot)
	player:SetAttribute("Walking", pilot.Walking)
	player:SetAttribute("Flying", pilot.Airborne)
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
	pilot.Walking, pilot.Airborne, pilot.Course, pilot.ManualTumble, pilot.Power = true, false, 0, false, 0
	mark(player, pilot)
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
		humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
			local pilot = pilots[player]
			if humanoid.SeatPart and pilot and pilot.Walking and pilot.Airborne then
				pilot.Airborne, pilot.Power = false, 0
				mark(player, pilot)
			end
		end)
		humanoid.Died:Once(function()
			for _, part in character:GetChildren() do
				if part:IsA("BasePart") and part:CanSetNetworkOwnership() then
					part:SetNetworkOwner(player)
				end
			end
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
		Limit = nil,
		Power = 0,
		ManualTumble = false,
		Recover = false,
		Course = 0,
		LastInput = 0,
		Ready = false,
		ShockAt = 0,
		Walking = true,
		Airborne = false,
		Dive = 0,
		DiveAt = 0,
		HandoffAt = 0,
		LiftAt = 0,
		Focus = Focus.New(),
		Feats = Feats.New(services),
	}
	player:SetAttribute("Walking", true)
	player:SetAttribute("Flying", false)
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

local function input(player: Player, direction: Vector3, boost: boolean, recover: boolean, gear: number)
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
		or typeof(gear) ~= "number"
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
	pilot.Recover, pilot.Limit = recover, Planet.DashGears[gear]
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
			if pilot.Walking and pilot.Ready and not pilot.Airborne then
				pilot.Airborne, pilot.Course, pilot.Power = true, 0, 0
				mark(player, pilot)
			end
			return
		end
		if pilot.Walking then
			if pilot.Airborne then
				pilot.Airborne, pilot.Power = false, 0
				mark(player, pilot)
			end
			return
		end
		local _, _, _, distance = Flight.District(pilot.State)
		if pilot.Ready and pilot.State.Altitude < Planet.WalkCeiling and distance < Planet.WalkRange then
			pilot.Walking, pilot.Airborne, pilot.HandoffAt = true, false, os.clock()
			pilot.Course, pilot.ManualTumble, pilot.State.Tumble, pilot.Power = 0, false, 0, 0
			pilot.State.Velocity = Vector3.zero
			mark(player, pilot)
		end
	elseif id == Flight.SlamAction then
		if pilot.Walking and pilot.Airborne then
			local speed = pilot.Dive
			local hard = os.clock() - pilot.DiveAt < 0.6 and speed >= Planet.ImpactSpeed * 0.6
			pilot.Airborne, pilot.Power, pilot.Dive = false, 0, 0
			mark(player, pilot)
			if not hard then
				return
			end
			Feats.Landed(player, pilot, speed)
			if
				os.clock() >= pilot.ShockAt
				and shock(player, pilot, pilot.State, 0.8, speed / Planet.BoostSpeed)
			then
				services.ProgressService:Stunt(player, "HeroLanding", 1)
			end
		end
	elseif id == Flight.ShockAction then
		if
			os.clock() >= pilot.ShockAt
			and pilot.Ready
			and services.ProgressService:Perk(player, "Shockwave")
		then
			shock(player, pilot, pilot.State, 1, 1)
		end
	elseif id == Flight.TumbleAction then
		if pilot.Walking then
			return
		end
		pilot.Course = 0
		pilot.ManualTumble = pilot.State.Tumble <= 0
		pilot.State.Tumble = if pilot.ManualTumble then 1 else 0
	elseif id >= 0 and id <= Flight.Destinations then
		if pilot.Walking then
			if id == 0 or not pilot.Ready then
				return
			end
			pilot.Walking, pilot.Airborne = false, true
			mark(player, pilot)
		end
		pilot.Course = id
		if id > 0 then
			pilot.ManualTumble, pilot.State.Tumble = false, 0
		end
	end
end

local function velocity(pilot: Pilot, dt: number): Vector3
	local state = pilot.State
	pilot.Power = Flight.Charge(
		pilot.Power,
		pilot.Boost and pilot.Input.Magnitude > 0.05 and pilot.Course == 0 and state.Tumble <= 0,
		dt,
		pilot.Limit
	)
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
		return Flight.Thrust(state, pilot.Input, pilot.Power, dt)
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
	local airborne = pilot.Airborne
	if airborne and os.clock() - pilot.HandoffAt < 1.5 and delta.Magnitude > 80 then
		Flight.Advance(state, state.Velocity, dt)
		return
	end
	local cap = if airborne
		then Flight.DashSpeed(state.Altitude, math.min(1, pilot.Power + 0.25)) * 1.3 + 30
		else Planet.BoostSpeed
	if delta.Magnitude > cap * dt then
		delta = delta.Unit * cap * dt
	end
	state.Velocity = delta / dt
	if airborne then
		local now = os.clock()
		local moving = root.AssemblyLinearVelocity / scale
		local fall = -moving.Y
		if fall >= pilot.Dive or now - pilot.DiveAt > 0.5 then
			pilot.Dive, pilot.DiveAt = fall, now
		end
		if delta.Magnitude > 0 and moving.Magnitude >= Planet.ImpactSpeed then
			local hit, crushed, share = Impacts.Sweep(state, dt, ruins)
			if crushed > 0 then
				Feats.Smash(player, pilot, crushed)
				smashed(player, state, share)
			end
			if
				hit
				and crushed > 0
				and moving.Magnitude > Planet.BoostSpeed * 0.65
				and now >= pilot.ShockAt
			then
				local contact = table.clone(state)
				Flight.Advance(contact, state.Velocity, dt * hit)
				shock(player, pilot, contact, 0.74, moving.Magnitude / Planet.BoostSpeed)
			end
		end
	end
	state.Latitude, state.Longitude =
		Geodesy.Offset(state.Latitude, state.Longitude, delta.X, -delta.Z, Planet.Radius)
	state.Altitude = math.clamp(
		state.Altitude + delta.Y,
		Planet.SeaFloor,
		if airborne then Planet.MaxAltitude else Planet.WalkCeiling
	)
end

local function handoff(player: Player, pilot: Pilot)
	if not pilot.Ready or not pilot.Airborne then
		return
	end
	local state = pilot.State
	if pilot.Walking then
		local _, _, _, distance = Flight.District(state)
		if state.Altitude > Planet.WalkCeiling or distance > Planet.WalkRange then
			pilot.Walking, pilot.LiftAt = false, os.clock()
			mark(player, pilot)
		end
	elseif
		pilot.Course == 0
		and state.Altitude < Planet.AirCeiling
		and os.clock() - pilot.LiftAt >= Planet.LiftSeconds
	then
		local _, _, _, distance = Flight.District(state)
		if distance < Planet.WalkRange - 500 then
			pilot.Walking, pilot.HandoffAt = true, os.clock()
			pilot.ManualTumble, state.Tumble = false, 0
			mark(player, pilot)
		end
	end
end

local function step(player: Player, pilot: Pilot, dt: number)
	local state = pilot.State
	state.Velocity = Flight.Brake(state.Altitude, velocity(pilot, dt))
	local hit, crushed, share = Impacts.Sweep(state, dt, ruins)
	if hit then
		pilot.Course = 0
		if crushed > 0 then
			Feats.Smash(player, pilot, crushed)
			smashed(player, state, share)
		end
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
		local fall = -state.Velocity.Y
		if fall > Planet.ImpactSpeed then
			Feats.Landed(player, pilot, fall)
			if os.clock() >= pilot.ShockAt and shock(player, pilot, state, 0.8, fall / Planet.BoostSpeed) then
				services.ProgressService:Stunt(player, "HeroLanding", 1)
			end
		end
		state.Velocity *= Vector3.new(1, 0, 1)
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
					if pilot.Airborne then
						pilot.Power = Flight.Charge(pilot.Power, pilot.Boost, Planet.PhysicsStep, pilot.Limit)
					end
					walk(player, pilot, Planet.PhysicsStep)
				else
					step(player, pilot, Planet.PhysicsStep)
				end
				if pilot.Airborne and pilot.Ready then
					Feats.Step(player, pilot, Planet.PhysicsStep)
				end
			end
			handoff(player, pilot)
			if pilot.Ready then
				local state = pilot.State
				local _, east, south, distance = Flight.District(state)
				local scale = Planet.SurfaceScale
				Focus.Step(
					player,
					pilot.Focus,
					if pilot.Walking
						then Vector3.new(
							east * scale,
							Planet.RenderHeight + state.Altitude * scale,
							south * scale
						)
						else Flight.Anchor(east, south, distance, state.Altitude),
					pilot.State.Velocity,
					pilot.Walking and not pilot.Airborne,
					pilot.Walking and pilot.Airborne,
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
					if not pilot.Walking
						then pilot.Course
						elseif pilot.Airborne then Flight.AirCourse
						else Flight.WalkCourse,
					workspace:GetServerTimeNow() - accumulator,
					pilot.Power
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
		if pilot.Ready and (pilot.Airborne or not pilot.Walking) then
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

function FlightService.Where(_self: any, player: Player): (Vector3?, Vector3)
	local pilot = pilots[player]
	if not pilot or not pilot.Ready then
		return nil, Vector3.zero
	end
	local city, position = render(pilot.State)
	if city ~= 1 then
		return nil, Vector3.zero
	end
	return position, pilot.State.Velocity * Planet.SurfaceScale
end

function FlightService.Respawn(_self: any, player: Player)
	local character = player.Character
	if character then
		character:Destroy()
		player.Character = nil
	end
	respawn(player)
end

function FlightService.Blast(_self: any, center: Vector3, radius: number, power: number, by: Player?)
	local tune = Planet.Demolition
	local now = os.clock()
	if now - razedAt >= 1 then
		razed, razedAt = 0, now
	end
	if power < tune.Power or razed >= tune.Rate then
		return
	end
	local share = Impacts.Blast(ruins, 1, ground(center), radius / Planet.SurfaceScale, power)
	if share > 0 then
		razed += 1
		if by then
			FlightService.Wrecked:Fire(by, center, share)
		end
	end
end

function FlightService.Cast(_self: any, from: Vector3, path: Vector3): number?
	return Impacts.Cast(ruins, 1, ground(from), path / Planet.SurfaceScale)
end

function FlightService.Ruin(_self: any, city: number, x: number, z: number)
	local radius = Planet.CityRadius
	local wreck = ruins.Cities[city].Wrecks[(x + radius) * (2 * radius + 1) + z + radius]
	return if wreck and wreck.Expires > workspace:GetServerTimeNow() then wreck else nil
end

return FlightService
