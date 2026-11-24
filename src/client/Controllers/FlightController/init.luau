--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Planet = require(ReplicatedStorage.Config.Planet)
local Flight = require(ReplicatedStorage.World.Flight)
local Geodesy = require(ReplicatedStorage.World.Geodesy)
local Packets = require(ReplicatedStorage.Packets)
local Atmosphere = require(script.Atmosphere)
local CityScene = require(script.CityScene)
local Collapse = require(script.Collapse)
local Controls = require(script.Controls)
local Geography = require(script.Geography)
local Pilot = require(script.Pilot)
local Pressure = require(script.Pressure)
local Celestials = require(script.Celestials)
local Wingmates = require(script.Wingmates)
local Atlas = require(script.Atlas)
local Pace = require(script.Pace)
local EarthDisc = require(script.EarthDisc)
local Seabed = require(script.Seabed)
local Waypoints = require(script.Waypoints)
local DistantCity = require(script.DistantCity)
local Impact = require(script.Impact)
local Dressing = require(script.Dressing)
local Foundry = require(script.Foundry)

local FlightController = { Name = "FlightController" }
local trove: typeof(Trove.new())? = nil
local control: Controls.Input? = nil
local destination = Vide.source(Flight.OrbitId)
local navigation = Vide.source(0)
local telemetry = Vide.source(`{Planet.SpawnAltitude} m   /   0 m/s`)
local phase = Vide.source("HUDSON REACH")
local cruise = Vide.source(false)
local fast = Vide.source(false)
local grit = Vide.source(0)
local pins = Vide.source({} :: { Waypoints.Pin })
local tracked = 0
local Motion = require(script.Motion)
local motion = Motion.Create()
local visual = motion.Visual
local lastRequest = -1

function FlightController.GetReadout(_self: any): (string, string, string, boolean, boolean, boolean)
	return phase(), telemetry(), Flight.Name(destination()), navigation() ~= 0, cruise(), fast()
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
	local input = control
	if input then
		input.Cruise = false
		input.ManualLook = false
		cruise(false)
	end
	sendAction(if navigation() ~= 0 then 0 else destination())
end

function FlightController.Tumble(_self: any)
	sendAction(Flight.TumbleAction)
end

function FlightController.Shock(_self: any)
	sendAction(Flight.ShockAction)
end

function FlightController.Cruise(_self: any)
	local input = control
	if input then
		input.Cruise = not input.Cruise
		cruise(input.Cruise)
	end
end

function FlightController.Boost(_self: any)
	local input = control
	if input then
		input.Fast = not input.Fast
		fast(input.Fast)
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
	Motion.Receive(motion, lat, lon, alt, velocity, tumble, course, stamp, held)
	navigation(course)
end

local function height(alt: number): number
	if alt < 850 then
		return alt * Planet.SurfaceScale
	end
	return 850 * Planet.SurfaceScale + math.log(1 + (alt - 850) / 950) * 800
end

local function instruments(alt: number, speed: number, city: number, distance: number)
	local altitude = if alt >= 1e10
		then string.format("%.1f M km", alt / 1e9)
		elseif alt >= 1000 then string.format("%.1f km", alt / 1000)
		else string.format("%d m", math.round(alt))
	local velocity = if speed >= 1e9
		then string.format("%.1f M km/s", speed / 1e9)
		elseif speed >= 1000 then string.format("%.1f km/s", speed / 1000)
		else string.format("%d m/s", math.round(speed))
	telemetry(`{altitude}   /   {velocity}`)
	if visual.Tumble > 0 then
		phase("TUMBLING")
	elseif alt >= Planet.MaxAltitude * 0.995 then
		phase("OUTER VOID")
	elseif alt > 15000000 then
		local closest, proximity = "DEEP SPACE", 32
		for _, body in Flight.Bodies do
			local relative = Flight.Relative(visual, body).Magnitude / body.Radius
			if relative < proximity then
				closest, proximity = string.upper(body.Name), relative
			end
		end
		phase(closest)
	elseif alt > 110000 then
		phase("ORBIT")
	elseif alt > 9000 then
		phase("UPPER ATMOSPHERE")
	elseif alt < 0 then
		phase("SUBMERGED")
	elseif distance < Planet.CityRadius * Planet.Cell then
		phase(string.upper(Planet.Cities[city].Name))
	else
		phase(string.format("%s  ·  %.0f km", string.upper(Planet.Cities[city].Name), distance / 1000))
	end
end

local function aim(input: Controls.Input, alt: number, dt: number)
	if input.ManualLook then
		return
	end
	local pitch = -0.13 - 0.90 * math.clamp(math.log(1 + math.max(0, alt) / 600) / math.log(6000), 0, 1)
	local body = Flight.Bodies[destination() - Flight.OrbitId]
	if
		body
		and alt > Planet.OrbitAltitude
		and (navigation() > Flight.OrbitId or Flight.Relative(visual, body).Magnitude < body.Radius * 12)
	then
		local ray = Flight.Relative(visual, body).Unit
		local yaw = math.atan2(-ray.X, -ray.Z)
		input.Yaw += Geodesy.Wrap(yaw - input.Yaw) * (1 - math.exp(-dt * 3))
		pitch = math.asin(math.clamp(ray.Y, -0.995, 0.995))
	end
	input.Pitch += (pitch - input.Pitch) * (1 - math.exp(-dt * 3))
end

function FlightController.Init(_self: any)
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
	local seabed = Seabed.Create(root, cleanup)
	local kit = Foundry.Create(cleanup)
	local scene = CityScene.Create(root, atlas)
	local dressing = Dressing.Create(root, kit)
	cleanup:Add(function()
		Dressing.Destroy(dressing)
	end)
	local drawHorizon = DistantCity.Create(root, cleanup, atlas)
	cleanup:Add(function()
		CityScene.Destroy(scene)
	end)
	local hero = Pilot.Create(root)
	local air = Atmosphere.Create(cleanup)
	local debris = Collapse.New(root)
	cleanup:Add(Impact.Reset)
	cleanup:Add(function()
		Collapse.Destroy(debris)
	end)
	local pressure = Pressure.Create(root)
	local input = Controls.Create(cleanup, function()
		FlightController:Route()
	end, function()
		FlightController:Cycle()
	end, function()
		FlightController:Tumble()
	end)
	control = input
	cleanup:Add(ReplicatedStorage.FlightInputs.Shock.Pressed:Connect(function()
		FlightController:Shock()
	end))
	cleanup:Add(
		Packets.NearbyPilot.OnClientEvent:Connect(
			function(id: number, lat: number, lon: number, alt: number, v: Vector3, t: number)
				Wingmates.Receive(wing, root, id, lat, lon, alt, v, t)
			end
		)
	)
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
		pressure.Trigger(
			center,
			radius * 1.4 * Planet.SurfaceScale,
			math.clamp(1 - distance / (radius * 5), 0, 1)
		)
		Collapse.Shock(debris, center, radius * Planet.SurfaceScale)
	end))
	cleanup:Add(Packets.FlightState.OnClientEvent:Connect(snapshot))
	cleanup:Add(
		Packets.CityImpacts.OnClientEvent:Connect(
			function(city: number, now: number, bytes: buffer, effects: boolean)
				Impact.Receive(city, now, bytes, effects and visual.Altitude < 1300)
			end
		)
	)
	local uiTime, inputTime, housekeeping = 0, 1, 0
	local sentDirection, sentBoost, sentRecover = Vector3.zero, false, false
	local heroFrame = CFrame.identity
	local lastEye: Vector3? = nil
	local city, east, south, distance = Flight.District(visual)
	local markerTime = 1
	local targets = Waypoints.Nearest(visual, city, distance, tracked)
	cleanup:Add(RunService.Heartbeat:Connect(function(dt)
		debug.profilebegin("Perigee city streaming")
		if input.Focused then
			Pace.Step(dt)
		end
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
		local current = workspace.CurrentCamera
		if current then
			current.CameraType = oldType
			current.FieldOfView = oldFov
		end
	end)
	RunService:BindToRenderStep("PerigeeFlight", Enum.RenderPriority.Camera.Value + 2, function(delta)
		local dt = math.min(delta, 0.12)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		debug.profilebegin("Perigee flight view")
		aim(input, visual.Altitude, dt)
		local view, direction, boost, recover = Controls.Read(input, dt)
		Motion.Step(motion, direction, boost, dt)
		city, east, south, distance = Flight.District(visual)
		local alt, speed = visual.Altitude, visual.Velocity.Magnitude
		local nearby = distance < Planet.Cell * (Planet.CityRadius + 7)
		inputTime += dt
		local changed = (direction - sentDirection).Magnitude > 0.025
			or sentBoost ~= boost
			or sentRecover ~= recover
		if inputTime >= 0.25 or (changed and inputTime >= 1 / 16) then
			inputTime = 0
			sentDirection, sentBoost, sentRecover = direction, boost, recover
			Packets.FlightInput:Fire(direction, boost, recover)
		end
		local inSpace = alt > 95000
		local orbitBlend = math.clamp((alt - 95000) / 35000, 0, 1)
		local scale = Planet.SurfaceScale
			* math.min(1, Planet.FrameRadius / math.max(1, distance))
			* (1 - orbitBlend)
		local rise = math.clamp((alt - 65000) * 0.35, 0, 16000)
		local anchor = Vector3.new(east * scale, Planet.RenderHeight + height(alt) + rise, south * scale)
		drawHorizon(city, east, south, distance, alt, anchor)
		seabed(visual, anchor)
		local speedFactor = math.clamp(speed / 300, 0, 1)
		local eye = anchor - view.LookVector * (16.5 + speedFactor * 5.3) + view.UpVector * 3.2
		cam.CameraType = Enum.CameraType.Scriptable
		local bank = math.clamp(-visual.Velocity:Dot(view.RightVector) / 420, -0.17, 0.17)
		cam.CFrame = CFrame.new(eye)
			* view
			* CFrame.Angles(0, 0, bank * 0.36)
			* pressure.Update(dt, speed, math.clamp(1 - alt / 85000, 0, 1))
		cam.Focus = CFrame.new(anchor + view.LookVector * 16)
		cam.FieldOfView += (68 + speedFactor * 13 - cam.FieldOfView) * (1 - math.exp(-dt * 3))
		air(alt, debris.Murk)
		local flightPose = view.Rotation * CFrame.Angles(-math.min(1, speed / 45) * 1.24, 0, bank)
		if visual.Tumble > 0 and speed > 1 then
			local heading = visual.Velocity.Unit
			local up = if math.abs(heading.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
			flightPose = CFrame.lookAt(Vector3.zero, heading, up) * CFrame.Angles(-1.24, 0, 0)
		end
		heroFrame = heroFrame:Lerp(flightPose, 1 - math.exp(-dt * 10))
		local heroPos = anchor - view.RightVector * 1.6
		Pilot.Update(hero, CFrame.new(heroPos) * heroFrame, visual.Tumble, speed, dt)
		Wingmates.Update(wing, visual, anchor, dt)
		scene.Ground.LocalTransparencyModifier = if inSpace then 1 else 0
		orbital.Parent = if alt > 65000 then root else nil
		if orbital.Parent then
			stars(eye)
			drawEarth(eye, visual.Latitude, visual.Longitude, alt, Planet.Radius)
		end
		if not lastEye or (eye - lastEye).Magnitude > 300 then
			for _, trail in hero.Trails do
				trail:Clear()
			end
		end
		lastEye = eye
		Collapse.Update(debris, dt, eye, heroPos)
		if debris.Jolt > 0 then
			pressure.Jolt(debris.Jolt)
			debris.Jolt = 0
		end
		Dressing.Step(dressing, dt)
		uiTime += dt
		markerTime += dt
		housekeeping += dt
		if markerTime >= 0.08 then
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
		if uiTime >= 0.16 then
			uiTime = 0
			targets = Waypoints.Nearest(visual, city, distance, tracked)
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
			if not nearby and not inSpace then
				local land = Geography.Land(math.deg(visual.Latitude), math.deg(visual.Longitude))
				scene.Ground.Color = if land then Color3.fromRGB(76, 105, 84) else Color3.fromRGB(36, 91, 119)
			elseif nearby then
				scene.Ground.Color = Color3.fromRGB(76, 105, 84)
			end
		end
		debug.profileend()
	end)
end

function FlightController.Destroy(_self: any)
	if trove then
		trove:Destroy()
	end
	control = nil
end

return FlightController
