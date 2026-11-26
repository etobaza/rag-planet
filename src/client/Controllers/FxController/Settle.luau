--!strict

local Types = require(script.Parent.Types)

type Context = Types.Context

local Settle = {
	Above = 0.4,
	Reach = 0.6,
	Plane = 0.12,
	Spread = 0.7,
}

local function strike(part: BasePart, origin: Vector3, direction: Vector3, length: number): number?
	local frame = part.CFrame
	local from = frame:PointToObjectSpace(origin)
	local along = frame:VectorToObjectSpace(direction)
	local half = part.Size / 2
	local near, far = 0, length
	local starts = { from.X, from.Y, from.Z }
	local steps = { along.X, along.Y, along.Z }
	local limits = { half.X, half.Y, half.Z }
	for axis = 1, 3 do
		local start, step, limit = starts[axis], steps[axis], limits[axis]
		if math.abs(step) < 1e-6 then
			if math.abs(start) > limit then
				return nil
			end
		else
			local first, second = (-limit - start) / step, (limit - start) / step
			if first > second then
				first, second = second, first
			end
			near, far = math.max(near, first), math.min(far, second)
			if near > far then
				return nil
			end
		end
	end
	return if near > 0 then near else nil
end

local function shown(part: BasePart): boolean
	return part:IsA("Terrain") or part.Transparency < 0.9
end

local function under(proxy: BasePart, position: Vector3, normal: Vector3): (BasePart?, number)
	local parent = proxy.Parent
	if not parent then
		return nil, 0
	end
	local origin = position + normal * Settle.Above
	local best: BasePart? = nil
	local travel = 0
	for _, sibling in parent:GetChildren() do
		if sibling ~= proxy and sibling:IsA("BasePart") and sibling.Transparency < 0.9 then
			local hit = strike(sibling, origin, -normal, Settle.Above + Settle.Reach)
			if hit and hit > travel then
				best, travel = sibling, hit
			end
		end
	end
	return best, travel - Settle.Above
end

local function held(
	context: Context,
	support: BasePart?,
	position: Vector3,
	normal: Vector3,
	radius: number
): boolean
	local side = normal:Cross(if math.abs(normal.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis).Unit
	local other = normal:Cross(side)
	local reach = radius * Settle.Spread
	local firm = 0
	for index = 1, 4 do
		local offset = if index == 1
			then side
			elseif index == 2 then -side
			elseif index == 3 then other
			else -other
		local point = position + offset * reach
		if support then
			if strike(support, point + normal * Settle.Above, -normal, Settle.Above + Settle.Plane) then
				firm += 1
			end
		else
			local result =
				workspace:Raycast(point + normal * 0.3, -normal * (0.3 + Settle.Plane), context.Params)
			if result and result.Instance.Anchored then
				firm += 1
			end
		end
	end
	return firm >= 3
end

function Settle.On(context: Context, result: RaycastResult, radius: number): (Vector3?, number)
	local part = result.Instance
	if not part:IsA("BasePart") then
		return nil, 0
	end
	local position, normal = result.Position, result.Normal
	local support: BasePart? = nil
	if not shown(part) then
		local found, sink = under(part, position, normal)
		if not found then
			return nil, 0
		end
		support = found
		position -= normal * sink
	end
	local size = radius
	for _ = 1, 3 do
		if held(context, support, position, normal, size) then
			return position, size
		end
		size *= 0.5
	end
	return nil, 0
end

return table.freeze(Settle)
