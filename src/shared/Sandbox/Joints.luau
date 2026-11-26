--!strict

export type Kind = Motor6D | AnimationConstraint

export type Joint = {
	Instance: Kind,
	Part0: BasePart,
	Part1: BasePart,
	C0: CFrame,
	C1: CFrame,
}

local Joints = {}

function Joints.Of(item: Instance): Joint?
	if item:IsA("Motor6D") then
		local part0, part1 = item.Part0, item.Part1
		if part0 and part1 then
			return { Instance = item, Part0 = part0, Part1 = part1, C0 = item.C0, C1 = item.C1 }
		end
	elseif item:IsA("AnimationConstraint") then
		local from, to = item.Attachment0, item.Attachment1
		local part0 = from and from.Parent
		local part1 = to and to.Parent
		if from and to and part0 and part1 and part0:IsA("BasePart") and part1:IsA("BasePart") then
			return { Instance = item, Part0 = part0, Part1 = part1, C0 = from.CFrame, C1 = to.CFrame }
		end
	end
	return nil
end

function Joints.Find(model: Model, part: string, name: string): Joint?
	local holder = model:FindFirstChild(part)
	local found = holder and holder:FindFirstChild(name)
	return if found then Joints.Of(found) else nil
end

function Joints.Get(joint: Joint): CFrame
	return joint.Instance.Transform
end

function Joints.Set(joint: Joint, value: CFrame)
	local item = joint.Instance
	if item:IsA("Motor6D") then
		item.Transform = value
		return
	end
	(item :: AnimationConstraint).Transform = value
end

function Joints.Enable(item: Kind, on: boolean)
	if item:IsA("Motor6D") then
		item.Enabled = on
		return
	end
	(item :: AnimationConstraint).Enabled = on
end

return table.freeze(Joints)
