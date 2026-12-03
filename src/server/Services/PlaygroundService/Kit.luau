--!strict

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Textures = require(ReplicatedStorage.Assets.Images).Playground :: { [string]: string }
local PlaygroundKit = require(ReplicatedStorage.Sandbox.PlaygroundKit)
local ModelLibrary = require(script.Parent.Parent.Parent.Utils.ModelLibrary)

export type Entry = PlaygroundKit.Entry

local Kit = {}
local group = "Playground"
local templates: { [string]: Model } = {}
local groupReady = false

local function ensureGroup()
	if groupReady then
		return
	end
	groupReady = true
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
end

local function quiet(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

local function makeRoot(): Part
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.Transparency = 1
	root.Anchored = true
	root.CastShadow = false
	root.CFrame = CFrame.identity
	quiet(root)
	return root
end

local function meshesOf(source: Model, name: string): { [string]: MeshPart }
	local found: { [string]: MeshPart } = {}
	local prefix = name .. "_"
	for _, item in source:GetDescendants() do
		if item:IsA("MeshPart") then
			local short = if string.sub(item.Name, 1, #prefix) == prefix
				then string.sub(item.Name, #prefix + 1)
				else item.Name
			found[short] = item
		end
	end
	return found
end

local function dress(part: MeshPart, spec: PlaygroundKit.Part)
	part.Anchored = true
	part.Material = spec.Material
	part.Color = spec.Color
	local texture = spec.Texture
	if texture then
		part.TextureID = Textures[texture]
	end
	part.Transparency = spec.Transparency or 0
	part.CastShadow = spec.Shadow
	part.CollisionGroup = group
	if spec.Collide == "Mesh" then
		part.CanCollide = true
		part.CanQuery = true
		part.CanTouch = false
	else
		quiet(part)
	end
	local pivot, axis = spec.Pivot, spec.Axis
	if spec.Motion and pivot and axis then
		part.PivotOffset = part.CFrame:ToObjectSpace(CFrame.new(pivot))
		part:SetAttribute("Motion", spec.Motion)
		part:SetAttribute("Axis", axis)
		part:SetAttribute("Range", spec.Range or 0)
	end
end

local function addBox(model: Model, owner: BasePart, box: PlaygroundKit.Box)
	local part = Instance.new("Part")
	part.Name = "Collision"
	part.Size = box.Size
	part.CFrame = box.CFrame
	part.Transparency = 1
	part.CastShadow = false
	part.CanCollide = true
	part.CanQuery = true
	part.CanTouch = false
	part.Anchored = false
	part.Massless = true
	part.CollisionGroup = group
	part:SetAttribute("Owner", box.Owner)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = owner
	weld.Part1 = part
	weld.Parent = part
	part.Parent = model
end

local function fadeOf(info: Entry): number?
	if info.Fade then
		return info.Fade
	end
	local extent = math.max(info.Size.X, info.Size.Y, info.Size.Z)
	return if extent >= 40 then nil else math.clamp(extent * 60, 80, 1000)
end

local function prepare(name: string, info: Entry, source: Model): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local root = makeRoot()
	root.Parent = model
	model.PrimaryPart = root
	local meshes = meshesOf(source, name)
	local made: { [string]: MeshPart } = {}
	for partName, spec in info.Parts do
		local mesh = meshes[partName]
		if not mesh then
			warn(`[Kit] {name} asset has no mesh for part {partName}; re-sync the Playground models`)
			continue
		end
		local part = mesh:Clone()
		part.Name = partName
		part.CFrame = CFrame.new(spec.Center) * mesh.CFrame.Rotation
		dress(part, spec)
		part.Parent = model
		made[partName] = part
	end
	for _, box in info.Boxes do
		local owner = made[box.Owner]
		if owner then
			addBox(model, owner, box)
		end
	end
	for markerName, cframe in info.Markers do
		local attachment = Instance.new("Attachment")
		attachment.Name = markerName
		attachment.CFrame = cframe
		attachment.Parent = root
	end
	model:SetAttribute("KitName", name)
	model:SetAttribute("Fade", fadeOf(info))
	if info.Breakable then
		model:SetAttribute("Breakable", true)
	end
	model.WorldPivot = CFrame.identity
	return model
end

local function template(name: string): Model?
	local ready = templates[name]
	if ready then
		return ready
	end
	local info = PlaygroundKit[name]
	if not info then
		warn(`[Kit] unknown model {name}`)
		return nil
	end
	local source = ModelLibrary.Get("Playground/" .. name)
	if not source then
		return nil
	end
	ready = templates[name]
	if ready then
		return ready
	end
	ensureGroup()
	local made = prepare(name, info, source)
	templates[name] = made
	return made
end

function Kit.Has(name: string): boolean
	return PlaygroundKit[name] ~= nil and ModelLibrary.Has("Playground/" .. name)
end

function Kit.Info(name: string): Entry?
	return PlaygroundKit[name]
end

function Kit.Preload(names: { string })
	for _, name in names do
		task.spawn(template, name)
	end
end

function Kit.Spawn(name: string, cframe: CFrame, parent: Instance): Model?
	local source = template(name)
	if not source then
		return nil
	end
	local model = source:Clone()
	model:PivotTo(cframe)
	model.Parent = parent
	return model
end

return Kit
