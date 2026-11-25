--!strict

type Plume = { Recipe: string, Rate: number }
type Entry = {
	Host: BasePart,
	Offset: CFrame,
	Plumes: { Plume },
	Slots: { any },
	Attached: boolean,
}

local Smoulder = {}
local reach = 260
local upward = CFrame.Angles(math.pi / 2, 0, 0)
local wreck: { Plume } = { { Recipe = "Smoke", Rate = 6 }, { Recipe = "Embers", Rate = 5 } }
local smoking: { Plume } = { { Recipe = "Smoke", Rate = 2.5 } }
local fuse: { Plume } = { { Recipe = "Embers", Rate = 10 }, { Recipe = "Smoke", Rate = 1.5 } }
local entries: { [Model]: Entry } = {}
local peaks: { [Model]: number } = {}
local fx: any = nil
local generation = 0
local looping = false

local function fusing(model: Model): boolean
	local health = model:GetAttribute("Health")
	if model:GetAttribute("Explosive") ~= true or type(health) ~= "number" then
		return false
	end
	local peak = math.max(peaks[model] or 0, health)
	peaks[model] = peak
	return health > 0 and health < peak * 0.98
end

local function plumesFor(model: Model): { Plume }?
	if model:GetAttribute("Wrecked") == true then
		return wreck
	elseif model:GetAttribute("Smoking") == true then
		return smoking
	end
	return if fusing(model) then fuse else nil
end

local function biggest(model: Model): BasePart?
	local best, volume = nil, -1
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= model.PrimaryPart then
			local size = child.Size.X * child.Size.Y * child.Size.Z
			if size > volume then
				best, volume = child, size
			end
		end
	end
	return best
end

local function spot(model: Model): (BasePart?, CFrame)
	if model:GetAttribute("Explosive") == true then
		local part = biggest(model)
		if not part then
			return nil, CFrame.identity
		end
		local half = part.CFrame:VectorToObjectSpace(Vector3.yAxis):Abs():Dot(part.Size) / 2
		return part, part.CFrame:ToObjectSpace(CFrame.new(part.Position + Vector3.new(0, half, 0)) * upward)
	end
	local root = model.PrimaryPart
	if not root then
		return nil, CFrame.identity
	end
	local box, size = model:GetBoundingBox()
	return root, root.CFrame:ToObjectSpace(CFrame.new(box.Position + Vector3.new(0, size.Y / 2, 0)) * upward)
end

local function eye(): Vector3?
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil
end

local function near(entry: Entry, at: Vector3?): boolean
	return at ~= nil and entry.Host.Parent ~= nil and (entry.Host.Position - at).Magnitude < reach
end

local function attach(entry: Entry)
	for _, plume in entry.Plumes do
		local slot = fx:Hold(plume.Recipe, entry.Host, entry.Offset, plume.Rate)
		if slot then
			table.insert(entry.Slots, slot)
		end
	end
	entry.Attached = true
end

local function detach(entry: Entry)
	for _, slot in entry.Slots do
		fx:Free(slot)
	end
	table.clear(entry.Slots)
	entry.Attached = false
end

local function remove(model: Model)
	local entry = entries[model]
	if entry then
		entries[model] = nil
		detach(entry)
	end
end

local function sweep()
	local at = eye()
	for model, entry in entries do
		if model.Parent == nil or entry.Host.Parent == nil then
			remove(model)
		elseif near(entry, at) ~= entry.Attached then
			if entry.Attached then
				detach(entry)
			else
				attach(entry)
			end
		end
	end
end

local function run()
	if looping then
		return
	end
	looping = true
	generation += 1
	local mine = generation
	task.spawn(function()
		while generation == mine and next(entries) ~= nil do
			task.wait(1)
			if generation == mine then
				sweep()
			end
		end
		if generation == mine then
			looping = false
		end
	end)
end

function Smoulder.Bind(controller: any)
	fx = controller
end

function Smoulder.Refresh(model: Model)
	if not fx then
		return
	end
	local plumes = plumesFor(model)
	local entry = entries[model]
	if entry and entry.Plumes == plumes then
		return
	end
	remove(model)
	if not plumes then
		return
	end
	local host, offset = spot(model)
	if not host then
		return
	end
	local made: Entry = { Host = host, Offset = offset, Plumes = plumes, Slots = {}, Attached = false }
	entries[model] = made
	if near(made, eye()) then
		attach(made)
	end
	run()
end

function Smoulder.Forget(model: Model)
	remove(model)
	peaks[model] = nil
end

function Smoulder.Clear()
	generation += 1
	looping = false
	for model in entries do
		remove(model)
	end
	table.clear(peaks)
end

return Smoulder
