--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Engine = require(script.Parent.Engine)
local RiderPose = require(script.Parent.RiderPose)
local RollingGear = require(script.Parent.RollingGear)
local TankTreads = require(script.Parent.TankTreads)

export type View = {
	Model: Model,
	Row: Vehicles.Row,
	Chassis: BasePart,
	Engine: Attachment?,
	Sound: Sound?,
	Skid: Sound?,
	Trails: { Trail },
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
	Shown: boolean,
}

type Tracer = { Part: BasePart, Trail: Trail, Velocity: Vector3, Age: number, Live: boolean }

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
local skidFade = NumberSequence.new(0.35, 1)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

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

local function trail(chassis: BasePart, x: number, z: number, width: number): Trail
	local a = Instance.new("Attachment")
	a.Position =
		chassis.CFrame:PointToObjectSpace(chassis.CFrame * Vector3.new(x - width / 2, -chassis.Size.Y / 2, z))
	a.Parent = chassis
	local b = Instance.new("Attachment")
	b.Position = a.Position + Vector3.new(width, 0, 0)
	b.Parent = chassis
	local made = Instance.new("Trail")
	made.Attachment0 = a
	made.Attachment1 = b
	made.Color = skidColor
	made.Transparency = skidFade
	made.Lifetime = 4
	made.MinLength = 0.4
	made.FaceCamera = false
	made.LightInfluence = 1
	made.Enabled = false
	made.Parent = chassis
	return made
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
	return {
		Model = model,
		Row = row,
		Chassis = chassis,
		Engine = if engine and engine:IsA("Attachment") then engine else nil,
		Sound = nil,
		Skid = nil,
		Trails = {},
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
	if view.Sound then
		view.Sound:Destroy()
	end
	if view.Skid then
		view.Skid:Destroy()
	end
	for _, strip in view.Trails do
		if strip.Attachment0 then
			strip.Attachment0:Destroy()
		end
		if strip.Attachment1 then
			strip.Attachment1:Destroy()
		end
		strip:Destroy()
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

local function sounds(view: View)
	local row = view.Row
	local sound = view.Sound
	local chassis = view.Chassis
	local velocity = chassis.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	if sound then
		local wrecked = view.Stage >= 3
		local pitch = Engine.Pitch(speed, row.Top, row.Gears, row.Pitch[1], row.Pitch[2], view.Load)
		sound.PlaybackSpeed = pitch
		sound.Volume = if wrecked
			then 0
			else 0.35 + 0.4 * math.clamp(speed / row.Top, 0, 1) + view.Load * 0.15
	end
	if row.Tracked or row.Upright or row.Name == "Wheelchair" then
		local moving = row.Tracked and speed > 2
		for _, item in view.Trails do
			item.Enabled = moving
		end
		return
	end
	local slip = math.abs(velocity:Dot(chassis.CFrame.RightVector))
	local skidding = slip > 14 and speed > 12
	if skidding ~= view.Skidding then
		view.Skidding = skidding
		for _, item in view.Trails do
			item.Enabled = skidding
		end
		if skidding and not view.Skid then
			view.Skid = loop("Skid", chassis)
		end
		local skid = view.Skid
		if skid then
			skid.Volume = if skidding then 0.5 else 0
			if skidding and not skid.IsPlaying then
				skid:Play()
			end
		end
	end
end

local function dress(view: View)
	if view.Shown then
		return
	end
	view.Shown = true
	local row = view.Row
	local chassis = view.Chassis
	if row.Tracked and row.Name == "Tank" then
		for _, spec in { -1, 1 } do
			table.insert(view.Trails, trail(chassis, spec * 4.4, row.Chassis[3] / 2 - 1, 2))
		end
	elseif not row.Upright and row.Name ~= "Wheelchair" then
		for _, spec in row.Wheels do
			if spec[3] == 0 then
				table.insert(view.Trails, trail(chassis, spec[1], spec[2], row.Width))
			end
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
		local wanted = index <= soundSlots and view.Distance < soundRange and view.Row.Sound ~= ""
		if wanted and not view.Sound then
			local sound = loop(view.Row.Sound, view.Chassis)
			if sound then
				sound:Play()
				view.Sound = sound
			end
		elseif not wanted and view.Sound then
			view.Sound:Destroy()
			view.Sound = nil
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
	end
	if midClock >= 1 / 15 then
		for _, view in order do
			if view.Pose then
				RiderPose.Update(view.Pose, view.Distance < 150)
			end
			if view.Distance < 160 then
				dress(view)
				sounds(view)
			elseif view.Sound then
				view.Sound.Volume = 0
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
		if hit or tracer.Age > 1.6 then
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
	local item: Tracer = { Part = part, Trail = made, Velocity = Vector3.zero, Age = 0, Live = false }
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

function Views.Shot(model: Model, origin: Vector3, velocity: Vector3)
	local view = views[model]
	if view then
		view.Recoil = gun.Recoil
	end
	muzzle(origin, velocity.Unit)
	local item = tracer()
	item.Velocity = velocity
	item.Age = 0
	item.Live = true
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
