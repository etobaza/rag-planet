--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Engine = require(script.Parent.Engine)
local RiderPose = require(script.Parent.RiderPose)
local RollingGear = require(script.Parent.RollingGear)
local TankTreads = require(script.Parent.TankTreads)

type Layer = { Sound: Sound, Gain: number }

type Mark = {
	Wheel: BasePart,
	Marker: BasePart,
	Trail: Trail,
	Radius: number,
	Down: boolean,
	Placed: boolean,
}

type Rim = { Axle: Instance, Wheel: BasePart, Sparks: ParticleEmitter? }

export type View = {
	Model: Model,
	Row: Vehicles.Row,
	Chassis: BasePart,
	Engine: Attachment?,
	Layers: { Layer }?,
	Mix: { Engine.Layer },
	Seat: VehicleSeat?,
	Running: number,
	Skid: Sound?,
	Marks: { Mark },
	Rims: { Rim },
	Rpm: number,
	Throttle: number,
	LastSpeed: number,
	Smoke: ParticleEmitter?,
	Fire: ParticleEmitter?,
	Turret: Motor6D?,
	Barrel: Motor6D?,
	Fork: Motor6D?,
	Steering: Motor6D?,
	Pose: RiderPose.State?,
	Gear: RollingGear.State?,
	Treads: TankTreads.State?,
	Front: BasePart?,
	SteeringAngle: number,
	Yaw: number,
	Pitch: number,
	Recoil: number,
	Load: number,
	Local: boolean,
	Stage: number,
	Distance: number,
	Skidding: boolean,
	Marked: boolean,
	Shown: boolean,
}

type Stop = (from: Vector3, to: Vector3) -> Vector3?
type Tracer = {
	Part: BasePart,
	Trail: Trail,
	Velocity: Vector3,
	Age: number,
	Live: boolean,
	Stop: Stop?,
}

local Views = {}

local gun = Vehicles.Gun
local views: { [Model]: View } = {}
local order: { View } = {}
local tracers: { Tracer } = {}
local flash: Attachment? = nil
local flashEmitter: ParticleEmitter? = nil
local puffEmitter: ParticleEmitter? = nil
local audio: any = nil
local quality = 1
local soundSlots = 4
local soundRange = 180
local fxRange = 420
local steeringTravel = math.rad(145)
local skidColor = ColorSequence.new(Color3.fromRGB(28, 28, 30))
local skidFade = NumberSequence.new(0.3, 1)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
local markFolder: Folder? = nil
local profiles: { [string]: { { Key: string, Role: "Idle" | "On" | "Off" } } } = {
	V8 = {
		{ Key = "V8Idle", Role = "Idle" },
		{ Key = "V8Low", Role = "On" },
		{ Key = "V8Mid", Role = "On" },
		{ Key = "V8High", Role = "On" },
		{ Key = "V8Off", Role = "Off" },
	},
	Tank = { { Key = "TankIdle", Role = "Idle" }, { Key = "TankDrive", Role = "On" } },
	Moped = { { Key = "MopedLow", Role = "On" }, { Key = "MopedHigh", Role = "On" } },
	Pedal = { { Key = "Pedal", Role = "On" } },
	Outboard = { { Key = "OutboardIdle", Role = "Idle" }, { Key = "OutboardRun", Role = "On" } },
	Inboard = { { Key = "InboardIdle", Role = "Idle" }, { Key = "InboardRun", Role = "On" } },
}

local function template(key: string): Sound?
	if key == "" or not audio then
		return nil
	end
	local holder = audio:Find("Vehicle", key)
	if not holder then
		return nil
	end
	if holder:IsA("Sound") then
		return holder
	end
	return holder:FindFirstChildWhichIsA("Sound")
end

local function loop(key: string, parent: Instance): Sound?
	local source = template(key)
	if not source then
		return nil
	end
	local sound = source:Clone()
	sound.Looped = true
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 24
	sound.RollOffMaxDistance = soundRange + 40
	sound.Volume = 0
	sound.Parent = parent
	return sound
end

local function emitter(
	parent: Instance,
	texture: string,
	color: ColorSequence,
	size: NumberSequence,
	life: NumberRange,
	play: number?
): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	ParticleTexture.Apply(made, texture, play)
	made.Color = color
	made.Size = size
	made.Lifetime = life
	made.Speed = NumberRange.new(4, 9)
	made.SpreadAngle = Vector2.new(18, 18)
	made.Acceleration = Vector3.new(0, 6, 0)
	made.Rotation = NumberRange.new(0, 360)
	made.RotSpeed = NumberRange.new(-40, 40)
	made.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	made.LightInfluence = 1
	made.Enabled = false
	made.Parent = parent
	return made
end

local function marks(): Folder
	local folder = markFolder
	if folder and folder.Parent then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "VehicleMarks"
	made.Parent = workspace
	markFolder = made
	return made
end

local function mark(wheel: BasePart, radius: number, width: number): Mark
	local marker = Instance.new("Part")
	marker.Name = "SkidMarker"
	marker.Size = Vector3.new(width, 0.05, 0.2)
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.CastShadow = false
	marker.Transparency = 1
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(-width / 2, 0, 0)
	a.Parent = marker
	local b = Instance.new("Attachment")
	b.Position = Vector3.new(width / 2, 0, 0)
	b.Parent = marker
	local made = Instance.new("Trail")
	made.Attachment0 = a
	made.Attachment1 = b
	made.Color = skidColor
	made.Transparency = skidFade
	made.Lifetime = 6
	made.MinLength = 0.3
	made.FaceCamera = false
	made.LightInfluence = 1
	made.Enabled = false
	made.Parent = marker
	marker.Parent = marks()
	return { Wheel = wheel, Marker = marker, Trail = made, Radius = radius, Down = false, Placed = false }
end

local function create(model: Model): View?
	local kind = model:GetAttribute("Kind")
	local row = if type(kind) == "string" then Vehicles.Rows[kind] else nil
	local chassis = model.PrimaryPart
	if not row or not chassis then
		return nil
	end
	local engine = chassis:FindFirstChild("Engine")
	local turret, barrel, fork =
		model:FindFirstChild("TurretJoint", true),
		model:FindFirstChild("BarrelJoint", true),
		model:FindFirstChild("ForkJoint", true)
	local steering = model:FindFirstChild("SteeringJoint", true)
	local front = model:FindFirstChild("Wheel1")
	local seat = model:FindFirstChild("Seat1")
	return {
		Model = model,
		Row = row,
		Chassis = chassis,
		Engine = if engine and engine:IsA("Attachment") then engine else nil,
		Layers = nil,
		Mix = {},
		Seat = if seat and seat:IsA("VehicleSeat") then seat else nil,
		Running = 0,
		Skid = nil,
		Marks = {},
		Rims = {},
		Rpm = row.Rpm[1],
		Throttle = 0,
		LastSpeed = 0,
		Smoke = nil,
		Fire = nil,
		Turret = if turret and turret:IsA("Motor6D") then turret else nil,
		Barrel = if barrel and barrel:IsA("Motor6D") then barrel else nil,
		Fork = if fork and fork:IsA("Motor6D") then fork else nil,
		Steering = if steering and steering:IsA("Motor6D") then steering else nil,
		Pose = RiderPose.Bind(model),
		Gear = RollingGear.Bind(model, row),
		Treads = if row.Rollers then TankTreads.Bind(model) else nil,
		Front = if front and front:IsA("BasePart") then front else nil,
		SteeringAngle = 0,
		Yaw = 0,
		Pitch = 0,
		Recoil = 0,
		Load = 0,
		Local = false,
		Stage = 0,
		Distance = math.huge,
		Skidding = false,
		Marked = false,
		Shown = false,
	}
end

function Views.Add(model: Model)
	if views[model] then
		return
	end
	local view = create(model)
	if view then
		views[model] = view
		table.insert(order, view)
	end
end

function Views.Remove(model: Model)
	local view = views[model]
	if not view then
		return
	end
	views[model] = nil
	local index = table.find(order, view)
	if index then
		table.remove(order, index)
	end
	if view.Layers then
		for _, layer in view.Layers do
			layer.Sound:Destroy()
		end
	end
	if view.Skid then
		view.Skid:Destroy()
	end
	for _, item in view.Marks do
		item.Marker:Destroy()
	end
	for _, rim in view.Rims do
		local sparks = rim.Sparks
		if sparks and sparks.Parent then
			sparks.Parent:Destroy()
		end
	end
	if view.Smoke then
		view.Smoke:Destroy()
	end
	if view.Fire then
		view.Fire:Destroy()
	end
	if view.Pose then
		RiderPose.Clear(view.Pose)
	end
	if view.Treads then
		TankTreads.Clear(view.Treads)
	end
end

function Views.Get(model: Model): View?
	return views[model]
end

function Views.Refresh(model: Model)
	local before = views[model]
	Views.Remove(model)
	Views.Add(model)
	local after = views[model]
	if before and after then
		after.Local = before.Local
		after.Load = before.Load
		after.Yaw = before.Yaw
		after.Pitch = before.Pitch
	end
	Views.Stage(model)
end

local function steeringJoints(view: View, dt: number)
	local fork, steering, front = view.Fork, view.Steering, view.Front
	if not front or not (fork or steering) then
		return
	end
	local axle = front.CFrame.RightVector
	local frame = view.Chassis.CFrame
	local angle = math.atan2(axle:Dot(frame.LookVector), axle:Dot(frame.RightVector))
	if fork then
		local bearing = frame * fork.C0
		local steer = math.atan2(axle:Dot(bearing.LookVector), axle:Dot(bearing.RightVector))
		fork.Transform = CFrame.Angles(0, steer, 0)
	end
	if steering and view.Row.SteerMax > 0 then
		local target = math.clamp(math.deg(angle) / view.Row.SteerMax, -1, 1) * steeringTravel
		if math.abs(view.SteeringAngle - target) > 0.002 then
			view.SteeringAngle = Engine.Ease(view.SteeringAngle, target, 18, dt)
			steering.Transform = CFrame.Angles(0, 0, view.SteeringAngle)
		end
	end
end

local function joints(view: View, dt: number)
	local model = view.Model
	if view.Turret then
		if not view.Local then
			local yaw, pitch = model:GetAttribute("Yaw"), model:GetAttribute("Pitch")
			view.Yaw = Engine.Turn(view.Yaw, if type(yaw) == "number" then yaw else 0, gun.TurnRate, dt)
			view.Pitch = Engine.Turn(view.Pitch, if type(pitch) == "number" then pitch else 0, 60, dt)
		end
		view.Turret.Transform = CFrame.Angles(0, math.rad(view.Yaw), 0)
		if view.Recoil > 0 then
			view.Recoil = math.max(0, view.Recoil - dt * gun.Recoil / 0.7)
		end
		if view.Barrel then
			view.Barrel.Transform = CFrame.Angles(math.rad(view.Pitch), 0, 0) * CFrame.new(0, 0, view.Recoil)
		end
	end
	steeringJoints(view, dt)
	if view.Gear then
		RollingGear.Step(view.Gear, view.Chassis, view.Row, dt)
	end
end

local function engineLayers(view: View): { Layer }?
	local spec = profiles[view.Row.Sound]
	if not spec then
		return nil
	end
	local made: { Layer } = {}
	table.clear(view.Mix)
	for _, entry in spec do
		local source = template(entry.Key)
		local sound = source and loop(entry.Key, view.Engine or view.Chassis)
		if source and sound then
			local rpm = source:GetAttribute("Rpm")
			sound:Play()
			table.insert(made, { Sound = sound, Gain = source.Volume })
			table.insert(view.Mix, { Rpm = if type(rpm) == "number" then rpm else 1000, Role = entry.Role })
		end
	end
	return if #made > 0 then made else nil
end

local function engineStep(view: View, dt: number)
	local layers = view.Layers
	if not layers or dt <= 0 then
		return
	end
	local row = view.Row
	local chassis = view.Chassis
	local speed = math.abs(chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector))
	local gain = (speed - view.LastSpeed) / dt
	view.LastSpeed = speed
	local seat = view.Seat
	local manned = view.Local or (seat ~= nil and seat.Occupant ~= nil) or speed > 2
	local alive = manned and view.Stage < 3
	view.Running = Engine.Ease(view.Running, if alive then 1 else 0, if alive then 3 else 1.5, dt)
	local wanted = if view.Local then view.Load else math.clamp(gain / math.max(row.Accel * 0.35, 1), 0, 1)
	view.Throttle = Engine.Ease(view.Throttle, wanted, if wanted > view.Throttle then 8 else 3, dt)
	local share = math.clamp(speed / row.Top, 0, 1)
	if row.Sound == "Pedal" then
		local pedal = layers[1]
		pedal.Sound.PlaybackSpeed = 0.75 + share * 0.6
		pedal.Sound.Volume = pedal.Gain * math.clamp(share * 1.8, 0, 1) * (0.55 + 0.45 * view.Throttle)
		return
	end
	local low, high = row.Rpm[1], row.Rpm[2]
	local target = Engine.Rpm(speed, row.Top, row.Gears, low, high, view.Throttle)
	view.Rpm = Engine.Ease(view.Rpm, target, if target > view.Rpm then 9 else 5, dt)
	local weights = Engine.Mix(view.Rpm, view.Throttle, view.Mix)
	local band = math.clamp((view.Rpm - low) / math.max(high - low, 1), 0, 1)
	local loud = (0.5 + 0.3 * band + 0.2 * view.Throttle) * view.Running
	for index, layer in layers do
		layer.Sound.PlaybackSpeed = math.clamp(view.Rpm / view.Mix[index].Rpm, 0.4, 2.4)
		layer.Sound.Volume = layer.Gain * weights[index] * loud
	end
end

local function skidding(view: View)
	local row = view.Row
	if row.Upright or row.Name == "Wheelchair" then
		return
	end
	local chassis = view.Chassis
	local velocity = chassis.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	view.Skidding = if row.Tracked
		then speed > 2
		else math.abs(velocity:Dot(chassis.CFrame.RightVector)) > 12 and speed > 12
end

local function stepMarks(view: View)
	local down = false
	local folder = view.Model.Parent
	groundParams.FilterDescendantsInstances = if folder then { folder, marks() } else { marks() }
	for _, item in view.Marks do
		local hit = if view.Skidding
			then workspace:Raycast(item.Wheel.Position, Vector3.new(0, -(item.Radius + 1.2), 0), groundParams)
			else nil
		local forward = view.Chassis.CFrame.LookVector
		local along = if hit then forward - hit.Normal * forward:Dot(hit.Normal) else Vector3.zero
		if hit and hit.Normal.Y > 0.6 and along.Magnitude > 0.01 then
			item.Marker.CFrame = CFrame.lookAlong(hit.Position + hit.Normal * 0.04, along.Unit, hit.Normal)
			item.Trail.Enabled = item.Placed
			item.Placed = true
			down = true
		elseif item.Placed then
			item.Trail.Enabled = false
			item.Placed = false
		end
	end
	view.Marked = down
	if view.Row.Tracked then
		return
	end
	if down and not view.Skid then
		view.Skid = loop("Skid", view.Chassis)
	end
	local skid = view.Skid
	if skid then
		skid.Volume = if down then 0.5 else 0
		if down and not skid.IsPlaying then
			skid:Play()
		end
	end
end

local function dress(view: View)
	if view.Shown then
		return
	end
	view.Shown = true
	local row = view.Row
	if row.Upright or row.Name == "Wheelchair" then
		return
	end
	for index, spec in row.Wheels do
		local wheel = view.Model:FindFirstChild("Wheel" .. index)
		local rear = if row.Tracked then spec[2] > 0 else spec[3] == 0
		if not wheel or not wheel:IsA("BasePart") then
			continue
		end
		local axle = wheel:FindFirstChild("Axle")
		if axle then
			table.insert(view.Rims, { Axle = axle, Wheel = wheel, Sparks = nil })
		end
		if rear then
			table.insert(view.Marks, mark(wheel, row.Radius, if row.Tracked then 2.2 else row.Width))
		end
	end
end

local function grind(view: View)
	local chassis = view.Chassis
	local speed = chassis.AssemblyLinearVelocity.Magnitude
	local near = view.Distance < 160 and speed > 10
	for _, rim in view.Rims do
		local sparks = rim.Sparks
		local grinding = near and rim.Axle:GetAttribute("Flat") == true
		if grinding and not sparks then
			local contact = Instance.new("Attachment")
			contact.Name = "RimSparks"
			contact.Position = chassis.CFrame:PointToObjectSpace(
				rim.Wheel.Position - chassis.CFrame.UpVector * view.Row.Radius * 0.7
			)
			contact.Parent = chassis
			local made = emitter(
				contact,
				Images.Effects.Sparks,
				ColorSequence.new(Color3.fromRGB(255, 226, 160), Color3.fromRGB(255, 140, 50)),
				NumberSequence.new(0.55, 0.1),
				NumberRange.new(0.18, 0.4)
			)
			made.EmissionDirection = Enum.NormalId.Back
			made.Speed = NumberRange.new(10, 24)
			made.SpreadAngle = Vector2.new(24, 24)
			made.Acceleration = Vector3.new(0, -50, 0)
			made.LightEmission = 1
			made.LightInfluence = 0
			rim.Sparks = made
			sparks = made
		end
		if sparks then
			sparks.Enabled = grinding
			sparks.Rate = math.clamp(speed * 0.7, 8, 40) * quality
		end
	end
end

local function smoke(view: View)
	local stage = view.Stage
	local engine = view.Engine
	if not engine then
		return
	end
	local near = view.Distance < fxRange
	if stage >= 1 and near and not view.Smoke then
		view.Smoke = emitter(
			engine,
			Images.Effects.SmokeRoll,
			ColorSequence.new(Color3.fromRGB(150, 150, 150), Color3.fromRGB(60, 60, 62)),
			NumberSequence.new(1.5, 7),
			NumberRange.new(2, 3.5)
		)
	end
	if stage >= 3 and near and not view.Fire then
		local fire = emitter(
			engine,
			Images.Effects.Flames,
			ColorSequence.new(Color3.fromRGB(255, 196, 90), Color3.fromRGB(230, 90, 30)),
			NumberSequence.new(2.5, 0.8),
			NumberRange.new(0.5, 0.9),
			18
		)
		fire.LightEmission = 0.8
		fire.LightInfluence = 0
		fire.Speed = NumberRange.new(3, 6)
		view.Fire = fire
	end
	local smoker = view.Smoke
	if smoker then
		smoker.Enabled = near and stage >= 1
		smoker.Rate = (if stage >= 2 then 22 elseif stage >= 1 then 6 else 0) * quality
		smoker.Color = if stage >= 2
			then ColorSequence.new(Color3.fromRGB(70, 70, 72), Color3.fromRGB(30, 30, 32))
			else ColorSequence.new(Color3.fromRGB(170, 170, 170), Color3.fromRGB(110, 110, 112))
	end
	local fire = view.Fire
	if fire then
		fire.Enabled = near and stage >= 3
		fire.Rate = 34 * quality
	end
end

function Views.Stage(model: Model)
	local view = views[model]
	if not view then
		return
	end
	local stage = model:GetAttribute("Stage")
	view.Stage = if type(stage) == "number" then stage else 0
	smoke(view)
end

local function assignSounds()
	table.sort(order, function(a, b)
		return a.Distance < b.Distance
	end)
	for index, view in order do
		local wanted = index <= soundSlots and view.Distance < soundRange and profiles[view.Row.Sound] ~= nil
		if wanted and not view.Layers then
			view.Layers = engineLayers(view)
		elseif not wanted and view.Layers then
			for _, layer in view.Layers do
				layer.Sound:Destroy()
			end
			view.Layers = nil
		end
	end
end

local slowClock, midClock = 0, 0

function Views.Step(dt: number, origin: Vector3)
	debug.profilebegin("Sandbox Vehicles Views")
	slowClock += dt
	midClock += dt
	local treadSlots = 2
	for _, view in order do
		local distance = (view.Chassis.Position - origin).Magnitude
		view.Distance = distance
		if distance < 220 then
			joints(view, dt)
		end
		if view.Treads then
			local near = treadSlots > 0 and distance < 105
			if TankTreads.Step(view.Treads, view.Chassis, view.Row, dt, near) then
				treadSlots -= 1
			end
		end
		if view.Layers then
			engineStep(view, dt)
		end
		if #view.Marks > 0 and (view.Skidding or view.Marked) then
			stepMarks(view)
		end
	end
	if midClock >= 1 / 15 then
		for _, view in order do
			if view.Pose then
				RiderPose.Update(view.Pose, view.Distance < 150)
			end
			if view.Distance < 160 then
				dress(view)
				skidding(view)
			else
				view.Skidding = false
			end
			if #view.Rims > 0 then
				grind(view)
			end
		end
		midClock = 0
	end
	if slowClock >= 0.5 then
		slowClock = 0
		assignSounds()
		for _, view in order do
			if view.Stage > 0 or view.Smoke then
				smoke(view)
			end
		end
	end
	for _, tracer in tracers do
		if not tracer.Live then
			continue
		end
		tracer.Age += dt
		local from = tracer.Part.Position
		tracer.Velocity -= Vector3.new(0, gun.Gravity * dt, 0)
		local step = tracer.Velocity * dt
		local hit = workspace:Raycast(from, step, params)
		local stop = tracer.Stop
		if hit or tracer.Age > 1.6 or (stop and stop(from, from + step)) then
			tracer.Live = false
			tracer.Trail.Enabled = false
			tracer.Part.Transparency = 1
		else
			tracer.Part.CFrame = CFrame.lookAlong(from + step, tracer.Velocity.Unit)
		end
	end
	debug.profileend()
end

local function tracer(): Tracer
	for _, item in tracers do
		if not item.Live then
			return item
		end
	end
	if #tracers >= 4 then
		return tracers[1]
	end
	local part = Instance.new("Part")
	part.Name = "Shell"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 214, 140)
	part.Size = Vector3.new(0.5, 0.5, 2.2)
	part.Transparency = 1
	part.Parent = workspace.Terrain
	local a = Instance.new("Attachment")
	a.Position = Vector3.new(0, 0.2, 0)
	a.Parent = part
	local b = Instance.new("Attachment")
	b.Position = Vector3.new(0, -0.2, 0)
	b.Parent = part
	local made = Instance.new("Trail")
	made.Attachment0, made.Attachment1 = a, b
	made.Color = ColorSequence.new(Color3.fromRGB(255, 220, 160), Color3.fromRGB(200, 200, 200))
	made.Transparency = NumberSequence.new(0.2, 1)
	made.Lifetime = 0.35
	made.LightEmission = 0.6
	made.FaceCamera = true
	made.Enabled = false
	made.Parent = part
	local item: Tracer =
		{ Part = part, Trail = made, Velocity = Vector3.zero, Age = 0, Live = false, Stop = nil }
	table.insert(tracers, item)
	return item
end

local function muzzle(at: Vector3, direction: Vector3)
	if not flash then
		local holder = Instance.new("Attachment")
		holder.Name = "VehicleMuzzle"
		holder.Parent = workspace.Terrain
		flash = holder
		local burst = emitter(
			holder,
			Images.Effects.Muzzle,
			ColorSequence.new(Color3.fromRGB(255, 230, 170)),
			NumberSequence.new(4, 1),
			NumberRange.new(0.08, 0.14)
		)
		burst.LightEmission = 1
		burst.Speed = NumberRange.new(0, 1)
		flashEmitter = burst
		local puff = emitter(
			holder,
			Images.Effects.SmokeRoll,
			ColorSequence.new(Color3.fromRGB(200, 200, 200)),
			NumberSequence.new(2, 6),
			NumberRange.new(1, 1.8)
		)
		puffEmitter = puff
	end
	local holder = flash :: Attachment
	holder.WorldCFrame = CFrame.lookAlong(at, direction)
	if flashEmitter then
		flashEmitter.EmissionDirection = Enum.NormalId.Front
		flashEmitter:Emit(2)
	end
	if puffEmitter then
		puffEmitter:Emit(math.max(2, math.round(8 * quality)))
	end
end

function Views.Shot(model: Model, origin: Vector3, velocity: Vector3, stop: Stop?)
	local view = views[model]
	if view then
		view.Recoil = gun.Recoil
	end
	muzzle(origin, velocity.Unit)
	local item = tracer()
	item.Velocity = velocity
	item.Age = 0
	item.Live = true
	item.Stop = stop
	item.Part.CFrame = CFrame.lookAlong(origin, velocity.Unit)
	item.Part.Transparency = 0
	item.Trail.Enabled = true
	params.FilterDescendantsInstances = { model }
	if audio then
		audio:Play("Vehicle/Cannon", origin, 1, 1)
	end
end

function Views.Configure(controller: any, level: number)
	audio = controller
	quality = math.clamp(level, 0.4, 1)
end

function Views.Clear()
	for model in table.clone(views) do
		Views.Remove(model)
	end
	for _, item in tracers do
		item.Part:Destroy()
	end
	table.clear(tracers)
	if flash then
		flash:Destroy()
		flash = nil
	end
end

return Views
