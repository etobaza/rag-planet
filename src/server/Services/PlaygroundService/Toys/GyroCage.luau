--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local GyroCage = {}

local spinSeconds = 5
local motorAcceleration = math.deg(3)
local coastSeconds = 1.6
local homeSpeed = math.deg(2.5)
local colors = Shape.Colors
local metal = Enum.Material.Metal

type Ring = {
	Primary: BasePart,
	Parts: { BasePart },
	Collide: { boolean },
	Axis: Vector3,
	Rig: GlideRig.Rig?,
	Speed: number,
}

local function wrap(angle: number): number
	return (angle + 180) % 360 - 180
end

local spread: { [string]: Vector3 } = {
	LeftHand = Vector3.new(-2.5, 1.9, 0),
	RightHand = Vector3.new(2.5, 1.9, 0),
	LeftFoot = Vector3.new(-1.4, -4, 0),
	RightFoot = Vector3.new(1.4, -4, 0),
}

local function spinTrack(speed: number): { Glide.Segment }
	local rate = math.deg(speed)
	local ramp = rate / motorAcceleration
	local spun = rate * ramp / 2
	local cruiseTo = spun + rate * (spinSeconds - ramp)
	local stopped = cruiseTo + rate * ramp / 2
	local home = wrap(stopped)
	return {
		Glide.Fall(ramp, 0, spun, 0),
		Glide.Ease("Linear", spinSeconds - ramp, spun, cruiseTo),
		Glide.Fall(ramp, cruiseTo, stopped, rate),
		Glide.Hold(coastSeconds - ramp, home),
		Glide.Ease("Linear", math.abs(home) / homeSpeed, home, 0),
	}
end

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
	local collide = {}
	for index, part in list do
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
		Collide = collide,
		Axis = Shape.Root(model).CFrame:VectorToWorldSpace(direction),
		Rig = nil,
		Speed = 0,
	}
end

local function mount(ring: Ring, base: BasePart, center: Vector3): GlideRig.Rig
	local world = frame(center, ring.Axis)
	local joint = Instance.new("Weld")
	joint.Name = "GyroJoint"
	joint.C0 = base.CFrame:ToObjectSpace(world)
	joint.C1 = ring.Primary.CFrame:ToObjectSpace(world)
	joint.Part0, joint.Part1 = base, ring.Primary
	joint.Parent = ring.Primary
	return GlideRig.Joint(joint, Vector3.xAxis, true)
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

	for index, ring in rings do
		ring.Rig = mount(ring, if index == 1 then root else rings[index - 1].Primary, center)
	end
	for _, ring in rings do
		for _, part in ring.Parts do
			part.Anchored = false
		end
	end

	local function free()
		for _, ring in rings do
			for _, part in ring.Parts do
				part.CanCollide = false
			end
			if ring.Rig then
				GlideRig.Play(ring.Rig, spinTrack(ring.Speed))
			end
		end
		Crowd.Lease(context, strapped, operator)
	end

	local function freeze()
		for _, ring in rings do
			if ring.Rig then
				GlideRig.Apply(ring.Rig, GlideRig.Value(ring.Rig))
			end
		end
	end

	local function park()
		for _, ring in rings do
			if ring.Rig then
				GlideRig.Snap(ring.Rig, 0)
			end
			for index, part in ring.Parts do
				part.CanCollide = ring.Collide[index]
			end
		end
	end

	local function unstrap(): Model?
		local dummy = strapped
		strapped = nil
		Crowd.Lease(context, dummy, nil)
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

	local function settle(current: number, untilTime: number)
		if current ~= token then
			return
		end
		local aligned = true
		for _, ring in rings do
			if ring.Rig and math.abs(wrap(GlideRig.Value(ring.Rig))) > 1.5 then
				aligned = false
				break
			end
		end
		if not aligned and os.clock() < untilTime then
			task.delay(0.12, settle, current, untilTime)
			return
		end
		park()
		phase = "Ready"
		control.Enable(true)
	end

	local function fling(current: number)
		if current ~= token then
			return
		end
		local stillStrapped = strapped ~= nil and context.Busy[strapped] == "Strapped"
		freeze()
		local dummy = unstrap()
		Crowd.Fx(context, Wire.Spark, center, Vector3.yAxis, 10)
		Crowd.Shake(context, center, 0.35)
		if stillStrapped and dummy and dummy.Parent then
			local angle = context.Random:NextNumber(-math.pi / 3, math.pi / 3)
			local direction = (place.Rotation * CFrame.Angles(0, angle, 0)).LookVector
			Crowd.Launch(context, dummy, direction * 60 + Vector3.yAxis * 25, operator, "GyroCage", true)
			task.delay(0.6, function()
				if current == token and dummy.Parent then
					Crowd.Caption(dummy, "Spun out of the gyro cage!")
					Crowd.Say(context, dummy, "Dizzy")
				end
			end)
		end
		task.delay(coastSeconds, function()
			if current ~= token then
				return
			end
			stop()
			Sfx.Play(context, root, "World", "Creak")
			task.delay(0.45, settle, current, os.clock() + 3.5)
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
		if strapped or phase ~= "Fetching" or not dummy.Parent or dummy:GetAttribute("Mode") == "Held" then
			return
		end
		local seat = Shape.At(model, "Seat")
		local unbuckle = Crowd.Strap(context, dummy, harness, harness.CFrame:ToObjectSpace(seat), true)
		local holds: { [string]: Vector3 } = {}
		for name, offset in spread do
			holds[name] = harness.CFrame:PointToObjectSpace(seat:PointToWorldSpace(offset))
		end
		local uncuff = Crowd.Cuff(dummy, harness, holds)
		release = function()
			uncuff()
			unbuckle()
		end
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
		phase = "Fetching"
		token += 1
		local current = token
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "GyroCage")
		end
		local models = Crowd.Query(context, CFrame.new(center), Vector3.new(16, 22, 12))
		for _, dummy in models do
			if context.Busy[dummy] == nil then
				strap(dummy)
				if (phase :: string) ~= "Fetching" then
					return
				end
			end
		end
		Crowd.Fetch(context, {
			At = Shape.At(model, "Seat"),
			Walk = (place * CFrame.new(0, 0, -9)).Position,
			Near = 7,
			Owner = model,
			Board = function(dummy)
				if current == token and (phase :: string) == "Fetching" then
					strap(dummy)
					if (phase :: string) == "Fetching" then
						phase = "Ready"
						control.Enable(true)
					end
				end
			end,
			Fail = function()
				if current == token and (phase :: string) == "Fetching" then
					phase = "Ready"
					control.Enable(true)
				end
			end,
		})
	end

	control = Controls.Add(context, "Button", Shape.At(model, "Control"), "Spin", "Tumble ring", 0.3, start)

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
