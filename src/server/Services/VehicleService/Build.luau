--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Crumple = require(ReplicatedStorage.Config.Crumple)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Drive = require(ReplicatedStorage.Sandbox.Drive)
local Rubble = require(script.Parent.Parent.Parent.Utils.Rubble)
local Types = require(script.Parent.Types)

type Vehicle = Types.Vehicle
type Kit = Types.Kit

local Build = {}

Build.BodyGroup = "VehicleBody"
Build.WheelGroup = "VehicleWheel"
Build.RootPriority = 10

local glassColor = Color3.fromRGB(196, 222, 238)
local glowColor = Color3.fromRGB(255, 238, 196)
local tyreColor = Color3.fromRGB(38, 40, 44)
local steeringAxis = Vector3.new(0, -0.45, -1)
local joints = {
	Turret = true,
	Barrel = true,
	Fork = true,
	ForkTrim = true,
	Steering = true,
	Crank = true,
	PedalL = true,
	PedalR = true,
}
local templates = { Wheel = true, Roller = true, Caster = true, CasterFork = true }
local unpainted = {
	Steering = true,
	ForkTrim = true,
	Trim = true,
	Cabin = true,
	Canvas = true,
	TrackL = true,
	TrackR = true,
	Crank = true,
	PedalL = true,
	PedalR = true,
}
local shadowless = { Wheel = true, Caster = true, Fork = true, Barrel = true, Steering = true }
local hittable = { Trim = true, Cabin = true, Canvas = true, TrackL = true, TrackR = true }
local tuning = Vehicles.Parts
local barColors = { LightRed = Color3.fromRGB(96, 26, 24), LightBlue = Color3.fromRGB(28, 46, 100) }

local function doorWindow(name: string): string?
	return string.match(name, "^(Door%a+)Glass$") or string.match(name, "^(Door%a+)Frame$")
end

local function isGlass(name: string): boolean
	return string.find(name, "Glass", 1, true) ~= nil
end

local function lampKind(name: string): string?
	if name == "Glow" or string.match(name, "^Lamp%u") then
		return "Head"
	elseif string.match(name, "^Tail%u") then
		return "Tail"
	elseif name == "LightRed" or name == "LightBlue" then
		return "Bar"
	end
	return nil
end

local function vector(values: { number }): Vector3
	return Vector3.new(values[1], values[2], values[3])
end

local function part(name: string, shape: Enum.PartType, size: Vector3, cframe: CFrame, parent: Instance): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Shape = shape
	made.Size = size
	made.CFrame = cframe
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.CanTouch = false
	made.Parent = parent
	return made
end

local function attach(holder: BasePart, name: string, world: CFrame): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.CFrame = holder.CFrame:ToObjectSpace(world)
	made.Parent = holder
	return made
end

local function weld(part0: BasePart, part1: BasePart, name: string?): WeldConstraint
	local made = Instance.new("WeldConstraint")
	made.Name = name or "Weld"
	made.Part0 = part0
	made.Part1 = part1
	made.Parent = part1
	return made
end

local function visual(item: BasePart, painted: boolean, paint: Color3, name: string)
	item.Anchored = false
	item.CanCollide = false
	item.CanTouch = false
	item.Massless = true
	local glass = isGlass(name)
	local lamp = lampKind(name)
	item.CanQuery = painted or glass or lamp ~= nil or hittable[name] == true
	item.CastShadow = not glass and not lamp and not shadowless[name] and not templates[name]
	if glass then
		item.Material = Enum.Material.SmoothPlastic
		item.Transparency = 0.5
		item.Color = glassColor
	elseif lamp == "Head" then
		item.Material = Enum.Material.Neon
		item.Color = glowColor
	elseif lamp == "Tail" then
		item.Material = Enum.Material.Neon
		item.Color = Color3.new(1, 1, 1)
	elseif lamp == "Bar" then
		item.Material = Enum.Material.SmoothPlastic
		item.Color = barColors[name]
	else
		item.Material = Enum.Material.SmoothPlastic
		item.Color = if painted then paint else Color3.new(1, 1, 1)
	end
end

function Build.Kits(library: Instance): { [string]: Kit }
	local found: { [string]: { [string]: BasePart } } = {}
	for _, item in library:GetDescendants() do
		if item:IsA("BasePart") then
			local kind, name = string.match(item.Name, "^(%a+)_(%a+)$")
			if kind and name and Vehicles.Rows[kind] then
				found[kind] = found[kind] or {}
				found[kind][name] = item
			end
		end
	end
	local kits: { [string]: Kit } = {}
	for kind, parts in found do
		local row = Vehicles.Rows[kind]
		local hold = row.Anchor
		local first = row.Wheels[1]
		local anchor = if hold then parts.Body else parts.Wheel
		local center = if hold
			then CFrame.new(hold[1], hold[2], hold[3])
			elseif first then CFrame.new(first[1], row.Radius, first[2])
			else nil
		if not anchor or not center then
			warn(`[VehicleService] {kind} meshes have no {kind}_Wheel or {kind}_Body anchor`)
			continue
		end
		local kit: Kit = {}
		for name, item in parts do
			kit[name] = { Template = item, Offset = center * anchor.CFrame:ToObjectSpace(item.CFrame) }
		end
		kits[kind] = kit
	end
	return kits
end

local function placeholder(vehicle: Vehicle, origin: CFrame)
	local row = vehicle.Row
	local turret, barrel = row.Turret, row.Barrel
	if not turret or not barrel then
		return
	end
	local model = vehicle.Model
	local top = part(
		"Turret",
		Enum.PartType.Block,
		Vector3.new(6.4, 2.2, 7.2),
		origin * CFrame.new(vector(turret) + Vector3.new(0, 1.1, 0)),
		model
	)
	local gun = part(
		"Barrel",
		Enum.PartType.Cylinder,
		Vector3.new(barrel[4], 0.7, 0.7),
		origin
			* CFrame.new(barrel[1], barrel[2], barrel[3] - barrel[4] / 2)
			* CFrame.Angles(0, math.pi / 2, 0),
		model
	)
	for _, item in { top, gun } do
		visual(item, true, vehicle.Paint, item.Name)
		table.insert(vehicle.Painted, item)
	end
	vehicle.Turret = Build.Joint(vehicle.Chassis, top, origin * CFrame.new(vector(turret)), "TurretJoint")
	vehicle.Barrel =
		Build.Joint(top, gun, origin * CFrame.new(barrel[1], barrel[2], barrel[3]), "BarrelJoint")
end

function Build.Joint(part0: BasePart, part1: BasePart, pivot: CFrame, name: string): Motor6D
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = part0.CFrame:ToObjectSpace(pivot)
	joint.C1 = part1.CFrame:ToObjectSpace(pivot)
	joint.Parent = part1
	return joint
end

local function wheelVisual(
	template: BasePart,
	offset: CFrame,
	wheel: BasePart,
	rest: CFrame,
	flip: boolean
): BasePart
	local copy = template:Clone()
	local relative = rest.Rotation:Inverse() * offset.Rotation
	copy.CFrame = wheel.CFrame * (if flip then CFrame.Angles(0, math.pi, 0) else CFrame.identity) * relative
	visual(copy, false, Color3.new(1, 1, 1), "Wheel")
	copy.CanQuery = true
	copy.Name = "WheelMesh"
	weld(wheel, copy)
	copy.Parent = wheel.Parent
	return copy
end

local function copyVisual(model: Model, template: BasePart, name: string, frame: CFrame): BasePart
	local copy = template:Clone()
	copy.Name = name
	copy.CFrame = frame
	visual(copy, false, Color3.new(1, 1, 1), name)
	copy.Parent = model
	return copy
end

local function putCasters(vehicle: Vehicle, kit: Kit, origin: CFrame)
	local wheel, fork = kit.Caster, kit.CasterFork
	local first, swivel = vehicle.Row.Casters[1], vehicle.Row.CasterSwivel
	if not wheel or not fork or not first or not swivel then
		return
	end
	for index, spec in vehicle.Row.Casters do
		local frame = origin * CFrame.new(spec[1] - first[1], 0, spec[2] - first[2])
		local forkMesh = copyVisual(vehicle.Model, fork.Template, "CasterFork", frame * fork.Offset)
		local wheelMesh = copyVisual(vehicle.Model, wheel.Template, "Caster", frame * wheel.Offset)
		Build.Joint(vehicle.Chassis, forkMesh, frame * CFrame.new(vector(swivel)), "CasterSwivel" .. index)
		local pivot = origin * CFrame.new(spec[1], spec[3], spec[2])
		Build.Joint(forkMesh, wheelMesh, pivot, "CasterRoll" .. index)
	end
end

local function putRollers(vehicle: Vehicle, kit: Kit, origin: CFrame)
	local entry, spec = kit.Roller, vehicle.Row.Rollers
	if not entry or not spec then
		return
	end
	local spacing, count = spec[4], spec[5]
	local base = Vector3.new(-spec[1], spec[2], spec[3])
	for _, side in { -1, 1 } do
		local turn = if side > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		for index = 1, count do
			local center = Vector3.new(side * spec[1], spec[2], spec[3] + (index - 1) * spacing)
			local pivot = origin * CFrame.new(center)
			local frame = pivot * turn * CFrame.new(-base) * entry.Offset
			local mesh = copyVisual(vehicle.Model, entry.Template, "Roller", frame)
			local joint = Build.Joint(vehicle.Chassis, mesh, pivot, "RollerJoint")
			joint:SetAttribute("Side", side)
		end
	end
end

local function putGrips(vehicle: Vehicle, placed: { [string]: BasePart }, origin: CFrame)
	local wheel = placed.Steering
	if wheel then
		local spread = wheel.Size.X * 0.44
		attach(wheel, "LeftGrip", wheel.CFrame * CFrame.new(-spread, 0, 0))
		attach(wheel, "RightGrip", wheel.CFrame * CFrame.new(spread, 0, 0))
	elseif vehicle.Row.HandGrips then
		local grips = vehicle.Row.HandGrips
		local holder = placed.ForkTrim or placed.Hull or vehicle.Chassis
		attach(holder, "LeftGrip", origin * CFrame.new(vector(grips[1])))
		attach(holder, "RightGrip", origin * CFrame.new(vector(grips[2])))
	end
end

local function putCrank(vehicle: Vehicle, placed: { [string]: BasePart }, origin: CFrame)
	local crank, pivot = placed.Crank, vehicle.Row.Crank
	if not crank or not pivot then
		return
	end
	Build.Joint(vehicle.Chassis, crank, origin * CFrame.new(vector(pivot)), "CrankJoint")
	for index, name in { "PedalL", "PedalR" } do
		local pedal = placed[name]
		if pedal then
			local center = CFrame.new(origin:PointToObjectSpace(pedal.Position))
			Build.Joint(crank, pedal, origin * center, name .. "Joint")
			local side = if index == 1 then "Left" else "Right"
			attach(
				pedal,
				"Seat1" .. side .. "Foot",
				origin * center * CFrame.new((2 * index - 3) * 0.22, 0.22, 0)
			)
		end
	end
end

local function putFeet(vehicle: Vehicle, origin: CFrame)
	local foot = vehicle.Row.FootOffset
	if not foot then
		return
	end
	for index, spec in vehicle.Row.Seats do
		local seatFrame = origin * CFrame.new(vector(spec))
		attach(
			vehicle.Chassis,
			"Seat" .. index .. "LeftFoot",
			seatFrame * CFrame.new(-foot[1], foot[2], foot[3])
		)
		attach(
			vehicle.Chassis,
			"Seat" .. index .. "RightFoot",
			seatFrame * CFrame.new(foot[1], foot[2], foot[3])
		)
	end
end

local function piece(
	vehicle: Vehicle,
	item: BasePart,
	kind: "Panel" | "Pane" | "Lamp" | "Tyre",
	hp: number
): Types.Piece
	local made: Types.Piece = {
		Part = item,
		Kind = kind,
		Index = #vehicle.Pieces + 1,
		Hp = hp,
		Full = hp,
		Gone = false,
		Looks = {},
	}
	table.insert(vehicle.Pieces, made)
	vehicle.ByPart[item] = made
	if kind == "Panel" then
		table.insert(vehicle.Panels, made)
	end
	if kind ~= "Tyre" then
		Rubble.Mark(item, made.Index)
	end
	return made
end

function Build.Dress(vehicle: Vehicle, kit: Kit)
	if vehicle.Dressed then
		return
	end
	vehicle.Dressed = true
	local row = vehicle.Row
	local model = vehicle.Model
	local chassis = vehicle.Chassis
	local origin = chassis.CFrame * CFrame.new(0, -row.Chassis[4], 0)
	for _, name in { "Turret", "Barrel" } do
		local existing = model:FindFirstChild(name)
		if existing and existing:IsA("Part") then
			local index = table.find(vehicle.Painted, existing)
			if index then
				table.remove(vehicle.Painted, index)
			end
			existing:Destroy()
		end
	end
	vehicle.Turret, vehicle.Barrel = nil, nil
	for _, item in vehicle.Physical do
		item.Transparency = 1
	end
	local placed: { [string]: BasePart } = {}
	local windows: { [string]: string } = {}
	for name, entry in kit do
		if templates[name] then
			continue
		end
		local copy = entry.Template:Clone()
		copy.Name = name
		copy.CFrame = origin * entry.Offset
		local panelName = doorWindow(name)
		local glass, lamp = isGlass(name), lampKind(name) ~= nil
		local painted = not unpainted[name] and not glass and not lamp and not panelName
		visual(copy, painted, vehicle.Paint, name)
		copy.Parent = model
		placed[name] = copy
		if painted then
			table.insert(vehicle.Painted, copy)
		end
		if panelName then
			windows[name] = panelName
			continue
		end
		if joints[name] then
			continue
		end
		local isPanel = table.find(row.Panels, name) ~= nil
		weld(chassis, copy, if isPanel then "PanelWeld" else nil)
		if isPanel then
			piece(vehicle, copy, "Panel", tuning.Panel)
		elseif glass then
			piece(vehicle, copy, "Pane", 1)
		elseif lamp then
			piece(vehicle, copy, "Lamp", 1)
		end
	end
	for window, panelName in windows do
		local section, panel = placed[window], placed[panelName]
		if not panel then
			section:Destroy()
			placed[window] = nil
			continue
		end
		local joint = Instance.new("Weld")
		joint.Name = "WindowWeld"
		joint.Part0 = panel
		joint.Part1 = section
		joint.C0 = panel.CFrame:ToObjectSpace(section.CFrame)
		joint.Parent = section
		if isGlass(window) then
			piece(vehicle, section, "Pane", 1).Host = vehicle.ByPart[panel]
		else
			section.Parent = panel
		end
	end
	local turret, barrel, fork = row.Turret, row.Barrel, row.Fork
	if placed.Turret and turret then
		vehicle.Turret =
			Build.Joint(chassis, placed.Turret, origin * CFrame.new(vector(turret)), "TurretJoint")
		if placed.Barrel and barrel then
			vehicle.Barrel = Build.Joint(
				placed.Turret,
				placed.Barrel,
				origin * CFrame.new(barrel[1], barrel[2], barrel[3]),
				"BarrelJoint"
			)
		end
	end
	if placed.Fork and fork then
		local pivot = vector(fork)
		local front = Vector3.new(row.Wheels[1][1], row.Radius, row.Wheels[1][2])
		Build.Joint(
			chassis,
			placed.Fork,
			origin * CFrame.fromMatrix(pivot, Vector3.xAxis, (pivot - front).Unit),
			"ForkJoint"
		)
		if placed.ForkTrim then
			weld(placed.Fork, placed.ForkTrim)
		end
	end
	local steering = placed.Steering
	if steering then
		local pivot = CFrame.lookAlong(steering.Position, origin:VectorToWorldSpace(steeringAxis))
		Build.Joint(chassis, steering, pivot, "SteeringJoint")
	end
	local wheelEntry = kit.Wheel
	if wheelEntry then
		local first = row.Wheels[1]
		local firstRest =
			CFrame.fromMatrix(Vector3.new(first[1], row.Radius, first[2]), Vector3.xAxis, Vector3.yAxis)
		for index, spec in row.Wheels do
			local wheel = model:FindFirstChild("Wheel" .. index)
			if wheel and wheel:IsA("BasePart") then
				local mesh =
					wheelVisual(wheelEntry.Template, wheelEntry.Offset, wheel, firstRest, spec[1] > 0)
				local tyre = piece(vehicle, mesh, "Tyre", tuning.Tyre)
				tyre.Wheel, tyre.Size, tyre.Grip = wheel, mesh.Size, wheel.CustomPhysicalProperties
			end
		end
	end
	putGrips(vehicle, placed, origin)
	putFeet(vehicle, origin)
	putCrank(vehicle, placed, origin)
	putCasters(vehicle, kit, origin)
	putRollers(vehicle, kit, origin)
	model:SetAttribute("Dressed", true)
end

local function prompt(
	holder: Attachment,
	name: string,
	action: string,
	row: Vehicles.Row,
	reach: number
): ProximityPrompt
	local made = Instance.new("ProximityPrompt")
	made.Name = name
	made.ActionText = action
	made.ObjectText = row.Label
	made.HoldDuration = 0
	made.MaxActivationDistance = reach
	made.RequiresLineOfSight = false
	if name == "Ride" then
		made.KeyboardKeyCode = Enum.KeyCode.Q
		made.GamepadKeyCode = Enum.KeyCode.DPadUp
		made.UIOffset = Vector2.new(0, 72)
	end
	made.Parent = holder
	return made
end

local function seat(vehicle: Vehicle, index: number, spec: { number }, origin: CFrame)
	local cframe = origin * CFrame.new(spec[1], spec[2] - 0.1 + (vehicle.Row.SeatLift or 0), spec[3])
	local item: BasePart
	if index == 1 then
		local driver = Instance.new("VehicleSeat")
		driver.HeadsUpDisplay = false
		driver.MaxSpeed = 0
		driver.Torque = 0
		driver.TurnSpeed = 0
		vehicle.DriverSeat = driver
		item = driver
	else
		local passenger = Instance.new("Seat")
		table.insert(vehicle.Seats, passenger)
		item = passenger
	end
	item.Name = "Seat" .. index
	item.Size = Vector3.new(2, 0.2, 2)
	item.CFrame = cframe
	item.Transparency = 1
	item.CanCollide = false
	item.CanTouch = false
	item.CanQuery = false
	item.Massless = true
	item.Parent = vehicle.Model
	weld(vehicle.Chassis, item)
end

local function wheels(vehicle: Vehicle, origin: CFrame, gravity: number)
	local row = vehicle.Row
	local chassis = vehicle.Chassis
	local count = #row.Wheels
	local stiffness = if row.Sag > 0 then row.Mass * gravity / (count * row.Sag) else 0
	local damping = if stiffness > 0 then row.Feel.Damp * 2 * math.sqrt(stiffness * row.Mass / count) else 0
	local radius = row.Radius
	for index, spec in row.Wheels do
		local center = Vector3.new(spec[1], radius, spec[2])
		local wheel = part(
			"Wheel" .. index,
			Enum.PartType.Cylinder,
			Vector3.new(row.Width, radius * 2, radius * 2),
			origin * CFrame.fromMatrix(center, Vector3.xAxis, Vector3.yAxis),
			vehicle.Model
		)
		wheel.Color = tyreColor
		wheel.CanQuery = false
		wheel.CollisionGroup = Build.WheelGroup
		wheel.CustomPhysicalProperties = PhysicalProperties.new(row.WheelDensity, row.Grip, 0, 50, 50)
		table.insert(vehicle.Physical, wheel)
		local mountAxis = if index == 1 and row.Fork then (vector(row.Fork) - center).Unit else Vector3.yAxis
		local suspensionFrame = origin * CFrame.fromMatrix(center, mountAxis, Vector3.xAxis)
		local mount = attach(chassis, "Mount" .. index, suspensionFrame)
		mount:SetAttribute("Base", mount.CFrame)
		local hub = attach(wheel, "Hub", wheel.CFrame)
		local axle = Instance.new("CylindricalConstraint")
		axle.Name = "Axle"
		axle.Attachment0 = mount
		axle.Attachment1 = hub
		axle.InclinationAngle = 90
		axle.LimitsEnabled = true
		axle.LowerLimit = -row.Travel
		axle.UpperLimit = row.Travel
		axle.Restitution = 0
		axle.AngularActuatorType = Enum.ActuatorType.Motor
		axle.AngularVelocity = 0
		axle.MotorMaxTorque = row.Mass * row.Brake * radius
		axle:SetAttribute("Steer", spec[3])
		axle:SetAttribute("Drive", spec[4] == 1)
		axle:SetAttribute("Side", if spec[1] < 0 then -1 elseif spec[1] > 0 then 1 else 0)
		axle:SetAttribute("Radius", radius)
		axle.Parent = wheel
		if stiffness > 0 then
			local top = attach(chassis, "Top" .. index, origin * CFrame.new(center + Vector3.new(0, 2.5, 0)))
			local spring = Instance.new("SpringConstraint")
			spring.Name = "Spring"
			spring.Attachment0 = top
			spring.Attachment1 = hub
			spring.FreeLength = 2.5 + row.Sag
			spring.Stiffness = stiffness
			spring.Damping = damping
			spring.Visible = false
			spring.Parent = wheel
		end
	end
	for index, spec in row.Casters do
		local ball = part(
			"Caster" .. index,
			Enum.PartType.Ball,
			Vector3.one * spec[3] * 2,
			origin * CFrame.new(spec[1], spec[3], spec[2]),
			vehicle.Model
		)
		ball.Color = tyreColor
		ball.CanQuery = false
		ball.CollisionGroup = Build.BodyGroup
		ball.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
		weld(chassis, ball)
		table.insert(vehicle.Physical, ball)
	end
end

local function chassisPart(row: Vehicles.Row, origin: CFrame, paint: Color3, model: Model): Part
	local size = Vector3.new(row.Chassis[1], row.Chassis[2], row.Chassis[3])
	local wheelMass = 0
	for _ in row.Wheels do
		wheelMass += math.pi * row.Radius * row.Radius * row.Width * row.WheelDensity
	end
	local body = row.Mass - wheelMass
	local ballast = row.Ballast
	local share = if ballast then ballast[1] else 0
	local volume = size.X * size.Y * size.Z
	local density = math.clamp(body * (1 - share) / volume, 0.05, 100)
	local chassis =
		part("Chassis", Enum.PartType.Block, size, origin * CFrame.new(0, row.Chassis[4], 0), model)
	chassis.Color = paint
	chassis.CollisionGroup = Build.BodyGroup
	chassis.RootPriority = Build.RootPriority
	chassis.CustomPhysicalProperties = PhysicalProperties.new(density, 0.35, 0, 1, 1)
	if ballast then
		local weightSize = Vector3.new(size.X * 0.6, 0.6, size.Z * 0.6)
		local weight =
			part("Ballast", Enum.PartType.Block, weightSize, origin * CFrame.new(0, ballast[2], 0), model)
		weight.Transparency = 1
		weight.CanCollide = false
		weight.CanQuery = false
		weight.CastShadow = false
		local mass = body * share
		weight.CustomPhysicalProperties = PhysicalProperties.new(
			math.clamp(mass / (weightSize.X * weightSize.Y * weightSize.Z), 0.05, 100),
			0,
			0,
			1,
			1
		)
		weld(chassis, weight)
	end
	return chassis
end

local function guard(vehicle: Vehicle, origin: CFrame)
	local grips = vehicle.Row.HandGrips
	if not grips then
		return
	end
	local left, right = vector(grips[1]), vector(grips[2])
	local bar = part(
		"Guard",
		Enum.PartType.Block,
		Vector3.new((right - left).Magnitude + 0.3, 0.5, 0.5),
		origin * CFrame.new((left + right) / 2),
		vehicle.Model
	)
	bar.Transparency = 1
	bar.CanCollide = false
	bar.CanQuery = false
	bar.CastShadow = false
	bar.Massless = true
	bar.CollisionGroup = Build.BodyGroup
	weld(vehicle.Chassis, bar)
	table.insert(vehicle.Physical, bar)
	vehicle.Guard = bar
end

local function extras(vehicle: Vehicle, origin: CFrame)
	local row = vehicle.Row
	local chassis = vehicle.Chassis
	attach(chassis, "Engine", origin * CFrame.new(vector(row.Engine)))
	if row.Upright then
		local holder = attach(
			chassis,
			"UprightAxis",
			chassis.CFrame * CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis)
		)
		local align = Instance.new("AlignOrientation")
		align.Name = "Upright"
		align.Mode = Enum.OrientationAlignmentMode.OneAttachment
		align.AlignType = Enum.AlignType.PrimaryAxisParallel
		align.Attachment0 = holder
		align.PrimaryAxis = Vector3.yAxis
		align.MaxTorque = row.Mass * 900
		align.Responsiveness = 30
		align.Parent = chassis
		guard(vehicle, origin)
	end
	do
		local center = attach(chassis, "Center", chassis.CFrame)
		local turn = Instance.new("Torque")
		turn.Name = "Turn"
		turn.Attachment0 = center
		turn.RelativeTo = Enum.ActuatorRelativeTo.World
		turn.Torque = Vector3.zero
		turn.Parent = chassis
		if row.Tracked or row.Upright or row.Hull then
			local grip = Instance.new("VectorForce")
			grip.Name = "Grip"
			grip.Attachment0 = center
			grip.RelativeTo = Enum.ActuatorRelativeTo.World
			grip.ApplyAtCenterOfMass = true
			grip.Force = Vector3.zero
			grip.Parent = chassis
		end
	end
	local size = chassis.Size
	local reach = math.max(size.X, size.Z) / 2 + 6
	local holder = attach(chassis, "Prompt", chassis.CFrame * CFrame.new(0, size.Y / 2 + 1, 0))
	local action = if row.Name == "Wheelchair" then "Sit" elseif row.Upright then "Ride" else "Drive"
	table.insert(vehicle.Prompts, prompt(holder, "Drive", action, row, reach))
	if #row.Seats > 1 then
		table.insert(vehicle.Prompts, prompt(holder, "Ride", "Get in", row, reach))
	end
end

function Build.Create(
	row: Vehicles.Row,
	origin: CFrame,
	paint: Color3,
	id: number,
	kit: Kit?,
	parent: Instance,
	gravity: number
): Vehicle
	local model = Instance.new("Model")
	model.Name = row.Name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, Crumple.Tag)
	local chassis = chassisPart(row, origin, paint, model)
	model.PrimaryPart = chassis
	local physical: { BasePart } = { chassis }
	local weight = model:FindFirstChild("Ballast")
	if weight and weight:IsA("BasePart") then
		table.insert(physical, weight)
	end
	local vehicle: Vehicle = {
		Id = id,
		Row = row,
		Model = model,
		Chassis = chassis,
		Physical = physical,
		Rest = {},
		DriverSeat = nil :: any,
		Seats = {},
		Panels = {},
		Pieces = {},
		ByPart = {},
		Burning = nil,
		Painted = { chassis },
		Turret = nil,
		Barrel = nil,
		Prompts = {},
		Rig = nil :: any,
		Paint = paint,
		Health = row.Health,
		Stage = 0,
		Wrecked = false,
		WreckedAt = 0,
		Driver = nil,
		LastDriver = nil,
		Claimed = nil,
		ClaimedAt = 0,
		Home = origin,
		Pad = nil,
		Rider = nil,
		Chair = nil,
		Agent = false,
		Eased = 0,
		Npcs = {},
		Velocity = Vector3.zero,
		Spin = Vector3.zero,
		Twist = Vector3.zero,
		Dents = {},
		DentsDue = false,
		Position = origin.Position,
		Checked = origin.Position,
		Moving = false,
		Strikes = 0,
		EmptySince = os.clock(),
		Frozen = false,
		Woke = 0,
		Contacts = {},
		Fired = 0,
		Yaw = 0,
		Pitch = 0,
		Aimed = 0,
		Dressed = false,
	}
	wheels(vehicle, origin, gravity)
	for index, spec in row.Seats do
		seat(vehicle, index, spec, origin)
	end
	extras(vehicle, origin)
	if kit then
		Build.Dress(vehicle, kit)
	else
		placeholder(vehicle, origin)
	end
	for _, item in vehicle.Physical do
		vehicle.Rest[item] = origin:ToObjectSpace(item.CFrame)
	end
	model:SetAttribute("Kind", row.Name)
	model:SetAttribute("Health", row.Health)
	model:SetAttribute("Stage", 0)
	model:SetAttribute("Wrecked", false)
	model.Parent = parent
	local right = chassis.CFrame.RightVector
	for _, item in model:GetDescendants() do
		if item:IsA("CylindricalConstraint") then
			local axis = item.WorldRotationAxis
			item:SetAttribute("Spin", if axis.Magnitude > 0.5 and axis:Dot(right) < 0 then 1 else -1)
		end
	end
	local rig = Drive.Bind(model)
	assert(rig, `[VehicleService] {row.Name} has no wheels`)
	vehicle.Rig = rig
	return vehicle
end

function Build.Place(vehicle: Vehicle, origin: CFrame)
	for item, offset in vehicle.Rest do
		item.Anchored = true
		item.AssemblyLinearVelocity = Vector3.zero
		item.AssemblyAngularVelocity = Vector3.zero
		item.CFrame = origin * offset
	end
	vehicle.Position = origin.Position
	vehicle.Velocity = Vector3.zero
	if not vehicle.Frozen then
		for item in vehicle.Rest do
			item.Anchored = false
		end
	end
end

function Build.Freeze(vehicle: Vehicle, on: boolean)
	vehicle.Frozen = on
	vehicle.Velocity = Vector3.zero
	for item in vehicle.Rest do
		item.Anchored = on
		item.AssemblyLinearVelocity = Vector3.zero
		item.AssemblyAngularVelocity = Vector3.zero
	end
end

return Build
