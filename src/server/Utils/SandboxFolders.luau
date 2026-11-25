--!strict

local SandboxFolders = {}

function SandboxFolders.Root(): Folder
	local existing = workspace:FindFirstChild("Sandbox")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local root = Instance.new("Folder")
	root.Name = "Sandbox"
	root.Parent = workspace
	return root
end

function SandboxFolders.Get(name: string): Folder
	local root = SandboxFolders.Root()
	local existing = root:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = root
	return folder
end

return SandboxFolders
