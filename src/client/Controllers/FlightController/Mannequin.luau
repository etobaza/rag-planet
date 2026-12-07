--!strict

export type Arm = { X: number, Y: number, Z: number, Drop: number, Turn: number }
export type Body = { Parts: { BasePart }, Offsets: { CFrame }, Arms: { Arm }, Lift: number }
export type Limb = { Upper: Vector3, Lower: Vector3, Side: number, Leg: boolean }
export type Figure = { Parts: { BasePart }, Offsets: { CFrame }, Limbs: { Limb } }

local Mannequin = {}
local limbs = {
	LeftArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	RightArm = { "RightUpperArm", "RightLowerArm", "RightHand" },
	LeftLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	RightLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
}
local pieces = { "Head", "UpperTorso", "LowerTorso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local turns = { LeftArm = 1, RightArm = -1, LeftLeg = -1, RightLeg = 1 }
local joints = {
	{ Limb = "LeftArm", Upper = "LeftShoulder", Lower = "LeftElbow", Holder = "UpperTorso", Side = 1 },
	{ Limb = "RightArm", Upper = "RightShoulder", Lower = "RightElbow", Holder = "UpperTorso", Side = -1 },
	{ Limb = "LeftLeg", Upper = "LeftHip", Lower = "LeftKnee", Holder = "LowerTorso", Side = -1 },
	{ Limb = "RightLeg", Upper = "RightHip", Lower = "RightKnee", Holder = "LowerTorso", Side = 1 },
}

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

local function plain(source: BasePart): BasePart
	local copy: BasePart = if source:IsA("MeshPart") and source.HasSkinnedMesh
		then rigid(source)
		else source:Clone()
	for _, child in copy:GetChildren() do
		if not (child:IsA("SurfaceAppearance") or child:IsA("Decal") or child:IsA("DataModelMesh")) then
			child:Destroy()
		end
	end
	copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
	copy.CastShadow = false
	return copy
end

function Mannequin.Build(rig: Model): Body?
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local base = root.CFrame
	local made: Body = { Parts = {}, Offsets = {}, Arms = {}, Lift = 0 }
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
		local copy = plain(first)
		if limbs[name] then
			local middle = (low + high) / 2
			local pivot = high.Y - first.Size.X * 0.4
			copy.Size = Vector3.new(first.Size.X, high.Y - low.Y, first.Size.Z)
			table.insert(made.Offsets, CFrame.new(middle))
			table.insert(
				made.Arms,
				{ X = middle.X, Y = pivot, Z = middle.Z, Drop = middle.Y - pivot, Turn = turns[name] }
			)
		else
			table.insert(made.Offsets, base:ToObjectSpace(first.CFrame))
		end
		table.insert(made.Parts, copy)
	end
	made.Lift = -lowest
	return made
end

local function socket(rig: Model, base: CFrame, holder: string, name: string): Vector3?
	local part = rig:FindFirstChild(holder)
	local found = part and part:FindFirstChild(name)
	if not part or not part:IsA("BasePart") or not found or not found:IsA("Attachment") then
		return nil
	end
	return base:PointToObjectSpace(part.CFrame * found.Position)
end

function Mannequin.Detail(rig: Model): Figure?
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local base = root.CFrame
	local names = { "Head", "UpperTorso", "LowerTorso" }
	local made: Figure = { Parts = {}, Offsets = {}, Limbs = {} }
	for _, joint in joints do
		local chain = limbs[joint.Limb]
		local top = socket(rig, base, joint.Holder, `{joint.Upper}RigAttachment`)
		local middle = socket(rig, base, chain[1], `{joint.Lower}RigAttachment`)
		if not top or not middle then
			return nil
		end
		table.insert(
			made.Limbs,
			{ Upper = top, Lower = middle, Side = joint.Side, Leg = joint.Holder == "LowerTorso" }
		)
		for _, member in chain do
			table.insert(names, member)
		end
	end
	for _, name in names do
		local part = rig:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then
			return nil
		end
		table.insert(made.Parts, plain(part))
		table.insert(made.Offsets, base:ToObjectSpace(part.CFrame))
	end
	return made
end

function Mannequin.Swing(
	body: Body,
	parts: { BasePart },
	root: CFrame,
	angle: number,
	moved: { BasePart },
	frames: { CFrame }
)
	local size = #moved
	local offsets, stiff = body.Offsets, #parts - #body.Arms
	for index = 1, stiff do
		moved[size + index], frames[size + index] = parts[index], root * offsets[index]
	end
	local c, s = math.cos(angle), math.sin(angle)
	for index, arm in body.Arms do
		local at, t, drop = stiff + index, s * arm.Turn, arm.Drop
		moved[size + at] = parts[at]
		frames[size + at] = root
			* CFrame.new(arm.X, arm.Y + drop * c, arm.Z + drop * t, 1, 0, 0, 0, c, -t, 0, t, c)
	end
end

local function hinge(pivot: Vector3, angle: number): CFrame
	local c, s = math.cos(angle), math.sin(angle)
	local y, z = pivot.Y, pivot.Z
	return CFrame.new(0, y - y * c + z * s, z - y * s - z * c, 1, 0, 0, 0, c, -s, 0, s, c)
end

function Mannequin.Stride(
	figure: Figure,
	parts: { BasePart },
	root: CFrame,
	phase: number,
	reach: number,
	moved: { BasePart },
	frames: { CFrame }
)
	local offsets = figure.Offsets
	local size = #moved
	for index = 1, 3 do
		moved[size + index], frames[size + index] = parts[index], root * offsets[index]
	end
	local sway, pace = math.sin(phase), math.cos(phase)
	for index, limb in figure.Limbs do
		local lead = sway * limb.Side
		local upper, lower
		if limb.Leg then
			upper = lead * reach + 0.06
			lower = -0.1 - reach * 1.5 * math.max(0, pace * limb.Side)
		else
			upper = lead * reach * 0.8
			lower = 0.3 + reach * 0.5 * math.max(0, lead)
		end
		local top = root * hinge(limb.Upper, upper)
		local bent = top * hinge(limb.Lower, lower)
		local at = index * 3
		moved[size + at + 1], frames[size + at + 1] = parts[at + 1], top * offsets[at + 1]
		moved[size + at + 2], frames[size + at + 2] = parts[at + 2], bent * offsets[at + 2]
		moved[size + at + 3], frames[size + at + 3] = parts[at + 3], bent * offsets[at + 3]
	end
end

return Mannequin
