--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Site = require(ReplicatedStorage.Sandbox.Site)
local TowerBetween = require(ReplicatedStorage.Utils.TowerBetween)
local Footpaths = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Footpaths)

type Paths = Footpaths.Paths
export type Leg = { Points: { Vector3 }, Seat: CFrame?, Rest: number }
export type Walker = {
	Paths: Footpaths.Paths,
	Node: Footpaths.Node,
	Came: Footpaths.Node?,
	Behind: Footpaths.Paths?,
	Flee: Vector3?,
	SatAt: number,
	Bound: boolean,
	Side: number,
}
export type Spawn = {
	At: Vector3,
	Eye: Vector3,
	Look: Vector3?,
	Near: number,
	Far: number,
	Open: number,
	Others: { Vector3 },
	Taken: { Vector3 },
}
export type Context = {
	Book: Footpaths.Book,
	Ready: (x: number, z: number) -> boolean,
	Near: (position: Vector3) -> number,
	Kept: (position: Vector3) -> number,
	Random: Random,
}

local Routes = {}
local s, base, cell = Planet.SurfaceScale, Planet.RenderHeight, Planet.Cell
local lingering = { [Footpaths.Hub] = true, [Footpaths.Corner] = true, [Footpaths.Gate] = true }

function Routes.World(paths: Footpaths.Paths, x: number, y: number, z: number): Vector3
	return Vector3.new((paths.X * cell + x) * s, base + y * s, (paths.Z * cell + z) * s)
end

local function at(paths: Paths, node: Footpaths.Node): Vector3
	return Routes.World(paths, node.X, node.Y, node.Z)
end

local function flat(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function beside(paths: Paths, node: Footpaths.Node, from: Vector3, side: number): Vector3
	local goal = at(paths, node)
	local x, z = Footpaths.Aside(node, goal.X - from.X, goal.Z - from.Z, side)
	return goal + Vector3.new(x, 0, z) * s
end

local function locate(context: Context, position: Vector3, except: Footpaths.Node?): (Paths?, Footpaths.Node?)
	local east, south = position.X / s, position.Z / s
	local x, z = math.round(east / cell), math.round(south / cell)
	if not context.Ready(x, z) then
		return nil, nil
	end
	local paths = Footpaths.Cell(context.Book, x, z)
	local node = Footpaths.Nearest(paths, east - x * cell, south - z * cell, except)
	return paths, node
end

Routes.Locate = locate

function Routes.Walker(context: Context, paths: Paths, node: Footpaths.Node, bound: boolean): Walker
	return {
		Paths = paths,
		Node = node,
		Came = nil,
		Behind = nil,
		Flee = nil,
		SatAt = -math.huge,
		Bound = bound,
		Side = context.Random:NextNumber(Config.KeepRight[1], Config.KeepRight[2]),
	}
end

local function suits(site: Spawn, spot: Vector3): boolean
	if Site.Inside(spot, Config.Margin) or flat(spot, site.Eye) < site.Near then
		return false
	end
	for _, other in site.Others do
		if flat(spot, other) < Config.SpawnNear then
			return false
		end
	end
	for _, other in site.Taken do
		if flat(spot, other) < Config.Spacing then
			return false
		end
	end
	local eye = site.Eye + Vector3.yAxis * 2
	return (spot - eye).Magnitude >= site.Open or TowerBetween(eye, spot + Vector3.yAxis * 3)
end

function Routes.Lane(context: Context, guess: Vector3): (Vector3?, Paths?, Footpaths.Node?)
	local paths, node = locate(context, guess)
	if not paths or not node then
		return nil, nil, nil
	end
	local best, home, goal = at(paths, node), paths, node
	local gap = flat(best, guess)
	for _, link in node.Links do
		local port = link.Port
		if
			link.Kind ~= Footpaths.Walk
			or (port and not context.Ready(paths.X + port.DX, paths.Z + port.DZ))
		then
			continue
		end
		local other, target = Footpaths.Resolve(context.Book, paths, link, true)
		if not other or not target or target.Kind == Footpaths.Seat then
			continue
		end
		local bend = link.Bend
		local last = if bend then #bend else 0
		local from = if bend
			then Routes.World(paths, bend[last - 2], bend[last - 1], bend[last])
			else at(paths, node)
		local span = at(other, target) - from
		local along = math.clamp((guess - from):Dot(span) / math.max(span:Dot(span), 1e-3), 0, 1)
		local point = from + span * along
		if flat(point, guess) < gap then
			best, home, goal, gap = point, other, target, flat(point, guess)
		end
	end
	return best, home, goal
end

local function skirts(
	paths: Paths,
	node: Footpaths.Node,
	link: Footpaths.Link,
	other: Paths,
	target: Footpaths.Node,
	x: number,
	z: number
): boolean
	local ex, ez = target.X + (other.X - paths.X) * cell, target.Z + (other.Z - paths.Z) * cell
	local west, east = math.min(node.X, ex), math.max(node.X, ex)
	local north, south = math.min(node.Z, ez), math.max(node.Z, ez)
	local bend = link.Bend
	if bend then
		for index = 1, #bend, 3 do
			west, east = math.min(west, bend[index]), math.max(east, bend[index])
			north, south = math.min(north, bend[index + 2]), math.max(south, bend[index + 2])
		end
	end
	local margin = Config.JoinReach / s + 1
	return x > west - margin and x < east + margin and z > north - margin and z < south + margin
end

function Routes.Join(context: Context, guess: Vector3, heading: Vector3): (Paths?, Footpaths.Node?)
	local x, z = math.round(guess.X / s / cell), math.round(guess.Z / s / cell)
	if not context.Ready(x, z) then
		return nil, nil
	end
	local paths = Footpaths.Cell(context.Book, x, z)
	local home: Paths?, goal: Footpaths.Node?, best = nil, nil, Config.JoinReach
	local gx, gz = guess.X / s - x * cell, guess.Z / s - z * cell
	for _, node in paths.Nodes do
		for _, link in node.Links do
			local port = link.Port
			if link.Kind == Footpaths.Sit or (port and not context.Ready(x + port.DX, z + port.DZ)) then
				continue
			end
			local other, target = Footpaths.Resolve(context.Book, paths, link, true)
			if not other or not target or not skirts(paths, node, link, other, target, gx, gz) then
				continue
			end
			local last: Vector3? = nil
			Footpaths.Trace(paths, node, link, other, target, 1, function(to, px, py, pz)
				local point = Routes.World(to, px, py, pz)
				local from = last or point
				local span = point - from
				local along = math.clamp((guess - from):Dot(span) / math.max(span:Dot(span), 1e-3), 0, 1)
				local gap = flat(from + span * along, guess)
					+ (if span:Dot(heading) < 0 then Config.JoinTurn else 0)
				if gap < best and math.abs(from.Y + span.Y * along - guess.Y) < Config.JoinReach then
					home, goal, best = other, target, gap
				end
				last = point
			end)
		end
	end
	return home, goal
end

function Routes.Spot(context: Context, site: Spawn): (Vector3?, Paths?, Footpaths.Node?)
	local random = context.Random
	local inner = math.max(0, site.Near - flat(site.At, site.Eye))
	local look = site.Look
	for try = 1, 10 do
		local angle = if look and try <= 6
			then math.atan2(look.Z, look.X) + random:NextNumber(-0.8, 0.8)
			else random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(inner, site.Far)
		local guess = site.At + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		local point, paths, node = Routes.Lane(context, guess)
		if point and suits(site, point) then
			return point, paths, node
		end
	end
	return nil, nil, nil
end

local function choose(
	context: Context,
	walker: Walker,
	position: Vector3,
	sitting: boolean
): (Paths?, Footpaths.Node?, Footpaths.Link?)
	local book, random = context.Book, context.Random
	local paths, node, came = walker.Paths, walker.Node, walker.Came
	local gap, reach = context.Near(position), math.max(Config.Keep * 0.85, context.Kept(position))
	local function open(other: Paths, target: Footpaths.Node): boolean
		return context.Ready(other.X, other.Z) and context.Kept(at(other, target)) <= reach
	end
	if gap > Config.Gather then
		local other, target, link = Footpaths.Choose(
			book,
			paths,
			node,
			came,
			random,
			sitting,
			true,
			function(to: Paths, spot: Footpaths.Node)
				return spot ~= came and context.Near(at(to, spot)) <= gap and open(to, spot)
			end
		)
		if target then
			return other, target, link
		end
	end
	return Footpaths.Choose(book, paths, node, came, random, sitting, true, open)
end

local function straight(walker: Walker, position: Vector3): Leg
	walker.Bound = false
	local goal = beside(walker.Paths, walker.Node, position, walker.Side)
	return { Points = { goal }, Seat = nil, Rest = 0 }
end

function Routes.Leg(context: Context, walker: Walker, position: Vector3, now: number, blocked: boolean): Leg?
	walker.Flee = nil
	local came, behind = walker.Came, walker.Behind
	if blocked and came and behind then
		walker.Paths, walker.Node, walker.Came, walker.Behind = behind, came, walker.Node, walker.Paths
		return straight(walker, position)
	elseif walker.Bound and not blocked then
		return straight(walker, position)
	elseif blocked or flat(at(walker.Paths, walker.Node), position) > 16 then
		local paths, node = locate(context, position, if blocked then walker.Node else nil)
		if not paths or not node then
			return nil
		end
		walker.Paths, walker.Node, walker.Came, walker.Behind = paths, node, nil, nil
		return straight(walker, position)
	end
	local random = context.Random
	local paths, node = walker.Paths, walker.Node
	local other, target, link = choose(context, walker, position, now - walker.SatAt > 60)
	if not other or not target or not link then
		return nil
	end
	local points: { Vector3 } = {}
	Footpaths.Trace(paths, node, link, other, target, walker.Side, function(to, x, y, z)
		table.insert(points, Routes.World(to, x, y, z))
	end)
	walker.Came, walker.Behind, walker.Paths, walker.Node = node, paths, other, target
	local seat = other.Seats[target]
	if seat then
		walker.SatAt = now
		local spot = Routes.World(other, seat.X, seat.Y, seat.Z)
		local sit = CFrame.lookAlong(spot, Vector3.new(seat.LookX, 0, seat.LookZ))
		return {
			Points = points,
			Seat = sit,
			Rest = random:NextNumber(Config.SitSeconds[1], Config.SitSeconds[2]),
		}
	end
	local pause = 0
	if lingering[target.Kind] and random:NextNumber() < Config.IdleChance then
		pause = random:NextNumber(Config.IdleSeconds[1], Config.IdleSeconds[2])
	end
	return { Points = points, Seat = nil, Rest = pause }
end

function Routes.Away(context: Context, walker: Walker, position: Vector3, threat: Vector3?): Vector3?
	local current = walker.Flee
	if current and flat(current, position) > 5 then
		if not threat or flat(current, threat) > flat(position, threat) then
			return current
		end
	end
	local paths, node = locate(context, position)
	if not paths or not node then
		return nil
	end
	local best: Vector3?, score = nil, -math.huge
	local function consider(other: Paths, candidate: Footpaths.Node)
		local spot = beside(other, candidate, position, walker.Side)
		if flat(spot, position) < 4 or not context.Ready(other.X, other.Z) then
			return
		end
		local rating = if threat then flat(spot, threat) else context.Random:NextNumber()
		if rating > score then
			best, score = spot, rating
			walker.Paths, walker.Node, walker.Came, walker.Behind = other, candidate, nil, nil
		end
	end
	consider(paths, node)
	for _, link in node.Links do
		local other, target = Footpaths.Resolve(context.Book, paths, link, true)
		if other and target and target.Kind ~= Footpaths.Seat then
			consider(other, target)
		end
	end
	walker.Flee = best
	return best
end

return Routes
