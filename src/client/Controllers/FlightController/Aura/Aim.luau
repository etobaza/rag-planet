--!strict

local Aim = {}

local function side(axis: Vector3): Vector3
	local cross = axis:Cross(Vector3.yAxis)
	if cross.Magnitude < 0.05 then
		cross = axis:Cross(Vector3.xAxis)
	end
	return cross.Unit
end

function Aim.Facing(at: Vector3, direction: Vector3): CFrame
	local right = side(direction)
	return CFrame.fromMatrix(at, right, right:Cross(direction), -direction)
end

function Aim.Around(at: Vector3, axis: Vector3): CFrame
	return CFrame.fromMatrix(at, side(axis), axis)
end

function Aim.Approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

function Aim.Ramp(low: number, high: number, value: number): number
	local t = math.clamp((value - low) / (high - low), 0, 1)
	return t * t * (3 - 2 * t)
end

return table.freeze(Aim)
