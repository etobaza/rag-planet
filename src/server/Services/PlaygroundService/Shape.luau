--!strict

local Types = require(script.Parent.Types)

local Shape = {}

function Shape.Liquid(part: BasePart, kind: "Water" | "Acid" | "Lava" | "Honey")
	part:SetAttribute("Liquid", kind)
	game:GetService("CollectionService"):AddTag(part, "SandboxLiquid")
end

Shape.Colors = table.freeze({
	Steel = Color3.fromRGB(140, 146, 154),
	Dark = Color3.fromRGB(52, 56, 62),
	Yellow = Color3.fromRGB(240, 190, 40),
	Red = Color3.fromRGB(200, 58, 48),
	Blue = Color3.fromRGB(52, 110, 196),
	Wood = Color3.fromRGB(150, 108, 66),
	White = Color3.fromRGB(236, 236, 230),
	Concrete = Color3.fromRGB(176, 172, 162),
	Rubber = Color3.fromRGB(38, 38, 42),
	Green = Color3.fromRGB(70, 128, 72),
	Orange = Color3.fromRGB(232, 118, 40),
	Glass = Color3.fromRGB(170, 214, 230),
	Dirt = Color3.fromRGB(104, 80, 56),
	Stone = Color3.fromRGB(128, 124, 118),
})

local plastic = Enum.Material.SmoothPlastic

function Shape.Place(context: Types.Context, zone: Types.Zone): CFrame
	return context.Origin * CFrame.new(zone.X, 0, zone.Z) * CFrame.Angles(0, zone.Turn * math.pi / 2, 0)
end

function Shape.Spot(context: Types.Context, kind: string, cframe: CFrame)
	local list = context.Spots[kind]
	if not list then
		list = {}
		context.Spots[kind] = list
	end
	table.insert(list, cframe)
end

function Shape.Area(
	context: Types.Context,
	name: string,
	kind: string,
	cframe: CFrame,
	size: Vector3,
	deadly: boolean
)
	table.insert(context.Areas, { Name = name, Kind = kind, CFrame = cframe, Size = size, Deadly = deadly })
end

function Shape.Model(name: string, cframe: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.CFrame = cframe
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Transparency = 1
	root.CastShadow = false
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("KitName", name)
	return model
end

function Shape.Root(model: Model): BasePart
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart") :: BasePart
end

function Shape.Part(
	model: Model,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = Shape.Root(model).CFrame * offset
	part.Color = color
	part.Material = material or plastic
	part.Anchored = true
	part.CanCollide = collide ~= false
	part.CanQuery = collide ~= false
	part.CanTouch = false
	part.CastShadow = size.X * size.Y * size.Z > 600
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

function Shape.Cylinder(
	model: Model,
	name: string,
	length: number,
	diameter: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	local part =
		Shape.Part(model, name, Vector3.new(length, diameter, diameter), offset, color, material, collide)
	part.Shape = Enum.PartType.Cylinder
	return part
end

function Shape.Ball(
	model: Model,
	name: string,
	diameter: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	local part = Shape.Part(model, name, Vector3.one * diameter, offset, color, material, collide)
	part.Shape = Enum.PartType.Ball
	return part
end

function Shape.Wedge(
	model: Model,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): WedgePart
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Size = size
	part.CFrame = Shape.Root(model).CFrame * offset
	part.Color = color
	part.Material = material or plastic
	part.Anchored = true
	part.CanTouch = false
	part.CastShadow = size.X * size.Y * size.Z > 600
	part.Parent = model
	return part
end

function Shape.Neon(part: BasePart, color: Color3): BasePart
	part.Material = Enum.Material.Neon
	part.Color = color
	part.CastShadow = false
	return part
end

function Shape.Marker(model: Model, name: string, offset: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = offset
	attachment.Parent = Shape.Root(model)
	return attachment
end

function Shape.Moving(part: BasePart, motion: string, axis: Vector3, range: number, pivot: CFrame)
	part:SetAttribute("Motion", motion)
	part:SetAttribute("Axis", axis)
	part:SetAttribute("Range", range)
	part.PivotOffset = part.CFrame:ToObjectSpace(pivot)
end

function Shape.Find(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

function Shape.Need(model: Model, name: string): BasePart
	local found = Shape.Find(model, name)
	assert(found, `{model.Name} has no part {name}`)
	return found
end

function Shape.Attachment(model: Model, name: string): Attachment?
	local found = Shape.Root(model):FindFirstChild(name)
	return if found and found:IsA("Attachment") then found else nil
end

function Shape.At(model: Model, name: string): CFrame
	local marker = Shape.Attachment(model, name)
	return if marker then marker.WorldCFrame else model:GetPivot()
end

function Shape.Follow(model: Model, name: string, part: BasePart): Attachment
	local existing = Shape.Attachment(model, name)
	local world = if existing then existing.WorldCFrame else part.CFrame
	local marker = existing or Instance.new("Attachment")
	marker.Name = name
	marker.CFrame = part.CFrame:ToObjectSpace(world)
	marker.Parent = part
	return marker
end

function Shape.Numbered(model: Model, prefix: string): { CFrame }
	local list = {}
	local index = 1
	while true do
		local marker = Shape.Attachment(model, prefix .. index)
		if not marker then
			break
		end
		table.insert(list, marker.WorldCFrame)
		index += 1
	end
	return list
end

function Shape.Spawn(
	context: Types.Context,
	name: string,
	cframe: CFrame,
	parent: Instance,
	standIn: (model: Model) -> ()
): Model
	local kit = context.Kit
	if kit and kit.Has(name) then
		local model = kit.Spawn(name, cframe, parent)
		if model then
			model:SetAttribute("Kit", true)
			return model
		end
	end
	local model = Shape.Model(name, cframe)
	standIn(model)
	model.Parent = parent
	return model
end

function Shape.Prompt(
	parent: Instance,
	action: string,
	object: string,
	hold: number,
	range: number,
	triggered: (player: Player) -> ()
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = range
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Triggered:Connect(triggered)
	prompt.Parent = parent
	return prompt
end

function Shape.Sensor(model: Model, name: string, size: Vector3, offset: CFrame): Part
	local part = Shape.Part(model, name, size, offset, Shape.Colors.White, plastic, false)
	part.Transparency = 1
	part.CanTouch = true
	part.CastShadow = false
	return part
end

function Shape.Hide(model: Model, names: { string })
	for _, name in names do
		local part = Shape.Find(model, name)
		if part then
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
		end
	end
end

return Shape
