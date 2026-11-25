--!strict

local Types = require(script.Parent.Parent.Types)
local SandboxTypes = require(script.Parent.Parent.Parent.SandboxController.Types)

type State = Types.State
export type Context = SandboxTypes.Context

local Common = {}

function Common.Aim(context: Context, range: number): (Vector3, Vector3, Vector3, RaycastResult?)
	local origin, direction = context.Aim()
	local hit = context.Target(range)
	local muzzle = context.Muzzle()
	local point = if hit then hit.Position else origin + direction * (range + (muzzle - origin).Magnitude)
	local offset = point - muzzle
	local aim = if offset.Magnitude > 0.5 then offset.Unit else direction
	return muzzle, aim, point, hit
end

function Common.Body(part: Instance?): Model?
	local model = part and part:FindFirstAncestorOfClass("Model")
	while model do
		if model:GetAttribute("Npc") ~= nil then
			return model
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return nil
end

function Common.Loose(part: Instance?): boolean
	local sandbox = workspace:FindFirstChild("Sandbox")
	return part ~= nil
		and part:IsA("BasePart")
		and not part.Anchored
		and sandbox ~= nil
		and part:IsDescendantOf(sandbox)
end

function Common.Ready(state: State, seconds: number): boolean
	local hold = state.Hold
	if state.Now < hold.Next then
		return false
	end
	hold.Next = state.Now + seconds
	return true
end

function Common.Point(state: State, muzzle: Vector3, direction: Vector3)
	state.Nozzle.WorldCFrame = CFrame.lookAlong(muzzle, direction)
end

return Common
