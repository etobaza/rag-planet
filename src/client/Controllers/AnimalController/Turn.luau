--!strict

export type Axis = { Value: number, Speed: number }

local Turn = {}

function Turn.New(): Axis
	return { Value = 0, Speed = 0 }
end

function Turn.Step(axis: Axis, target: number, omega: number, limit: number, dt: number): number
	if dt <= 0 then
		return axis.Value
	end
	local change = axis.Value - target
	local decay = math.exp(-omega * dt)
	local push = (axis.Speed + omega * change) * dt
	local speed = math.clamp((axis.Speed - omega * push) * decay, -limit, limit)
	local value = target + (change + push) * decay
	local step = math.clamp(value - axis.Value, -limit * dt, limit * dt)
	axis.Value += step
	axis.Speed = speed
	return axis.Value
end

function Turn.Omega(axis: Axis, target: number, jump: number, quick: number, smooth: number): number
	return if math.abs(target - axis.Value) > jump then quick else smooth
end

return Turn
