--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AnatomyRig = require("./AnatomyRig")
local Innards = require("./Innards")

local InnardParts = {}

local flip = CFrame.Angles(0, math.pi, 0)
local bone: { [string]: Color3 } = {
	["."] = Color3.fromRGB(220, 214, 200),
	h = Color3.fromRGB(255, 178, 92),
	b = Color3.fromRGB(245, 160, 48),
	s = Color3.fromRGB(212, 106, 18),
}
local organ: { [string]: Color3 } = {
	["."] = Color3.fromRGB(126, 139, 134),
	h = Color3.fromRGB(255, 178, 92),
	b = Color3.fromRGB(242, 122, 34),
	s = Color3.fromRGB(242, 122, 34),
}

local function template(name: string): BasePart?
	local store = ReplicatedStorage:FindFirstChild("Anatomy")
	local found = store and store:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function standIn(size: Vector3): BasePart
	local part = Instance.new("Part")
	part.Size = size
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

function InnardParts.Make(slot: Innards.Slot, scale: number, code: string?): (BasePart, CFrame, string)
	local name = Innards.Mesh(slot.Piece, code or Innards.Ok)
	local piece = AnatomyRig[name]
	local source = template(name)
	local part: BasePart
	local turn = CFrame.identity
	if source then
		part = source:Clone()
		part.Size = source.Size * scale
		turn = source.CFrame.Rotation
	else
		part = standIn(piece.Size * scale)
	end
	part.Name = slot.Name
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	local offset = CFrame.new(piece.Center * scale) * turn
	return part, if slot.Flip then flip * offset else offset, name
end

function InnardParts.Color(kind: string, code: string): Color3
	local map = if kind == "Bone" then bone else organ
	return map[code] or map["."]
end

return table.freeze(InnardParts)
