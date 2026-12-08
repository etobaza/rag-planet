--!strict

local Layout = require("./Layout")
local PlaygroundKit = require("./PlaygroundKit")

export type Point = Layout.Point
export type View = { X: number, Z: number, Look: Point }

local Nav = {
	Cell = 4,
	Body = 1.6,
	Rim = 6,
	Budget = 9000,
	OpenSpacing = 12,
}

local margins: { [string]: number } = { Hazard = 5, Toy = 3, Structure = 2.2, Prop = 2.2, Breakable = 2.2 }
local walkable: { [string]: boolean } = {
	SpawnPlaza = true,
	Bullseye = true,
	SubwayGrate = true,
	Cones = true,
}
local draws: { [string]: number } = {
	SpawnPlaza = 5,
	Bench = 2,
	LogBench = 2,
	Bleachers = 2,
	Leaderboard = 2,
	FightRing = 2.5,
	Pavilion = 2,
	BounceCastle = 1,
	TargetBoard = 1,
}

local viewGaps: { [string]: number } = { Rocket = 12, Tesla = 22, Crane = 12, Cannon = 9, Catapult = 9 }
local unwatched: { [string]: boolean } = {
	Train = true,
	CrashCar = true,
	Hydrant = true,
	SubwayGrate = true,
	Graveyard = true,
	Pavilion = true,
	Slingshot = true,
	TargetBoard = true,
}
local graveGate = 5
local viewGap, viewEvery, viewSpacing = 7, 12, 8

local cell = Nav.Cell
local cols = math.floor(Layout.Width / cell)
local rows = math.floor(Layout.Depth / cell)
local total = cols * rows
local left, top = -cols * cell / 2, -rows * cell / 2
local zones = Layout.Zones
local owner: { number } = table.create(total, 0)
local stamp: { number } = table.create(total, 0)
local cost: { number } = table.create(total, 0)
local parent: { number } = table.create(total, 0)
local closed: { number } = table.create(total, 0)
local heapIds: { number } = {}
local heapKeys: { number } = {}
local heapSize = 0
local search = 0
local byName: { [string]: number } = {}
local open: { Point } = {}
local weights: { number } = {}
local views: { View } = {}

local function column(x: number): number
	return math.floor((x - left) / cell)
end

local function row(z: number): number
	return math.floor((z - top) / cell)
end

local function centerX(c: number): number
	return left + (c + 0.5) * cell
end

local function centerZ(r: number): number
	return top + (r + 0.5) * cell
end

local function inside(c: number, r: number): boolean
	return c >= 0 and c < cols and r >= 0 and r < rows
end

local function block(x0: number, x1: number, z0: number, z1: number, pad: number, obstacle: number)
	for r = math.max(row(z0 - pad), 0), math.min(row(z1 + pad), rows - 1) do
		local z = centerZ(r)
		if z > z0 - pad and z < z1 + pad then
			for c = math.max(column(x0 - pad), 0), math.min(column(x1 + pad), cols - 1) do
				local x = centerX(c)
				local id = r * cols + c + 1
				if x > x0 - pad and x < x1 + pad and owner[id] == 0 then
					owner[id] = obstacle
				end
			end
		end
	end
end

local function blockPlaza(zone: Layout.Zone)
	local frame = CFrame.new(zone.X, 0, zone.Z) * CFrame.Angles(0, zone.Turn * math.pi / 2, 0)
	for _, box in PlaygroundKit.SpawnPlaza.Boxes do
		if box.Owner ~= "Deck" then
			local cf = frame * box.CFrame
			local half = box.Size / 2
			local span = cf.RightVector:Abs() * half.X
				+ cf.UpVector:Abs() * half.Y
				+ cf.LookVector:Abs() * half.Z
			block(cf.X - span.X, cf.X + span.X, cf.Z - span.Z, cf.Z + span.Z, Nav.Body + cell / 2, -1)
		end
	end
	local stand = PlaygroundKit.DisplayStand.Size / 2
	for name, marker in PlaygroundKit.SpawnPlaza.Markers do
		if string.match(name, "^Stand%d+$") then
			local at = frame * marker
			block(at.X - stand.X, at.X + stand.X, at.Z - stand.Z, at.Z + stand.Z, Nav.Body + cell / 2, -1)
		end
	end
end

local function blockFence(zone: Layout.Zone)
	local x0, x1, z0, z1 = Layout.Footprint(zone)
	local pad = cell / 2 + 0.5
	block(x0, x0, z0, z1, pad, -1)
	block(x1, x1, z0, z1, pad, -1)
	block(x0, x1, z1, z1, pad, -1)
	block(x0, zone.X - graveGate, z0, z0, pad, -1)
	block(zone.X + graveGate, x1, z0, z0, pad, -1)
end

local function build()
	local rimX, rimZ = Layout.Width / 2 - Nav.Rim, Layout.Depth / 2 - Nav.Rim
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			if math.abs(centerX(c)) > rimX or math.abs(centerZ(r)) > rimZ then
				owner[r * cols + c + 1] = -1
			end
		end
	end
	for index, zone in zones do
		byName[zone.Name] = index
		local base = zone.Module or zone.Model or zone.Kind
		if base == "SpawnPlaza" then
			blockPlaza(zone)
		elseif base == "Graveyard" then
			blockFence(zone)
		elseif not walkable[base] and zone.Options.Vehicle ~= "Wheelchair" then
			local pad = (margins[zone.Kind] or 1) + Nav.Body
			local x0, x1, z0, z1 = Layout.Footprint(zone)
			block(x0, x1, z0, z1, pad, index)
		end
	end
end

local function free(c: number, r: number, allow: number): boolean
	if not inside(c, r) then
		return false
	end
	local held = owner[r * cols + c + 1]
	return held == 0 or held == allow
end

local function roomy(c: number, r: number): boolean
	for dr = -2, 2 do
		for dc = -2, 2 do
			if not free(c + dc, r + dr, 0) then
				return false
			end
		end
	end
	return true
end

type Direction = { X: number, Z: number, Cost: number, Offset: number, Bit: number }
local directions: { Direction } = {}
local edges = buffer.create(total)
local byMask: { [number]: { Direction } } = {}

local function canStep(c: number, r: number, direction: Direction, pass: number): boolean
	local x, z = direction.X, direction.Z
	return free(c + x, r + z, pass) and (x == 0 or z == 0 or (free(c + x, r, pass) and free(c, r + z, pass)))
end

local function connect()
	for z = -1, 1 do
		for x = -1, 1 do
			if x ~= 0 or z ~= 0 then
				table.insert(directions, {
					X = x,
					Z = z,
					Cost = if x == 0 or z == 0 then 10 else 14,
					Offset = z * cols + x,
					Bit = bit32.lshift(1, #directions),
				})
			end
		end
	end
	for mask = 0, 255 do
		local options = {}
		for _, direction in directions do
			if bit32.btest(mask, direction.Bit) then
				table.insert(options, direction)
			end
		end
		byMask[mask] = options
	end
	for id, obstacle in owner do
		if obstacle == 0 then
			local c, r = (id - 1) % cols, (id - 1) // cols
			local mask = 0
			for _, direction in directions do
				if canStep(c, r, direction, 0) then
					mask += direction.Bit
				end
			end
			buffer.writeu8(edges, id - 1, mask)
		end
	end
end

local function survey()
	local stride = math.max(1, math.floor(Nav.OpenSpacing / cell))
	local anchors: { { number } } = {}
	for _, zone in zones do
		local draw = draws[zone.Module or zone.Model or zone.Kind]
		if draw then
			table.insert(anchors, { zone.X, zone.Z, draw, math.max(zone.W, zone.D) / 2 + 26 })
		end
	end
	for r = 2, rows - 3, stride do
		for c = 2, cols - 3, stride do
			if roomy(c, r) then
				local x, z = centerX(c), centerZ(r)
				local weight = 0.15
				for _, anchor in anchors do
					local gap = math.sqrt((x - anchor[1]) ^ 2 + (z - anchor[2]) ^ 2)
					weight += anchor[3] * math.exp(-(gap / anchor[4]) ^ 2)
				end
				table.insert(open, { X = x, Z = z })
				table.insert(weights, weight)
			end
		end
	end
end

local function viewable(x: number, z: number): boolean
	local c, r = column(x), row(z)
	for dr = -1, 1 do
		for dc = -1, 1 do
			if not free(c + dc, r + dr, 0) then
				return false
			end
		end
	end
	for _, view in views do
		if (view.X - x) ^ 2 + (view.Z - z) ^ 2 < viewSpacing * viewSpacing then
			return false
		end
	end
	return true
end

local function overlook(zone: Layout.Zone)
	local gap = viewGaps[zone.Module or ""] or viewGap
	local x0, x1, z0, z1 = Layout.Footprint(zone)
	local alongX, alongZ = math.max(x1 - x0 - (z1 - z0), 0) / 2, math.max(z1 - z0 - (x1 - x0), 0) / 2
	x0, x1, z0, z1 = x0 - gap, x1 + gap, z0 - gap, z1 + gap
	local w, d = x1 - x0, z1 - z0
	local around = 2 * (w + d)
	local count = math.clamp(around // viewEvery, 4, 14)
	for index = 0, count - 1 do
		local run = (index + 0.5) / count * around
		local x, z = x0, z0
		if run < w then
			x = x0 + run
		elseif run < w + d then
			x, z = x1, z0 + run - w
		elseif run < 2 * w + d then
			x, z = x1 - (run - w - d), z1
		else
			z = z1 - (run - 2 * w - d)
		end
		if viewable(x, z) then
			local look = {
				X = zone.X + math.clamp(x - zone.X, -alongX, alongX),
				Z = zone.Z + math.clamp(z - zone.Z, -alongZ, alongZ),
			}
			table.insert(views, { X = x, Z = z, Look = look })
		end
	end
end

build()
connect()
survey()
for _, zone in zones do
	local shown = zone.Kind == "Toy" or zone.Kind == "Hazard" or zone.Options.Animal ~= nil
	if shown and not unwatched[zone.Module or ""] then
		overlook(zone)
	end
end

local function allowed(name: string?): number
	return if name then byName[name] or 0 else 0
end

local function push(id: number, key: number)
	heapSize += 1
	local at = heapSize
	while at > 1 do
		local up = at // 2
		if heapKeys[up] <= key then
			break
		end
		heapIds[at], heapKeys[at] = heapIds[up], heapKeys[up]
		at = up
	end
	heapIds[at], heapKeys[at] = id, key
end

local function pop(): number
	local first = heapIds[1]
	local id, key = heapIds[heapSize], heapKeys[heapSize]
	heapSize -= 1
	local at = 1
	while true do
		local child = at * 2
		if child > heapSize then
			break
		end
		if child < heapSize and heapKeys[child + 1] < heapKeys[child] then
			child += 1
		end
		if heapKeys[child] >= key then
			break
		end
		heapIds[at], heapKeys[at] = heapIds[child], heapKeys[child]
		at = child
	end
	heapIds[at], heapKeys[at] = id, key
	return first
end

local function nearest(c: number, r: number, allow: number, reach: number): (number?, number?)
	if free(c, r, allow) then
		return c, r
	end
	for ring = 1, reach do
		local bestC, bestR, best = nil, nil, math.huge
		for dr = -ring, ring do
			for dc = -ring, ring do
				if math.max(math.abs(dc), math.abs(dr)) == ring and free(c + dc, r + dr, allow) then
					local gap = dc * dc + dr * dr
					if gap < best then
						bestC, bestR, best = c + dc, r + dr, gap
					end
				end
			end
		end
		if bestC then
			return bestC, bestR
		end
	end
	return nil, nil
end

local function clear(x0: number, z0: number, x1: number, z1: number, allow: number): boolean
	if not inside(column(x0), row(z0)) or not inside(column(x1), row(z1)) then
		return false
	end
	local dx, dz = x1 - x0, z1 - z0
	local length = math.sqrt(dx * dx + dz * dz)
	local steps = math.max(1, math.ceil(length / (cell * 0.45)))
	for step = 0, steps do
		local t = step / steps
		local c = math.floor((x0 + dx * t - left) / cell)
		local r = math.floor((z0 + dz * t - top) / cell)
		local obstacle = owner[r * cols + c + 1]
		if obstacle ~= 0 and obstacle ~= allow then
			return false
		end
	end
	return true
end

function Nav.Free(x: number, z: number, allow: string?): boolean
	return free(column(x), row(z), allowed(allow))
end

function Nav.SeatApproach(frame: CFrame, standDistance: number): Vector3?
	for _, gap in { 3, 5 } do
		local point = frame.Position + frame.LookVector * (standDistance + gap)
		if Nav.Free(point.X, point.Z) then
			return point
		end
	end
	return nil
end

function Nav.Zone(x: number, z: number): Layout.Zone?
	for _, zone in zones do
		local x0, x1, z0, z1 = Layout.Footprint(zone)
		if x >= x0 and x <= x1 and z >= z0 and z <= z1 then
			return zone
		end
	end
	return nil
end

function Nav.Clear(x0: number, z0: number, x1: number, z1: number, allow: string?): boolean
	return clear(x0, z0, x1, z1, allowed(allow))
end

function Nav.Nearest(x: number, z: number, allow: string?): (number?, number?)
	local c, r = nearest(column(x), row(z), allowed(allow), 16)
	if c and r then
		return centerX(c), centerZ(r)
	end
	return nil, nil
end

local function route(x0: number, z0: number, x1: number, z1: number, pass: number): { Point }?
	local startC, startR = nearest(column(x0), row(z0), pass, 16)
	local goalC, goalR = nearest(column(x1), row(z1), pass, 16)
	if not startC or not startR or not goalC or not goalR then
		return nil
	end
	local exact = goalC == column(x1) and goalR == row(z1)
	local detour = startC ~= column(x0) or startR ~= row(z0)
	local endX, endZ = if exact then x1 else centerX(goalC), if exact then z1 else centerZ(goalR)
	if not detour and clear(x0, z0, endX, endZ, pass) then
		return { { X = endX, Z = endZ } }
	end
	search += 1
	heapSize = 0
	local start, goal = startR * cols + startC + 1, goalR * cols + goalC + 1
	stamp[start], cost[start], parent[start], closed[start] = search, 0, 0, 0
	push(start, 0)
	local found = start == goal
	local spent = 0
	while heapSize > 0 and not found and spent < Nav.Budget do
		local id = pop()
		if closed[id] ~= search then
			closed[id] = search
			spent += 1
			if id == goal then
				found = true
				break
			end
			local c, r = (id - 1) % cols, (id - 1) // cols
			local base = cost[id]
			local options: { Direction } = if pass == 0
				then byMask[buffer.readu8(edges, id - 1)]
				else directions
			for _, direction in options do
				local next = id + direction.Offset
				local reached = base + direction.Cost
				if stamp[next] == search and reached >= cost[next] then
					continue
				end
				if pass == 0 or canStep(c, r, direction, pass) then
					stamp[next], cost[next], parent[next] = search, reached, id
					local ax, az = math.abs(c + direction.X - goalC), math.abs(r + direction.Z - goalR)
					local remaining = 10 * math.max(ax, az) + 4 * math.min(ax, az)
					push(next, reached + remaining + remaining / total)
				end
			end
		end
	end
	if not found then
		return nil
	end
	local cells: { number } = {}
	local at = goal
	while at ~= 0 and at ~= start do
		table.insert(cells, at)
		at = parent[at]
	end
	local raw: { Point } = {}
	if detour then
		table.insert(raw, { X = centerX(startC), Z = centerZ(startR) })
	end
	for index = #cells, 1, -1 do
		local id = cells[index]
		table.insert(raw, { X = centerX((id - 1) % cols), Z = centerZ((id - 1) // cols) })
	end
	if #raw == 0 then
		raw[1] = { X = endX, Z = endZ }
	else
		raw[#raw] = { X = endX, Z = endZ }
	end
	local points: { Point } = {}
	local fromX, fromZ = x0, z0
	local index = 1
	if detour then
		points[1] = raw[1]
		fromX, fromZ = raw[1].X, raw[1].Z
		index = 2
	end
	while index <= #raw do
		local far = index
		for probe = #raw, index + 1, -1 do
			if clear(fromX, fromZ, raw[probe].X, raw[probe].Z, pass) then
				far = probe
				break
			end
		end
		table.insert(points, raw[far])
		fromX, fromZ = raw[far].X, raw[far].Z
		index = far + 1
	end
	return points
end

local function owned(x: number, z: number, pass: number): boolean
	local c, r = column(x), row(z)
	return inside(c, r) and owner[r * cols + c + 1] == pass
end

local function enter(x0: number, z0: number, x1: number, z1: number, pass: number): { Point }?
	if not owned(x1, z1, pass) or owned(x0, z0, pass) then
		return nil
	end
	local c, r = nearest(column(x1), row(z1), 0, 16)
	if not c or not r then
		return nil
	end
	local doorX, doorZ = centerX(c), centerZ(r)
	if not clear(doorX, doorZ, x1, z1, pass) then
		return nil
	end
	local points = route(x0, z0, doorX, doorZ, 0)
	if points then
		table.insert(points, { X = x1, Z = z1 })
	end
	return points
end

function Nav.Path(x0: number, z0: number, x1: number, z1: number, allow: string?): { Point }?
	local pass = allowed(allow)
	return (if pass ~= 0 then enter(x0, z0, x1, z1, pass) else nil) or route(x0, z0, x1, z1, pass)
end

function Nav.Around(x: number, z: number, radius: number, random: () -> number): (number, number)
	for _ = 1, 10 do
		local angle = random() * math.pi * 2
		local reach = radius * (0.35 + 0.65 * random())
		local px, pz = x + math.cos(angle) * reach, z + math.sin(angle) * reach
		if free(column(px), row(pz), 0) and clear(x, z, px, pz, 0) then
			return px, pz
		end
	end
	local nx, nz = Nav.Nearest(x, z)
	return nx or x, nz or z
end

function Nav.Away(
	x: number,
	z: number,
	fromX: number,
	fromZ: number,
	distance: number,
	random: () -> number
): (number, number)
	local dx, dz = x - fromX, z - fromZ
	local length = math.sqrt(dx * dx + dz * dz)
	local heading = if length > 0.1 then math.atan2(dz, dx) else random() * math.pi * 2
	local turns = { 0, 0.5, -0.5, 1, -1, 1.5, -1.5, 2.2, -2.2 }
	for _, reach in { distance, distance * 0.6, distance * 0.3 } do
		for _, turn in turns do
			local angle = heading + turn
			local px, pz = x + math.cos(angle) * reach, z + math.sin(angle) * reach
			if free(column(px), row(pz), 0) and clear(x, z, px, pz, 0) then
				return px, pz
			end
		end
	end
	local nx, nz = Nav.Nearest(x, z)
	return nx or x, nz or z
end

function Nav.Open(): { Point }
	return open
end

function Nav.Posts(count: number): { Point }
	local best = 1
	local gaps: { number } = table.create(#open, math.huge)
	for index, weight in weights do
		if weight > weights[best] then
			best = index
		end
	end
	local posts: { Point } = {}
	for _ = 1, math.min(count, #open) do
		local post = open[best]
		table.insert(posts, post)
		local highest = -1
		for index, point in open do
			gaps[index] = math.min(gaps[index], math.sqrt((point.X - post.X) ^ 2 + (point.Z - post.Z) ^ 2))
			local score = gaps[index] * (1 + 0.15 * math.min(weights[index], 5))
			if score > highest then
				best, highest = index, score
			end
		end
	end
	return posts
end

function Nav.Views(): { View }
	return views
end

return Nav
