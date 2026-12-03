--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ModelLibrary = require(script.Parent.Parent.Parent.Utils.ModelLibrary)
local ToolRigs = require(ReplicatedStorage.Sandbox.ToolRigs)

local ToolModels = {}

local loadsAtOnce = 6
local driftLimit = 0.05
local started = false

local function storage(): Folder
	local existing = ReplicatedStorage:FindFirstChild("ToolModels")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ToolModels"
	folder.Parent = ReplicatedStorage
	return folder
end

local function roleOf(name: string): string
	return string.match(name, "_(%w+)$") or name
end

local function attach(handle: BasePart, frame: CFrame, name: string, at: CFrame)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = handle.CFrame:ToObjectSpace(frame * at)
	attachment.Parent = handle
end

local function dress(part: BasePart, look: ToolRigs.Part)
	part.Material = if look.Material == Enum.Material.Glass
		then Enum.Material.SmoothPlastic
		else look.Material
	part.Color = look.Color
	part.Transparency = look.Transparency or 0
	part.CastShadow = look.Shadow
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	if look.Gold then
		part:SetAttribute("Gold", look.Gold)
	end
end

local function join(handle: BasePart, part: BasePart, look: ToolRigs.Part)
	if look.Spin or look.Slide then
		local pivot = CFrame.new(part.Position)
		local motor = Instance.new("Motor6D")
		motor.Name = part.Name
		motor.Part0 = handle
		motor.Part1 = part
		motor.C0 = handle.CFrame:ToObjectSpace(pivot)
		motor.C1 = part.CFrame:ToObjectSpace(pivot)
		motor.Parent = part
		return
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
end

local function collect(source: Model, key: string, rig: ToolRigs.Rig): ({ [string]: BasePart }, Vector3?)
	local parts: { [string]: BasePart } = {}
	local sum = Vector3.zero
	local count = 0
	for _, item in source:GetDescendants() do
		if item:IsA("BasePart") then
			local role = roleOf(item.Name)
			local look = rig.Parts[role]
			if look and not parts[role] then
				parts[role] = item
				sum += item.Position - look.Center
				count += 1
			else
				warn(`[ToolModels] {key}: unexpected part {item.Name}`)
			end
		end
	end
	if count == 0 or not parts.Handle then
		return parts, nil
	end
	local origin = sum / count
	for role, part in parts do
		if (part.Position - rig.Parts[role].Center - origin).Magnitude > driftLimit then
			warn(`[ToolModels] {key}: {role} is not where ToolRigs puts it; check the import axes`)
			break
		end
	end
	return parts, origin
end

local function finish(key: string, source: Model, rig: ToolRigs.Rig): Model?
	local parts, origin = collect(source, key, rig)
	if not origin then
		warn(`[ToolModels] {key}: no Handle mesh in the asset`)
		return nil
	end
	local model = Instance.new("Model")
	model.Name = key
	local handle = parts.Handle
	local frame = CFrame.new(origin)
	for role, part in parts do
		part.Name = role
		dress(part, rig.Parts[role])
		part.Parent = model
	end
	for role, part in parts do
		if part ~= handle then
			join(handle, part, rig.Parts[role])
		end
	end
	local points: { [string]: CFrame? } = {
		Grip = rig.Grip,
		Muzzle = rig.Muzzle,
		Tip = rig.Tip,
		Base = rig.Base,
		Support = rig.Support,
		Sight = rig.Sight,
		Eject = rig.Eject,
		Spark = rig.Spark,
		Back = rig.Back,
	}
	for name, at in points do
		attach(handle, frame, name, at :: CFrame)
	end
	model.PrimaryPart = handle
	handle.PivotOffset = handle.CFrame:ToObjectSpace(frame * rig.Grip)
	model:PivotTo(CFrame.identity)
	return model
end

local function load(key: string, folder: Folder, loaded: (key: string) -> ())
	if folder:FindFirstChild(key) then
		return
	end
	local source = ModelLibrary.Clone("Tools/" .. key)
	if not source then
		return
	end
	local model = finish(key, source, ToolRigs[key])
	source:Destroy()
	if model then
		model.Parent = folder
		loaded(key)
	end
end

function ToolModels.Preload(loaded: (key: string) -> ())
	if started then
		return
	end
	started = true
	local folder = storage()
	local queue: { string } = {}
	local missing: { string } = {}
	for key in ToolRigs do
		if ModelLibrary.Has("Tools/" .. key) then
			table.insert(queue, key)
		else
			table.insert(missing, key)
		end
	end
	table.sort(queue)
	if #missing > 0 then
		table.sort(missing)
		warn(`[ToolModels] no published model for {table.concat(missing, ", ")}`)
	end
	local index = 0
	local function worker()
		while true do
			index += 1
			local key = queue[index]
			if not key then
				return
			end
			load(key, folder, loaded)
		end
	end
	for _ = 1, math.min(loadsAtOnce, #queue) do
		task.spawn(worker)
	end
end

return ToolModels
