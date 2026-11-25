--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local GyroCage = {}

local spinSeconds = 5
local colors = Shape.Colors
local metal = Enum.Material.Metal

type Ring = {
	Primary: BasePart,
	Parts: { BasePart },
	Rest: { CFrame },
	Collide: { boolean },
	Axis: Vector3,
	Hinge: HingeConstraint?,
	Speed: number,
}

local function frame(position: Vector3, axis: Vector3): CFrame
	local x = axis.Unit
	local up = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local z = x:Cross(up).Unit
	return CFrame.fromMatrix(position, x, z:Cross(x), z)
end

local function hoop(model: Model, name: string, radius: number, center: Vector3)
	local length = radius * 2
	local thick = 0.8
	Shape.Part(
		model,
		name,
		Vector3.new(length, thick, thick),
		CFrame.new(center + Vector3.new(0, radius, 0)),
		colors.Yellow,
		metal
	)
	Shape.Part(
		model,
		name,
		Vector3.new(length, thick, thick),
		CFrame.new(center - Vector3.new(0, radius, 0)),
		colors.Yellow,
		metal
	)
	Shape.Part(
		model,
		name,
		Vector3.new(thick, length, thick),
		CFrame.new(center + Vector3.new(radius, 0, 0)),
		colors.Yellow,
		metal
	)
	Shape.Part(
		model,
		name,
		Vector3.new(thick, length, thick),
		CFrame.new(center - Vector3.new(radius, 0, 0)),
		colors.Yellow,
		metal
	)
end

local function standIn(model: Model)
	local center = Vector3.new(0, 14, 0)
	Shape.Part(model, "Stand", Vector3.new(26, 1, 12), CFrame.new(0, 0.5, 0), colors.Dark, metal)
	for _, x in { -12.2, 12.2 } do
		Shape.Part(model, "Stand", Vector3.new(1.6, 27, 1.6), CFrame.new(x, 13.5, 0), colors.Steel, metal)
	end
	hoop(model, "Outer", 10.6, center)
	hoop(model, "Middle", 8.6, center)
	hoop(model, "Inner", 6.6, center)
	Shape.Part(
		model,
		"Harness",
		Vector3.new(3, 5, 0.8),
		CFrame.new(center + Vector3.new(0, 0, 0.9)),
		colors.Red,
		Enum.Material.Fabric
	)
	Shape.Part(
		model,
		"Harness",
		Vector3.new(3, 0.6, 2.4),
		CFrame.new(center + Vector3.new(0, -2.6, 0)),
		colors.Red,
		Enum.Material.Fabric
	)
	local axes: { [string]: Vector3 } =
		{ Outer = Vector3.xAxis, Middle = Vector3.zAxis, Inner = Vector3.yAxis }
	for name, axis in axes do
		for _, part in model:GetChildren() do
			if part.Name == name and part:IsA("BasePart") then
				Shape.Moving(part, "Spin", axis, 0, Shape.Root(model).CFrame * CFrame.new(center))
			end
		end
	end
	Shape.Marker(model, "Center", CFrame.new(center))
	Shape.Marker(model, "Seat", CFrame.new(center))
	Shape.Marker(model, "Control", CFrame.new(0, 0, -9))
end

local function collect(model: Model, names: { string }, axis: Vector3): Ring?
	local wanted: { [string]: boolean } = {}
	for _, name in names do
		wanted[name] = true
	end
	local primary: BasePart? = nil
	local list: { BasePart } = {}
	for _, child in model:GetChildren() do
		local owner = child:GetAttribute("Owner")
		if child:IsA("BasePart") and (wanted[child.Name] or (type(owner) == "string" and wanted[owner])) then
			table.insert(list, child)
			if not primary and child.Name == names[1] then
				primary = child
			end
		end
	end
	if not primary then
		return nil
	end
	local rest, collide = {}, {}
	for index, part in list do
		rest[index] = part.CFrame
		collide[index] = part.CanCollide
		if part ~= primary and not part:FindFirstChildOfClass("WeldConstraint") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = primary
			weld.Part1 = part
			weld.Parent = part
		end
	end
	local attribute = primary:GetAttribute("Axis")
	local direction = if typeof(attribute) == "Vector3" then attribute else axis
	return {
		Primary = primary,
		Parts = list,
		Rest = rest,
		Collide = collide,
		Axis = Shape.Root(model).CFrame:VectorToWorldSpace(direction),
		Hinge = nil,
		Speed = 0,
	}
end

local function hinge(ring: Ring, base: BasePart, center: Vector3): HingeConstraint
	local existing = ring.Hinge
	if existing then
		existing.Enabled = true
		return existing
	end
	local world = frame(center, ring.Axis)
	local a0 = Instance.new("Attachment")
	a0.Name = "GyroA0"
	a0.Parent = base
	a0.WorldCFrame = world
	local a1 = Instance.new("Attachment")
	a1.Name = "GyroA1"
	a1.Parent = ring.Primary
	a1.WorldCFrame = world
	local made = Instance.new("HingeConstraint")
	made.Name = "GyroHinge"
	made.Attachment0 = a0
	made.Attachment1 = a1
	made.MotorMaxTorque = 1e9
	made.ServoMaxTorque = 1e9
	made.MotorMaxAcceleration = 3
	made.Parent = ring.Primary
	ring.Hinge = made
	return made
end

function GyroCage.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "GyroCage", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local center = Shape.At(model, "Center").Position
	local rings: { Ring } = {}
	local function add(names: { string }, axis: Vector3, speed: number)
		local ring = collect(model, names, axis)
		if ring then
			ring.Speed = speed
			table.insert(rings, ring)
		end
	end
	add({ "Outer" }, Vector3.xAxis, 2.2)
	add({ "Middle" }, Vector3.zAxis, 3.4)
	add({ "Inner", "Harness" }, Vector3.yAxis, 4.6)
	local harness = Shape.Find(model, "Harness") or (rings[#rings] and rings[#rings].Primary) or root
	local token = 0
	local phase: string = "Ready"
	local operator: Player? = nil
	local strapped: Model? = nil
	local release: (() -> ())? = nil
	local job: Types.Job? = nil
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function bases(index: number): BasePart
		return if index == 1 then root else rings[index - 1].Primary
	end

	local function free()
		for _, ring in rings do
			for _, part in ring.Parts do
				part.CanCollide = false
				part.Anchored = false
			end
		end
		for index, ring in rings do
			hinge(ring, bases(index), center)
			pcall(ring.Primary.SetNetworkOwner, ring.Primary, nil)
		end
	end

	local function park()
		for _, ring in rings do
			if ring.Hinge then
				ring.Hinge.Enabled = false
			end
			for index, part in ring.Parts do
				part.Anchored = true
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
				part.CFrame = ring.Rest[index]
				part.CanCollide = ring.Collide[index]
			end
		end
	end

	local function drive(kind: Enum.ActuatorType, scale: number)
		for _, ring in rings do
			local constraint = ring.Hinge
			if constraint then
				constraint.ActuatorType = kind
				constraint.AngularVelocity = ring.Speed * scale
				constraint.AngularSpeed = 2.5
				constraint.AngularResponsiveness = 40
				constraint.TargetAngle = 0
			end
		end
	end

	local function unstrap(): Model?
		local dummy = strapped
		strapped = nil
		if release then
			release()
			release = nil
		end
		return dummy
	end

	local function stop()
		Jobs.Stop(job)
		job = nil
		Sfx.Loop(context, root, "World", "SpinLoop", false)
	end

	local function fling(current: number)
		if current ~= token then
			return
		end
		local dummy = unstrap()
		Crowd.Fx(context, Wire.Spark, center, Vector3.yAxis, 10)
		Crowd.Shake(context, center, 0.35)
		if dummy and dummy.Parent then
			local angle = context.Random:NextNumber(-math.pi / 3, math.pi / 3)
			local direction = (place.Rotation * CFrame.Angles(0, angle, 0)).LookVector
			Crowd.Launch(context, dummy, direction * 60 + Vector3.yAxis * 25, operator, "GyroCage", true)
			task.delay(0.6, function()
				if dummy.Parent then
					Crowd.Caption(dummy, "Spun out of the gyro cage!")
					Crowd.Say(context, dummy, "Dizzy")
				end
			end)
		end
		drive(Enum.ActuatorType.Motor, 0)
		task.delay(1.6, function()
			if current ~= token then
				return
			end
			drive(Enum.ActuatorType.Servo, 1)
			Sfx.Play(context, root, "World", "Creak")
			task.delay(2.2, function()
				if current == token then
					stop()
					park()
					phase = "Ready"
					control.Enable(true)
				end
			end)
		end)
	end

	local function spin(current: number)
		phase = "Spinning"
		Sfx.Play(context, root, "World", "Creak")
		Crowd.Fx(context, Wire.Spark, center, Vector3.yAxis, 8)
		Crowd.Seen(context, center, "Toy", 70)
		Crowd.Caption(model, "Gyro engaged!")
		task.delay(0.8, function()
			if current ~= token then
				return
			end
			free()
			drive(Enum.ActuatorType.Motor, 1)
			Sfx.Loop(context, root, "World", "SpinLoop", true)
			job = Jobs.Every(context, "GyroCage", 0.5, function()
				if current ~= token then
					return false
				end
				local ring = rings[context.Random:NextInteger(1, #rings)]
				if ring then
					Crowd.Fx(context, Wire.Spark, ring.Primary.Position, context.Random:NextUnitVector(), 3)
				end
				if strapped then
					Crowd.Say(context, strapped, "Flying")
				end
				return true
			end)
			task.delay(spinSeconds, function()
				fling(current)
			end)
		end)
	end

	local function strap(dummy: Model)
		if strapped or (phase ~= "Ready" and phase ~= "Fetching") then
			return
		end
		local seat = Shape.At(model, "Seat")
		release = Crowd.Strap(context, dummy, harness, harness.CFrame:ToObjectSpace(seat), true)
		strapped = dummy
		Crowd.Caption(dummy, "Strapped into the gyro")
		Crowd.Say(context, dummy, "Scared")
		token += 1
		spin(token)
	end

	local function start(player: Player)
		if phase ~= "Ready" then
			return
		end
		operator = player
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "GyroCage")
		end
		local models = Crowd.Query(context, CFrame.new(center), Vector3.new(16, 22, 12))
		for _, dummy in models do
			if context.Busy[dummy] == nil then
				strap(dummy)
				return
			end
		end
		phase = "Fetching"
		local current = token
		Crowd.Fetch(context, {
			At = Shape.At(model, "Seat"),
			Walk = (place * CFrame.new(0, 0, -9)).Position,
			Near = 7,
			Owner = model,
			Board = strap,
			Fail = function()
				if current == token and (phase :: string) == "Fetching" then
					phase = "Ready"
					control.Enable(true)
				end
			end,
		})
	end

	control = Controls.Add(context, "Button", Shape.At(model, "Control"), "Spin", "Gyro cage", 0.3, start)

	local function reset()
		token += 1
		unstrap()
		stop()
		park()
		phase = "Ready"
		control.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return GyroCage
