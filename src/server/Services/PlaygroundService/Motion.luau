--!strict

local CollectionService = game:GetService("CollectionService")
local Shape = require(script.Parent.Shape)

export type Group = {
	Model: Model,
	Primary: BasePart,
	Parts: { BasePart },
	Rest: { CFrame },
	Axis: Vector3,
	Pivot: CFrame,
	Hinge: HingeConstraint?,
	Slider: PrismaticConstraint?,
	Live: boolean,
}

local Motion = {}
local strong = 1e9

local function frame(position: Vector3, axis: Vector3): CFrame
	local x = axis.Unit
	local up = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local z = x:Cross(up).Unit
	return CFrame.fromMatrix(position, x, z:Cross(x), z)
end

function Motion.Group(model: Model, names: { string }): Group
	local parts: { BasePart } = {}
	local wanted: { [string]: boolean } = {}
	for _, name in names do
		table.insert(parts, Shape.Need(model, name))
		wanted[name] = true
	end
	for _, child in model:GetChildren() do
		local owner = child:GetAttribute("Owner")
		if child:IsA("BasePart") and type(owner) == "string" and wanted[owner] then
			table.insert(parts, child)
		end
	end
	local primary = parts[1]
	for index = 2, #parts do
		local part = parts[index]
		if not part:FindFirstChild("MotionWeld") then
			local weld = Instance.new("WeldConstraint")
			weld.Name = "MotionWeld"
			weld.Part0 = primary
			weld.Part1 = part
			weld.Parent = part
		end
	end
	local rest = table.create(#parts)
	for index, part in parts do
		rest[index] = part.CFrame
	end
	local axis = primary:GetAttribute("Axis")
	local root = Shape.Root(model)
	return {
		Model = model,
		Primary = primary,
		Parts = parts,
		Rest = rest,
		Axis = root.CFrame:VectorToWorldSpace(if typeof(axis) == "Vector3" then axis else Vector3.xAxis),
		Pivot = primary:GetPivot(),
		Hinge = nil,
		Slider = nil,
		Live = false,
	}
end

local function attach(group: Group): (Attachment, Attachment)
	local root = Shape.Root(group.Model)
	local world = frame(group.Pivot.Position, group.Axis)
	local baseName = `MotionA0_{group.Primary.Name}`
	local a0 = root:FindFirstChild(baseName) :: Attachment?
	if not a0 then
		local made = Instance.new("Attachment")
		made.Name = baseName
		made.Parent = root
		a0 = made
	end
	local a1 = group.Primary:FindFirstChild("MotionA1") :: Attachment?
	if not a1 then
		local made = Instance.new("Attachment")
		made.Name = "MotionA1"
		made.Parent = group.Primary
		a1 = made
	end
	local base = a0 :: Attachment
	local moving = a1 :: Attachment
	base.WorldCFrame = world
	moving.WorldCFrame = world
	return base, moving
end

local function free(group: Group)
	if group.Live then
		return
	end
	group.Live = true
	for index, part in group.Parts do
		part.CFrame = group.Rest[index]
		part.Massless = index > 1
			and (part:GetAttribute("Owner") ~= nil or part:FindFirstChild("RailWheel") ~= nil)
		part.Anchored = false
	end
	pcall(group.Primary.SetNetworkOwner, group.Primary, nil)
end

local function hinge(group: Group): HingeConstraint
	local existing = group.Hinge
	if existing then
		existing.Enabled = true
		free(group)
		return existing
	end
	local a0, a1 = attach(group)
	local made = Instance.new("HingeConstraint")
	made.Name = "MotionHinge"
	made.Attachment0 = a0
	made.Attachment1 = a1
	made.MotorMaxTorque = strong
	made.ServoMaxTorque = strong
	made.Parent = group.Primary
	group.Hinge = made
	free(group)
	return made
end

local function slider(group: Group): PrismaticConstraint
	local existing = group.Slider
	if existing then
		existing.Enabled = true
		free(group)
		return existing
	end
	local a0, a1 = attach(group)
	local made = Instance.new("PrismaticConstraint")
	made.Name = "MotionSlide"
	made.Attachment0 = a0
	made.Attachment1 = a1
	made.ActuatorType = Enum.ActuatorType.Servo
	made.ServoMaxForce = strong
	made.LinearResponsiveness = 200
	made.Parent = group.Primary
	group.Slider = made
	free(group)
	return made
end

function Motion.Spin(group: Group, speed: number, acceleration: number?)
	local constraint = hinge(group)
	constraint.ActuatorType = Enum.ActuatorType.Motor
	constraint.MotorMaxAcceleration = acceleration or math.huge
	constraint.AngularVelocity = speed
end

function Motion.Swing(group: Group, angle: number, speed: number)
	local constraint = hinge(group)
	constraint.ActuatorType = Enum.ActuatorType.Servo
	constraint.AngularSpeed = speed
	constraint.AngularResponsiveness = 200
	constraint.TargetAngle = angle
end

function Motion.Loose(group: Group)
	hinge(group).ActuatorType = Enum.ActuatorType.None
end

function Motion.Slide(group: Group, offset: number, speed: number, limit: number?)
	local constraint = slider(group)
	if limit then
		constraint.LimitsEnabled = true
		constraint.LowerLimit = 0
		constraint.UpperLimit = limit
	end
	constraint.ActuatorType = Enum.ActuatorType.Servo
	constraint.Speed = speed
	constraint.TargetPosition = offset
end

function Motion.RollWheels(group: Group, radius: number?)
	for _, part in group.Parts do
		if not part.Name:match("^Wheel") or part:GetAttribute("Motion") ~= "Spin" then
			continue
		end
		local original = part:FindFirstChild("MotionWeld")
		if not original then
			continue
		end
		local pivot = part:GetPivot()
		original:Destroy()
		local wheel = Instance.new("Weld")
		wheel.Name = "RailWheel"
		wheel.C0 = group.Primary.CFrame:ToObjectSpace(pivot)
		wheel.C1 = part.CFrame:ToObjectSpace(pivot)
		wheel.Part0, wheel.Part1 = group.Primary, part
		wheel:SetAttribute("Radius", radius or part.Size.Y / 2)
		wheel.Parent = part
	end
	CollectionService:AddTag(group.Model, "RailWheels")
end

function Motion.Drift(group: Group)
	slider(group).ActuatorType = Enum.ActuatorType.None
end

function Motion.Angle(group: Group): number
	local constraint = group.Hinge
	return if constraint and group.Live then constraint.CurrentAngle else 0
end

function Motion.Offset(group: Group): number
	local constraint = group.Slider
	return if constraint and group.Live then constraint.CurrentPosition else 0
end

function Motion.Park(group: Group)
	if group.Hinge then
		group.Hinge.Enabled = false
	end
	if group.Slider then
		group.Slider.Enabled = false
	end
	for index, part in group.Parts do
		part.Anchored = true
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
		part.CFrame = group.Rest[index]
	end
	group.Live = false
end

function Motion.Pose(group: Group, transform: CFrame)
	if group.Live then
		Motion.Park(group)
	end
	local pivot = group.Pivot
	for index, part in group.Parts do
		part.CFrame = pivot * transform * pivot:ToObjectSpace(group.Rest[index])
	end
end

function Motion.Turn(group: Group, degrees: number)
	Motion.Pose(group, CFrame.fromAxisAngle(group.Pivot:VectorToObjectSpace(group.Axis), math.rad(degrees)))
end

function Motion.Shift(group: Group, studs: number)
	Motion.Pose(group, CFrame.new(group.Pivot:VectorToObjectSpace(group.Axis) * studs))
end

return Motion
