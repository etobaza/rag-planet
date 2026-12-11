--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Rescue)
local Kit = require(ReplicatedStorage.Rescue.Kit)
local ModelLibrary = require(script.Parent.Parent.Parent.Utils.ModelLibrary)

local Gear = {}
local ready: { [string]: Model } = {}

local function prepare(name: string, model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
			part.CastShadow = false
		end
	end
	ready[name] = model
end

function Gear.Preload()
	local names = table.clone(Config.Gear.Crew)
	for _, name in Config.Gear.Staff do
		if not table.find(names, name) then
			table.insert(names, name)
		end
	end
	table.insert(names, Config.Gear.Stretcher)
	for _, name in names do
		local key = `{Config.Kit}/{name}`
		if not ModelLibrary.Has(key) then
			continue
		end
		task.spawn(function()
			local model = ModelLibrary.Get(key)
			if model then
				prepare(name, model)
			end
		end)
	end
end

local function wear(model: Model, holder: Model, name: string)
	local entry = Kit[name]
	local template = ready[name]
	local mount = if entry and entry.Mount then model:FindFirstChild(entry.Mount) else nil
	if not template or not mount or not mount:IsA("BasePart") then
		return
	end
	local pivot = template:GetPivot()
	local offset = entry.Offset or CFrame.identity
	for _, source in template:GetDescendants() do
		if source:IsA("BasePart") then
			local part = source:Clone()
			local hold = offset * pivot:ToObjectSpace(source.CFrame)
			part.Anchored = false
			part.CFrame = mount.CFrame * hold
			local weld = Instance.new("Weld")
			weld.Part0 = mount
			weld.Part1 = part
			weld.C0 = hold
			weld.Parent = part
			part.Parent = holder
		end
	end
end

function Gear.Dress(model: Model, names: { string })
	local holder = Instance.new("Model")
	holder.Name = "Gear"
	for _, name in names do
		wear(model, holder, name)
	end
	holder.Parent = model
end

function Gear.Prop(name: string, at: CFrame, parent: Instance): Model?
	local template = ready[name]
	if not template then
		return nil
	end
	local model = template:Clone()
	model:PivotTo(at)
	model.Parent = parent
	return model
end

return Gear
