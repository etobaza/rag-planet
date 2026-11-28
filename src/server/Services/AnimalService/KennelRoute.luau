--!strict

local Types = require(script.Parent.Types)

local KennelRoute = {}
local gateClearance = 1.8
local cornerClearance = 3.5

local function sideDistance(point: Vector3, half: Vector3): number
	return math.max(math.abs(point.X) - half.X, math.abs(point.Z) - half.Z)
end

local function cutsYard(from: Vector3, to: Vector3, half: Vector3): boolean
	local delta = to - from
	local enter, leave = 0, 1
	local padding = math.clamp(math.min(sideDistance(from, half), sideDistance(to, half)), 0, 0.8)
	for _, span in { { from.X, delta.X, half.X + padding }, { from.Z, delta.Z, half.Z + padding } } do
		local start, change, width = span[1], span[2], span[3]
		if math.abs(change) < 0.001 then
			if math.abs(start) >= width then
				return false
			end
		else
			local a, b = (-width - start) / change, (width - start) / change
			enter = math.max(enter, math.min(a, b))
			leave = math.min(leave, math.max(a, b))
		end
	end
	return enter < leave
end

local function outside(from: Vector3, target: Vector3, half: Vector3): Vector3
	local start = Vector3.new(from.X, 0, from.Z)
	local finish = Vector3.new(target.X, 0, target.Z)
	local best, cost = target, math.huge
	local x, z = half.X + cornerClearance, half.Z + cornerClearance
	local corners =
		{ Vector3.new(-x, 0, -z), Vector3.new(-x, 0, z), Vector3.new(x, 0, z), Vector3.new(x, 0, -z) }
	local canFinish = {}
	for index, corner in corners do
		canFinish[index] = not cutsYard(corner, finish, half)
	end
	for index, first in corners do
		if cutsYard(start, first, half) then
			continue
		end
		local walk = (start - first).Magnitude
		if canFinish[index] then
			local score = walk + (finish - first).Magnitude
			if score < cost then
				best, cost = first, score
			end
		end
		for _, nextIndex in { (index - 2) % 4 + 1, index % 4 + 1 } do
			local nextCorner = corners[nextIndex]
			if canFinish[nextIndex] then
				local score = walk + (first - nextCorner).Magnitude + (finish - nextCorner).Magnitude
				if score < cost then
					best, cost = first, score
				end
			end
		end
	end
	return best
end

local function throughGate(pen: Types.Pen, gate: CFrame, from: Vector3, goal: Vector3): Vector3
	local start, target = pen.CFrame:PointToObjectSpace(from), pen.CFrame:PointToObjectSpace(goal)
	local half = pen.Size / 2
	local edge = pen.CFrame:PointToObjectSpace(gate.Position)
	local front = edge.Z
	local inner = Vector3.new(edge.X, 0, front + 2.6)
	local outer = Vector3.new(edge.X, 0, front - cornerClearance)
	local besideGate = math.abs(start.X - edge.X) < gateClearance
	local inside = math.abs(start.X) <= half.X and math.abs(start.Z) <= half.Z
	local goesIn = math.abs(target.X) <= half.X and math.abs(target.Z) <= half.Z
	local step: Vector3?
	if goesIn and besideGate and start.Z < inner.Z - 0.5 and start.Z > outer.Z - 1 then
		step = inner
	elseif goesIn and not inside then
		step = if cutsYard(start, outer, half) then outside(start, outer, half) else outer
	elseif not goesIn and (inside or (besideGate and start.Z > outer.Z + 0.5 and start.Z < front)) then
		step = if besideGate and start.Z <= inner.Z + 0.7 then outer else inner
	elseif not inside and not goesIn and cutsYard(start, target, half) then
		step = outside(start, target, half)
	end
	if not step then
		return goal
	end
	local point = pen.CFrame:PointToWorldSpace(step)
	return Vector3.new(point.X, pen.Floor, point.Z)
end

function KennelRoute.Goal(pen: Types.Pen, from: Vector3, goal: Vector3): Vector3
	local gate, door = pen.KennelGate, pen.KennelDoor
	if door then
		local position = door:PointToObjectSpace(from)
		local nap = door:PointToObjectSpace(pen.Home)
		if nap.Z > 0.8 then
			local aligned = math.abs(position.X) < 0.7
			local porch = door.Position + door.LookVector * 2.4
			local entering = goal == pen.Home and (not aligned or position.Z < -2.9)
			local leaving = goal ~= pen.Home and aligned and position.Z > -1.8 and position.Z < nap.Z + 0.6
			if entering or leaving then
				goal = porch
			end
		end
	end
	return if gate then throughGate(pen, gate, from, goal) else goal
end

return KennelRoute
