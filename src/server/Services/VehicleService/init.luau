--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Packets = require(ReplicatedStorage.Packets)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local RateLimit = require(ReplicatedStorage.Utils.RateLimit)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Store = require(ReplicatedStorage.Config.Store)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Folders = require(script.Parent.Parent.Utils.SandboxFolders)
local ModelLibrary = require(script.Parent.Parent.Utils.ModelLibrary)
local Ai = require(script.Ai)
local Build = require(script.Build)
local Crash = require(script.Crash)
local Dents = require(script.Dents)
local Gun = require(script.Gun)
local Impacts = require(script.Impacts)
local Lanes = require(script.Lanes)
local Loose = require(script.Loose)
local Marine = require(script.Marine)
local Pairing = require(script.Pairing)
local Parts = require(script.Parts)
local Seating = require(script.Seating)
local Types = require(script.Types)
local Wreck = require(script.Wreck)

type Vehicle = Types.Vehicle

type Pad = {
	Kind: string,
	Origin: CFrame,
	Vehicle: Vehicle?,
	LeftAt: number,
	Slab: BasePart?,
}

local VehicleService = {
	Name = "VehicleService",
	Stunt = Signal.new(),
	Removed = Signal.new(),
	Struck = Signal.new(),
	Wrecked = Signal.new(),
	Driven = Signal.new(),
	Honked = Signal.new(),
	Actions = table.freeze({ Leave = 1, Horn = 2, Aim = 3, Fire = 4 }),
}

local caps, timing, check = Vehicles.Caps, Vehicles.Timing, Vehicles.Validate
local context: Types.Context = {
	Services = {},
	Vehicles = {},
	ByModel = {},
	Kits = {},
	Folder = nil :: any,
	Npcs = nil,
	Characters = {},
	Targets = {},
	Lanes = {},
	Stunt = nil,
	Wrecked = nil,
}
local pads: { Pad } = {}
local customPads = false
local customLanes: { Lanes.Lane } = {}
local pool: { [string]: { Vehicle } } = {}
local connections: { any } = {}
local watched: { [Instance]: { RBXScriptConnection } } = {}
local paintIndex: { [string]: number } = {}
local started = false
local nextId = 0
local fastClock, midClock, slowClock = 0, 0, 0
local groundReach = 60
local padOverlap = OverlapParams.new()
padOverlap.FilterType = Enum.RaycastFilterType.Include
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Exclude
local limits: { [string]: typeof(RateLimit.new(1, 1)) } = {
	Act = RateLimit.new(30, 1),
	Enter = RateLimit.new(4, 1),
	Horn = RateLimit.new(2, 1),
}

local function root(player: Player): BasePart?
	local character = player.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function finite(value: number): boolean
	return value == value and math.abs(value) < 1e6
end

local function rebuildTargets()
	table.clear(context.Characters)
	table.clear(context.Targets)
	if context.Npcs then
		table.insert(context.Targets, context.Npcs)
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			table.insert(context.Characters, character)
			table.insert(context.Targets, character)
		end
	end
end

local function nextPaint(row: Vehicles.Row): Color3
	local index = (paintIndex[row.Name] or 0) % #row.Paints + 1
	paintIndex[row.Name] = index
	local rgb = row.Paints[index]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function vehicleOf(player: Player): (Vehicle?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local model = seat and seat.Parent
	local vehicle = if model and model:IsA("Model") then context.ByModel[model] else nil
	return vehicle, if vehicle then seat else nil
end

local function occupied(vehicle: Vehicle): boolean
	return Seating.Count(vehicle) > 0
end

local function refreshPrompts(vehicle: Vehicle)
	Seating.Prompts(vehicle)
end

local function solid(): { Instance }
	local list: { Instance } = { context.Folder }
	for _, target in context.Targets do
		table.insert(list, target)
	end
	return list
end

local function padClear(pad: Pad): boolean
	local row = Vehicles.Rows[pad.Kind]
	local size = Vector3.new(row.Chassis[1] + 3, 10, row.Chassis[3] + 4)
	padOverlap.FilterDescendantsInstances = solid()
	local box = pad.Origin * CFrame.new(0, size.Y / 2 + 0.3, 0)
	return #workspace:GetPartBoundsInBox(box, size, padOverlap) == 0
end

local function supported(vehicle: Vehicle): boolean
	local position = vehicle.Chassis.Position
	if not Site.Inside(position, 0) then
		return false
	end
	groundRay.FilterDescendantsInstances = solid()
	return workspace:Raycast(position, Vector3.new(0, -groundReach, 0), groundRay) ~= nil
end

local function claimed(player: Player): { Vehicle }
	local list: { Vehicle } = {}
	for _, vehicle in context.Vehicles do
		if
			vehicle.Claimed == player
			and vehicle.Pad == nil
			and vehicle.Rider == nil
			and vehicle.Chair == nil
		then
			table.insert(list, vehicle)
		end
	end
	table.sort(list, function(a, b)
		return a.ClaimedAt < b.ClaimedAt
	end)
	return list
end

local despawn: (vehicle: Vehicle) -> ()

local function enforceClaims(player: Player, keep: Vehicle)
	local list = claimed(player)
	local count = #list
	for _, vehicle in list do
		if count <= caps.PerPlayer then
			break
		end
		if vehicle ~= keep and not occupied(vehicle) then
			despawn(vehicle)
			count -= 1
		end
	end
end

local function coasts(vehicle: Vehicle, player: Player): boolean
	local chassis = vehicle.Chassis
	local body = root(player)
	local flat = chassis.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	return body ~= nil
		and player:GetAttribute("Walking") == true
		and (body.Position - chassis.Position).Magnitude < Vehicles.CoastReach
		and flat.Magnitude <= Crash.Limit(vehicle.Row.Top, check.Slack, check.Extra)
		and chassis:GetNetworkOwner() == player
end

local function settle(vehicle: Vehicle)
	vehicle.Loose, vehicle.Coast = nil, nil
	if supported(vehicle) then
		Loose.Own(vehicle, nil)
		Drive.Park(vehicle.Rig, vehicle.Row)
	else
		Build.Freeze(vehicle, true)
	end
end

local function adrift(vehicle: Vehicle): boolean
	local coaster = vehicle.Coast
	if coaster then
		return not coasts(vehicle, coaster)
	end
	return vehicle.Loose ~= nil and vehicle.Driver == nil and Loose.Strayed(vehicle)
end

local function driverLeft(vehicle: Vehicle, player: Player)
	if not coasts(vehicle, player) then
		settle(vehicle)
		return
	end
	local now = os.clock()
	vehicle.Coast, vehicle.Loose = player, now + timing.Coast
	if vehicle.Chassis.AssemblyLinearVelocity.Magnitude > Vehicles.Loose.Bail then
		Loose.Topple(vehicle)
	end
	Drive.Park(vehicle.Rig, vehicle.Row)
	local character = player.Character
	if character then
		vehicle.Contacts[character] = now
	end
end

local function driverChanged(vehicle: Vehicle)
	local humanoid = vehicle.DriverSeat.Occupant
	local player = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
	local previous = vehicle.Driver
	if player then
		if vehicle.Frozen then
			Build.Freeze(vehicle, false)
		end
		vehicle.Driver, vehicle.LastDriver = player, player
		vehicle.Claimed, vehicle.ClaimedAt = player, os.clock()
		vehicle.Strikes = 0
		vehicle.Checked = vehicle.Chassis.Position
		vehicle.Loose, vehicle.Coast = nil, nil
		Loose.Righten(vehicle)
		Loose.Own(vehicle, player)
		vehicle.Model:SetAttribute("Driver", player.UserId)
		if vehicle.Agent then
			VehicleService.Driven:Fire(vehicle.Model, player)
		elseif vehicle.Pad == nil and vehicle.Rider == nil and vehicle.Chair == nil then
			enforceClaims(player, vehicle)
		end
	elseif previous then
		vehicle.Driver = nil
		vehicle.Model:SetAttribute("Driver", nil)
		vehicle.EmptySince = os.clock()
		driverLeft(vehicle, previous)
		local chair = vehicle.Chair
		if chair then
			chair.State = "Return"
			chair.Since = os.clock()
		end
	end
	refreshPrompts(vehicle)
end

local function healthChanged(vehicle: Vehicle)
	local value = vehicle.Model:GetAttribute("Health")
	if type(value) ~= "number" or vehicle.Wrecked then
		return
	end
	local dealt = vehicle.Health - value
	if dealt > 0.01 then
		Wreck.Damage(context, vehicle, dealt, nil)
	end
end

local function locked(vehicle: Vehicle, player: Player): boolean
	local pass = vehicle.Row.Pass
	if not pass or context.Services.ProgressService:Perk(player, pass) then
		return false
	end
	local id = Store.Setup.Passes[pass] or 0
	if id > 0 then
		MarketplaceService:PromptGamePassPurchase(player, id)
	else
		Packets.SandboxNotice:FireClient(player, Gadgets.Notices.Locked, 0)
	end
	return true
end

local function enter(vehicle: Vehicle, prompt: ProximityPrompt, player: Player)
	if not limits.Enter:Allow(player) or vehicle.Wrecked then
		return
	end
	local body = root(player)
	if
		not body
		or (body.Position - vehicle.Chassis.Position).Magnitude > prompt.MaxActivationDistance + 6
	then
		return
	end
	if vehicleOf(player) then
		return
	end
	if prompt.Name == "Drive" then
		if vehicle.DriverSeat.Occupant == nil and not locked(vehicle, player) then
			Seating.Player(vehicle, player, vehicle.DriverSeat)
		end
	else
		local seat = Seating.Free(vehicle, false, body.Position, nil)
		if seat then
			Seating.Player(vehicle, player, seat)
		end
	end
end

local function watch(vehicle: Vehicle)
	local list: { RBXScriptConnection } = {}
	table.insert(
		list,
		vehicle.DriverSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
			Seating.PlayerCollision(vehicle.DriverSeat, vehicle.DriverSeat.Occupant)
			driverChanged(vehicle)
		end)
	)
	for _, seat in vehicle.Seats do
		table.insert(
			list,
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				Seating.PlayerCollision(seat, seat.Occupant)
				refreshPrompts(vehicle)
				if not occupied(vehicle) then
					vehicle.EmptySince = os.clock()
				end
			end)
		)
	end
	table.insert(
		list,
		vehicle.Model:GetAttributeChangedSignal("Health"):Connect(function()
			healthChanged(vehicle)
		end)
	)
	for _, prompt in vehicle.Prompts do
		table.insert(
			list,
			prompt.Triggered:Connect(function(player: Player)
				enter(vehicle, prompt, player)
			end)
		)
	end
	watched[vehicle.Model] = list
end

local function unwatch(vehicle: Vehicle)
	local list = watched[vehicle.Model]
	if list then
		for _, connection in list do
			connection:Disconnect()
		end
		watched[vehicle.Model] = nil
	end
	for _, seat in Seating.Seats(vehicle) do
		Seating.PlayerCollision(seat, nil)
	end
end

local function spawnVehicle(kind: string, origin: CFrame, tint: Color3?, room: number?): Vehicle?
	local row = Vehicles.Rows[kind]
	if not row or #context.Vehicles >= caps.Global + (room or 0) then
		return nil
	end
	local paint = tint or nextPaint(row)
	local stock = pool[kind]
	local vehicle = stock and table.remove(stock)
	if vehicle then
		vehicle.Paint = paint
		Wreck.Repair(vehicle)
		Build.Place(vehicle, origin)
		vehicle.Model.Parent = context.Folder
		Drive.Park(vehicle.Rig, row)
	else
		nextId += 1
		local made =
			Build.Create(row, origin, paint, nextId, context.Kits[kind], context.Folder, workspace.Gravity)
		Drive.Park(made.Rig, row)
		vehicle = made
	end
	local ready = vehicle :: Vehicle
	ready.Home = origin
	ready.EmptySince = os.clock()
	ready.Claimed, ready.Driver, ready.LastDriver = nil, nil, nil
	ready.Loose, ready.Coast = nil, nil
	ready.Agent = false
	ready.Eased = 0
	context.ByModel[ready.Model] = ready
	table.insert(context.Vehicles, ready)
	Loose.Own(ready, nil)
	watch(ready)
	refreshPrompts(ready)
	return ready
end

despawn = function(vehicle: Vehicle)
	local index = table.find(context.Vehicles, vehicle)
	if not index then
		return
	end
	table.remove(context.Vehicles, index)
	context.ByModel[vehicle.Model] = nil
	unwatch(vehicle)
	Seating.Clear(context, vehicle, nil)
	for _, pad in pads do
		if pad.Vehicle == vehicle then
			pad.Vehicle = nil
			pad.LeftAt = os.clock()
		end
	end
	vehicle.Pad, vehicle.Rider, vehicle.Chair = nil, nil, nil
	vehicle.Agent = false
	vehicle.Model:SetAttribute("Chauffeur", nil)
	vehicle.Model:SetAttribute("Path", nil)
	if vehicle.Frozen then
		Build.Freeze(vehicle, false)
	end
	VehicleService.Removed:Fire(vehicle.Model)
	local stock = pool[vehicle.Row.Name]
	if not stock then
		stock = {}
		pool[vehicle.Row.Name] = stock
	end
	if #stock < caps.Pool then
		vehicle.Model.Parent = nil
		table.insert(stock, vehicle)
	else
		vehicle.Model:Destroy()
	end
end

local function padOrigin(x: number, z: number, yaw: number): CFrame
	return CFrame.new(Site.World(x, z, 0.05)) * CFrame.Angles(0, math.rad(yaw), 0)
end

local function slab(pad: Pad)
	local row = Vehicles.Rows[pad.Kind]
	local part = Instance.new("Part")
	part.Name = pad.Kind .. "Pad"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Asphalt
	part.Color = Color3.fromRGB(64, 68, 74)
	part.Size = Vector3.new(row.Chassis[1] + 3, 0.1, row.Chassis[3] + 4)
	part.CFrame = pad.Origin * CFrame.new(0, -0.02, 0)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.Parent = Folders.Get("VehiclePads")
	pad.Slab = part
end

local function stockPad(pad: Pad, index: number)
	local vehicle = spawnVehicle(pad.Kind, pad.Origin)
	if not vehicle then
		return
	end
	pad.Vehicle = vehicle
	if pad.Kind == "Wheelchair" then
		vehicle.Chair = { State = "Parked", Patient = nil, Helper = nil, Since = os.clock(), Away = 0 }
	else
		vehicle.Pad = index
	end
end

local function buildLanes()
	table.clear(context.Lanes)
	if #customLanes > 0 then
		for _, lane in customLanes do
			table.insert(context.Lanes, lane)
		end
		return
	end
	local half = Site.Size / 2
	for _, spec in Vehicles.Lanes do
		table.insert(context.Lanes, Lanes.Loop(half.X - spec[1], half.Y - spec[1], spec[2], spec[3], 8))
	end
end

local function spawnRiders()
	for _, spec in Vehicles.Riders do
		if not context.Lanes[spec[1]] then
			continue
		end
		local vehicle = spawnVehicle(spec[2], Ai.Pose(context, spec[1], spec[3]))
		if vehicle then
			vehicle.Rider =
				{ Lane = spec[1], Index = 1, Npc = nil, CrashedAt = 0, BellAt = 0, Start = spec[3] }
			Ai.Spawn(context, vehicle)
		end
	end
end

local function loadKits()
	for kind, row in Vehicles.Rows do
		local library = ModelLibrary.Get((row.Library or "Vehicles") .. "/" .. kind)
		if not library or not started then
			continue
		end
		for name, kit in Build.Kits(library) do
			context.Kits[name] = kit
		end
		local kit = context.Kits[kind]
		if kit then
			for _, vehicle in context.Vehicles do
				if vehicle.Row.Name == kind then
					Build.Dress(vehicle, kit)
				end
			end
			local stock = pool[kind]
			if stock then
				for _, vehicle in stock do
					Build.Dress(vehicle, kit)
				end
			end
		end
	end
end

local function punish(vehicle: Vehicle)
	local driver = vehicle.Driver
	if driver then
		warn(`[VehicleService] {driver.Name} exceeded {vehicle.Row.Name} limits`)
		Seating.Unseat(vehicle, driver, nil)
	end
	Loose.Own(vehicle, nil)
	local frame = vehicle.Chassis.CFrame
	local flat = frame.LookVector * Vector3.new(1, 0, 1)
	Build.Place(
		vehicle,
		CFrame.lookAlong(vehicle.Checked, if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis)
	)
end

local function grabbed(vehicle: Vehicle, owner: Player): boolean
	local fighter = context.Services.CombatService:Fighter(owner)
	local part = fighter and fighter.GrabbedPart
	return part ~= nil and part:IsDescendantOf(vehicle.Model)
end

local function validate(vehicle: Vehicle, dt: number)
	local driver = vehicle.Driver
	if not driver then
		return
	end
	local chassis = vehicle.Chassis
	local row = vehicle.Row
	local velocity = chassis.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local limit = Crash.Limit(row.Top, check.Slack, check.Extra)
	local moved = (chassis.Position - vehicle.Checked) * Vector3.new(1, 0, 1)
	local stranded = row.Hull ~= nil and not Marine.Legal(chassis.Position)
	if flat > limit or moved.Magnitude > limit * dt + check.Jump or stranded then
		vehicle.Strikes += 1
		if vehicle.Strikes >= check.Strikes then
			vehicle.Strikes = 0
			punish(vehicle)
			return
		end
	else
		vehicle.Strikes = math.max(0, vehicle.Strikes - 0.5)
		vehicle.Checked = chassis.Position
	end
	local owner = chassis:GetNetworkOwner()
	if owner ~= driver and not (owner and grabbed(vehicle, owner)) then
		Loose.Own(vehicle, driver)
	end
end

local function crash(vehicle: Vehicle, change: number, before: Vector3, now: number)
	local row = vehicle.Row
	local by = vehicle.Driver or vehicle.LastDriver
	Wreck.Damage(context, vehicle, Crash.Damage(change, row.CrashSpeed, row.CrashDamage), by)
	local point = vehicle.Chassis.Position
	for _, player in Players:GetPlayers() do
		local body = root(player)
		if body and (body.Position - point).Magnitude < 220 then
			Packets.VehicleCue:FireClient(
				player,
				Impacts.Cue.Crash,
				vehicle.Model,
				point,
				Vector3.new(change, 0, 0)
			)
		end
	end
	if row.Upright then
		if vehicle.Rider then
			Ai.Wipeout(context, vehicle, now)
		elseif vehicle.Driver then
			local driver = vehicle.Driver
			Seating.Unseat(vehicle, driver, Vector3.zero)
			Packets.SandboxKnock:FireClient(driver, before * 0.8 + Vector3.yAxis * 16, 0, 0, 0.3, 0.5)
		end
		Loose.Topple(vehicle)
		return
	end
	if not Crash.Ejects(change, row.CrashSpeed, Vehicles.Damage.Windscreen) or vehicle.Wrecked then
		return
	end
	local thrown = false
	for model in table.clone(vehicle.Npcs) do
		local torso = model:FindFirstChild("UpperTorso")
		Seating.Release(context, vehicle, model, before * 0.85 + Vector3.yAxis * 18)
		if torso and torso:IsA("BasePart") then
			context.Services.NpcService:Hit(
				torso,
				Body.Blunt,
				change * 0.25,
				torso.Position,
				Vector3.zero,
				by
			)
		end
		Impacts.Say(model, "Flying")
		thrown = true
	end
	if thrown and by then
		VehicleService.Stunt:Fire(by, "Windscreen")
	end
end

local function fast(dt: number, now: number)
	debug.profilebegin("Sandbox Vehicles Fast")
	for _, vehicle in context.Vehicles do
		if vehicle.Frozen then
			continue
		end
		local before = vehicle.Velocity
		local change = Impacts.Sample(vehicle)
		Dents.Crash(context, vehicle, before, now)
		local speed = vehicle.Velocity.Magnitude
		local knock = vehicle.Row.CrashSpeed * Vehicles.Loose.Knock
		vehicle.Moving = speed > 1.5 or change >= knock or vehicle.Driver ~= nil
		if not vehicle.Moving then
			continue
		end
		if change >= vehicle.Row.CrashSpeed and not vehicle.Wrecked and now >= vehicle.Eased then
			crash(vehicle, change, before, now)
		elseif change >= knock and not occupied(vehicle) then
			Loose.Topple(vehicle)
		end
		local by = vehicle.Driver or vehicle.Coast
		if by then
			Loose.Stir(context.Vehicles, vehicle, by)
		end
		if speed > 4 and not vehicle.Wrecked then
			Impacts.Ram(context, vehicle, now)
		end
	end
	Gun.Step(context, dt)
	debug.profileend()
end

local function fullCar(vehicle: Vehicle)
	local driver = vehicle.Driver
	if driver and not vehicle.Model:GetAttribute("Full") and next(vehicle.Npcs) and Seating.Full(vehicle) then
		vehicle.Model:SetAttribute("Full", true)
		VehicleService.Stunt:Fire(driver, "FullCar")
	end
end

local function mid(dt: number, now: number)
	debug.profilebegin("Sandbox Vehicles Mid")
	Impacts.Steer(now)
	for _, vehicle in context.Vehicles do
		if vehicle.Frozen then
			continue
		end
		if adrift(vehicle) then
			settle(vehicle)
			continue
		end
		validate(vehicle, dt)
		local npcDriven = vehicle.Rider ~= nil or vehicle.Chair ~= nil
		if
			npcDriven
			and not vehicle.Driver
			and not vehicle.Coast
			and vehicle.Moving
			and vehicle.Chassis:GetNetworkOwner() ~= nil
		then
			Loose.Own(vehicle, nil)
		end
		if vehicle.Moving and not vehicle.Wrecked then
			Impacts.Dodge(context, vehicle, now)
		end
		if vehicle.Rider then
			Ai.Rider(context, vehicle, now, dt)
		end
		fullCar(vehicle)
	end
	debug.profileend()
end

local function retire(vehicle: Vehicle, now: number): boolean
	local loose = vehicle.Loose
	if
		loose
		and now >= loose
		and not vehicle.Driver
		and (now >= loose + Vehicles.Loose.Tumble or Loose.Resting(vehicle))
	then
		settle(vehicle)
	end
	if vehicle.Wrecked and now - vehicle.WreckedAt >= timing.Wreck then
		if vehicle.Rider or vehicle.Chair or vehicle.Pad then
			Seating.Clear(context, vehicle, nil)
			Wreck.Repair(vehicle)
			Build.Place(vehicle, vehicle.Home)
			Drive.Park(vehicle.Rig, vehicle.Row)
			refreshPrompts(vehicle)
			return false
		end
		despawn(vehicle)
		return true
	end
	if vehicle.Pad or vehicle.Rider or vehicle.Chair or vehicle.Agent or occupied(vehicle) then
		vehicle.EmptySince = now
		return false
	end
	if vehicle.Row.Hull and Marine.Tended(vehicle.Chassis.Position, vehicle.LastDriver) then
		vehicle.EmptySince = now
	end
	local inside = Site.Inside(vehicle.Chassis.Position, 30)
	if not vehicle.Frozen and not vehicle.Loose and not supported(vehicle) then
		local above = vehicle.Chassis.Position.Y > Site.Floor - 2
		if not above or not Loose.Release(vehicle, vehicle.LastDriver) then
			Build.Freeze(vehicle, true)
		end
	end
	local limit = if inside then timing.AbandonInside else timing.AbandonOutside
	if now - vehicle.EmptySince >= limit then
		despawn(vehicle)
		return true
	end
	return false
end

local function refill(now: number)
	for index, pad in pads do
		local vehicle = pad.Vehicle
		if vehicle and pad.Kind ~= "Wheelchair" then
			local away = (vehicle.Chassis.Position - pad.Origin.Position).Magnitude > timing.PadRadius
			if away then
				vehicle.Pad = nil
				pad.Vehicle = nil
				pad.LeftAt = now
			end
		elseif not vehicle and now - pad.LeftAt >= timing.PadRefill and padClear(pad) then
			pad.LeftAt = now
			stockPad(pad, index)
		end
	end
end

local function slow(dt: number, now: number)
	debug.profilebegin("Sandbox Vehicles Slow")
	for index = #context.Vehicles, 1, -1 do
		local vehicle = context.Vehicles[index]
		if vehicle then
			retire(vehicle, now)
		end
	end
	refill(now)
	local patients: { Model }? = nil
	for _, vehicle in context.Vehicles do
		local chair = vehicle.Chair
		if chair then
			if chair.State == "Parked" and not patients then
				patients = Ai.Patients(context)
			end
			Ai.Chair(context, vehicle, now, dt, patients or {})
		end
	end
	debug.profileend()
end

local function heartbeat(dt: number)
	local now = os.clock()
	fastClock += dt
	midClock += dt
	slowClock += dt
	if fastClock >= 1 / 30 then
		fast(math.min(fastClock, 0.1), now)
		fastClock = 0
	end
	if midClock >= 0.1 then
		mid(math.min(midClock, 0.3), now)
		midClock = 0
	end
	if slowClock >= 0.5 then
		slow(math.min(slowClock, 1), now)
		slowClock = 0
	end
end

local function act(player: Player, action: number, a: number, b: number)
	if
		not limits.Act:Allow(player)
		or typeof(action) ~= "number"
		or typeof(a) ~= "number"
		or typeof(b) ~= "number"
	then
		return
	end
	if not finite(a) or not finite(b) then
		return
	end
	local vehicle = vehicleOf(player)
	if not vehicle then
		return
	end
	local actions = VehicleService.Actions
	if action == actions.Leave then
		Seating.Unseat(vehicle, player, nil)
	elseif vehicle.Driver ~= player then
		return
	elseif action == actions.Horn then
		if limits.Horn:Allow(player) then
			Gun.Horn(context, vehicle)
			VehicleService.Honked:Fire(vehicle.Model, vehicle.Chassis.Position, vehicle.Row.Name == "Bicycle")
		end
	elseif action == actions.Aim then
		Gun.Aim(vehicle, a, b)
	elseif action == actions.Fire then
		Gun.Fire(context, vehicle, player, a, b)
	end
end

local function playerAdded(player: Player)
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character: Model)
			rebuildTargets()
			table.insert(
				connections,
				character:GetAttributeChangedSignal("Ragdoll"):Connect(function()
					local vehicle = vehicleOf(player)
					if vehicle and character:GetAttribute("Ragdoll") == true then
						Seating.Unseat(vehicle, player, Vector3.zero)
					end
				end)
			)
		end)
	)
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			task.defer(rebuildTargets)
		end)
	)
	table.insert(
		connections,
		player:GetAttributeChangedSignal("Walking"):Connect(function()
			local vehicle = vehicleOf(player)
			if vehicle and player:GetAttribute("Walking") ~= true then
				Seating.Unseat(vehicle, player, nil)
			end
		end)
	)
	rebuildTargets()
end

local function playerRemoving(player: Player)
	for _, limit in limits do
		limit:Remove(player)
	end
	for _, vehicle in context.Vehicles do
		if vehicle.Claimed == player then
			vehicle.Claimed = nil
		end
		if vehicle.LastDriver == player then
			vehicle.LastDriver = nil
		end
	end
	task.defer(rebuildTargets)
end

local function registerGroups()
	for _, name in { Build.BodyGroup, Build.WheelGroup, Seating.RiderGroup, Seating.ClearGroup } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
		PhysicsService:CollisionGroupSetCollidable(name, Ragdoll.CrawlGroup, false)
	end
	PhysicsService:CollisionGroupSetCollidable(Build.BodyGroup, Build.WheelGroup, false)
	for _, name in { Seating.RiderGroup, Seating.ClearGroup } do
		PhysicsService:CollisionGroupSetCollidable(name, Build.BodyGroup, false)
		PhysicsService:CollisionGroupSetCollidable(name, Build.WheelGroup, false)
	end
end

local function npcAdded(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local last = model:GetAttribute("Mode")
	local connection = model:GetAttributeChangedSignal("Mode"):Connect(function()
		local mode = model:GetAttribute("Mode")
		local previous = last
		last = mode
		if previous ~= "Held" or (mode ~= "Down" and mode ~= "Dead") then
			return
		end
		if model:GetAttribute("Riding") ~= nil then
			return
		end
		local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
		if not torso or not torso:IsA("BasePart") then
			return
		end
		for _, vehicle in context.Vehicles do
			if vehicle.Wrecked or (vehicle.Chassis.Position - torso.Position).Magnitude > 30 then
				continue
			end
			local seat = Seating.Free(
				vehicle,
				vehicle.Driver == nil and vehicle.Row.Name == "Wheelchair",
				torso.Position,
				6
			)
			if seat then
				Seating.Npc(context, vehicle, model, seat)
				refreshPrompts(vehicle)
				fullCar(vehicle)
				return
			end
		end
	end)
	watched[model] = { connection }
end

local function npcRemoved(model: Instance)
	local list = watched[model]
	if list then
		for _, connection in list do
			connection:Disconnect()
		end
		watched[model] = nil
	end
	if model:IsA("Model") then
		for _, vehicle in context.Vehicles do
			if vehicle.Npcs[model] then
				Seating.Release(context, vehicle, model, nil)
				refreshPrompts(vehicle)
			end
		end
	end
end

function VehicleService.Init(_self: any, registry: { [string]: any })
	context.Services = registry
	context.Stunt = function(player: Player, key: string)
		VehicleService.Stunt:Fire(player, key)
	end
	context.Wrecked = function(model: Model, by: Player?)
		VehicleService.Wrecked:Fire(model, by)
	end
end

function VehicleService.Start(_self: any)
	started = true
	registerGroups()
	context.Folder = Folders.Get("Vehicles")
	context.Npcs = Folders.Get("Npcs")
	buildLanes()
	if not customPads then
		for _, spec in Vehicles.Pads do
			table.insert(pads, {
				Kind = spec.Kind,
				Origin = padOrigin(spec.X, spec.Z, spec.Yaw),
				Vehicle = nil,
				LeftAt = 0,
				Slab = nil,
			})
		end
	end
	for index, pad in pads do
		slab(pad)
		stockPad(pad, index)
	end
	spawnRiders()
	table.insert(connections, Players.PlayerAdded:Connect(playerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(playerRemoving))
	for _, player in Players:GetPlayers() do
		playerAdded(player)
	end
	local npcs = context.Npcs :: Folder
	table.insert(connections, npcs.ChildAdded:Connect(npcAdded))
	table.insert(connections, npcs.ChildRemoved:Connect(npcRemoved))
	for _, model in npcs:GetChildren() do
		npcAdded(model)
	end
	table.insert(connections, Packets.VehicleAct.OnServerEvent:Connect(act))
	table.insert(connections, RunService.Heartbeat:Connect(heartbeat))
	task.spawn(loadKits)
end

function VehicleService.Destroy(_self: any)
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, list in watched do
		for _, connection in list do
			connection:Disconnect()
		end
	end
	table.clear(watched)
	for _, vehicle in context.Vehicles do
		vehicle.Model:Destroy()
	end
	for _, stock in pool do
		for _, vehicle in stock do
			vehicle.Model:Destroy()
		end
	end
	for _, pad in pads do
		if pad.Slab then
			pad.Slab:Destroy()
		end
	end
	table.clear(context.Vehicles)
	table.clear(context.ByModel)
	table.clear(pool)
	Gun.Clear()
end

function VehicleService.Pad(_self: any, kind: string, origin: CFrame)
	assert(Vehicles.Rows[kind], `[VehicleService] unknown vehicle kind {kind}`)
	if not customPads then
		customPads = true
		table.clear(pads)
	end
	local pad: Pad = { Kind = kind, Origin = origin, Vehicle = nil, LeftAt = 0, Slab = nil }
	table.insert(pads, pad)
	if started then
		slab(pad)
		stockPad(pad, #pads)
	end
end

function VehicleService.Lane(_self: any, points: { Vector3 })
	local flat: { { number } } = {}
	for _, point in points do
		local offset = Site.Local(point)
		table.insert(flat, { offset.X, offset.Z })
	end
	table.insert(customLanes, Lanes.From(flat))
	if started then
		buildLanes()
	end
end

function VehicleService.Find(_self: any, item: Instance?): Model?
	local current = item
	while current and current ~= workspace do
		if current:IsA("Model") and context.ByModel[current] then
			return current
		end
		current = current.Parent
	end
	return nil
end

function VehicleService.Occupied(_self: any, player: Player): Model?
	local vehicle = vehicleOf(player)
	return if vehicle then vehicle.Model else nil
end

function VehicleService.Eject(_self: any, player: Player)
	local vehicle = vehicleOf(player)
	if vehicle then
		Seating.Unseat(vehicle, player, nil)
	end
end

function VehicleService.Spawn(_self: any, kind: string, origin: CFrame, paint: Color3?, room: number?): Model?
	local vehicle = if started then spawnVehicle(kind, origin, paint, room) else nil
	return if vehicle then vehicle.Model else nil
end

function VehicleService.Seat(_self: any, model: Model, player: Player): boolean
	local vehicle = context.ByModel[model]
	if not vehicle or vehicle.Wrecked or vehicle.DriverSeat.Occupant or locked(vehicle, player) then
		return false
	end
	return Seating.Player(vehicle, player, vehicle.DriverSeat)
end

function VehicleService.Remove(_self: any, model: Model, crewed: boolean?)
	local vehicle = context.ByModel[model]
	if vehicle and #Seating.Players(vehicle) == 0 and (crewed or not occupied(vehicle)) then
		despawn(vehicle)
	end
end

local beside: { Pairing.Near } = {}

local function partner(vehicle: Vehicle): Player?
	local count, older = 0, true
	for _, other in context.Vehicles do
		if other == vehicle then
			older = false
			continue
		end
		local who = if other.Wrecked or other.Frozen
			then nil
			else other.Driver or (if other.Agent then Loose.Holder(other) else nil)
		if not who then
			continue
		end
		count += 1
		local entry = beside[count]
		if not entry then
			entry = { X = 0, Z = 0, Who = nil, Driven = false, Older = false }
			beside[count] = entry
		end
		local at = other.Chassis.Position
		entry.X, entry.Z, entry.Who, entry.Driven, entry.Older = at.X, at.Z, who, other.Driver ~= nil, older
	end
	local at = vehicle.Chassis.Position
	local pair = Vehicles.Loose
	return Pairing.Pick(at.X, at.Z, Loose.Holder(vehicle), beside, count, pair.Pair, pair.Keep)
end

function VehicleService.Chauffeur(_self: any, model: Model, prefer: Player?): Player?
	local vehicle = context.ByModel[model]
	if not vehicle or vehicle.Wrecked or vehicle.Driver then
		return nil
	end
	vehicle.Agent = true
	local holder = Loose.Near(vehicle, partner(vehicle) or prefer)
	if not holder then
		model:SetAttribute("Chauffeur", nil)
		if not vehicle.Frozen then
			settle(vehicle)
		end
		return nil
	end
	vehicle.Loose, vehicle.Coast = nil, nil
	if vehicle.Frozen then
		Build.Freeze(vehicle, false)
	end
	if Loose.Holder(vehicle) ~= holder then
		Loose.Own(vehicle, holder)
	end
	model:SetAttribute("Chauffeur", holder.UserId)
	return holder
end

function VehicleService.Idle(_self: any, model: Model)
	local vehicle = context.ByModel[model]
	if not vehicle then
		return
	end
	vehicle.Agent = true
	model:SetAttribute("Chauffeur", nil)
	model:SetAttribute("Path", nil)
	if not vehicle.Driver and not vehicle.Frozen then
		settle(vehicle)
	end
end

function VehicleService.Release(_self: any, model: Model)
	local vehicle = context.ByModel[model]
	if not vehicle then
		return
	end
	vehicle.Agent = false
	vehicle.EmptySince = os.clock()
	model:SetAttribute("Chauffeur", nil)
	model:SetAttribute("Path", nil)
end

function VehicleService.Board(_self: any, model: Model, npc: Model, driver: boolean): boolean
	local vehicle = context.ByModel[model]
	if not vehicle or vehicle.Wrecked then
		return false
	end
	local occupant = vehicle.Npcs[npc]
	if occupant and (occupant.Seat == vehicle.DriverSeat) == driver then
		return true
	end
	local seat = if driver then vehicle.DriverSeat else Seating.Free(vehicle, false, nil, nil)
	if not seat or (driver and (vehicle.DriverSeat.Occupant or Seating.Driver(vehicle))) then
		return false
	end
	if occupant then
		Seating.Release(context, vehicle, npc, nil, npc:GetPivot())
	end
	local seated = Seating.Npc(context, vehicle, npc, seat)
	refreshPrompts(vehicle)
	return seated
end

function VehicleService.Alight(_self: any, model: Model, npc: Model, ground: Vector3?, look: Vector3?)
	local vehicle = context.ByModel[model]
	if vehicle and vehicle.Npcs[npc] then
		local spot = if ground and look then Seating.Stand(npc, ground, look) else nil
		Seating.Release(context, vehicle, npc, nil, spot)
		refreshPrompts(vehicle)
	end
end

function VehicleService.Lend(_self: any, model: Model, player: Player, seconds: number)
	local vehicle = context.ByModel[model]
	if not vehicle then
		return
	end
	vehicle.Loose = os.clock() + seconds
	if vehicle.Frozen then
		Build.Freeze(vehicle, false)
	end
	Loose.Own(vehicle, player)
	Loose.Topple(vehicle)
end

function VehicleService.Wake(_self: any, part: BasePart, by: Player?): boolean
	local folder = context.Folder
	local model = if folder and part:IsDescendantOf(folder) then VehicleService:Find(part) else nil
	local vehicle = model and context.ByModel[model]
	if not vehicle then
		return false
	end
	if vehicle.Frozen then
		return Loose.Release(vehicle, by)
	end
	return os.clock() - vehicle.Woke < Vehicles.Loose.Fresh
end

function VehicleService.Hit(
	_self: any,
	part: BasePart,
	point: Vector3,
	impulse: Vector3,
	amount: number,
	by: Player?,
	kind: number?
): boolean
	local model = VehicleService:Find(part)
	local vehicle = model and context.ByModel[model]
	if not vehicle then
		return false
	end
	if vehicle.Wrecked or amount <= 0 then
		return true
	end
	local dealt = Parts.Hit(context, vehicle, part, point, impulse, amount, kind)
	VehicleService.Struck:Fire(vehicle.Model, by, amount)
	Wreck.Damage(context, vehicle, dealt, by, kind)
	return true
end

function VehicleService.Intercept(_self: any, player: Player, point: Vector3): boolean
	return Gun.Intercept(context, player, point)
end

function VehicleService.Ease(_self: any, model: Model, seconds: number)
	local vehicle = context.ByModel[model]
	if vehicle then
		vehicle.Eased = os.clock() + seconds
	end
end

function VehicleService.Puncture(_self: any, model: Model, count: number): number
	local vehicle = context.ByModel[model]
	local popped = 0
	if vehicle and not vehicle.Wrecked then
		for _, piece in vehicle.Pieces do
			if popped >= count then
				break
			elseif piece.Kind == "Tyre" and not piece.Gone then
				Parts.Pop(context, vehicle, piece)
				popped += 1
			end
		end
	end
	return popped
end

function VehicleService.Blast(
	_self: any,
	model: Model,
	center: Vector3,
	radius: number,
	amount: number,
	speed: number,
	by: Player?
)
	local vehicle = context.ByModel[model]
	if not vehicle then
		return
	end
	Parts.Blast(context, vehicle, center, radius, speed)
	if not vehicle.Wrecked and amount > 0 then
		VehicleService.Struck:Fire(model, by, amount)
		Wreck.Damage(context, vehicle, amount, by, Body.Blast)
	end
end

function VehicleService.Dent(_self: any, model: Model, from: Vector3, speed: number): boolean
	local vehicle = context.ByModel[model]
	return vehicle ~= nil and speed > 0 and Dents.Strike(context, vehicle, from, speed)
end

function VehicleService.Strike(
	_self: any,
	model: Model,
	kind: string,
	direction: Vector3,
	impact: number,
	by: Player?
): boolean
	local row = Vehicles.Rows[kind]
	return row ~= nil and Impacts.Strike(context, model, direction, impact, row.Ram, by)
end

function VehicleService.Showpiece(_self: any, kind: string): Model?
	local row, kit = Vehicles.Rows[kind], context.Kits[kind]
	if not row or not kit or not started then
		return nil
	end
	local origin = CFrame.new(0, 20000, 0)
	local made = Build.Create(row, origin, Color3.new(1, 1, 1), 0, kit, context.Folder, workspace.Gravity)
	Build.Freeze(made, true)
	local display = Instance.new("Model")
	display.Name = kind
	for _, item in made.Model:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 1 then
			local copy = item:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("SurfaceAppearance") and not child:IsA("DataModelMesh") then
					child:Destroy()
				end
			end
			copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
			copy:SetAttribute("Paint", table.find(made.Painted, item) ~= nil)
			copy.Parent = display
		end
	end
	display.WorldPivot = origin
	made.Model:Destroy()
	return display
end

return VehicleService
