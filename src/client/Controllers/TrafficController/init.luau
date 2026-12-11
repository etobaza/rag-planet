--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local Config = require(ReplicatedStorage.Config.Traffic)
local Planet = require(ReplicatedStorage.Config.Planet)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Packets = require(ReplicatedStorage.Packets)
local Fleet = require(ReplicatedStorage.Traffic.Fleet)
local Slots = require(ReplicatedStorage.Traffic.Slots)
local Layout = require(ReplicatedStorage.World.CityLayout)
local ImpactWire = require(ReplicatedStorage.World.ImpactWire)
local Pace = require(script.Parent.FlightController.Pace)
local Host = require(script.Host)
local Show = require(script.Show)
local Take = require(script.Take)
local Voices = require(script.Voices)

local TrafficController = { Name = "TrafficController" }
local controllers: { [string]: any } = {}
local trove: typeof(Trove.new())? = nil
local host: Host.State? = nil
local show: Show.State? = nil
local take: Take.State? = nil
local voices: Voices.State? = nil
local s = Planet.SurfaceScale
local cell = Planet.Cell
local road = Planet.RenderHeight - 0.15 * s
local kinds = Config.Kinds
local active = false
local spawnClock, detailClock, obstacleClock, pilotClock, aimClock, voiceClock = 0, 0, 0, 0, 0, 0
local hornAt, knockAt = 0, 0
local closures: { [number]: number } = {}
local empties: { Fleet.Agent } = {}
local candidates: { Fleet.Agent } = {}
local loose: { [Fleet.Agent]: number } = {}
local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local handoffs: { [number]: { Agent: Fleet.Agent, At: number, Seen: number, Model: Model? } } = {}
local swaps: { [Fleet.Agent]: { At: number, From: Vector3? } } = {}
local harms = Config.Harms
local token = 0
local refitted = false
local spent, peak, frames, statAt = 0, 0, 0, 0
local simSpent, drawSpent = 0, 0

local function segment(axis: number, a: number, b: number): number
	return ((a + 512) * 1024 + b + 512) * 2 + axis
end

local function close(x: number, z: number, radius: number, expires: number)
	local span = math.ceil(radius / cell)
	local i, k = math.round(x / cell), math.round(z / cell)
	for a = i - span, i + span do
		for b = k - span, k + span do
			if ((a + 0.5) * cell - x) ^ 2 + ((b + 0.5) * cell - z) ^ 2 < (radius + cell * 0.6) ^ 2 then
				closures[segment(0, a, b)] = expires
				closures[segment(0, a + 1, b)] = expires
				closures[segment(1, a, b)] = expires
				closures[segment(1, a, b + 1)] = expires
			end
		end
	end
end

local function rootOf(model: Instance?): BasePart?
	if model and model:IsA("Model") then
		return model.PrimaryPart
	end
	return nil
end

local function touches(agent: Fleet.Agent, x: number, z: number): boolean
	local kind = kinds[agent.Kind]
	local dx, dz = x - agent.X, z - agent.Z
	return agent.Mood < Fleet.Wreck
		and math.abs(dx * agent.HX + dz * agent.HZ) < kind.Length / 2 + 0.5
		and math.abs(dz * agent.HX - dx * agent.HZ) < kind.Width / 2 + 0.4
end

local function runOver(state: Host.State, model: Model, body: BasePart, now: number)
	if now - (struck[model] or 0) < Config.Knock.Gap then
		return
	end
	local at, velocity = body.Position, body.AssemblyLinearVelocity
	if at.Y - road > 7 then
		return
	end
	local x, z = at.X / s, at.Z / s
	local count = Fleet.Closest(state.Fleet, x, z, 5, candidates)
	for index = 1, count do
		local agent = candidates[index]
		local speed = agent.V - (velocity.X * agent.HX + velocity.Z * agent.HZ) / s
		if speed > Config.Knock.Speed and touches(agent, x, z) then
			struck[model] = now
			agent.Mood, agent.Until, agent.Honk = Fleet.Halt, now + 4, true
			Packets.TrafficHit:Fire(agent.Id, model, speed)
			return
		end
	end
end

local function obstacles(state: Host.State, east: number, south: number, now: number)
	local list = state.Fleet.Obstacles
	table.clear(list)
	local reach = Config.ObstacleReach * Config.ObstacleReach
	local function add(part: BasePart, radius: number): boolean
		local at = part.Position
		local x, z = at.X / s, at.Z / s
		if math.abs(at.Y - road) > 24 or (x - east) ^ 2 + (z - south) ^ 2 > reach then
			return false
		end
		local velocity = part.AssemblyLinearVelocity
		local size = #list
		list[size + 1], list[size + 2], list[size + 3] = x, z, radius
		list[size + 4], list[size + 5] = velocity.X / s, velocity.Z / s
		return true
	end
	local sandbox = workspace:FindFirstChild("Sandbox")
	local vehicles = sandbox and sandbox:FindFirstChild("Vehicles")
	if vehicles then
		for _, model in vehicles:GetChildren() do
			local chassis = rootOf(model)
			if chassis then
				add(chassis, math.max(chassis.Size.X, chassis.Size.Z) / s * 0.45)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local body = rootOf(character)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if body and character and player:GetAttribute("Walking") == true then
			if not (humanoid and humanoid.SeatPart) then
				add(body, 0.7)
			end
		end
	end
	local npcs = sandbox and sandbox:FindFirstChild("Npcs")
	if npcs then
		for _, model in npcs:GetChildren() do
			local body = rootOf(model)
			if body and model:IsA("Model") and model:GetAttribute("Riding") == nil and add(body, 0.7) then
				runOver(state, model, body, now)
			end
		end
	end
end

local function events(state: Host.State, view: Show.State, eye: Vector3, now: number)
	local audio, flight = controllers.AudioController, controllers.FlightController
	for _, agent in state.Honked do
		local at = Vector3.new(agent.X * s, road + 3, agent.Z * s)
		if audio and now >= hornAt and (at - eye).Magnitude < 420 then
			hornAt = now + 0.35
			audio:Play(kinds[agent.Kind].Horn, at, 0.7)
		end
	end
	table.clear(state.Honked)
	for _, agent in state.Bailed do
		local seen = view.Views[agent]
		if kinds[agent.Kind].Rider or not seen or agent.Mood == Fleet.Gone then
			continue
		end
		Show.Vacate(seen)
		if agent.Mood == Fleet.Halt then
			agent.Until = now + Config.WreckSeconds * 2
		end
		table.insert(empties, agent)
		if flight then
			flight:Pedestrian(
				Vector3.new((agent.X + agent.HZ * 2.2) * s, road + 0.5, (agent.Z - agent.HX * 2.2) * s)
			)
		end
	end
	table.clear(state.Bailed)
	for index = #empties, 1, -1 do
		local agent = empties[index]
		if agent.Mood == Fleet.Gone then
			table.remove(empties, index)
		elseif agent.Mood == Fleet.Cruise then
			agent.Mood = Fleet.Gone
			table.insert(state.Leaving, agent)
			table.remove(empties, index)
		end
	end
end

local function pinpoint(shape: { number }?): boolean
	return shape ~= nil
		and shape[1] == shape[4]
		and shape[2] == shape[5]
		and shape[3] == shape[6]
		and shape[7] <= Config.Blast.Small
end

local function burst(at: Vector3)
	local fx = controllers.FxController
	if fx then
		fx:Play(Wire.Fire, at + Vector3.yAxis * 2, Vector3.yAxis, Config.Blast.Glow)
	end
end

local function scorch(seen: Show.View, flames: boolean)
	seen.Agent.Bail = false
	Show.Char(seen)
	Show.Vacate(seen)
	if flames then
		burst(seen.Frame.Position)
	end
end

local function wreck(
	state: Host.State,
	view: Show.State,
	x: number,
	z: number,
	radius: number,
	power: number,
	burns: boolean
)
	local now = workspace:GetServerTimeNow()
	local from = Vector3.new(x * s, road, z * s)
	local burnt = 0
	for _, agent in Fleet.Blast(state.Fleet, x, z, radius, now) do
		local seen = view.Views[agent]
		if not seen then
			continue
		end
		local gap = (seen.Frame.Position - from).Magnitude / s
		if burns then
			burnt += 1
			scorch(seen, burnt <= Config.Blast.Burns)
		end
		Show.Fling(view, seen, from, power * (1.2 - math.clamp(gap / math.max(radius, 1), 0, 1)))
	end
end

local function claim(seen: Show.View, harm: number, from: Vector3?): boolean
	local agent = seen.Agent
	local now = workspace:GetServerTimeNow()
	local drive = Vector3.new(agent.HX, 0, agent.HZ) * agent.V * s
	local woken = harm ~= harms.Blown and Show.Wake(seen, drive)
	if not woken and harm == harms.Body then
		agent.Mood, agent.Until, agent.Honk = Fleet.Flee, now + Config.HazardSeconds, true
		return false
	end
	Show.Vacate(seen)
	Fleet.Crash(agent, now, Config.Ram.Wreck)
	agent.Bail = false
	token = (token + 1) % 65536
	local _, yaw = seen.Frame:ToOrientation()
	Packets.TrafficCrash:Fire(agent.Id, seen.Frame.Position, yaw, drive, token, harm)
	if woken then
		loose[agent] = now
		handoffs[token] = { Agent = agent, At = now, Seen = 0 }
	else
		agent.V, agent.A = 0, 0
		swaps[agent] = { At = now, From = from }
	end
	return true
end

local function fresh(view: Show.State, agent: Fleet.Agent): Show.View?
	local seen = view.Views[agent]
	if not seen or agent.Mood >= Fleet.Wreck or loose[agent] or Show.Struck(seen) then
		return nil
	end
	return seen
end

local function blasted(state: Host.State, view: Show.State, center: Vector3, radius: number)
	local now = workspace:GetServerTimeNow()
	local x, z, reach = center.X / s, center.Z / s, radius / s
	local near: { Show.View } = {}
	local count = Fleet.Closest(state.Fleet, x, z, reach, candidates)
	for index = 1, count do
		local seen = fresh(view, candidates[index])
		if seen then
			table.insert(near, seen)
		end
	end
	table.sort(near, function(a, b)
		return (a.Frame.Position - center).Magnitude < (b.Frame.Position - center).Magnitude
	end)
	for rank, seen in near do
		if rank <= Config.Blast.Claims then
			claim(seen, harms.Blown, center)
		else
			Fleet.Crash(seen.Agent, now, Config.WreckSeconds)
			scorch(seen, rank <= Config.Blast.Claims + Config.Blast.Burns)
			Show.Fling(view, seen, center, Config.Blast.Power)
		end
	end
end

local function resolve(view: Show.State, now: number)
	for agent, swap in swaps do
		local seen = view.Views[agent]
		if not seen then
			swaps[agent] = nil
		elseif now - swap.At > Config.Blast.Wait then
			swaps[agent] = nil
			if swap.From then
				scorch(seen, true)
				Show.Fling(view, seen, swap.From, Config.Blast.Power)
			end
		end
	end
end

local function touching(
	ax: number,
	az: number,
	ahx: number,
	ahz: number,
	bx: number,
	bz: number,
	bhx: number,
	bhz: number
): boolean
	local ram = Config.Ram
	local near = (ram.Circle * 2) ^ 2
	for i = -1, 1, 2 do
		for k = -1, 1, 2 do
			local dx = (ax + ahx * 5 * i) - (bx + bhx * 5 * k)
			local dz = (az + ahz * 5 * i) - (bz + bhz * 5 * k)
			if dx * dx + dz * dz < near then
				return true
			end
		end
	end
	return false
end

local function ram(state: Host.State, view: Show.State, chassis: BasePart, now: number)
	local settings = Config.Ram
	local at, velocity = chassis.Position, chassis.AssemblyLinearVelocity
	local look = chassis.CFrame.LookVector
	local reach = (settings.Reach + velocity.Magnitude * settings.Lead * 2) / s
	local count = Fleet.Closest(state.Fleet, at.X / s, at.Z / s, reach, candidates)
	for index = 1, count do
		local agent = candidates[index]
		local seen = view.Views[agent]
		if not seen or seen.Loose or agent.Mood >= Fleet.Wreck or loose[agent] then
			continue
		end
		local speed = agent.V * s
		local hit = false
		for step = 0, 2 do
			local t = settings.Lead * step / 2
			hit = hit
				or touching(
					at.X + velocity.X * t,
					at.Z + velocity.Z * t,
					look.X,
					look.Z,
					agent.X * s + agent.HX * speed * t,
					agent.Z * s + agent.HZ * speed * t,
					agent.HX,
					agent.HZ
				)
		end
		if not hit then
			continue
		end
		local drive = Vector3.new(agent.HX, 0, agent.HZ) * speed
		if Show.Wake(seen, drive) then
			loose[agent] = now
		elseif (velocity - drive).Magnitude > 20 then
			Fleet.Crash(agent, now, Config.WreckSeconds)
			Show.Fling(view, seen, at, math.clamp((velocity - drive).Magnitude * 0.6, 20, 110))
		end
	end
end

local function settle(view: Show.State, chassis: BasePart?, now: number)
	local settings = Config.Ram
	for agent, since in loose do
		local seen = view.Views[agent]
		if not seen or not seen.Loose then
			loose[agent] = nil
			continue
		end
		local frame, velocity = Show.Drift(seen)
		local home = Show.Pose(agent)
		local wrecked = agent.Mood >= Fleet.Wreck
		if not wrecked then
			local slipped = (frame.Position - home.Position).Magnitude > settings.Slip * s
				or frame.UpVector.Y < 0.92
			if slipped then
				Fleet.Crash(agent, now, settings.Wreck)
				loose[agent] = now
				token = (token + 1) % 65536
				local _, yaw = frame:ToOrientation()
				Packets.TrafficCrash:Fire(agent.Id, frame.Position, yaw, velocity, token, 0)
				handoffs[token] = { Agent = agent, At = now, Seen = 0 }
			elseif
				now - since > 0.6 and (not chassis or (chassis.Position - frame.Position).Magnitude > 28)
			then
				Show.Calm(seen)
				loose[agent] = nil
			end
		elseif velocity.Magnitude > 2 then
			loose[agent] = now
		elseif now - since > settings.Settle then
			Show.Park(seen)
			loose[agent] = nil
		end
	end
end

local function veil(model: Model?, alpha: number)
	if not model then
		return
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = alpha
		end
	end
end

local function adopt(state: Host.State, view: Show.State, now: number)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local vehicles = sandbox and sandbox:FindFirstChild("Vehicles")
	local me = Players.LocalPlayer.UserId
	for id, entry in handoffs do
		local agent = entry.Agent
		local seen = view.Views[agent]
		if now - entry.At > Config.Ram.Handoff or not seen or not seen.Loose or not vehicles then
			veil(entry.Model, 0)
			handoffs[id] = nil
			continue
		end
		for _, model in vehicles:GetChildren() do
			if model:GetAttribute("Traffic") ~= id or model:GetAttribute("TrafficOwner") ~= me then
				continue
			end
			local chassis = if model:IsA("Model") then model.PrimaryPart else nil
			if entry.Seen == 0 and model:IsA("Model") then
				entry.Seen, entry.Model = now, model
				veil(model, 1)
			end
			if chassis and model:IsA("Model") and now - entry.Seen > 0.12 and chassis.ReceiveAge == 0 then
				local frame, velocity, spin = Show.Drift(seen)
				local row = Vehicles.Rows[kinds[agent.Kind].Model]
				model:PivotTo(frame * CFrame.new(0, row.Chassis[4], 0))
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") and not part.Anchored and part.AssemblyRootPart == part then
						local arm = part.AssemblyCenterOfMass - chassis.AssemblyCenterOfMass
						part.AssemblyLinearVelocity = velocity + spin:Cross(arm)
						part.AssemblyAngularVelocity = spin
					end
				end
				veil(model, 0)
				Show.Release(view, seen)
				Host.Drop(state, agent, Config.Scan.Respawn, now)
				loose[agent] = nil
				handoffs[id] = nil
			end
			break
		end
	end
end

local function strike(
	state: Host.State,
	view: Show.State,
	hero: BasePart?,
	afoot: boolean,
	now: number,
	east: number,
	south: number,
	altitude: number,
	drift: Vector3
)
	local sandbox, vehicle = controllers.SandboxController, controllers.VehicleController
	if not afoot then
		local speed = (drift * Vector3.new(1, 0, 1)).Magnitude
		if speed > 5 and altitude < Config.Ram.Pilot then
			local push = math.clamp(speed * s * 0.9, 30, 150)
			wreck(state, view, east, south, 3.2, push, speed > Planet.ImpactSpeed)
		end
		return
	end
	if not hero or math.abs(hero.Position.Y - road) > 14 then
		return
	end
	local at = hero.Position
	local x, z = at.X / s, at.Z / s
	if vehicle and vehicle:IsDriving() then
		local character = hero.Parent
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local seat = humanoid and humanoid.SeatPart
		local model = seat and seat.Parent
		local chassis = if model and model:IsA("Model") then model.PrimaryPart else nil
		if chassis then
			ram(state, view, chassis, now)
		end
		settle(view, chassis, now)
		return
	end
	if next(loose) then
		settle(view, nil, now)
	end
	if now < knockAt or not sandbox or (vehicle and vehicle:IsRiding()) then
		return
	end
	local count = Fleet.Closest(state.Fleet, x, z, 5, candidates)
	for index = 1, count do
		local agent = candidates[index]
		if agent.V > Config.Knock.Speed and touches(agent, x, z) then
			knockAt = now + Config.Knock.Gap
			local push = Vector3.new(agent.HX, 0, agent.HZ) * agent.V * s * Config.Knock.Launch
			sandbox:Knock(push + Vector3.yAxis * Config.Knock.Lift)
			agent.Mood, agent.Until = Fleet.Halt, now + 4
			break
		end
	end
end

local function clear(state: Host.State, view: Show.State)
	for _, seen in table.clone(view.Views) do
		Show.Release(view, seen)
	end
	for _, agent in table.clone(state.Fleet.Agents) do
		Host.Drop(state, agent, nil, 0)
	end
	state.Reach = 0
	table.clear(state.Leaving)
	table.clear(empties)
	table.clear(loose)
	table.clear(swaps)
	for _, entry in handoffs do
		veil(entry.Model, 0)
	end
	table.clear(handoffs)
	if voices then
		Voices.Clear(voices)
	end
	Show.Step(view, 0, os.clock())
end

local function screened(origin: Vector3, x: number, z: number): boolean
	local seed, limit = Planet.Cities[1].Seed, Planet.CityRadius
	local ax, ay, az = origin.X / s, (origin.Y - Planet.RenderHeight) / s, origin.Z / s
	local dx, dy, dz = x - ax, 1 - ay, z - az
	local blocked = false
	Layout.Trace(ax, az, dx, dz, cell, limit, function(i: number, k: number)
		if Layout.Kind(i, k, seed, limit) ~= "Tower" then
			return false
		end
		local w, h, d = Layout.Tower(i, k, seed, limit, cell)
		local ox, oz = Layout.Lot(i, k, seed, limit, cell)
		blocked = Layout.Contact(ax, ay, az, dx, dy, dz, i * cell + ox, k * cell + oz, w, h, d) ~= nil
		return blocked
	end)
	return blocked
end

local function refit(view: Show.State): boolean
	local flight = controllers.FlightController
	local kit = flight and flight:GetKit()
	local body, trim = view.Body, view.Trim
	if not kit or not body or not trim then
		return false
	end
	for _, name in Slots.Names do
		if not kit.Modules[name] then
			return false
		end
	end
	local white = Color3.new(1, 1, 1)
	for _, name in Slots.Names do
		kit.Modules[name] = {
			{
				Proto = body,
				Offset = Vector3.new(1.35, view.Rise / s, 2.9),
				Extent = body.Size / s,
				Slot = "Wall",
				Color = Slots.Paint(name),
			},
			{
				Proto = trim,
				Offset = Vector3.new(1.35, trim.Size.Y / 2 / s, 2.9),
				Extent = trim.Size / s,
				Slot = "Glass",
				Color = white,
			},
		}
	end
	kit.Ready += 1
	return true
end

local function populate(
	state: Host.State,
	view: Show.State,
	east: number,
	south: number,
	eye: CFrame,
	drift: Vector3
)
	local tier = Pace.Tier()
	local full = Config.Reach[tier] / s
	local now = workspace:GetServerTimeNow()
	local want = math.floor(Config.Count[tier] * math.clamp(Pace.Scale * 1.4, 0.4, 1))
	local count = #state.Fleet.Agents
	local reach = if state.Reach > 0 then state.Reach else full
	if count > want then
		reach = math.max(full * 0.4, reach * 0.97)
	elseif count < want * 0.85 then
		reach = math.min(full, reach * 1.03)
	end
	state.Reach = reach
	local lead = drift * Vector3.new(1, 0, 1) * Config.SpawnLead
	if lead.Magnitude > reach * 0.7 then
		lead = lead.Unit * reach * 0.7
	end
	local cx, cz = east + lead.X, south + lead.Z
	Host.Prune(state, cx, cz, reach * 1.1)
	local ring = Config.SpawnRing * reach
	local look, origin = eye.LookVector, eye.Position
	local function hidden(x: number, z: number): boolean
		local offset = Vector3.new(x * s, road, z * s) - origin
		local gap = offset.Magnitude
		if gap > ring * s then
			return true
		elseif gap < Config.SpawnClose then
			return false
		end
		return offset:Dot(look) < -gap * 0.2 or screened(origin, x, z)
	end
	Host.Fill(state, cx, cz, reach, now, os.clock(), hidden, function(agent: Fleet.Agent): boolean
		return Show.Bind(view, agent, false) ~= nil
	end)
end

local function twins(state: Host.State, view: Show.State, now: number)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local vehicles = sandbox and sandbox:FindFirstChild("Vehicles")
	if not vehicles then
		return
	end
	for _, model in vehicles:GetChildren() do
		local id = model:GetAttribute("TrafficId")
		local agent = if type(id) == "number" then Host.Retire(state, id, Config.Scan.Respawn, now) else nil
		if agent and not loose[agent] then
			local seen = view.Views[agent]
			if seen then
				Show.Release(view, seen)
			end
			Host.Drop(state, agent, nil, now)
		end
	end
end

local function leave(state: Host.State, view: Show.State, east: number, south: number, now: number)
	local leaving = state.Leaving
	local near = state.Reach * state.Reach
	for index = #leaving, 1, -1 do
		local agent = leaving[index]
		local seen = view.Views[agent]
		if seen and seen.Goal ~= 1 then
			Show.Fade(view, seen, 1)
		elseif not seen or seen.Alpha >= 1 then
			if seen then
				Show.Release(view, seen)
			end
			local inside = (agent.X - east) ^ 2 + (agent.Z - south) ^ 2 < near
			Host.Drop(state, agent, if inside then Config.Scan.Respawn else nil, now)
			leaving[index] = leaving[#leaving]
			leaving[#leaving] = nil
		end
	end
end

local function hum(view: Show.State, dt: number, eye: Vector3, ranked: boolean)
	local held = voices
	if not held then
		return
	end
	if ranked then
		Voices.Assign(held, view, Config.Voices.Count[Pace.Tier()])
	end
	voiceClock += dt
	if voiceClock >= Config.Voices.Rate then
		Voices.Step(held, voiceClock, eye, Config.DetailReach[Pace.Tier()])
		voiceClock = 0
	end
end

local function step(dt: number)
	local state, view, flight = host, show, controllers.FlightController
	local camera = workspace.CurrentCamera
	if not state or not view or not flight or not camera or not view.Ready then
		return
	end
	debug.profilebegin("Perigee traffic")
	local began = os.clock()
	local east, south, altitude, velocity, afoot, distance = flight:GetFocus()
	local live = altitude < Config.Ceiling and distance < (Planet.CityRadius + 4) * cell
	if live ~= active then
		active = live
		if not live then
			clear(state, view)
			if take then
				Take.Hide(take)
			end
		end
	end
	if not live then
		debug.profileend()
		return
	end
	local now = workspace:GetServerTimeNow()
	local eye = camera.CFrame
	view.Clones = 3
	spawnClock += dt
	if spawnClock >= (if velocity.Magnitude > Config.SpawnRush then 0.08 else 0.25) then
		spawnClock = 0
		populate(state, view, east, south, eye, velocity)
	end
	obstacleClock += dt
	if obstacleClock >= Config.ObstacleTick then
		obstacleClock = 0
		twins(state, view, now)
		if altitude < 80 then
			obstacles(state, east, south, now)
		else
			table.clear(state.Fleet.Obstacles)
		end
	end
	local speed = velocity.Magnitude
	pilotClock += dt
	if not afoot and altitude < Config.PilotHeight and speed > Config.PilotSpeed and pilotClock >= 0.25 then
		pilotClock = 0
		local ahead = velocity * 0.7
		Fleet.Hazard(state.Fleet, east + ahead.X, south + ahead.Z, Config.PilotRadius, now + 1.5, now)
	end
	local simAt = os.clock()
	Host.Step(state, dt, now, began, east, south)
	simSpent += os.clock() - simAt
	events(state, view, eye.Position, now)
	local character = Players.LocalPlayer.Character
	if altitude < 12 then
		strike(state, view, rootOf(character), afoot, now, east, south, altitude, velocity)
	end
	if next(handoffs) then
		adopt(state, view, now)
	end
	if next(swaps) then
		twins(state, view, now)
		resolve(view, now)
	end
	leave(state, view, east, south, now)
	detailClock += dt
	if detailClock >= Config.Sight then
		detailClock = 0
		local tier = Pace.Tier()
		Show.Detail(
			view,
			eye,
			velocity * Vector3.new(s, 0, s) * Config.DetailLead,
			Config.DetailReach[tier],
			Config.Detail[tier],
			Config.Smooth[tier],
			Config.Coarse[tier]
		)
	end
	hum(view, dt, eye.Position, detailClock == 0)
	if not refitted and detailClock == 0 and Show.Adopt(view) then
		refitted = refit(view)
	end
	aimClock += dt
	local held = take
	if held and aimClock >= 0.25 then
		aimClock = 0
		Take.Aim(held, state, view, rootOf(character), afoot, controllers)
	end
	local drawAt = os.clock()
	Show.Step(view, dt, began)
	debug.profileend()
	local took = os.clock() - began
	drawSpent += os.clock() - drawAt
	spent, peak, frames = spent + took, math.max(peak, took), frames + 1
	if now >= statAt then
		statAt = now + 2
		local root = view.Root
		root:SetAttribute("StepMs", math.round(spent / frames * 1e6) / 1000)
		root:SetAttribute("PeakMs", math.round(peak * 1e6) / 1000)
		root:SetAttribute("SimMs", math.round(simSpent / frames * 1e6) / 1000)
		root:SetAttribute("DrawMs", math.round(drawSpent / frames * 1e6) / 1000)
		root:SetAttribute("Fluid", #view.Smooth)
		root:SetAttribute("Agents", #state.Fleet.Agents)
		root:SetAttribute("Detail", view.Detail)
		spent, peak, frames, simSpent, drawSpent = 0, 0, 0, 0, 0
	end
end

function TrafficController.Strike(
	_self: any,
	origin: Vector3,
	direction: Vector3,
	reach: number,
	damage: number
): (Vector3?, boolean)
	local view = show
	if not view or not active then
		return nil, false
	end
	local unit = direction.Unit
	local seen, crew, far = Show.Trace(view, origin, unit, reach)
	if not seen then
		return nil, false
	end
	local target = fresh(view, seen.Agent)
	if target then
		local heavy = damage >= Config.Ram.Heavy
		claim(target, if not crew then harms.Body elseif heavy then harms.Heavy else harms.Driver)
	end
	return origin + unit * far, crew and target ~= nil
end

function TrafficController.Aim(_self: any, origin: Vector3, direction: Vector3, reach: number): number
	local view = show
	if not view or not active then
		return reach
	end
	local _, _, far = Show.Trace(view, origin, direction, reach)
	return far
end

function TrafficController.Intercept(_self: any, from: Vector3, to: Vector3): Vector3?
	local view = show
	local path = to - from
	if
		not view
		or not active
		or path.Magnitude < 0.01
		or math.min(from.Y, to.Y) > road + Config.Blast.Height
	then
		return nil
	end
	local seen, _, far = Show.Trace(view, from, path.Unit, path.Magnitude)
	if not seen or not fresh(view, seen.Agent) then
		return nil
	end
	local point = from + path.Unit * far
	Packets.TrafficShell:Fire(point)
	return point
end

function TrafficController.Ram(_self: any, chassis: BasePart)
	local state, view = host, show
	if state and view and active then
		ram(state, view, chassis, workspace:GetServerTimeNow())
	end
end

function TrafficController.Near(
	_self: any,
	x: number,
	z: number,
	reach: number,
	visit: (
		key: any,
		x: number,
		z: number,
		hx: number,
		hz: number,
		speed: number,
		long: number,
		wide: number
	) -> ()
)
	local state = host
	if not state or not active then
		return
	end
	local count = Fleet.Closest(state.Fleet, x / s, z / s, reach / s, candidates)
	for index = 1, count do
		local agent = candidates[index]
		if agent.Mood ~= Fleet.Gone then
			local kind = Config.Kinds[agent.Kind]
			local half = s / 2
			visit(
				agent,
				agent.X * s,
				agent.Z * s,
				agent.HX,
				agent.HZ,
				agent.V * s,
				kind.Length * half,
				kind.Width * half
			)
		end
	end
end

function TrafficController.Stats(_self: any): { [string]: number }
	local state, view = host, show
	if not state or not view then
		return {}
	end
	local shown, detail, rigs = Show.Count(view)
	return { Agents = #state.Fleet.Agents, Shown = shown, Detail = detail, Rigs = rigs }
end

function TrafficController.Init(_self: any, registry: { [string]: any })
	controllers = registry
	trove = Trove.new()
end

function TrafficController.Start(_self: any)
	local cleanup = assert(trove, "TrafficController.Init must run first")
	local state, view = Host.New(), Show.New(workspace)
	host, show = state, view
	take = Take.New(view.Root)
	local heard = Voices.New(controllers.AudioController)
	voices = heard
	state.Fleet.Closed = function(axis: number, a: number, b: number): boolean
		local expires = closures[segment(axis, a, b)]
		return expires ~= nil and expires > workspace:GetServerTimeNow()
	end
	cleanup:Add(function()
		Voices.Clear(heard)
		Show.Destroy(view)
		host, show, take, voices, active, refitted = nil, nil, nil, nil, false, false
		table.clear(closures)
	end)
	cleanup:Add(task.spawn(Show.Bake, view))
	cleanup:Add(RunService.Heartbeat:Connect(step))
	cleanup:Add(
		Packets.TrafficBlast.OnClientEvent:Connect(function(center: Vector3, radius: number, mine: boolean)
			if not active then
				return
			end
			local now = workspace:GetServerTimeNow()
			local panic = radius / s + Config.Blast.Panic
			Fleet.Hazard(state.Fleet, center.X / s, center.Z / s, panic, now + Config.HazardSeconds, now)
			if mine then
				blasted(state, view, center, radius)
			end
		end)
	)
	cleanup:Add(Packets.ShockFront.OnClientEvent:Connect(function(_city: number, pos: Vector3, radius: number)
		if not active then
			return
		end
		local now = workspace:GetServerTimeNow()
		local reach = math.sqrt(math.max(0, radius ^ 2 - pos.Y ^ 2)) * 0.8
		if reach > 8 then
			wreck(state, view, pos.X, pos.Z, reach, 120, true)
			close(pos.X, pos.Z, reach, now + 45)
		end
		Fleet.Hazard(state.Fleet, pos.X, pos.Z, radius * Config.ShockPanic, now + Config.HazardSeconds, now)
	end))
	cleanup:Add(
		Packets.CityImpacts.OnClientEvent:Connect(
			function(_city: number, _now: number, bytes: buffer, effects: boolean)
				if not active or not effects then
					return
				end
				local now = workspace:GetServerTimeNow()
				ImpactWire.Decode(bytes, function(change)
					if change.Kind == ImpactWire.Hit or change.Kind == ImpactWire.Fresh then
						if pinpoint(change.Shape) then
							return
						end
						local x, z = change.X * cell, change.Z * cell
						Fleet.Hazard(state.Fleet, x, z, Config.ImpactRadius, now + Config.HazardSeconds, now)
						close(x, z, 20, now + 30)
					end
				end)
			end
		)
	)
end

function TrafficController.Destroy(_self: any)
	if trove then
		trove:Destroy()
		trove = nil
	end
end

return TrafficController
