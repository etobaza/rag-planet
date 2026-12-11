--!strict

local Config = require("../Config/Crumple")

export type Dent = { Point: Vector3, Push: Vector3, Radius: number, Kind: number }
export type Cell = { Low: Vector3, High: Vector3 }
export type Jolt = { From: Vector3?, Spun: Vector3?, Since: number, Size: Vector3?, Center: Vector3? }

local Crumple = {
	Kinds = table.freeze({ Crash = 1, Blunt = 2, Sharp = 3, Blast = 4 }),
	Width = 15,
}

local digits = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_"
local values: { [number]: number } = {}
for index = 1, #digits do
	values[string.byte(digits, index)] = index - 1
end

local span, reachPush, reachRadius = 40, 4, 8
local steps = 4095
local ranges = {
	{ -span, span },
	{ -span, span },
	{ -span, span },
	{ -reachPush, reachPush },
	{ -reachPush, reachPush },
	{ -reachPush, reachPush },
	{ 0, reachRadius },
}

local function put(out: { string }, value: number, low: number, high: number)
	local level = math.clamp(math.round((value - low) / (high - low) * steps), 0, steps)
	local top, bottom = level // 64, level % 64
	table.insert(out, string.sub(digits, top + 1, top + 1) .. string.sub(digits, bottom + 1, bottom + 1))
end

local function take(text: string, at: number, low: number, high: number): number?
	local top, bottom = values[string.byte(text, at)], values[string.byte(text, at + 1)]
	if not top or not bottom then
		return nil
	end
	return low + (top * 64 + bottom) / steps * (high - low)
end

function Crumple.Encode(dents: { Dent }): string
	local out = {}
	for _, dent in dents do
		local point, push = dent.Point, dent.Push
		for index, value in { point.X, point.Y, point.Z, push.X, push.Y, push.Z, dent.Radius } do
			put(out, value, ranges[index][1], ranges[index][2])
		end
		table.insert(out, string.sub(digits, dent.Kind + 1, dent.Kind + 1))
	end
	return table.concat(out)
end

local function decodeOne(text: string, at: number): Dent?
	local numbers = {}
	for index, range in ranges do
		local value = take(text, at + (index - 1) * 2, range[1], range[2])
		if not value then
			return nil
		end
		numbers[index] = value
	end
	local kind = values[string.byte(text, at + 14)]
	local push = Vector3.new(numbers[4], numbers[5], numbers[6])
	if not kind or not Config.Shapes[kind] or push.Magnitude < 1e-3 or numbers[7] <= 0 then
		return nil
	end
	return {
		Point = Vector3.new(numbers[1], numbers[2], numbers[3]),
		Push = push,
		Radius = numbers[7],
		Kind = kind,
	}
end

function Crumple.Decode(text: string?): { Dent }
	local dents = {}
	if type(text) ~= "string" then
		return dents
	end
	for at = 1, #text - Crumple.Width + 1, Crumple.Width do
		local dent = decodeOne(text, at)
		if dent then
			table.insert(dents, dent)
		end
		if #dents >= Config.Limit then
			break
		end
	end
	return dents
end

function Crumple.Merge(a: Dent, b: Dent): Dent
	local depthA, depthB = a.Push.Magnitude, b.Push.Magnitude
	local sum = depthA + depthB
	local direction = a.Push + b.Push
	if direction.Magnitude < 1e-3 then
		direction = if depthA >= depthB then a.Push else b.Push
	end
	return {
		Point = (a.Point * depthA + b.Point * depthB) / sum,
		Push = direction.Unit * math.min(Config.MaxDepth, math.sqrt(depthA * depthA + depthB * depthB)),
		Radius = math.min(
			Config.MaxRadius,
			math.max(a.Radius, b.Radius) + 0.25 * math.min(a.Radius, b.Radius)
		),
		Kind = if depthA >= depthB then a.Kind else b.Kind,
	}
end

function Crumple.Add(dents: { Dent }, dent: Dent): boolean
	if dent.Push.Magnitude < Config.MinDepth or dent.Radius <= 0 then
		return false
	end
	local nearest, best = 0, math.huge
	for index, other in dents do
		local gap = (other.Point - dent.Point).Magnitude
		if gap < best then
			nearest, best = index, gap
		end
	end
	local other = dents[nearest]
	if other and (best < math.max(other.Radius, dent.Radius) * Config.Merge or #dents >= Config.Limit) then
		dents[nearest] = Crumple.Merge(other, dent)
	else
		table.insert(dents, dent)
	end
	return true
end

function Crumple.Crash(change: number, crash: number, give: number): (number, number)
	local over = change / crash - Config.Threshold
	if over <= 0 or give <= 0 then
		return 0, 0
	end
	local tune = Config.Crash
	return math.min(Config.MaxDepth, over * tune.Depth) * give,
		math.min(Config.MaxRadius, tune.Radius + over * tune.Grow)
end

function Crumple.Tool(amount: number, kind: number, give: number): (number, number)
	local tune = Config.Tool
	if kind == Crumple.Kinds.Sharp then
		return math.clamp(amount / tune.Sharp, 0, 0.6) * give, math.clamp(0.9 + amount / tune.Reach, 0.9, 1.6)
	end
	return math.clamp(amount / tune.Blunt, 0, 1) * give, math.clamp(1.1 + amount / tune.Reach, 1.1, 2.6)
end

function Crumple.Blast(near: number, speed: number, give: number): (number, number)
	local tune = Config.Blast
	local left = math.clamp(1 - near, 0, 1)
	return math.clamp(speed / tune.Speed, tune.Low, tune.High) * left ^ 1.5 * give, tune.Radius * (1 + left)
end

function Crumple.Ram(impact: number, give: number): (number, number)
	local tune = Config.Ram
	return math.clamp(impact / tune.Speed, 0, tune.High) * give, tune.Radius
end

function Crumple.Locate(change: Vector3, twist: Vector3, size: Vector3): Vector3
	local length = change.Magnitude
	if length < 1e-3 then
		return Vector3.zero
	end
	local square = size * size
	local inertia = Vector3.new(square.Y + square.Z, square.X + square.Z, square.X + square.Y) / 12
	local lateral = change:Cross(inertia * twist) / (length * length) * Config.Crash.Lift
	local half = size / 2
	return Vector3.new(
		math.clamp(lateral.X, -half.X, half.X),
		math.clamp(lateral.Y, -half.Y, half.Y),
		math.clamp(lateral.Z, -half.Z, half.Z)
	)
end

local function closing(from: Vector3, velocity: Vector3): Vector3
	local change = velocity - from
	if change.Magnitude < 1e-3 then
		return change
	end
	local normal = change.Unit
	local rebound = velocity:Dot(normal)
	if from:Dot(normal) < 0 and rebound > 0 then
		return change - normal * rebound
	end
	return change
end

function Crumple.Jolt(
	jolt: Jolt,
	before: Vector3,
	velocity: Vector3,
	spun: Vector3,
	spin: Vector3,
	crash: number,
	now: number
): (Vector3?, Vector3?, boolean)
	local from, twisted = jolt.From, jolt.Spun
	if from and twisted then
		local age = now - jolt.Since
		if age <= Config.Jolt * 2 then
			local final = age >= Config.Jolt
			if final then
				jolt.From, jolt.Spun = nil, nil
			end
			return closing(from, velocity), spin - twisted, final
		end
		jolt.From, jolt.Spun = nil, nil
	end
	if (velocity - before).Magnitude >= crash * Config.Threshold then
		jolt.From, jolt.Spun, jolt.Since = before, spun, now
		return closing(before, velocity), spin - spun, false
	end
	return nil, nil, false
end

function Crumple.Impact(
	jolt: Jolt,
	model: Model,
	frame: CFrame,
	change: Vector3,
	twist: Vector3,
	crash: number,
	give: number
): Dent?
	if change.Magnitude < 1e-3 or change.Unit.Y > 0.6 then
		return nil
	end
	local size = jolt.Size or model:GetExtentsSize()
	local center = jolt.Center or frame:PointToObjectSpace(model:GetBoundingBox().Position)
	jolt.Size, jolt.Center = size, center
	local depth, radius = Crumple.Crash(change.Magnitude, crash, give)
	if depth < Config.MinDepth then
		return nil
	end
	local push = change.Unit
	return {
		Point = center + Crumple.Locate(change, twist, size) - push * size.Magnitude / 2,
		Push = push * depth,
		Radius = radius,
		Kind = Crumple.Kinds.Crash,
	}
end

function Crumple.Snap(
	model: Model,
	frame: CFrame,
	point: Vector3,
	push: Vector3,
	cast: RaycastParams
): Vector3
	local reach = model:GetExtentsSize().Magnitude
	local direction = frame:VectorToWorldSpace(push.Unit)
	local origin = frame:PointToWorldSpace(point) - direction * reach
	cast.FilterDescendantsInstances = { model }
	local hit = workspace:Raycast(origin, direction * reach * 2, cast)
	return if hit then frame:PointToObjectSpace(hit.Position) else point
end

function Crumple.Reach(dent: Dent): number
	local shape = Config.Shapes[dent.Kind]
	return dent.Radius * math.max(1 / shape.Deep, shape.Wide, 1) + dent.Push.Magnitude
end

function Crumple.Cell(seats: { Vector3 }): Cell?
	if #seats == 0 then
		return nil
	end
	local low, high = seats[1], seats[1]
	for _, seat in seats do
		low, high = low:Min(seat), high:Max(seat)
	end
	local margin = Config.Margin
	return {
		Low = low - Vector3.new(margin.Side, margin.Foot, margin.Length),
		High = high + Vector3.new(margin.Side, margin.Head, margin.Length),
	}
end

local function weight(dent: Dent, at: Vector3, deep: number, wide: number): (number, number, Vector3)
	local depth = dent.Push.Magnitude
	local direction = dent.Push / depth
	local offset = at - dent.Point
	local along = offset:Dot(direction)
	local side = offset - direction * along
	local reach = if along > 0 then along * deep else -along * 2
	local radius = dent.Radius
	local ratio = (side:Dot(side) / (wide * wide) + reach * reach) / (radius * radius)
	if ratio >= 1 then
		return 0, along, side
	end
	return (1 - ratio) * (1 - ratio), along, side
end

function Crumple.Depth(dents: { Dent }, at: Vector3): number
	local total = 0
	for _, dent in dents do
		local amount = weight(dent, at, 1, 1)
		total += amount * dent.Push.Magnitude
	end
	return total
end

function Crumple.Near(dents: { Dent }, low: Vector3, high: Vector3): { Dent }
	local found = {}
	for _, dent in dents do
		local nearest = dent.Point:Max(low):Min(high)
		if (nearest - dent.Point).Magnitude <= Crumple.Reach(dent) then
			table.insert(found, dent)
		end
	end
	return found
end

local function inside(point: Vector3, cell: Cell): boolean
	local low, high = cell.Low, cell.High
	return point.X > low.X
		and point.X < high.X
		and point.Y > low.Y
		and point.Y < high.Y
		and point.Z > low.Z
		and point.Z < high.Z
end

local function keepOut(at: Vector3, moved: Vector3, cell: Cell): Vector3
	if inside(at, cell) or not inside(moved, cell) then
		return moved
	end
	local best, result = math.huge, moved
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local rest, now = at:Dot(axis), moved:Dot(axis)
		local low, high = cell.Low:Dot(axis), cell.High:Dot(axis)
		local face = if rest <= low then low elseif rest >= high then high else nil
		if face and math.abs(now - face) < best then
			best = math.abs(now - face)
			result = moved + axis * (face - now)
		end
	end
	return result
end

local function zone(at: Vector3, cell: Cell?): number
	if not cell then
		return 1
	end
	local out = math.max(cell.Low.Z - at.Z, at.Z - cell.High.Z, 0)
	return Config.Cabin + (1 - Config.Cabin) * math.min(out / Config.Zone, 1)
end

function Crumple.Offset(dents: { Dent }, at: Vector3, cell: Cell?): Vector3
	local total = Vector3.zero
	local grain = math.noise(at.X * Config.Grain, at.Y * Config.Grain, at.Z * Config.Grain)
	for _, dent in dents do
		local shape = Config.Shapes[dent.Kind]
		local amount, along, side = weight(dent, at, shape.Deep, shape.Wide)
		if amount <= 0 then
			continue
		end
		local depth = dent.Push.Magnitude
		total += dent.Push * (amount * (1 + shape.Crease * grain))
		local spread = side.Magnitude
		if shape.Fold > 0 and spread > 1e-3 then
			local reach = math.max(spread, dent.Radius * 0.5)
			total += side * (depth * amount * Config.Bulge * math.sin(along * shape.Fold + grain * 2) / reach)
		end
	end
	if total.Magnitude < 1e-4 then
		return Vector3.zero
	end
	total *= zone(at, cell)
	local limit = Config.MaxDepth * 1.2
	if total.Magnitude > limit then
		total = total.Unit * limit
	end
	return if cell then keepOut(at, at + total, cell) - at else total
end

return Crumple
