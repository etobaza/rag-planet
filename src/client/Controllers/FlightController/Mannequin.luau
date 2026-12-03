--!strict

export type Body = { Parts: { BasePart }, Offsets: { CFrame }, Pivots: { Vector3 }, Lift: number }

local Mannequin = {}
local limbs = {
	LeftArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	RightArm = { "RightUpperArm", "RightLowerArm", "RightHand" },
	LeftLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	RightLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
}
local pieces = { "Head", "UpperTorso", "LowerTorso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local function corners(base: CFrame, part: BasePart, visit: (point: Vector3) -> ())
	local half = part.Size / 2
	for _, sign in
		{ Vector3.new(1, 1, 1), Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, 1, -1) }
	do
		visit(base:PointToObjectSpace((part.CFrame * CFrame.new(half * sign)).Position))
	end
end

local function rigid(source: MeshPart): BasePart
	local copy = Instance.new("Part")
	copy.Name = source.Name
	copy.Size, copy.CFrame = source.Size, source.CFrame
	copy.Color, copy.Material, copy.Reflectance = source.Color, source.Material, source.Reflectance
	local skin = source:FindFirstChildOfClass("SurfaceAppearance")
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = source.MeshId
	mesh.TextureId = if skin then skin.ColorMapContent.Uri or "" else source.TextureID
	mesh.Scale = source.Size / source.MeshSize
	mesh.VertexColor = Vector3.new(source.Color.R, source.Color.G, source.Color.B)
	mesh.Parent = copy
	return copy
end

function Mannequin.Build(rig: Model): Body?
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local base = root.CFrame
	local made: Body = { Parts = {}, Offsets = {}, Pivots = {}, Lift = 0 }
	local lowest = 0
	for _, name in pieces do
		local chain = limbs[name] or { name }
		local first = rig:FindFirstChild(chain[1])
		if not first or not first:IsA("BasePart") then
			return nil
		end
		local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, member in chain do
			local part = rig:FindFirstChild(member)
			if part and part:IsA("BasePart") then
				corners(base, part, function(point)
					low, high = low:Min(point), high:Max(point)
				end)
			end
		end
		lowest = math.min(lowest, low.Y)
		local copy: BasePart = if first:IsA("MeshPart") and first.HasSkinnedMesh
			then rigid(first)
			else first:Clone()
		for _, child in copy:GetChildren() do
			if not (child:IsA("SurfaceAppearance") or child:IsA("Decal") or child:IsA("DataModelMesh")) then
				child:Destroy()
			end
		end
		copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
		copy.CastShadow = false
		if limbs[name] then
			local middle = (low + high) / 2
			copy.Size = Vector3.new(first.Size.X, high.Y - low.Y, first.Size.Z)
			table.insert(made.Offsets, CFrame.new(middle))
			table.insert(made.Pivots, Vector3.new(middle.X, high.Y - first.Size.X * 0.4, middle.Z))
		else
			table.insert(made.Offsets, base:ToObjectSpace(first.CFrame))
			table.insert(made.Pivots, Vector3.zero)
		end
		table.insert(made.Parts, copy)
	end
	made.Lift = -lowest
	return made
end

return Mannequin
