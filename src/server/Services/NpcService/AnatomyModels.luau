--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnatomyRig = require(ReplicatedStorage.Sandbox.AnatomyRig)
local ModelLibrary = require(script.Parent.Parent.Parent.Utils.ModelLibrary)

local AnatomyModels = {}
local started = false
local loadsAtOnce = 6

local function storage(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Anatomy")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Anatomy"
	folder.Parent = ReplicatedStorage
	return folder
end

local function load(name: string, folder: Folder)
	local source = ModelLibrary.Clone("Anatomy/" .. name)
	if not source then
		return
	end
	local mesh = source:FindFirstChildWhichIsA("MeshPart", true)
	if mesh then
		mesh.Name = name
		mesh.Anchored = true
		mesh.CanCollide = false
		mesh.CanQuery = false
		mesh.CanTouch = false
		mesh.Massless = true
		mesh.CastShadow = false
		mesh.Material = Enum.Material.SmoothPlastic
		mesh.CFrame = CFrame.identity
		mesh.Parent = folder
	end
	source:Destroy()
end

function AnatomyModels.Preload()
	if started then
		return
	end
	started = true
	local folder = storage()
	local names: { string } = {}
	for name in AnatomyRig do
		table.insert(names, name)
	end
	table.sort(names)
	local cursor = 0
	for _ = 1, loadsAtOnce do
		task.spawn(function()
			while cursor < #names do
				cursor += 1
				load(names[cursor], folder)
			end
		end)
	end
end

return AnatomyModels
