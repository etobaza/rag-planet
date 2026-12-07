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
	Flee: Vector3?,
	SatAt: number,
	Bound: boolean,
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

local function locate(context: Context, position: Vector3): (Paths?, Footpaths.Node?)
	local east, south = position.X / s, position.Z / s
	local x, z = math.round(east / cell), math.round(south / cell)
	if not context.Ready(x, z) then
		return nil, nil
	end
	local paths = Footpaths.Cell(context.Book, x, z)
	local node = Footpaths.Nearest(paths, east - x * cell, south - z * cell)
	return paths, node
end

Routes.Locate = locate

function Routes.Walker(paths: Paths, node: Footpaths.Node, bound: boolean): Walker
	return { Paths = paths, Node = node, Came = nil, Flee = nil, SatAt = -math.huge, Bound = bound }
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

function Routes.Leg(context: Context, walker: Walker, position: Vector3, now: number): Leg?
	walker.Flee = nil
	if walker.Bound then
		walker.Bound = false
		return { Points = { at(walker.Paths, walker.Node) }, Seat = nil, Rest = 0 }
	elseif flat(at(walker.Paths, walker.Node), position) > 16 then
		local paths, node = locate(context, position)
		if not paths or not node then
			return nil
		end
		walker.Paths, walker.Node, walker.Came = paths, node, nil
		return { Points = { at(paths, node) }, Seat = nil, Rest = 0 }
	end
	local random = context.Random
	local paths, node = walker.Paths, walker.Node
	local gap = context.Near(position)
	for try = 1, 3 do
		local sitting = now - walker.SatAt > 60
		local other, target, link =
			Footpaths.Choose(context.Book, paths, node, walker.Came, random, sitting, true)
		if not other or not target or not link then
			return nil
		end
		local goal = at(other, target)
		local strays = try < 3 and gap > Config.Gather and context.Near(goal) > gap
		if strays or not context.Ready(other.X, other.Z) or context.Kept(goal) > Config.Keep * 0.85 then
			continue
		end
		local points: { Vector3 } = {}
		local bend = link.Bend
		if bend then
			for index = 1, #bend, 3 do
				table.insert(points, Routes.World(paths, bend[index], bend[index + 1], bend[index + 2]))
			end
		end
		table.insert(points, goal)
		walker.Came, walker.Paths, walker.Node = node, other, target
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
	return nil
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
		local spot = at(other, candidate)
		if flat(spot, position) < 4 or not context.Ready(other.X, other.Z) then
			return
		end
		local rating = if threat then flat(spot, threat) else context.Random:NextNumber()
		if rating > score then
			best, score = spot, rating
			walker.Paths, walker.Node, walker.Came = other, candidate, nil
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
