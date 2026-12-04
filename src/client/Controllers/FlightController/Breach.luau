--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Aura = require(script.Parent.Aura)
local CityMesh = require(script.Parent.CityMesh)
local Collapse = require(script.Parent.Collapse)
local Lots = require(script.Parent.Lots)
local Pace = require(script.Parent.Pace)
local Wrecks = require(script.Parent.Wrecks)

type Plot = { Grid: Structure.Grid, CellX: number, CellZ: number, X: number, Z: number, Wall: Color3 }
export type State = {
	Aura: Aura.Aura,
	Debris: Collapse.Pool,
	Plots: { [number]: Plot },
	Open: { [number]: boolean },
	Held: number,
	City: number,
	Wrecks: Wrecks.Registry,
	From: Vector3,
	Span: Vector3,
	Found: Plot?,
	At: number,
	Visit: (x: number, z: number) -> boolean,
	Tower: Plot?,
	Last: Vector3?,
	Entered: number,
	Strength: number,
	Puff: number,
}

local Breach = {}
local s = Planet.SurfaceScale
local cell, limit = Planet.Cell, Planet.CityRadius

local function place(at: Vector3): Vector3
	return Vector3.new(at.X * s, Planet.RenderHeight + at.Y * s, at.Z * s)
end

local function leave(plot: Plot, from: Vector3, span: Vector3): number
	local grid = plot.Grid
	local _, out =
		Layout.Contact(from.X, from.Y, from.Z, span.X, span.Y, span.Z, plot.X, plot.Z, grid.W, grid.H, grid.D)
	return out
end

local function survey(city: number, x: number, z: number): Plot?
	if Layout.Kind(x, z, Planet.Cities[city].Seed, limit) ~= "Tower" or Wrecks.Site(city, x, z) then
		return nil
	end
	local plan, east, south = Lots.Plan(city, x, z)
	return {
		Grid = Wrecks.Grid(city, x, z),
		CellX = x,
		CellZ = z,
		X = east,
		Z = south,
		Wall = CityMesh.Wall(plan),
	}
end

local function forget(state: State)
	table.clear(state.Plots)
	table.clear(state.Open)
	state.Held = 0
end

local function lookup(state: State, x: number, z: number): Plot?
	local key = (x + limit) * (2 * limit + 1) + z + limit
	if state.Open[key] then
		return nil
	end
	local plot: Plot? = state.Plots[key]
	if not plot then
		if state.Held >= 48 then
			forget(state)
		end
		plot = survey(state.City, x, z)
		state.Held += 1
		if plot then
			state.Plots[key] = plot
		else
			state.Open[key] = true
		end
	end
	return plot
end

local function contact(state: State, plot: Plot): number?
	local from, span, grid = state.From, state.Span, plot.Grid
	local x, z = from.X - plot.X, from.Z - plot.Z
	local wreck = Wrecks.Standing(state.Wrecks, state.City, plot.CellX, plot.CellZ)
	if not wreck then
		return (Layout.Contact(x, from.Y, z, span.X, span.Y, span.Z, 0, 0, grid.W, grid.H, grid.D))
	elseif wreck.Alive == 0 then
		return nil
	end
	return Structure.Trace(wreck.Grid, wreck.Mask, x, from.Y, z, span.X, span.Y, span.Z)
end

local function probe(state: State, x: number, z: number): boolean
	local plot = lookup(state, x, z)
	local t = if plot then contact(state, plot) else nil
	if not plot or not t then
		return false
	end
	state.Found, state.At = plot, t
	return true
end

local function solid(state: State, plot: Plot, at: Vector3, back: Vector3): boolean
	local wreck = Wrecks.Standing(state.Wrecks, state.City, plot.CellX, plot.CellZ)
	if not wreck then
		return true
	end
	local grid = wreck.Grid
	local reach = back * (grid.Reach * 2 + 2)
	local x, z = at.X - plot.X, at.Z - plot.Z
	return wreck.Alive > 0 and Structure.Trace(grid, wreck.Mask, x, at.Y, z, reach.X, reach.Y, reach.Z) ~= nil
end

local function burst(
	state: State,
	phase: "Enter" | "Exit",
	plot: Plot,
	at: Vector3,
	forward: Vector3,
	speed: number,
	strength: number
)
	local point, pace = place(at), speed * s
	Aura.Breach(state.Aura, phase, point, forward, pace, strength, plot.Wall)
	Collapse.Wound(state.Debris, point, if phase == "Enter" then -forward else forward, strength)
	Collapse.Hurl(state.Debris, point, forward, 3 + 4 * strength, plot.Wall, pace)
end

local function plough(state: State, plot: Plot, at: Vector3, forward: Vector3, speed: number, dt: number)
	state.Puff -= dt
	if state.Puff <= 0 then
		state.Puff = Planet.BreachPuff * (4 - Pace.Tier()) / Pace.Scale
		Aura.Breach(state.Aura, "Inside", place(at), forward, speed * s, 1, plot.Wall)
	end
end

local function arrive(
	state: State,
	from: Vector3,
	at: Vector3,
	forward: Vector3,
	speed: number
): (Vector3?, number)
	local span = at - from
	state.From, state.Span, state.Found = from, span, nil
	Layout.Trace(from.X, from.Z, span.X, span.Z, cell, limit, state.Visit)
	local plot = state.Found
	if not plot then
		return nil, 0
	end
	local clock = os.clock()
	local strength = math.clamp(speed / (Planet.ImpactSpeed * 4), 0.3, 1)
	if clock - state.Entered < Planet.BreachChain then
		strength *= 0.6
	end
	local point = from + span * state.At
	state.Tower, state.Entered, state.Strength, state.Puff = plot, clock, strength, Planet.BreachPuff
	burst(state, "Enter", plot, point, forward, speed, strength)
	return point, strength
end

local function depart(
	state: State,
	tower: Plot,
	from: Vector3,
	at: Vector3,
	forward: Vector3,
	speed: number
): (Vector3?, number)
	local span = at - from
	local out = leave(tower, from, span)
	if out > 1 then
		return nil, 0
	end
	local gap = from + span * math.max(out, 0)
	state.Tower = nil
	if not solid(state, tower, gap, -forward) then
		return gap + forward * 0.05, 0
	end
	burst(state, "Exit", tower, gap, forward, speed, state.Strength)
	return gap + forward * 0.05, state.Strength * 0.6
end

function Breach.Create(aura: Aura.Aura, debris: Collapse.Pool): State
	local state: State
	local function visit(x: number, z: number): boolean
		return probe(state, x, z)
	end
	state = {
		Aura = aura,
		Debris = debris,
		Plots = {},
		Open = {},
		Held = 0,
		City = 0,
		Wrecks = {},
		From = Vector3.zero,
		Span = Vector3.zero,
		Found = nil,
		At = 0,
		Visit = visit,
		Tower = nil,
		Last = nil,
		Entered = 0,
		Strength = 0,
		Puff = 0,
	}
	return state
end

function Breach.Step(
	state: State,
	wrecks: Wrecks.Registry,
	city: number,
	at: Vector3,
	speed: number,
	fast: boolean,
	dt: number
): number
	local last = state.Last
	if city ~= state.City then
		forget(state)
		state.City, last = city, nil
	end
	local low = fast and at.Y < Planet.BreachCeiling
	local span = if last then at - last else Vector3.zero
	local length = span.Magnitude
	if not low or not last or length > 400 then
		state.Last, state.Tower = if low then at else nil, nil
		return 0
	elseif length < 1e-3 then
		return 0
	end
	state.Wrecks = wrecks
	local forward = span / length
	local cursor: Vector3, hit = last, 0
	for _ = 1, 2 do
		if (at - cursor):Dot(forward) <= 0 then
			break
		end
		local tower = state.Tower
		local moved: Vector3?, strength
		if tower then
			moved, strength = depart(state, tower, cursor, at, forward, speed)
		else
			moved, strength = arrive(state, cursor, at, forward, speed)
		end
		cursor, hit = moved or at, math.max(hit, strength)
		if not moved then
			break
		end
	end
	local inside = state.Tower
	if inside and hit == 0 and cursor == at then
		plough(state, inside, at, forward, speed, dt)
	end
	state.Last = cursor
	return hit
end

return Breach
