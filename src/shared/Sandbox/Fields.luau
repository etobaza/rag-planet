--!strict

local Fields = {}

local flip = CFrame.Angles(0, math.pi, 0)

local function noise(seed: number, index: number, channel: number): number
	local value = math.sin(seed * 12.9898 + index * 78.233 + channel * 37.719) * 43758.5453
	return (value - math.floor(value)) * 2 - 1
end

function Fields.Cone(
	origin: Vector3,
	direction: Vector3,
	point: Vector3,
	range: number,
	halfAngle: number
): number?
	local offset = point - origin
	local distance = offset.Magnitude
	if distance > range then
		return nil
	end
	if distance < 0.5 then
		return distance
	end
	if offset:Dot(direction) / distance < math.cos(halfAngle) then
		return nil
	end
	return distance
end

function Fields.Falloff(distance: number, range: number, exponent: number): number
	return math.clamp(1 - (math.clamp(distance, 0, range) / range) ^ exponent, 0, 1)
end

function Fields.Pull(
	offset: Vector3,
	velocity: Vector3,
	radius: number,
	pull: number,
	maxSpeed: number,
	dt: number
): Vector3
	local distance = offset.Magnitude
	if distance > radius or distance < 0.05 then
		return velocity
	end
	local closeness = 1 - distance / radius
	local accel = pull * (0.3 + 0.7 * closeness * closeness)
	local nextVelocity = velocity * (1 - math.min(0.9, dt * 2 * closeness)) + offset / distance * accel * dt
	local speed = nextVelocity.Magnitude
	return if speed > maxSpeed then nextVelocity * (maxSpeed / speed) else nextVelocity
end

function Fields.Chain(
	points: { Vector3 },
	from: Vector3,
	radius: number,
	count: number,
	skip: number?
): { number }
	local order: { number } = {}
	local used: { [number]: boolean } = {}
	if skip then
		used[skip] = true
	end
	local at = from
	for _ = 1, count do
		local best, bestDistance = nil, radius
		for index, point in points do
			local distance = (point - at).Magnitude
			if not used[index] and distance <= bestDistance then
				best, bestDistance = index, distance
			end
		end
		if not best then
			break
		end
		used[best] = true
		table.insert(order, best)
		at = points[best]
	end
	return order
end

function Fields.Scale(current: number, grow: boolean, step: number, low: number, high: number): number
	local nextScale = if grow then current * step else current / step
	return math.clamp(math.round(nextScale * 1000) / 1000, low, high)
end

function Fields.Snap(value: number, low: number, high: number, step: number): number
	return math.clamp(low + math.round((value - low) / step) * step, low, high)
end

function Fields.Through(enter: CFrame, exit: CFrame, frame: CFrame, depth: number): CFrame
	local relative = enter:ToObjectSpace(frame)
	local x, y = relative.Position.X, relative.Position.Y
	return exit * CFrame.new(-x, y, -depth) * flip * relative.Rotation
end

function Fields.Carry(enter: CFrame, exit: CFrame, velocity: Vector3, minimum: number): Vector3
	local inner = enter:VectorToObjectSpace(velocity)
	local out = exit:VectorToWorldSpace(Vector3.new(-inner.X, inner.Y, -inner.Z))
	local along = out:Dot(exit.LookVector)
	return if along < minimum then out + exit.LookVector * (minimum - along) else out
end

function Fields.Entering(
	frame: CFrame,
	size: Vector2,
	depth: number,
	position: Vector3,
	velocity: Vector3
): boolean
	local relative = frame:PointToObjectSpace(position)
	if math.abs(relative.X) > size.X * 0.5 or math.abs(relative.Y) > size.Y * 0.5 then
		return false
	end
	if relative.Z < -depth or relative.Z > 1 then
		return false
	end
	return frame:VectorToObjectSpace(velocity).Z > 0 or relative.Z > -1
end

function Fields.Face(point: Vector3, normal: Vector3, look: Vector3): CFrame
	local up = if math.abs(normal.Y) > 0.7 then Vector3.new(look.X, 0, look.Z) else Vector3.yAxis
	if up.Magnitude < 0.01 then
		up = Vector3.zAxis
	end
	local right = normal:Cross(up.Unit)
	if right.Magnitude < 0.01 then
		right = normal:Cross(Vector3.xAxis)
	end
	right = right.Unit
	local trueUp = right:Cross(normal).Unit
	return CFrame.fromMatrix(point, right, trueUp, -normal)
end

function Fields.Bolt(from: Vector3, to: Vector3, seed: number, count: number, jitter: number): { Vector3 }
	local points = table.create(count + 1)
	local axis = to - from
	local length = axis.Magnitude
	if length < 0.01 then
		return { from, to }
	end
	local forward = axis / length
	local side = forward:Cross(if math.abs(forward.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
	local other = forward:Cross(side).Unit
	local spread = length / count * jitter
	points[1] = from
	for index = 1, count - 1 do
		local t = index / count
		local taper = math.sin(t * math.pi) * 0.6 + 0.4
		local a = noise(seed, index, 1) * spread * taper
		local b = noise(seed, index, 2) * spread * taper
		points[index + 1] = from + axis * t + side * a + other * b
	end
	points[count + 1] = to
	return points
end

function Fields.Ring(center: Vector3, count: number, radius: number, phase: number): { Vector3 }
	local points = table.create(count)
	for index = 1, count do
		local angle = phase + (index - 1) / count * math.pi * 2
		points[index] = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	end
	return points
end

return table.freeze(Fields)
