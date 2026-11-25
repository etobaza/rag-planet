--!strict

export type Lane = { X: { number }, Z: { number }, Length: number }

local Lanes = {}

function Lanes.Loop(halfX: number, halfZ: number, radius: number, direction: number, spacing: number): Lane
	local xs: { number }, zs: { number } = {}, {}
	local corners = {
		{ halfX - radius, halfZ - radius, 0 },
		{ -(halfX - radius), halfZ - radius, math.pi / 2 },
		{ -(halfX - radius), -(halfZ - radius), math.pi },
		{ halfX - radius, -(halfZ - radius), math.pi * 1.5 },
	}
	local arcSteps = math.max(3, math.ceil(radius * math.pi / 2 / spacing))
	for index, corner in corners do
		for step = 0, arcSteps do
			local angle = corner[3] + step / arcSteps * math.pi / 2
			table.insert(xs, corner[1] + math.cos(angle) * radius)
			table.insert(zs, corner[2] + math.sin(angle) * radius)
		end
		local nextCorner = corners[index % 4 + 1]
		local fromX, fromZ = xs[#xs], zs[#zs]
		local toAngle = nextCorner[3]
		local toX, toZ =
			nextCorner[1] + math.cos(toAngle) * radius, nextCorner[2] + math.sin(toAngle) * radius
		local gap = math.sqrt((toX - fromX) ^ 2 + (toZ - fromZ) ^ 2)
		local steps = math.max(1, math.floor(gap / spacing))
		for step = 1, steps - 1 do
			local t = step / steps
			table.insert(xs, fromX + (toX - fromX) * t)
			table.insert(zs, fromZ + (toZ - fromZ) * t)
		end
	end
	if direction < 0 then
		local count = #xs
		for index = 1, count // 2 do
			local other = count - index + 1
			xs[index], xs[other] = xs[other], xs[index]
			zs[index], zs[other] = zs[other], zs[index]
		end
	end
	local length = 0
	for index = 1, #xs do
		local nextIndex = index % #xs + 1
		length += math.sqrt((xs[nextIndex] - xs[index]) ^ 2 + (zs[nextIndex] - zs[index]) ^ 2)
	end
	return { X = xs, Z = zs, Length = length }
end

function Lanes.From(points: { { number } }): Lane
	local xs: { number }, zs: { number } = {}, {}
	local length = 0
	for index, point in points do
		xs[index], zs[index] = point[1], point[2]
	end
	for index = 1, #xs do
		local nextIndex = index % #xs + 1
		length += math.sqrt((xs[nextIndex] - xs[index]) ^ 2 + (zs[nextIndex] - zs[index]) ^ 2)
	end
	return { X = xs, Z = zs, Length = length }
end

function Lanes.Nearest(lane: Lane, x: number, z: number, hint: number?, window: number?): number
	local count = #lane.X
	local best, bestGap = 1, math.huge
	local from, to = 1, count
	if hint and window then
		from, to = hint - window, hint + window
	end
	for raw = from, to do
		local index = (raw - 1) % count + 1
		local gap = (lane.X[index] - x) ^ 2 + (lane.Z[index] - z) ^ 2
		if gap < bestGap then
			best, bestGap = index, gap
		end
	end
	return best
end

function Lanes.Ahead(lane: Lane, index: number, distance: number): (number, number, number)
	local count = #lane.X
	local current = index
	local left = distance
	for _ = 1, count do
		local nextIndex = current % count + 1
		local dx, dz = lane.X[nextIndex] - lane.X[current], lane.Z[nextIndex] - lane.Z[current]
		local gap = math.sqrt(dx * dx + dz * dz)
		if gap >= left and gap > 0 then
			local t = left / gap
			return lane.X[current] + dx * t, lane.Z[current] + dz * t, current
		end
		left -= gap
		current = nextIndex
	end
	return lane.X[current], lane.Z[current], current
end

function Lanes.At(lane: Lane, fraction: number): (number, number, number)
	return Lanes.Ahead(lane, 1, (fraction % 1) * lane.Length)
end

return Lanes
