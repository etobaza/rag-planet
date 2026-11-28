--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Bed = require(script.Parent.Bed)
local Stages = require(script.Parent.Stages)

local Water = {}

local sinkDensity = 3
local bubbleEvery = 0.6
local thrashEvery = 1

function Water.Volume(model: Model, top: number, bottom: number): (CFrame, Vector3)
	local root = Shape.Root(model)
	local surface = Shape.Find(model, "Water")
	local width, length, x, z = 8, 8, 0, 0
	if surface then
		local offset = root.CFrame:ToObjectSpace(surface.CFrame)
		width, length = surface.Size.X + 0.3, surface.Size.Z + 0.3
		x, z = offset.Position.X, offset.Position.Z
		surface.Transparency = 1
		surface.CanCollide = false
		surface.CanQuery = false
		surface.CanTouch = false
	end
	return root.CFrame * CFrame.new(x, (top + bottom) / 2, z), Vector3.new(width, top - bottom, length)
end

local function sink(victim: Bed.Victim)
	if victim.Data.Sunk then
		return
	end
	local sunk: { [BasePart]: any } = {}
	for _, child in victim.Model:GetChildren() do
		if child:IsA("BasePart") then
			sunk[child] = child.CustomPhysicalProperties or false
			child.CustomPhysicalProperties = PhysicalProperties.new(sinkDensity, 0.3, 0)
		end
	end
	victim.Data.Sunk = sunk
	victim.Deep = true
end

local function float(victim: Bed.Victim)
	local sunk = victim.Data.Sunk :: { [BasePart]: any }?
	if not sunk then
		return
	end
	for part, original in sunk do
		if part.Parent then
			part.CustomPhysicalProperties = if typeof(original) == "PhysicalProperties"
				then original
				else PhysicalProperties.new(part.Material)
		end
	end
	victim.Data.Sunk = nil
	victim.Deep = false
end

local function submerge(bed: Bed.Bed, victim: Bed.Victim)
	Crowd.Hurt(bed.Context, victim.Model, victim.Torso, Body.Drown, 1, Vector3.zero)
end

local function buoyancy(victim: Bed.Victim, level: number)
	local torso = victim.Torso
	if torso.Anchored then
		return
	end
	local lift = victim.Data.Buoyancy :: VectorForce?
	if not lift then
		local attachment = Instance.new("Attachment")
		attachment.Name = "WaterLift"
		attachment.Parent = torso
		local support = Instance.new("VectorForce")
		support.Attachment0 = attachment
		support.RelativeTo = Enum.ActuatorRelativeTo.World
		support.ApplyAtCenterOfMass = true
		support.Parent = torso
		table.insert(victim.Holds, support)
		table.insert(victim.Holds, attachment)
		victim.Data.Buoyancy = support
		lift = support
	end
	local velocity = torso.AssemblyLinearVelocity
	local gravity = workspace.Gravity
	local mass = math.min(Ragdoll.Mass(victim.Model), torso.AssemblyMass * 6)
	local support = math.clamp(gravity + (level - torso.Position.Y) * 10 - velocity.Y * 5, 0, gravity + 75)
	local force = lift :: VectorForce
	force.Enabled = true
	force.Force = Vector3.new(-velocity.X * 2.3, support, -velocity.Z * 2.3) * mass
end

local function alive(bed: Bed.Bed, victim: Bed.Victim, dt: number, now: number)
	local model = victim.Model
	if victim.Data.Sunk then
		float(victim)
	end
	local stage = Stages.Swim(now - victim.Since, model:GetAttribute("Awake") == true)
	local context = bed.Context
	local surface = bed.Config.WaterSurface :: number
	buoyancy(victim, surface - (if stage == 3 then 3.4 elseif stage == 2 then 1.4 else 0.7))
	if stage == 1 then
		Bed.Stage(bed, victim, 1, Stages.Water[1], "Calm")
		return
	end
	Bed.Rescue(bed, victim)
	victim.Timer += dt
	local at = victim.Torso.Position
	if stage == 2 then
		Bed.Stage(bed, victim, 2, "In trouble!", "Help")
		victim.Data.Flip = not victim.Data.Flip
		if victim.Data.Flip then
			submerge(bed, victim)
		end
		if victim.Timer >= thrashEvery then
			victim.Timer = 0
			Crowd.Fx(context, Wire.Splash, Vector3.new(at.X, surface, at.Z), Vector3.yAxis, 3)
		end
		return
	end
	Bed.Stage(bed, victim, 3, "Drowning!", "Drown")
	submerge(bed, victim)
	if victim.Timer >= bubbleEvery then
		victim.Timer = 0
		Crowd.Fx(context, Wire.Splash, Vector3.new(at.X, surface, at.Z), Vector3.yAxis, 1)
	end
end

local function enter(bed: Bed.Bed, victim: Bed.Victim, _now: number)
	local context = bed.Context
	local torso = victim.Torso
	local speed = torso.AssemblyLinearVelocity.Magnitude
	local surface = bed.Config.WaterSurface :: number
	local at = torso.Position
	buoyancy(victim, surface - 0.7)
	Crowd.Fx(
		context,
		Wire.Splash,
		Vector3.new(at.X, surface, at.Z),
		Vector3.yAxis,
		math.clamp(speed / 4, 2, 24)
	)
	Sfx.Play(context, bed.Config.Sound, "Hit", "Water", math.clamp(speed / 60, 0.3, 1))
	if victim.Model:GetAttribute("Burning") == true then
		Crowd.Fx(context, Wire.Steam, at, Vector3.yAxis, 6)
		Crowd.Caption(victim.Model, "Fizzle!")
	end
	Crowd.Hurt(context, victim.Model, torso, Body.Water, 5, Vector3.zero)
end

local function step(bed: Bed.Bed, victim: Bed.Victim, dt: number, now: number)
	local model = victim.Model
	if model:GetAttribute("Alive") == true then
		alive(bed, victim, dt, now)
		return
	end
	Bed.Rescue(bed, victim)
	if not victim.Data.Sunk then
		local force: VectorForce? = victim.Data.Buoyancy
		if force then
			force.Enabled = false
		end
		sink(victim)
		Bed.Stage(bed, victim, 4, if victim.Stage == 3 then "Drowned" else nil, nil)
	end
end

function Water.Attach(
	context: Types.Context,
	model: Model,
	name: string,
	box: CFrame,
	size: Vector3,
	exits: { CFrame },
	color: Color3,
	reach: number?
): Bed.Bed
	local level = box.Position.Y + size.Y / 2
	local root = Shape.Root(model)
	local surface = Shape.Part(
		model,
		"WaterSurface",
		Vector3.new(size.X, 0.16, size.Z),
		root.CFrame:ToObjectSpace(box + Vector3.yAxis * (size.Y / 2 - 0.08)),
		color,
		Enum.Material.SmoothPlastic,
		false
	)
	surface.CanQuery = false
	surface.Transparency = 0.38
	surface.Reflectance = 0.08
	surface.CastShadow = false
	Shape.Liquid(surface, "Water")
	Shape.Area(context, name, "Water", box, size, true)
	local points: { Vector3 } = {}
	for _, exit in exits do
		table.insert(points, exit.Position)
		Shape.Spot(context, "Climb", exit)
	end
	local sensor = Shape.Sensor(model, "WaterSensor", size, Shape.Root(model).CFrame:ToObjectSpace(box))
	local center = box.Position
	return Bed.New(context, {
		Name = "Water",
		Box = box * CFrame.new(0, 1, 0),
		Size = size + Vector3.new(0, 2, 0),
		Sensor = sensor,
		Sound = sensor,
		Loop = nil,
		People = true,
		WaterSurface = level,
		PlayerInside = function(part: BasePart): boolean
			local at = box:PointToObjectSpace(part.Position)
			return math.abs(at.X) <= size.X / 2 + 0.24 and math.abs(at.Z) <= size.Z / 2 + 0.24
		end,
		Keep = false,
		Enter = enter,
		Step = step,
		Leave = function(_bed: Bed.Bed, victim: Bed.Victim)
			float(victim)
		end,
		Exit = function(_bed: Bed.Bed, victim: Bed.Victim): Vector3
			local exit = Bed.Nearest(points, victim.Torso.Position)
			local outward = (exit - center) * Vector3.new(1, 0, 1)
			local out = reach or 3
			return exit + (if outward.Magnitude > 0.1 then outward.Unit * out else Vector3.zero)
		end,
	})
end

return Water
