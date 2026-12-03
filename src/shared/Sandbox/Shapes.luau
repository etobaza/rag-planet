--!strict

local Joints = require(script.Parent.Joints)

export type Shape = { Width: number, Depth: number, Limb: number, Scale: number }

local Shapes = {}

local torsos: { [string]: boolean } = { UpperTorso = true, LowerTorso = true }

local function factor(part: BasePart, shape: Shape): Vector3?
	if part.Name == "HumanoidRootPart" or part.Name == "Head" then
		return nil
	elseif torsos[part.Name] then
		return Vector3.new(shape.Width, 1, shape.Depth)
	end
	return Vector3.new(shape.Limb, 1, shape.Limb)
end

local function scaled(frame: CFrame, by: Vector3?): CFrame
	return if by then frame.Rotation + frame.Position * by else frame
end

local function stretch(item: Instance, name: string, by: Vector3)
	local stored = item:FindFirstChild(name)
	if stored and stored:IsA("Vector3Value") then
		stored.Value *= by
	end
end

function Shapes.Apply(model: Model, shape: Shape)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	if shape.Width == 1 and shape.Depth == 1 and shape.Limb == 1 then
		return
	end
	local factors: { [Instance]: Vector3 } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local by = factor(item, shape)
			if by then
				factors[item] = by
				item.Size *= by
				stretch(item, "OriginalSize", by)
			end
		end
	end
	for _, item in model:GetDescendants() do
		local parent = item.Parent
		if item:IsA("Attachment") and parent then
			local by = factors[parent]
			if by then
				item.Position *= by
				stretch(item, "OriginalPosition", by)
			end
		elseif item:IsA("Motor6D") then
			item.C0 = scaled(item.C0, item.Part0 and factors[item.Part0])
			item.C1 = scaled(item.C1, item.Part1 and factors[item.Part1])
		end
	end
	local joints: { Joints.Joint } = {}
	local placed: { [BasePart]: boolean } = { [root] = true }
	for _, item in model:GetDescendants() do
		local joint = Joints.Of(item)
		if joint and item.Name == "Root" then
			placed[joint.Part1] = true
		elseif joint then
			table.insert(joints, joint)
		end
	end
	local moved = true
	while moved do
		moved = false
		for _, joint in joints do
			if placed[joint.Part0] and not placed[joint.Part1] then
				joint.Part1.CFrame = joint.Part0.CFrame * joint.C0 * joint.C1:Inverse()
				placed[joint.Part1] = true
				moved = true
			end
		end
	end
end

return table.freeze(Shapes)
