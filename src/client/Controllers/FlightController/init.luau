--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Stats = game:GetService("Stats")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Planet = require(ReplicatedStorage.Config.Planet)
local Store = require(ReplicatedStorage.Config.Store)
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Flight = require(ReplicatedStorage.World.Flight)
local Geodesy = require(ReplicatedStorage.World.Geodesy)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Packets = require(ReplicatedStorage.Packets)
local Atmosphere = require(script.Atmosphere)
local CityScene = require(script.CityScene)
local Clouds = require(script.Clouds)
local Collapse = require(script.Collapse)
local Controls = require(script.Controls)
local Colliders = require(script.Colliders)
local Pilot = require(script.Pilot)
local Walker = require(script.Walker)
local Pressure = require(script.Pressure)
local Celestials = require(script.Celestials)
local Wingmates = require(script.Wingmates)
local Standins = require(script.Standins)
local Atlas = require(script.Atlas)
local Pace = require(script.Pace)
local EarthDisc = require(script.EarthDisc)
local Seabed = require(script.Seabed)
local Sea = require(script.Sea)
local Harbor = require(script.Harbor)
local Blasts = require(script.Blasts)
local Breach = require(script.Breach)
local Waypoints = require(script.Waypoints)
local DistantCity = require(script.DistantCity)
local Impact = require(script.Impact)
local Dressing = require(script.Dressing)
local Foundry = require(script.Foundry)
local Props = require(script.Props)
local Soar = require(script.Soar)
local Poses = require(script.Poses)
local Fliers = require(script.Fliers)
local Aura = require(script.Aura)
local Body = require(script.Body)
local ImpactWire = require(ReplicatedStorage.World.ImpactWire)
local Joints = require(ReplicatedStorage.Sandbox.Joints)

local FlightController = { Name = "FlightController" }
local trove: typeof(Trove.new())? = nil
local controllers: { [string]: any } = {}
local foundry: Foundry.Kit? = nil
local street: typeof(CityScene.Create(Instance.new("Folder"), nil :: any))? = nil
local control: Controls.Input? = nil
local destination = Vide.source(Flight.OrbitId)
local navigation = Vide.source(0)
local telemetry = Vide.source(`{Planet.SpawnAltitude} m   /   0 m/s`)
local phase = Vide.source("HUDSON REACH")
local walking = Vide.source(false)
local flying = Vide.source(false)
local dashPower = Vide.source(0)
local dashSpeed = Vide.source(0)
local dashGear = Vide.source(0)
local reported: Controls.Mode = "High"
local mode: Controls.Mode = "High"
local wanted: Controls.Mode? = nil
local wantedUntil = 0
local poser: ((dt: number) -> ())? = nil
local grit = Vide.source(0)
local pins = Vide.source({} :: { Waypoints.Pin })
local tracked = 0
local Motion = require(script.Motion)
local motion = Motion.Create()
local visual = motion.Visual
local lastRequest = -1
local lastOffer = -math.huge
local offerGap = 3

function FlightController.GetReadout(_self: any): (string, string, string, boolean)
	return phase(), telemetry(), Flight.Name(destination()), navigation() ~= 0
end

function FlightController.GetDash(_self: any): (number, number)
	return dashPower(), dashSpeed()
end

function FlightController.IsFlying(_self: any): boolean
	return flying()
end

function FlightController.IsHere(_self: any, id: number?): boolean
	telemetry()
	return Flight.Here(visual, id or destination())
end

function FlightController.IsWalking(_self: any): boolean
	return walking()
end

function FlightController.GetFocus(_self: any): (number, number, number, Vector3, boolean, number)
	local _, east, south, distance = Flight.District(visual)
	return east, south, visual.Altitude, visual.Velocity, mode ~= "High", distance
end

function FlightController.GetKit(_self: any): Foundry.Kit?
	return foundry
end

function FlightController.Pedestrian(_self: any, at: Vector3)
	local scene = street
	if scene then
		CityScene.Appear(scene, at)
	end
end

function FlightController.Folk(_self: any): any
	local scene = street
	return if scene then CityScene.Folk(scene) else nil
end

function FlightController.GetGrit(_self: any): number
	return grit()
end

function FlightController.GetMarker(_self: any, index: number): Waypoints.Pin?
	return pins()[index]
end

local function sendAction(id: number)
	if os.clock() - lastRequest < 0.24 then
		return
	end
	lastRequest = os.clock()
	Packets.FlightAction:Fire(id)
end

function FlightController.Cycle(_self: any)
	destination(destination() % Flight.Destinations + 1)
	tracked = destination()
end

function FlightController.Select(_self: any, id: number)
	destination(id)
	tracked = id
end

function FlightController.Route(_self: any)
	sendAction(if navigation() ~= 0 then 0 else destination())
end

function FlightController.Tumble(_self: any)
	if mode == "High" then
		sendAction(Flight.TumbleAction)
		return
	end
	local sandbox = controllers.SandboxController
	if sandbox then
		sandbox:Fall()
	end
end

function FlightController.Shock(_self: any)
	local player = Players.LocalPlayer
	local mask = player:GetAttribute("Passes")
	if type(mask) == "number" and not Ladder.Perks(Ladder.Unmask(mask)).Shockwave then
		local now = os.clock()
		if now - lastOffer >= offerGap then
			lastOffer = now
			MarketplaceService:PromptGamePassPurchase(player, Store.Setup.Passes.Shockwave)
		end
		return
	end
	sendAction(Flight.ShockAction)
end

function FlightController.Switch(_self: any)
	local character = Players.LocalPlayer.Character
	if
		character
		and (
			character:GetAttribute("RocketRiding") == true
			or character:GetAttribute("ElevatorRiding") == true
		)
	then
		return
	end
	if os.clock() - lastRequest < 0.24 then
		return
	end
	if mode == "Walk" then
		wanted, wantedUntil = "Air", os.clock() + 1.2
		sendAction(Flight.FlyAction)
	else
		if mode == "Air" then
			wanted, wantedUntil = "Walk", os.clock() + 1.2
		end
		sendAction(Flight.WalkAction)
	end
end

function FlightController.Pose(_self: any, dt: number)
	if poser then
		poser(dt)
	end
end

function FlightController.GetGear(_self: any): number
	return dashGear()
end

function FlightController.CycleDash(_self: any)
	local input = control
	if input and mode ~= "Walk" then
		input.Gear = (input.Gear + 1) % (#Planet.DashGears + 1)
	end
end

local function snapshot(
	lat: number,
	lon: number,
	alt: number,
	velocity: Vector3,
	tumble: number,
	course: number,
	stamp: number,
	held: number
)
	reported = if course == Flight.WalkCourse
		then "Walk"
		elseif course == Flight.AirCourse then "Air"
		else "High"
	local route = if reported == "High" then course else 0
	Motion.Receive(motion, lat, lon, alt, velocity, tumble, route, stamp, held)
	navigation(route)
end

local function instruments(alt: number, speed: number, city: number, distance: number)
	local altitude = if alt >= 1000
		then string.format("%.1f km", alt / 1000)
		else string.format("%d m", math.round(alt))
	local velocity = if speed >= 1000
		then string.format("%.1f km/s", speed / 1000)
		else string.format("%d m/s", math.round(speed))
	telemetry(`{altitude}   /   {velocity}`)
	if visual.Tumble > 0 then
		phase("TUMBLING")
	elseif alt > 110000 then
		phase("ORBIT")
	elseif alt > 9000 then
		phase("UPPER ATMOSPHERE")
	elseif alt < Planet.SeaLevel - 0.5 then
		phase("SUBMERGED")
	elseif distance < Planet.CityRadius * Planet.Cell then
		phase(string.upper(Planet.Cities[city].Name))
	else
		phase(string.format("%s  ·  %.0f km", string.upper(Planet.Cities[city].Name), distance / 1000))
	end
end

local function wet(east: number, south: number): boolean
	local x, z = math.round(east / Planet.Cell), math.round(south / Planet.Cell)
	return Layout.Kind(x, z, Planet.Cities[1].Seed, Planet.CityRadius) == "Water"
end

local function ripple(
	debris: Collapse.Pool,
	over: boolean,
	anchor: Vector3,
	plunge: number
): (number, Vector3?)
	local depth = visual.Altitude - Planet.SeaLevel
	local low = over and depth < 16 and depth > -4
	if low and (depth > 0) ~= (plunge > 0) and math.abs(visual.Velocity.Y) > 6 then
		local surface =
			Vector3.new(anchor.X, Planet.RenderHeight + Planet.SeaLevel * Planet.SurfaceScale, anchor.Z)
		Collapse.Splash(debris, surface, 14)
		return depth, surface
	end
	return depth, nil
end

function FlightController.Init(_self: any, registry: { [string]: any })
	controllers = registry
	trove = Trove.new()
end

function FlightController.Start(_self: any)
	local cleanup = assert(trove, "FlightController.Init must run first")
	local root = Instance.new("Folder")
	root.Name = "Perigee"
	root.Parent = workspace
	cleanup:Add(root)
	motion = Motion.Create()
	visual = motion.Visual
	local atlas = Atlas.Create(cleanup)
	local orbital = Instance.new("Folder")
	orbital.Name = "OrbitalSpace"
	cleanup:Add(orbital)
	local drawEarth = EarthDisc.Create(orbital, cleanup)
	local sky, prepareBodies = Celestials.Create(cleanup)
	local stars, prepareStars = Celestials.Stars(orbital)
	local wing: Wingmates.Group = {}
	local standins = Standins.Create(root)
	local seabed = Seabed.Create(root, cleanup)
	local kit = Foundry.Create(cleanup)
	foundry = kit
	local scene = CityScene.Create(root, atlas)
	street = scene
	local sea = Sea.Create(root, cleanup, scene.Ground)
	local harbor = Harbor.Create(root, cleanup)
	local dressing = Dressing.Create(root, kit)
	cleanup:Add(function()
		Dressing.Destroy(dressing)
	end)
	local drawHorizon = DistantCity.Create(root, cleanup, atlas)
	cleanup:Add(function()
		street, foundry = nil, nil
		CityScene.Destroy(scene)
	end)
	local hero = Walker.Create(cleanup)
	local footing = Colliders.Create(root)
	local atmosphere = Atmosphere.Create(cleanup)
	local clouds = Clouds.Create(root)
	local debris = Collapse.New(root)
	cleanup:Add(Impact.Reset)
	cleanup:Add(Blasts.Clear)
	cleanup:Add(function()
		Collapse.Destroy(debris)
	end)
	local pressure = Pressure.Create(root)
	local aura = Aura.New(root)
	cleanup:Add(function()
		Aura.Destroy(aura)
	end)
	local breach = Breach.Create(aura, debris)
	local rammed = 0
	local function smashed(bytes: buffer)
		local rig = hero.Rig
		local speed = visual.Velocity.Magnitude
		if mode ~= "Air" or not rig or speed < Planet.ImpactSpeed or os.clock() - rammed < 1 then
			return
		end
		local _, east, south = Flight.District(visual)
		local x, z, struck = east / Planet.Cell, south / Planet.Cell, false
		ImpactWire.Decode(bytes, function(change)
			struck = struck
				or change.Kind == ImpactWire.Hit
					and math.abs(change.X - x) <= 1.5
					and math.abs(change.Z - z) <= 1.5
		end)
		if struck then
			Aura.Burst(aura, "Smash", rig.Root.Position, math.clamp(speed / (Planet.ImpactSpeed * 4), 0.3, 1))
		end
	end
	local function soaked(x: number, z: number): boolean
		return wet(x / Planet.SurfaceScale, z / Planet.SurfaceScale)
	end
	Collapse.Ground(debris, { footing.Root, workspace:FindFirstChild("Sandbox") or footing.Root }, soaked)
	Dressing.Ground(dressing, debris.Probe, soaked)
	local props = Props.Create(root, dressing, footing, debris, function(key, at, volume)
		local audio = controllers.AudioController
		if audio then
			audio:Play(key, at, volume)
		end
	end, function(x, z)
		CityScene.Blast(scene, x, z, 0.5)
	end, function(x, z)
		return CityScene.Settled(scene, x, z)
	end, function(id, velocity)
		Packets.StreetPropHit:Fire(id, velocity)
	end)
	local sounds = controllers.AudioController
	if sounds then
		sounds:Preload({ "World" })
	end
	cleanup:Add(function()
		Props.Destroy(props)
	end)
	cleanup:Add(Packets.StreetProps.OnClientEvent:Connect(function(kind: number, bytes: buffer)
		Props.Receive(props, kind, bytes)
	end))
	cleanup:Add(task.spawn(function()
		local bytes = Packets.StreetPropSync:Fire()
		if typeof(bytes) == "buffer" then
			Props.Sync(props, bytes)
		end
	end))
	local input = Controls.Create(cleanup, function()
		FlightController:Route()
	end, function()
		FlightController:Cycle()
	end, function()
		FlightController:Tumble()
	end, function()
		FlightController:Switch()
	end)
	control = input
	cleanup:Add(ReplicatedStorage.FlightInputs.Shock.Pressed:Connect(function()
		FlightController:Shock()
	end))
	cleanup:Add(
		Packets.NearbyPilot.OnClientEvent:Connect(
			function(id: number, lat: number, lon: number, alt: number, v: Vector3, t: number)
				Wingmates.Receive(wing, id, lat, lon, alt, v, t)
			end
		)
	)
	cleanup:Add(Packets.SandboxStandins.OnClientEvent:Connect(function(bytes: buffer)
		Standins.Receive(standins, bytes)
	end))
	cleanup:Add(Packets.DistrictSync.OnClientEvent:Connect(function(id: number)
		if id ~= 0 then
			Impact.Forget(id)
			CityScene.Forget(scene, id)
		end
	end))
	cleanup:Add(Packets.ShockFront.OnClientEvent:Connect(function(city: number, pos: Vector3, radius: number)
		if scene.City ~= city then
			return
		end
		local _, x, z = Flight.District(visual)
		local distance = (pos - Vector3.new(x, visual.Altitude, z)).Magnitude
		if distance > radius * 5 then
			return
		end
		local center = Vector3.yAxis * Planet.RenderHeight + pos * Planet.SurfaceScale
		if pos.Y - Planet.SeaLevel < radius and wet(pos.X, pos.Z) then
			local surface = Planet.RenderHeight + Planet.SeaLevel * Planet.SurfaceScale
			Collapse.Splash(
				debris,
				Vector3.new(center.X, surface, center.Z),
				radius * Planet.SurfaceScale * 0.45
			)
		end
		local strength = math.clamp(1 - distance / (radius * 5), 0, 1)
		pressure.Trigger(center, radius * 1.4 * Planet.SurfaceScale, strength)
		local sandbox = controllers.SandboxController
		if mode ~= "High" and sandbox then
			sandbox:Shake(strength * 0.5)
		end
		Collapse.Shock(debris, center, radius * Planet.SurfaceScale)
		local reach = math.sqrt(math.max(0, radius ^ 2 - pos.Y ^ 2)) * 0.8
		if reach > 8 then
			Blasts.Add(pos.X, pos.Z, reach, workspace:GetServerTimeNow() + Planet.RebuildSeconds)
			CityScene.Blast(scene, pos.X, pos.Z, reach)
			Props.Shock(props, city, pos.X, pos.Z, reach, center)
		end
	end))
	cleanup:Add(Packets.FlightState.OnClientEvent:Connect(snapshot))
	cleanup:Add(
		Packets.CityImpacts.OnClientEvent:Connect(
			function(city: number, now: number, bytes: buffer, effects: boolean)
				Impact.Receive(city, now, bytes, effects and visual.Altitude < 1300)
				smashed(bytes)
			end
		)
	)
	local uiTime, inputTime, housekeeping = 0, 1, 0
	local sentDirection, sentBoost, sentRecover, sentGear = Vector3.zero, false, false, 0
	local heroFrame = CFrame.identity
	local lastEye: Vector3? = nil
	local city, east, south, distance = Flight.District(visual)
	local markerTime = 1
	local heap = gcinfo()
	local targets = Waypoints.Nearest(visual, distance, tracked)
	local home = Planet.Cities[1]
	local footTime, plunge = 1, 1
	local heroPos = Vector3.new(0, Planet.RenderHeight, 0)
	local drive: Soar.Drive? = nil
	local aloft = Flight.Spawn()
	local power, heading, turn, landing, tilt = 0, 0, 0, 0, 0
	local cleared, wasDown, raise = true, false, 0
	local fliers = Fliers.Create(cleanup)
	local posed = false
	local bases: { CFrame } = {}
	local lensBase: CFrame?, lensApplied: CFrame? = nil, nil
	local probe = RaycastParams.new()
	probe.FilterType = Enum.RaycastFilterType.Include
	probe.IgnoreWater = true
	probe.RespectCanCollide = true
	probe.FilterDescendantsInstances = { footing.Root, workspace:FindFirstChild("Sandbox") or footing.Root }
	local solid = OverlapParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.RespectCanCollide = true
	solid.FilterDescendantsInstances = { footing.Root }
	cleanup:Add(RunService.Heartbeat:Connect(function(dt)
		debug.profilebegin("Perigee city streaming")
		if dt > 2 then
			warn(
				string.format(
					"[Perigee] Stall %.1f s: %.0f m up, %.0f m/s, %.0f m from city %d, Luau %.0f to %.0f MB, %.0f MB in use",
					dt,
					visual.Altitude,
					visual.Velocity.Magnitude,
					distance,
					city,
					heap / 1024,
					gcinfo() / 1024,
					Stats:GetTotalMemoryUsageMb()
				)
			)
		end
		heap = gcinfo()
		Pace.Step(dt, input.Focused)
		prepareStars()
		prepareBodies()
		Collapse.Prepare(debris)
		CityScene.Update(
			scene,
			city,
			east,
			south,
			distance,
			visual.Altitude,
			dt,
			visual.Tumble > 0 or visual.Velocity.Magnitude > 120,
			visual.Velocity
		)
		debug.profileend()
		debug.profilebegin("Perigee impacts")
		Impact.Step(scene, debris, dressing)
		debug.profileend()
		debug.profilebegin("Perigee facade dressing")
		Dressing.Update(
			dressing,
			city,
			east,
			south,
			visual.Altitude,
			visual.Velocity.Magnitude,
			scene.Wrecks,
			scene.Revision,
			dt
		)
		debug.profileend()
	end))
	local camera = workspace.CurrentCamera
	local oldType = if camera then camera.CameraType else Enum.CameraType.Custom
	local oldFov = if camera then camera.FieldOfView else 70
	cleanup:Add(function()
		RunService:UnbindFromRenderStep("PerigeeFlight")
		RunService:UnbindFromRenderStep("PerigeeLens")
		if drive then
			Soar.Unbind(drive)
			drive = nil
		end
		local current = workspace.CurrentCamera
		if current then
			current.CameraType = oldType
			current.FieldOfView = oldFov
		end
	end)
	local function bound(): Soar.Drive?
		local rig, humanoid = hero.Rig, hero.Humanoid
		if not rig or not humanoid then
			return nil
		end
		local current = drive
		if current and current.Model == rig.Model then
			return current
		end
		if current then
			Soar.Unbind(current)
		end
		local made = Soar.Bind(rig.Model, humanoid, rig.Root)
		drive = made
		return made
	end
	local function below(at: Vector3, reach: number, floor: number, cast: boolean): (number, Vector3, boolean)
		local water = wet(at.X / Planet.SurfaceScale, at.Z / Planet.SurfaceScale)
		local seaY = Planet.RenderHeight + Planet.SeaLevel * Planet.SurfaceScale
		local hit = if cast then workspace:Raycast(at, Vector3.new(0, -reach, 0), probe) else nil
		if hit and (not water or hit.Position.Y > seaY) then
			return at.Y - hit.Position.Y, hit.Position, false
		end
		local level = if water then Planet.SeaLevel elseif floor > Planet.SeaFloor then floor else 0
		local y = Planet.RenderHeight + level * Planet.SurfaceScale
		return at.Y - y, Vector3.new(at.X, y, at.Z), water
	end
	local function request(target: Controls.Mode, id: number)
		wanted, wantedUntil = target, os.clock() + 1.2
		lastRequest = os.clock()
		Packets.FlightAction:Fire(id)
	end
	local function slam(engine: Soar.Drive, surface: Vector3, speed: number)
		local body = engine.Root
		local hip = engine.Humanoid.HipHeight + body.Size.Y / 2
		body.CFrame = CFrame.new(surface + Vector3.yAxis * hip) * CFrame.Angles(0, engine.Heading, 0)
		body.AssemblyLinearVelocity = Vector3.zero
		landing, power = 1, 0
		request("Walk", Flight.SlamAction)
		Aura.Burst(aura, "Slam", surface, math.clamp(speed / (Planet.ImpactSpeed * 3), 0.25, 1))
		local sandbox = controllers.SandboxController
		if sandbox then
			sandbox:Shake(math.clamp(speed / 220, 0.35, 1))
		end
	end
	local function slide(engine: Soar.Drive, goal: Vector3, dt: number): Vector3
		local speed = goal.Magnitude
		if cleared or speed < 0.5 then
			return goal
		end
		local ahead = goal / speed
		local reach = speed * Planet.SurfaceScale * dt + 5
		local hit = workspace:Spherecast(engine.Root.Position - ahead * 2, 1.3, ahead * reach, probe)
		if not hit or hit.Normal.Y > 0.7 then
			return goal
		end
		local into = goal:Dot(hit.Normal)
		return if into < 0 then goal - hit.Normal * into else goal
	end
	local function skim(engine: Soar.Drive, goal: Vector3, dt: number): Vector3
		if not cleared then
			return goal
		end
		local hip = (engine.Humanoid.HipHeight + engine.Root.Size.Y / 2) / Planet.SurfaceScale
		local under = math.max(Flight.Floor(visual), Planet.Shelf + hip) - visual.Altitude
		if under <= 0 then
			return Vector3.new(goal.X, math.max(goal.Y, under / dt), goal.Z)
		end
		local rise = math.min(under, math.max(goal.Magnitude, 40) * dt)
		engine.Root.CFrame += Vector3.yAxis * (rise * Planet.SurfaceScale)
		return Vector3.new(goal.X, math.max(goal.Y, 0), goal.Z)
	end
	local function rescue(engine: Soar.Drive)
		local bed = if Flight.Floor(visual) > Planet.SeaFloor then 0 else Planet.Shelf
		local floor = bed + 0.8
		if visual.Altitude >= (if cleared then floor else bed - 6) then
			return
		end
		local model = engine.Model
		model:PivotTo(model:GetPivot() + Vector3.yAxis * ((floor - visual.Altitude) * Planet.SurfaceScale))
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				local falling = part.AssemblyLinearVelocity
				part.AssemblyLinearVelocity = Vector3.new(falling.X, math.max(falling.Y, 0), falling.Z)
			end
		end
	end
	local function touchdown(engine: Soar.Drive, velocity: Vector3, dt: number)
		local fall = -velocity.Y
		if fall <= Planet.ImpactSpeed * 0.6 or fall < velocity.Magnitude * 0.5 then
			return
		end
		local body = engine.Root
		local hip = engine.Humanoid.HipHeight + body.Size.Y / 2
		local scale = Planet.SurfaceScale
		local gap, surface, water =
			below(body.Position, fall * scale * 0.1 + hip + 4, Flight.Floor(visual), true)
		if not water and gap - hip <= fall * scale * dt * 1.6 + 0.6 then
			slam(engine, surface, fall)
		end
	end
	local function shift(cam: Camera, target: Controls.Mode)
		local before = mode
		local rig = hero.Rig
		if before == "High" and target ~= "High" then
			local drift = visual.Velocity * Planet.SurfaceScale
			if target == "Walk" then
				drift = drift / math.max(1, drift.Magnitude / 90)
			end
			Walker.Land(hero, heroPos, heading, drift)
			footTime, cleared = 1, false
			local sandbox = controllers.SandboxController
			if visual.Tumble > 0 and sandbox then
				sandbox:Knock(drift, 0)
			end
			if sandbox then
				sandbox:SetRush(cam.FieldOfView - sandbox:BaseFov(), true)
			end
		elseif before ~= "High" and target == "High" then
			if drive then
				Soar.Engage(drive, false)
			end
			local velocity = if rig
				then rig.Root.AssemblyLinearVelocity / Planet.SurfaceScale
				else Vector3.zero
			Walker.Lift(hero)
			posed = false
			Colliders.Clear(footing)
			cleared = true
			visual.Velocity, motion.Error, motion.Power = velocity, Vector3.zero, power
			heroFrame = if rig then rig.Root.CFrame.Rotation else CFrame.identity
		end
		local engine = if target == "Air" then bound() else drive
		if engine then
			if target == "Air" and not engine.Engaged then
				Soar.Engage(engine, true)
				if before == "Walk" then
					local velocity = engine.Root.AssemblyLinearVelocity
					engine.Root.AssemblyLinearVelocity =
						Vector3.new(velocity.X, math.max(velocity.Y, 0) + 30, velocity.Z)
				end
			elseif target ~= "Air" then
				Soar.Engage(engine, false)
			end
		end
		if target == "Walk" then
			power = 0
		end
		local boost = ReplicatedStorage.FlightInputs.Boost
		if before == "Walk" and target ~= "Walk" and boost:GetState() == true then
			boost:Fire(false)
		end
		mode = target
		walking(target ~= "High")
		flying(target ~= "Walk")
		input.Mode = target
		input.Refresh()
		cam.CameraType = Enum.CameraType.Custom
		if hero.Humanoid and not hero.Humanoid.SeatPart then
			cam.CameraSubject = hero.Humanoid
		end
	end
	local bodies: { Body.Body } = {}
	local own: { Body.Body } = {}
	local flown: { Body.Body } = {}
	local wingBodies: { Body.Body } = {}
	local flownCount = 0
	local function fill(
		list: { Body.Body },
		index: number,
		model: Model,
		part: BasePart,
		velocity: Vector3,
		charge: number,
		ragdoll: boolean
	): Body.Body
		local body = list[index]
		local speed = velocity.Magnitude
		if body then
			body.Model, body.Root, body.Velocity, body.Speed =
				model, part, velocity * Planet.SurfaceScale, speed
			body.Power, body.Ragdoll, body.Ground = charge, ragdoll, math.huge
		else
			body = {
				Model = model,
				Root = part,
				Velocity = velocity * Planet.SurfaceScale,
				Speed = speed,
				Power = charge,
				Ground = math.huge,
				Surface = Vector3.zero,
				Water = false,
				Armed = false,
				Ragdoll = ragdoll,
				Local = list == own,
			}
			list[index] = body
		end
		return body
	end
	local function grounded(body: Body.Body, floor: number, cast: boolean)
		local gap, surface, water = below(body.Root.Position, 250, floor, cast)
		if gap < 250 then
			body.Ground, body.Surface, body.Water = math.max(0, gap), surface, water
		end
	end
	local function visit(
		character: Model,
		part: BasePart,
		velocity: Vector3,
		charge: number,
		armed: boolean,
		ragdoll: boolean
	)
		flownCount += 1
		local body = fill(flown, flownCount, character, part, velocity, charge, ragdoll)
		body.Armed = armed
		grounded(body, 1.4, (part.Position - heroPos).Magnitude < 600)
	end
	local function gather(eye: Vector3, dt: number)
		table.clear(bodies)
		local rig = hero.Rig
		if rig and mode ~= "Walk" and visual.Altitude < Planet.AuraCeiling then
			local sandbox = controllers.SandboxController
			local down = if mode == "Air" then sandbox ~= nil and sandbox:IsRagdolled() else visual.Tumble > 0
			local body = fill(own, 1, rig.Model, rig.Root, visual.Velocity, power, down)
			if mode == "Air" or visual.Altitude < 80 then
				grounded(body, Flight.Floor(visual), mode == "Air")
			end
			table.insert(bodies, body)
		end
		for index = 1, flownCount do
			table.insert(bodies, flown[index])
		end
		local count = 0
		for _, peer in wing do
			local copy = peer.Rig
			local state = peer.State
			if copy and peer.Frame and state.Altitude < Planet.AuraCeiling then
				count += 1
				local charge = Flight.PowerAt(state.Altitude, state.Velocity.Magnitude)
				table.insert(
					bodies,
					fill(wingBodies, count, copy.Model, copy.Root, state.Velocity, charge, state.Tumble > 0)
				)
			end
		end
		Aura.Step(aura, bodies, eye, dt)
	end
	poser = function(dt: number)
		local rig = hero.Rig
		local pose = rig and rig.Pose
		local sandbox = controllers.SandboxController
		local down = sandbox ~= nil and sandbox:IsRagdolled()
		local active = mode == "Air" or (mode == "Walk" and landing > 0)
		if pose and mode == "High" then
			local tumbling = visual.Tumble > 0
			Poses.Update(
				pose,
				Pilot.Sample(pose.Root.CFrame, visual.Velocity, power, turn, false, 0, tumbling),
				dt
			)
			posed = true
		elseif pose and active and not down then
			local weight = if mode == "Air" then 1 else landing * landing * (3 - 2 * landing)
			local joints = pose.Joints
			if weight < 1 then
				for index, joint in joints do
					bases[index] = Joints.Get(joint)
				end
			end
			local tool = if sandbox then sandbox:GetTool() else nil
			local armed = mode == "Walk" or (tool ~= nil and tool.Family ~= "Hand")
			Poses.Update(
				pose,
				Pilot.Sample(pose.Root.CFrame, visual.Velocity, power, turn, armed, landing, false),
				dt
			)
			if weight < 1 then
				for index, joint in joints do
					Joints.Set(joint, bases[index]:Lerp(Joints.Get(joint), weight))
				end
			end
			posed = true
		elseif pose and posed then
			Poses.Rest(pose)
			posed = false
		end
		local cam = workspace.CurrentCamera
		flownCount = 0
		Fliers.Step(fliers, if cam then cam.CFrame.Position else heroPos, dt, visit)
		for index = #flown, flownCount + 1, -1 do
			flown[index] = nil
		end
	end
	cleanup:Add(function()
		poser = nil
	end)
	local function resolve(cam: Camera)
		if lensApplied and lensBase and cam.CFrame == lensApplied then
			cam.CFrame = lensBase
		end
		lensBase, lensApplied = nil, nil
		local target: Controls.Mode = reported
		if wanted then
			if wanted == reported or reported == "High" or os.clock() > wantedUntil then
				wanted = nil
			else
				target = wanted
			end
		end
		local humanoid = hero.Humanoid
		if target == "Air" and humanoid and humanoid.SeatPart then
			target = "Walk"
		end
		if target ~= mode and (hero.Rig or target == "High") then
			shift(cam, target)
		end
	end
	local function hover(cam: Camera, direction: Vector3, dashing: boolean, limit: number?, dt: number)
		local engine = bound()
		if not engine then
			return
		end
		Soar.Engage(engine, true)
		local sandbox = controllers.SandboxController
		local down = sandbox ~= nil and sandbox:IsRagdolled()
		Soar.Release(engine, down)
		if down then
			power, input.Gear = 0, 0
			rescue(engine)
		else
			Soar.Hold(engine)
			power = Flight.Charge(power, dashing, dt, limit)
			aloft.Altitude, aloft.Velocity = visual.Altitude, visual.Velocity
			local thrust = slide(engine, Flight.Thrust(aloft, direction, power, dt), dt)
			local goal = skim(engine, thrust, dt)
			local _, yaw = cam.CFrame:ToOrientation()
			local facing = if sandbox and sandbox:IsFacing() and power < 0.05 then yaw else nil
			engine.Heading, engine.Turn = Soar.Steer(engine.Heading, engine.Turn, goal, facing, dt)
			Soar.Push(
				engine,
				goal * Planet.SurfaceScale,
				Soar.Attitude(goal, engine.Heading, power, engine.Turn, tilt)
			)
			heading, turn = engine.Heading, engine.Turn
			touchdown(engine, thrust, dt)
		end
		if wasDown and not down then
			local gap = below(engine.Root.Position, 10, Flight.Floor(visual), true)
			if gap < engine.Humanoid.HipHeight + engine.Root.Size.Y / 2 + 3 then
				landing = math.max(landing, 0.5)
				request("Walk", Flight.WalkAction)
			end
		end
		wasDown = down
	end
	local function pilot(cam: Camera, dt: number): (Vector3, boolean, boolean, number)
		local direction, lift = Controls.Steer(hero.Humanoid)
		local dashing, gear = Controls.Dashing(input)
		if mode == "Walk" then
			dashing, gear, input.Gear = false, 0, 0
		end
		if gear ~= dashGear() then
			dashGear(gear)
		end
		local limit: number? = Planet.DashGears[gear]
		if dashing and direction.Magnitude < 0.05 then
			direction = cam.CFrame.LookVector
		end
		landing = math.max(0, landing - dt * 1.6)
		local strafe = if mode == "Walk" then 0 else direction:Dot(cam.CFrame.RightVector)
		tilt = Soar.Strafe(tilt, strafe, visual.Velocity.Magnitude, dt)
		if mode ~= "High" and hero.Rig then
			local x, y, z, velocity = Walker.Read(hero)
			visual.Latitude, visual.Longitude =
				Geodesy.Offset(home.Latitude, home.Longitude, x, -z, Planet.Radius)
			visual.Altitude, visual.Velocity, visual.Tumble = y, velocity, 0
		end
		if mode == "Walk" then
			Walker.Sprint(hero, ReplicatedStorage.FlightInputs.Boost:GetState() == true)
			local afloat = hero.Humanoid ~= nil and hero.Humanoid.SeatPart ~= nil
			if visual.Altitude < Planet.SeaLevel + 0.8 and not afloat then
				FlightController:Switch()
			end
			return Vector3.zero, false, false, 0
		elseif mode == "Air" then
			hover(cam, direction, dashing, limit, dt)
			return direction, dashing, false, gear
		end
		Motion.Step(motion, direction, dashing, limit, dt)
		power = motion.Power
		return direction, dashing, lift > 0, gear
	end
	local function send(
		direction: Vector3,
		dashing: boolean,
		recover: boolean,
		gear: number,
		speed: number,
		dt: number
	)
		if math.abs(power - dashPower()) > 0.004 or (power == 0 and dashPower() ~= 0) then
			dashPower(power)
		end
		if math.abs(speed - dashSpeed()) > 1.5 then
			dashSpeed(speed)
		end
		inputTime += dt
		local changed = (direction - sentDirection).Magnitude > 0.025
			or sentBoost ~= dashing
			or sentRecover ~= recover
			or sentGear ~= gear
		if inputTime >= 0.25 or (changed and inputTime >= 1 / 16) then
			inputTime = 0
			sentDirection, sentBoost, sentRecover, sentGear = direction, dashing, recover, gear
			Packets.FlightInput:Fire(direction, dashing, recover, gear)
		end
	end
	local function carry(cam: Camera, speed: number, dt: number)
		local sandbox = controllers.SandboxController
		local down = sandbox ~= nil and sandbox:IsRagdolled()
		if mode == "Air" and speed >= Planet.ImpactSpeed then
			if not cleared then
				cleared = true
				Colliders.Clear(footing)
			end
			return
		elseif mode ~= "High" then
			footTime += dt
			if footTime >= 0.1 then
				local reentry = cleared and mode == "Air" and not down
				footTime, cleared = 0, false
				Colliders.Update(footing, city, east, south, scene.Wrecks, scene.Revision)
				local rig = hero.Rig
				local top = if rig then Colliders.Sunk(footing, rig.Root.Position) else nil
				Walker.Release(hero)
				if top then
					Walker.Surface(hero, top)
				end
				if
					reentry
					and rig
					and #workspace:GetPartBoundsInRadius(rig.Root.Position, 1.2, solid) > 0
				then
					cleared = true
					Colliders.Clear(footing)
				end
			end
			if not cleared then
				Colliders.Step(footing, city, scene.Wrecks)
			end
			return
		end
		if visual.Tumble <= 0 then
			heading, turn = Soar.Steer(heading, turn, visual.Velocity, nil, dt)
		end
		heroFrame =
			heroFrame:Lerp(Soar.Attitude(visual.Velocity, heading, power, turn, tilt), 1 - math.exp(-dt * 8))
		local rig = hero.Rig
		if rig then
			local frame = CFrame.new(heroPos) * heroFrame
			local sample = Pilot.Sample(frame, visual.Velocity, power, turn, false, 0, visual.Tumble > 0)
			Pilot.Place(rig, frame, sample, dt)
			Pilot.Plume(rig, if visual.Altitude < Planet.AuraCeiling then 0 else speed)
		end
		if cam.CameraType ~= Enum.CameraType.Custom then
			cam.CameraType = Enum.CameraType.Custom
		end
		if hero.Humanoid and cam.CameraSubject ~= hero.Humanoid then
			cam.CameraSubject = hero.Humanoid
		end
	end
	local function ram(alt: number, speed: number, dt: number)
		local fast = mode == "Air" and speed >= Planet.ImpactSpeed
		local hit = Breach.Step(breach, scene.Wrecks, city, Vector3.new(east, alt, south), speed, fast, dt)
		local sandbox = controllers.SandboxController
		if hit > 0 or breach.Tower then
			rammed = os.clock()
		end
		if hit > 0 and sandbox then
			sandbox:Shake(Planet.BreachShake * hit)
			sandbox:GetContext().Feedback.Punch(Planet.BreachPunch * hit)
		end
	end
	local function overlook(cam: Camera, dt: number)
		local zoom = (cam.CFrame.Position - cam.Focus.Position).Magnitude
		local goal = if mode == "Walk" then 0 else math.clamp((zoom - 1.2) / 6, 0, 1)
		raise += (goal - raise) * (1 - math.exp(-dt * 4))
		Walker.Raise(hero, raise)
	end
	local function mark(cam: Camera, dt: number)
		markerTime += dt
		if markerTime < 0.08 then
			return
		end
		markerTime = 0
		local projected = {}
		local inset = GuiService:GetGuiInset()
		for i = 1, math.min(2, #targets) do
			local pin = Waypoints.Project(targets[i], cam, inset)
			local first = projected[1]
			if
				first
				and math.abs(first.X - pin.X) * cam.ViewportSize.X < 170
				and math.abs(first.Y - pin.Y) * cam.ViewportSize.Y < 52
			then
				pin.Y += (if pin.Y > 0.5 then -1 else 1) * 54 / math.max(1, cam.ViewportSize.Y - inset.Y)
			end
			table.insert(projected, pin)
		end
		pins(projected)
	end
	local function chores(eye: Vector3, alt: number, speed: number, dt: number)
		uiTime += dt
		housekeeping += dt
		if uiTime >= 0.16 then
			uiTime = 0
			targets = Waypoints.Nearest(visual, distance, tracked)
			Wingmates.Veil()
			if alt > 25000 then
				Celestials.Update(sky, orbital, visual, eye)
			end
			instruments(alt, speed, city, distance)
			local level = math.round(math.min(1, debris.Murk * 1.4) * 10) / 10
			if level ~= grit() then
				grit(level)
			end
		end
		if housekeeping >= 1 then
			housekeeping = 0
			CityScene.Expire(scene, workspace:GetServerTimeNow())
			Blasts.Expire(workspace:GetServerTimeNow(), function(x, z, radius)
				CityScene.Blast(scene, x, z, radius)
			end)
		end
	end
	RunService:BindToRenderStep("PerigeeFlight", Enum.RenderPriority.Camera.Value - 2, function(delta)
		local dt = math.min(delta, 0.12)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		debug.profilebegin("Perigee flight view")
		resolve(cam)
		local direction, dashing, recover, gear = pilot(cam, dt)
		city, east, south, distance = Flight.District(visual)
		local alt, speed = visual.Altitude, visual.Velocity.Magnitude
		send(direction, dashing, recover, gear, speed, dt)
		local inSpace = alt > 95000
		local anchor = Flight.Anchor(east, south, distance, alt)
		drawHorizon(city, east, south, distance, alt, anchor)
		seabed(visual, anchor)
		local eye = cam.CFrame.Position
		heroPos = anchor
		carry(cam, speed, dt)
		ram(alt, speed, dt)
		overlook(cam, dt)
		atmosphere(alt, debris.Murk, clouds(cam.CFrame, east, south, distance, alt, visual.Velocity, dt))
		sea(eye, alt, dt)
		harbor(alt, eye)
		local splash: Vector3?
		plunge, splash = ripple(debris, mode ~= "Walk" and wet(east, south), anchor, plunge)
		local fall = math.abs(visual.Velocity.Y)
		if splash and fall > 30 then
			Aura.Burst(aura, "Slam", splash, math.clamp(fall / 200, 0.2, 1))
		end
		Wingmates.Update(wing, root, visual, anchor, dt)
		gather(eye, dt)
		Standins.Step(standins)
		scene.Ground.LocalTransparencyModifier = if inSpace then 1 else 0
		orbital.Parent = if alt > 65000 then root else nil
		if orbital.Parent then
			stars(eye)
			drawEarth(eye, visual.Latitude, visual.Longitude, alt, Planet.Radius)
		end
		if not lastEye or (eye - lastEye).Magnitude > 300 then
			local trails: { Trail } = if hero.Rig then hero.Rig.Trails else {}
			for _, trail in trails do
				trail:Clear()
			end
		end
		lastEye = eye
		Collapse.Update(debris, dt, eye, heroPos)
		if debris.Jolt > 0 then
			pressure.Jolt(debris.Jolt)
			local sandbox = controllers.SandboxController
			if mode ~= "High" and sandbox then
				sandbox:Shake(debris.Jolt * 0.4)
			end
			debris.Jolt = 0
		end
		debris.Afoot = mode == "Walk"
		Dressing.Step(dressing, dt)
		Props.Step(props, dt, mode ~= "High", heroPos, visual.Velocity * Planet.SurfaceScale, eye)
		mark(cam, dt)
		chores(eye, alt, speed, dt)
		debug.profileend()
	end)
	RunService:BindToRenderStep("PerigeeLens", Enum.RenderPriority.Camera.Value + 2, function(delta)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local dt = math.min(delta, 0.12)
		local speed = visual.Velocity.Magnitude
		local rush = math.clamp(speed / 300, 0, 1) * 13 + power * 14
		local sandbox = controllers.SandboxController
		if mode == "High" then
			local base = cam.CFrame
			local bank = math.clamp(-turn * 0.06, -0.12, 0.12)
			local applied = base * CFrame.Angles(0, 0, bank) * pressure.Update(dt)
			cam.CFrame = applied
			lensBase, lensApplied = base, applied
			local fov = (if sandbox then sandbox:BaseFov() else 70) + rush
			cam.FieldOfView += (fov - cam.FieldOfView) * (1 - math.exp(-dt * 3))
		elseif sandbox then
			pressure.Update(dt)
			sandbox:SetRush(if mode == "Air" then rush else 0, false)
			if mode == "Air" and power > 0.3 then
				sandbox:Shake(dt * (power - 0.3) * 0.9)
			end
		end
	end)
end

function FlightController.Destroy(_self: any)
	if trove then
		trove:Destroy()
	end
	control = nil
end

return FlightController
