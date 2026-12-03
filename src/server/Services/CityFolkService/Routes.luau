--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Footpaths = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Footpaths)

type Paths = Footpaths.Paths
export type Leg = { Points: { Vector3 }, Seat: CFrame?, Rest: number }
export type Walker = {
	Paths: Footpaths.Paths,
	Node: Footpaths.Node,
	Came: Footpaths.Node?,
	Flee: Vector3?,
	SatAt: number,
}
export type Context = {
	Book: Footpaths.Book,
	Ready: (x: number, z: number) -> boolean,
	Near: (position: Vector3) -> number,
	Random: Random,
}

local Routes = {}
local s, base, cell, limit = Planet.SurfaceScale, Planet.RenderHeight, Planet.Cell, Planet.CityRadius
local seed = Planet.Cities[1].Seed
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

local function hidden(from: Vector3, to: Vector3): boolean
	local a = Vector3.new(from.X / s, (from.Y - base) / s, from.Z / s)
	local b = Vector3.new(to.X / s, (to.Y - base) / s, to.Z / s)
	local delta = b - a
	local blocked = false
	Layout.Trace(a.X, a.Z, delta.X, delta.Z, cell, limit, function(x, z)
		if Layout.Kind(x, z, seed, limit) ~= "Tower" then
			return false
		end
		local w, h, d = Layout.Tower(x, z, seed, limit, cell)
		local ox, oz = Layout.Lot(x, z, seed, limit, cell)
		blocked = Layout.Contact(
			a.X,
			a.Y,
			a.Z,
			delta.X,
			delta.Y,
			delta.Z,
			x * cell + ox,
			z * cell + oz,
			w,
			h,
			d
		) ~= nil
		return blocked
	end)
	return blocked
end

function Routes.Walker(paths: Paths, node: Footpaths.Node): Walker
	return { Paths = paths, Node = node, Came = nil, Flee = nil, SatAt = -math.huge }
end

function Routes.Spot(
	context: Context,
	anchor: Vector3,
	taken: { Vector3 },
	eye: Vector3?
): (Paths?, Footpaths.Node?)
	local random = context.Random
	for attempt = 1, 8 do
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = if attempt <= 5
			then random:NextNumber(Config.SpawnNear, Config.SpawnFar)
			else random:NextNumber(Config.SpawnOpen[1], Config.SpawnOpen[2])
		local guess = anchor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		local paths, node = locate(context, guess)
		if not paths or not node or node.Kind == Footpaths.Seat then
			continue
		end
		local spot = at(paths, node)
		if Site.Inside(spot, Config.Margin) or context.Near(spot) < Config.SpawnNear * 0.8 then
			continue
		end
		local crowded = false
		for _, other in taken do
			crowded = crowded or flat(other, spot) < Config.Spacing
		end
		if
			crowded
			or (attempt <= 5 and not hidden((eye or anchor) + Vector3.yAxis * 2, spot + Vector3.yAxis * 3))
		then
			continue
		end
		return paths, node
	end
	return nil, nil
end

function Routes.Leg(context: Context, walker: Walker, position: Vector3, now: number): Leg?
	walker.Flee = nil
	if flat(at(walker.Paths, walker.Node), position) > 16 then
		local paths, node = locate(context, position)
		if not paths or not node then
			return nil
		end
		walker.Paths, walker.Node, walker.Came = paths, node, nil
		return { Points = { at(paths, node) }, Seat = nil, Rest = 0 }
	end
	local random = context.Random
	local paths, node = walker.Paths, walker.Node
	for _ = 1, 3 do
		local sitting = now - walker.SatAt > 60
		local other, target, link =
			Footpaths.Choose(context.Book, paths, node, walker.Came, random, sitting, true)
		if not other or not target or not link then
			return nil
		end
		local goal = at(other, target)
		if not context.Ready(other.X, other.Z) or context.Near(goal) > Config.Keep * 0.85 then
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
