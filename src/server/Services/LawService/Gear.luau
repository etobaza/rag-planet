--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Law)
local Kit = require(ReplicatedStorage.Law.Kit)
local Shield = require(ReplicatedStorage.Law.Shield)
local ModelLibrary = require(script.Parent.Parent.Parent.Utils.ModelLibrary)
local Folders = require(script.Parent.Parent.Parent.Utils.SandboxFolders)

local Gear = {}
local ready: { [string]: Model } = {}
local painted = table.freeze({ Body = true, Mesh = true })
local arm = table.freeze({ LeftUpperArm = true, LeftLowerArm = true, LeftHand = true })

local function prepare(name: string, entry: Kit.Entry, model: Model)
	local roles: { [string]: string } = {}
	for _, part in entry.Parts do
		roles[part.Name] = part.Role
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local role = roles[part.Name]
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
			part.CastShadow = false
			part.Material = Enum.Material.SmoothPlastic
			part.Color = if entry.Paint and painted[role] then entry.Paint else Color3.new(1, 1, 1)
			part.Transparency = if role == "Window" then 0.5 else 0
		end
	end
	ready[name] = model
end

function Gear.Preload()
	for name, entry in Kit do
		if entry.Kind == "vehicle" then
			continue
		end
		task.spawn(function()
			local key = "Law/" .. name
			if entry.Mount == nil then
				ModelLibrary.Replicate(key, "LawModels")
				return
			end
			local model = ModelLibrary.Get(key)
			if model then
				prepare(name, entry, model)
			end
		end)
	end
end

function Gear.Size(name: string): Vector3
	return Kit[name].Size
end

local function wear(model: Model, holder: Model, name: string, on: string?, at: CFrame?)
	local entry = Kit[name]
	local template = ready[name]
	local mount = if entry then model:FindFirstChild(on or entry.Mount or "") else nil
	if not template or not entry or not mount or not mount:IsA("BasePart") then
		return
	end
	local pivot = template:GetPivot()
	local offset = at or entry.Offset or CFrame.identity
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

local function shed(holder: Model)
	local frame = holder:FindFirstChild(Shield.Part)
	if not frame or not frame:IsA("BasePart") then
		return
	end
	for _, part in holder:GetChildren() do
		if part ~= frame and string.find(part.Name, "Shield", 1, true) then
			part:Destroy()
		end
	end
	local weld = frame:FindFirstChildOfClass("Weld")
	if weld then
		weld:Destroy()
	end
	frame.Massless = false
	frame.CanCollide = true
	frame.CollisionGroup = "SandboxDebris"
	frame.Parent = Folders.Get("Loose")
	frame:SetNetworkOwner(nil)
	frame.AssemblyLinearVelocity = frame.CFrame.LookVector * 6 + Vector3.yAxis * 8
	frame.AssemblyAngularVelocity = frame.CFrame.RightVector * -5
	Debris:AddItem(frame, Config.Block.Loose)
end

function Gear.Struck(model: Model): boolean
	local holder = model:FindFirstChild("Gear")
	if not holder or not holder:IsA("Model") or not holder:FindFirstChild(Shield.Part) then
		return false
	end
	local blocked = holder:GetAttribute("Blocked")
	local count = (if type(blocked) == "number" then blocked else 0) + 1
	if count < Config.Block.Hits then
		holder:SetAttribute("Blocked", count)
		return false
	end
	shed(holder)
	return true
end

function Gear.Dress(model: Model, row: Config.Unit)
	local holder = Instance.new("Model")
	holder.Name = "Gear"
	for _, name in row.Gear do
		wear(model, holder, name)
	end
	if row.Shield then
		local block = Config.Block
		wear(model, holder, "Shield", block.Mount, CFrame.new(block.Hold[1], block.Hold[2], block.Hold[3]))
		model.ChildRemoved:Connect(function(child: Instance)
			if arm[child.Name] then
				shed(holder)
			end
		end)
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
