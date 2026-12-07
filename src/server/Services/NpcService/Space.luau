--!strict

local Space = {
	Reach = 7,
	Width = 2.4,
	Berth = 2.9,
	Near = 4,
	Clear = 6,
	Slow = 0.6,
	Pause = 6,
	Personal = 3.2,
}

function Space.Trails(ahead: number, side: number, along: boolean, senior: boolean, slowed: boolean): boolean
	if
		not along
		or math.abs(side) >= Space.Width
		or ahead >= (if slowed then Space.Clear else Space.Near)
	then
		return false
	end
	return ahead > 1 or (senior and ahead > -1)
end

function Space.Pass(ahead: number, side: number, along: boolean): number?
	if along or ahead <= 0 or ahead > Space.Reach or math.abs(side) >= Space.Width then
		return nil
	end
	return if side > 0.4 then side - Space.Berth else side + Space.Berth
end

function Space.Step(x: number, z: number, id: number): (number, number)
	local gap = math.sqrt(x * x + z * z)
	if gap < 0.1 then
		local angle = id * 2.4
		return math.cos(angle) * Space.Personal, math.sin(angle) * Space.Personal
	end
	local step = math.max(Space.Personal + 0.4 - gap, 0) / gap
	return x * step, z * step
end

return Space
