--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Packets = require(ReplicatedStorage.Packets)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Impacts = require(script.Impacts)
local Neighbors = require(script.Neighbors)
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
	}
end

local function releasing(player: Player)
	Impacts.Leave(ruins, player)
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
	if id == Flight.ShockAction then
		if os.clock() >= pilot.ShockAt and pilot.Ready and Impacts.Shock(pilot.State, ruins, 1) then
			pilot.ShockAt = os.clock() + Planet.ShockCooldown
		end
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

local function step(pilot: Pilot, dt: number)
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
			Impacts.Shock(contact, ruins, 0.74)
			pilot.ShockAt = os.clock() + Planet.ShockCooldown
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
			if os.clock() >= pilot.ShockAt and Impacts.Shock(state, ruins, 0.8) then
				pilot.ShockAt = os.clock() + Planet.ShockCooldown
			end
			state.Tumble = 1.3
			state.Velocity *= Vector3.new(0.98, -0.22, 0.98)
		else
			state.Velocity *= Vector3.new(1, 0, 1)
		end
	end
end

local function publishRig(template: Model, cleanup: typeof(Trove.new()))
	template.Name = "FlightRig"
	for _, item in template:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
			if item.Name ~= "HumanoidRootPart" then
				item.Color = Color3.new(1, 1, 1)
				item.Material = Enum.Material.SmoothPlastic
				if item.Parent == template then
					item.Transparency = 0
				end
			end
		elseif
			item:IsA("LuaSourceContainer")
			or item:IsA("Humanoid")
			or item:IsA("Constraint")
			or item:IsA("JointInstance")
		then
			item:Destroy()
		end
	end
	template.Parent = ReplicatedStorage
	cleanup:Add(template)
end

function FlightService.Init(_self: any, registry: { [string]: any })
	services = registry
	local cleanup = Trove.new()
	trove = cleanup
	local authored = workspace:FindFirstChild("Rig")
	if not (authored and authored:IsA("Model")) then
		authored = ServerStorage:FindFirstChild("FlightRig")
	end
	if authored and authored:IsA("Model") then
		publishRig(authored:Clone(), cleanup)
		return
	end
	local description = Instance.new("HumanoidDescription")
	cleanup:Add(description)
	cleanup:Add(task.defer(function()
		local delaySeconds = 1
		while true do
			local ok, model = pcall(function()
				return Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
			end)
			if ok then
				publishRig(model, cleanup)
				return
			end
			task.wait(delaySeconds)
			delaySeconds = math.min(30, delaySeconds * 2)
		end
	end))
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
	local accumulator, publish, expiry, peers = 0, 0, 0, 0
	cleanup:Add(RunService.Heartbeat:Connect(function(dt: number)
		accumulator = math.min(accumulator + dt, Planet.PhysicsStep * 5)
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
				step(pilot, Planet.PhysicsStep)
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
					pilot.Course,
					workspace:GetServerTimeNow() - accumulator,
					pilot.BoostTime
				)
			end
		end
		Impacts.Flush(ruins)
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

return FlightService
