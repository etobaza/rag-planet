--!strict

local Types = require(script.Parent.Types)

type View = Types.View

local Gait = {}
local tau = math.pi * 2

function Gait.Ease(view: View, name: string, target: number, rate: number, dt: number): number
	local params = view.Params
	local current = params[name] or target
	local next = current + (target - current) * math.min(1, rate * dt)
	params[name] = next
	return next
end

function Gait.Get(view: View, name: string): number
	return view.Params[name] or 0
end

function Gait.Advance(view: View, dt: number, stride: number): number
	view.Phase = (view.Phase + view.Speed * dt / math.max(0.1, stride * view.Rig.Scale)) % 1
	return view.Phase * tau
end

function Gait.Swing(phase: number, offset: number, amount: number): number
	return math.sin(phase + offset) * amount
end

function Gait.Lift(phase: number, offset: number): number
	return math.max(0, math.sin(phase + offset))
end

function Gait.Set(view: View, name: string, rotation: CFrame)
	local index = view.Rig.Index[name]
	if index then
		view.Locals[index] = rotation
	end
end

function Gait.Look(view: View, name: string, yawLimit: number, pitchLimit: number): (number, number)
	local look = view.Look
	local index = view.Rig.Index[name]
	if not look or not index then
		return 0, 0
	end
	local joint = view.Root * view.Rig.Joints[index]
	local offset = view.Root:VectorToObjectSpace(look - joint)
	local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
	if flat < 0.2 then
		return 0, 0
	end
	local yaw = math.atan2(-offset.X, -offset.Z)
	local pitch = math.atan2(offset.Y, flat)
	return math.clamp(yaw, -yawLimit, yawLimit), math.clamp(pitch, -pitchLimit, pitchLimit)
end

function Gait.Clear(view: View)
	for index in view.Locals do
		view.Locals[index] = CFrame.identity
	end
	view.Body = CFrame.identity
	view.Lift = 0
end

function Gait.Pivot(view: View, rotation: CFrame): CFrame
	local joint = view.Rig.Joints[1]
	return CFrame.new(joint) * rotation * CFrame.new(-joint)
end

function Gait.Pulse(t: number, every: number, width: number): number
	if every <= 0 then
		return 0
	end
	local phase = (t % every) / every
	return if phase < width then math.sin(phase / width * math.pi) else 0
end

function Gait.Window(t: number, from: number, to: number): number
	if t <= from or t >= to then
		return 0
	end
	return math.sin((t - from) / (to - from) * math.pi)
end

return Gait
