--!strict

export type Row = {
	Kind: string,
	Low: Vector3,
	High: Vector3,
	Under: { number },
	Course: number,
}

type Rule = {
	Mode: string,
	On: { [string]: boolean },
	Stack: boolean,
	Glue: boolean,
	Hang: number,
	Hp: number,
}

local Support = {}

Support.Ground = 0.6
Support.Touch = 0.15
Support.Keep = 0.55
Support.Big = 200

local function rule(mode: string, on: { string }, stack: boolean, glue: boolean, hp: number): Rule
	local set: { [string]: boolean } = {}
	for _, kind in on do
		set[kind] = true
	end
	return table.freeze({ Mode = mode, On = set, Stack = stack, Glue = glue, Hang = 2, Hp = hp })
end

local rules: { [string]: Rule } = {
	Post = rule("any", {}, false, false, 3),
	Plate = rule("all", { "Post" }, false, true, 3),
	Lintel = rule("all", { "Post" }, false, true, 2),
	Rafter = rule("all", { "Plate" }, false, true, 2),
	Ridge = rule("any", { "Rafter" }, false, true, 2),
	Shingle = rule("any", { "Rafter" }, false, true, 0.6),
	Board = rule("any", { "Plate", "Lintel" }, false, true, 1),
	Glass = rule("any", { "Board" }, false, true, 1),
	Trim = rule("any", { "Board" }, false, true, 1),
	Door = rule("any", { "Post" }, false, true, 1.5),
	Rail = rule("all", { "Post" }, false, true, 1),
	Picket = rule("any", { "Rail" }, false, true, 0.7),
	Brick = rule("hang", {}, true, false, 1),
	Stone = rule("hang", {}, true, false, 1),
	Panel = rule("any", { "Post" }, true, false, 1),
}

function Support.Parse(name: string): (string?, string)
	local section, kind = string.match(name, "^(%w+)_(%a+)%d*$")
	if section and kind then
		return section, kind
	end
	return nil, string.match(name, "^(%a+)") or name
end

function Support.Known(kind: string): boolean
	return rules[kind] ~= nil
end

function Support.Health(kind: string): number
	local entry = rules[kind]
	return if entry then entry.Hp else 1
end

function Support.Glued(rows: { Row }): boolean
	for _, row in rows do
		local entry = rules[row.Kind]
		if entry and entry.Glue then
			return true
		end
	end
	return false
end

function Support.Volume(row: Row): number
	local size = row.High - row.Low
	return size.X * size.Y * size.Z
end

local function touching(a: Row, b: Row, pad: number): boolean
	return a.Low.X <= b.High.X + pad
		and b.Low.X <= a.High.X + pad
		and a.Low.Y <= b.High.Y + pad
		and b.Low.Y <= a.High.Y + pad
		and a.Low.Z <= b.High.Z + pad
		and b.Low.Z <= a.High.Z + pad
end

local function shared(a0: number, a1: number, b0: number, b1: number): number
	return math.min(a1, b1) - math.max(a0, b0)
end

local function middle(row: Row): number
	return (row.Low.Y + row.High.Y) / 2
end

local function stacked(row: Row, below: Row): boolean
	if row.Kind == "Panel" then
		return touching(row, below, 0.2) and middle(below) < middle(row)
	end
	return math.abs(below.High.Y - row.Low.Y) < 0.25
		and shared(row.Low.X, row.High.X, below.Low.X, below.High.X) > 0.3
		and shared(row.Low.Z, row.High.Z, below.Low.Z, below.High.Z) > 0.3
end

function Support.Link(rows: { Row })
	for index, row in rows do
		table.clear(row.Under)
		local entry = rules[row.Kind]
		if not entry or row.Low.Y < Support.Ground then
			continue
		end
		for other, below in rows do
			if other == index then
				continue
			end
			if entry.Stack and below.Kind == row.Kind then
				if stacked(row, below) then
					table.insert(row.Under, other)
				end
			elseif entry.On[below.Kind] and touching(row, below, Support.Touch) then
				table.insert(row.Under, other)
			end
		end
		if #row.Under == 0 and row.Kind == "Panel" then
			local best, distance = nil, math.huge
			for other, below in rows do
				if other ~= index and below.Kind == "Panel" and middle(below) < middle(row) then
					local gap = ((below.Low + below.High) / 2 - (row.Low + row.High) / 2).Magnitude
					if gap < distance then
						best, distance = other, gap
					end
				end
			end
			if best then
				table.insert(row.Under, best)
			end
		end
	end
end

function Support.Carve(rows: { Row }, parent: number, fresh: { number }, pad: number)
	local old = rows[parent]
	local linked: { [number]: boolean } = {}
	local frontier: { number } = {}
	for _, index in fresh do
		local row = rows[index]
		if #old.Under == 0 and row.Low.Y < old.Low.Y + Support.Touch then
			linked[index] = true
			table.insert(frontier, index)
			continue
		end
		for _, below in old.Under do
			if touching(row, rows[below], Support.Touch) then
				table.insert(row.Under, below)
			end
		end
		if #row.Under > 0 then
			linked[index] = true
			table.insert(frontier, index)
		end
	end
	while #frontier > 0 do
		local next: { number } = {}
		for _, index in fresh do
			if linked[index] then
				continue
			end
			local row = rows[index]
			for _, anchor in frontier do
				if touching(row, rows[anchor], pad) then
					table.insert(row.Under, anchor)
				end
			end
			if #row.Under > 0 then
				table.insert(next, index)
			end
		end
		for _, index in next do
			linked[index] = true
		end
		frontier = next
	end
	for _, index in fresh do
		if not linked[index] then
			table.insert(rows[index].Under, parent)
		end
	end
	for index, row in rows do
		local at = table.find(row.Under, parent)
		if at and not table.find(fresh, index) then
			for _, piece in fresh do
				if touching(row, rows[piece], Support.Touch) then
					table.insert(row.Under, piece)
				end
			end
		end
	end
end

function Support.Order(rows: { Row }): { number }
	local order: { number } = {}
	for index in rows do
		table.insert(order, index)
	end
	table.sort(order, function(a: number, b: number): boolean
		if rows[a].Low.Y ~= rows[b].Low.Y then
			return rows[a].Low.Y < rows[b].Low.Y
		end
		return a < b
	end)
	return order
end

function Support.Courses(rows: { Row }, order: { number }): number
	local count, level = 0, -math.huge
	for _, index in order do
		local row = rows[index]
		if row.Kind == "Stone" then
			if row.Low.Y > level + 0.3 then
				count += 1
				level = row.Low.Y
			end
			row.Course = count
		end
	end
	return count
end

local function falls(
	rows: { Row },
	held: { [number]: boolean },
	index: number,
	depth: { [number]: number }
): boolean
	local row = rows[index]
	local entry = rules[row.Kind]
	if not entry then
		return false
	end
	if entry.Mode == "all" then
		for _, below in row.Under do
			if not held[below] then
				return true
			end
		end
		return false
	end
	local count, last = 0, 0
	for _, below in row.Under do
		if held[below] then
			count += 1
			last = below
		end
	end
	if count == 0 then
		return true
	end
	if entry.Mode == "hang" and count == 1 then
		local chain = (depth[last] or 0) + 1
		depth[index] = chain
		return chain > entry.Hang
	end
	return false
end

function Support.Unsupported(rows: { Row }, held: { [number]: boolean }, order: { number }): { number }
	local depth: { [number]: number } = {}
	local loose: { number } = {}
	for _, index in order do
		if held[index] and #rows[index].Under > 0 and falls(rows, held, index, depth) then
			table.insert(loose, index)
		end
	end
	return loose
end

function Support.Closure(rows: { Row }, held: { [number]: boolean }, order: { number }): { number }
	local fallen: { number } = {}
	while true do
		local loose = Support.Unsupported(rows, held, order)
		if #loose == 0 then
			return fallen
		end
		for _, index in loose do
			held[index] = nil
			table.insert(fallen, index)
		end
	end
end

function Support.Clusters(rows: { Row }, members: { number }): { { number } }
	local inside: { [number]: boolean } = {}
	local parent: { [number]: number } = {}
	for _, index in members do
		inside[index] = true
		parent[index] = index
	end
	local function find(index: number): number
		while parent[index] ~= index do
			parent[index] = parent[parent[index]]
			index = parent[index]
		end
		return index
	end
	for _, index in members do
		for _, below in rows[index].Under do
			if inside[below] then
				parent[find(index)] = find(below)
			end
		end
	end
	local groups: { [number]: { number } } = {}
	local result: { { number } } = {}
	for _, index in members do
		local root = find(index)
		local group = groups[root]
		if group then
			table.insert(group, index)
		else
			local fresh = { index }
			groups[root] = fresh
			table.insert(result, fresh)
		end
	end
	return result
end

function Support.Collapse(rows: { Row }, held: { [number]: boolean }, keep: number): (number?, number, number)
	local total: { [number]: number } = {}
	local standing: { [number]: number } = {}
	local lostX: { [number]: number } = {}
	local lostZ: { [number]: number } = {}
	local lost: { [number]: number } = {}
	local sumX: { [number]: number } = {}
	local sumZ: { [number]: number } = {}
	local top = 0
	for index, row in rows do
		local course = row.Course
		if course > 0 then
			local volume = Support.Volume(row)
			local centre = (row.Low + row.High) / 2
			total[course] = (total[course] or 0) + volume
			sumX[course] = (sumX[course] or 0) + centre.X * volume
			sumZ[course] = (sumZ[course] or 0) + centre.Z * volume
			if held[index] then
				standing[course] = (standing[course] or 0) + volume
				top = math.max(top, course)
			else
				lost[course] = (lost[course] or 0) + volume
				lostX[course] = (lostX[course] or 0) + centre.X * volume
				lostZ[course] = (lostZ[course] or 0) + centre.Z * volume
			end
		end
	end
	for course = 1, top - 1 do
		local all = total[course]
		if all and (standing[course] or 0) < all * keep then
			local missing = lost[course] or 0
			if missing <= 0 then
				return course, 0, 0
			end
			return course,
				lostX[course] / missing - sumX[course] / all,
				lostZ[course] / missing - sumZ[course] / all
		end
	end
	return nil, 0, 0
end

function Support.BoxDistance(point: Vector3, low: Vector3, high: Vector3): number
	local nearest = point:Max(low):Min(high)
	return (point - nearest).Magnitude
end

function Support.BlastShare(distance: number, radius: number): number
	if distance >= radius then
		return 0
	end
	local inner = radius * 0.25
	if distance <= inner then
		return 1
	end
	local t = (distance - inner) / (radius - inner)
	return (1 - t) * (1 - t)
end

return table.freeze(Support)
