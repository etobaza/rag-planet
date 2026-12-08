--!strict

local Config = require("../Config/Law")

local Shield = { Part = "Shield_Frame" }
local down: { [string]: boolean } = { Down = true, Dead = true, Held = true, Frozen = true }
local open: { [string]: boolean } =
	{ LeftLowerLeg = true, RightLowerLeg = true, LeftFoot = true, RightFoot = true }

function Shield.Covers(facing: Vector3, direction: Vector3): boolean
	local flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude < 1e-3 or direction.Magnitude < 1e-3 then
		return false
	end
	return -direction.Unit:Dot(flat.Unit) > Config.Block.Arc
end

function Shield.Blocks(model: Model, part: BasePart, direction: Vector3): boolean
	local gear = model:FindFirstChild("Gear")
	local mode = model:GetAttribute("Mode")
	if
		not gear
		or not gear:FindFirstChild(Shield.Part)
		or open[part.Name]
		or (type(mode) == "string" and down[mode])
	then
		return false
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	return root ~= nil and root:IsA("BasePart") and Shield.Covers(root.CFrame.LookVector, direction)
end

return table.freeze(Shield)
