--!strict

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ModelLibrary = {}
local cache: { [string]: Model } = {}
local waiting: { [string]: { thread } } = {}
local failed: { [string]: boolean } = {}

local function ids(): { [string]: any }
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local module = assets and assets:FindFirstChild("Models")
	if module and module:IsA("ModuleScript") then
		return (require :: any)(module)
	end
	return {}
end

local function find(name: string): string?
	local node: any = ids()
	for piece in string.gmatch(name, "[^/]+") do
		if type(node) ~= "table" then
			return nil
		end
		node = node[piece]
	end
	return if type(node) == "string" then node else nil
end

local function store(): Folder
	local existing = ServerStorage:FindFirstChild("ModelLibrary")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ModelLibrary"
	folder.Parent = ServerStorage
	return folder
end

local function load(name: string): Model?
	local id = find(name)
	local number = id and tonumber(string.match(id, "%d+"))
	if not number then
		return nil
	end
	for attempt = 1, 3 do
		local ok, container = pcall(InsertService.LoadAsset, InsertService, number)
		if ok and container then
			local model = container:FindFirstChildWhichIsA("Model") or container
			model.Name = string.match(name, "[^/]+$") or name
			model.Parent = store()
			if model ~= container then
				container:Destroy()
			end
			return model :: Model
		end
		task.wait(attempt * 2)
	end
	warn(`[ModelLibrary] could not load {name}`)
	return nil
end

function ModelLibrary.Has(name: string): boolean
	return find(name) ~= nil
end

function ModelLibrary.Get(name: string): Model?
	local ready = cache[name]
	if ready then
		return ready
	end
	if failed[name] or not find(name) then
		return nil
	end
	local queue = waiting[name]
	if queue then
		table.insert(queue, coroutine.running())
		coroutine.yield()
		return cache[name]
	end
	waiting[name] = {}
	local model = load(name)
	if model then
		cache[name] = model
	else
		failed[name] = true
	end
	local threads = waiting[name]
	waiting[name] = nil
	for _, thread in threads do
		task.spawn(thread)
	end
	return model
end

function ModelLibrary.Clone(name: string): Model?
	local model = ModelLibrary.Get(name)
	return if model then model:Clone() else nil
end

function ModelLibrary.Replicate(name: string, folderName: string): Model?
	local model = ModelLibrary.Get(name)
	if not model then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(folderName)
	if not folder then
		local made = Instance.new("Folder")
		made.Name = folderName
		made.Parent = ReplicatedStorage
		folder = made
	end
	local target = folder :: Instance
	local existing = target:FindFirstChild(model.Name)
	if existing and existing:IsA("Model") then
		return existing
	end
	local copy = model:Clone()
	copy.Parent = target
	return copy
end

return ModelLibrary
