--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local Works = require(ReplicatedStorage.World.Works)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Catalog = require(script.Parent.Kit.Catalog)
local Footing = require(script.Parent.Kit.Footing)
local Street = require(script.Parent.Kit.Street)
local Sheath = require(script.Parent.Kit.Sheath)
local Wrecks = require(script.Parent.Wrecks)
local Lots = require(script.Parent.Lots)

export type Emit = (size: Vector3, frame: CFrame, detail: boolean?) -> ()
export type Standing = (x: number, z: number) -> Wrecks.Wreck?

local Solids = {}
local s = Planet.SurfaceScale
local cell, limit = Planet.Cell, Planet.CityRadius
local middles: { [string]: Vector3 } = {}
for _, module in Catalog do
	middles[module.Name] = Vector3.new(module.Size[1] / 2, 0, module.Size[3] / 2) * s
end
local turns = {
	CFrame.identity,
	CFrame.Angles(0, math.pi / 2, 0),
	CFrame.Angles(0, math.pi, 0),
	CFrame.Angles(0, -math.pi / 2, 0),
}
local scratch: { number } = {}
local crust, stub = 4, 1.4

local function slope(emit: Emit, base: CFrame, a: Vector3, b: Vector3, c: Vector3, d: Vector3)
	local middle = (a + b + c + d) / 4
	local along, across = (b + c - a - d) / 2, (c + d - a - b) / 2
	if along.Magnitude < 0.05 or across.Magnitude < 0.05 then
		return
	end
	local up = along:Cross(across)
	if up.Y < 0 then
		up = -up
	end
	local frame = CFrame.fromMatrix(middle, across.Unit, up.Unit)
	emit(
		Vector3.new(across.Magnitude, crust, along.Magnitude),
		base * frame * CFrame.new(0, -crust / 2, 0),
		true
	)
end

function Solids.Origin(x: number, z: number): CFrame
	return CFrame.new(x * cell * s, Planet.RenderHeight, z * cell * s)
end

function Solids.Ground(lot: Layout.Site, origin: CFrame, emit: Emit)
	local rects = Footing.Slabs(lot, Site.Pits(lot.X, lot.Z))
	for at = 1, #rects, 6 do
		local x0, z0, x1, z1, top, deep =
			rects[at], rects[at + 1], rects[at + 2], rects[at + 3], rects[at + 4], rects[at + 5]
		emit(
			Vector3.new((x1 - x0) * s, deep, (z1 - z0) * s),
			origin * CFrame.new((x0 + x1) / 2 * s, top * s - deep / 2, (z0 + z1) / 2 * s)
		)
	end
end

function Solids.Spots(lot: Layout.Site, names: { string }, spots: { number })
	if lot.Kind == "Wild" then
		return
	end
	Street.Visit(lot, function(name, px, py, pz, turn, sway)
		table.insert(names, name)
		table.move({ px, py, pz, turn, sway }, 1, 5, #spots + 1, spots)
	end)
end

function Solids.Anchor(origin: CFrame, name: string, spots: { number }, at: number): CFrame
	local anchor = origin
		* CFrame.new(spots[at] * s, spots[at + 1] * s, spots[at + 2] * s)
		* turns[spots[at + 3] + 1]
	local middle = middles[name]
	if spots[at + 4] ~= 0 and middle then
		anchor = anchor * CFrame.new(middle) * CFrame.Angles(0, spots[at + 4], 0) * CFrame.new(-middle)
	end
	return anchor
end

function Solids.Furniture(anchor: CFrame, name: string, emit: Emit)
	local solids = Street.Solids(name)
	for solid = 1, #solids, 6 do
		local low = Vector3.new(solids[solid], solids[solid + 1], solids[solid + 2])
		local high = Vector3.new(solids[solid + 3], solids[solid + 4], solids[solid + 5])
		emit(((high - low) * s):Max(Vector3.one * 0.3), anchor * CFrame.new((low + high) / 2 * s))
	end
end

local function terraces(
	grid: Structure.Grid,
	mask: buffer,
	mound: (a: number, b: number) -> number,
	middle: CFrame,
	emit: Emit
)
	local dx, dz = grid.W / grid.NX, grid.D / grid.NZ
	for k = 0, grid.NZ - 1 do
		local first, sum = -1, 0
		for i = 0, grid.NX do
			local heap = 0
			if i < grid.NX and not Structure.Live(grid, mask, i, 0, k) then
				heap = math.min(mound(i, k), mound(i, k + 1), mound(i + 1, k + 1), mound(i + 1, k))
			end
			if heap > 0.3 then
				first, sum = if first < 0 then i else first, sum + heap
			elseif first >= 0 then
				local high = sum / (i - first)
				emit(
					Vector3.new((i - first) * dx, high, dz) * s,
					middle
						* CFrame.new(
							((first + i) / 2 * dx - grid.W / 2) * s,
							high / 2 * s,
							((k + 0.5) * dz - grid.D / 2) * s
						),
					true
				)
				first, sum = -1, 0
			end
		end
	end
end

function Solids.Tower(
	lot: Layout.Site,
	city: number,
	origin: CFrame,
	wreck: Wrecks.Wreck?,
	emit: Emit,
	coarse: boolean?
)
	local plot = lot.Tower
	if not plot then
		return
	end
	local grid = if wreck then wreck.Grid else Wrecks.Grid(city, lot.X, lot.Z)
	local middle = origin * CFrame.new((plot[1] + plot[2]) / 2 * s, 0, (plot[3] + plot[4]) / 2 * s)
	if not wreck then
		emit(Vector3.new(grid.W, grid.H, grid.D) * s, middle * CFrame.new(0, grid.H / 2 * s, 0))
		return
	end
	local mask = wreck.Mask
	local dx, dy, dz = grid.W / grid.NX, grid.H / grid.NY, grid.D / grid.NZ
	local _, tall, _, noise = Layout.Tower(lot.X, lot.Z, lot.Seed, limit, cell)
	local shape = {
		Plan = Lots.Plan(city, lot.X, lot.Z),
		W = grid.W,
		H = grid.H,
		D = grid.D,
		Shoulder = Layout.Shoulder(tall, noise),
		Crown = Layout.Crown,
		NX = grid.NX,
		NY = grid.NY,
		NZ = grid.NZ,
		Alive = function(i, j, k)
			return Structure.Live(grid, mask, i, j, k)
		end,
	}
	local mound = Sheath.Mound(shape)
	if coarse and mound then
		terraces(grid, mask, mound, middle, emit)
		mound = nil
	elseif not coarse then
		Sheath.Remnants(shape, function(ax, az, bx, bz, top, tx, tz)
			local low = Vector3.new((ax + bx) / 2, 0, (az + bz) / 2) * s
			local rise = Vector3.new(tx, top, tz) * s
			local along = Vector3.new(bx - ax, 0, bz - az) * s
			emit(
				Vector3.new(along.Magnitude, rise.Magnitude, stub),
				middle * CFrame.fromMatrix(low + rise / 2, along.Unit, rise.Unit),
				true
			)
		end)
	end
	for k = -1, if mound then grid.NZ else -2 do
		for i = -1, grid.NX do
			local inner = i >= 0 and k >= 0 and i < grid.NX and k < grid.NZ
			if not mound or (inner and Structure.Live(grid, mask, i, 0, k)) then
				continue
			end
			local x0, x1 = (i * dx - grid.W / 2) * s, ((i + 1) * dx - grid.W / 2) * s
			local z0, z1 = (k * dz - grid.D / 2) * s, ((k + 1) * dz - grid.D / 2) * s
			local a, b, c, d = mound(i, k), mound(i, k + 1), mound(i + 1, k + 1), mound(i + 1, k)
			if math.max(a, b, c, d) > 0.3 then
				slope(
					emit,
					middle,
					Vector3.new(x0, a * s, z0),
					Vector3.new(x0, b * s, z1),
					Vector3.new(x1, c * s, z1),
					Vector3.new(x1, d * s, z0)
				)
			end
		end
	end
	for index = 0, Structure.Boxes(grid, mask, scratch) - 1 do
		local at = index * 6
		local i0, i1, j0, j1, k0, k1 =
			scratch[at + 1],
			scratch[at + 2],
			scratch[at + 3],
			scratch[at + 4],
			scratch[at + 5],
			scratch[at + 6]
		emit(
			Vector3.new((i1 - i0) * dx, (j1 - j0) * dy, (k1 - k0) * dz) * s,
			middle
				* CFrame.new(
					((i0 + i1) / 2 * dx - grid.W / 2) * s,
					(j0 + j1) / 2 * dy * s,
					((k0 + k1) / 2 * dz - grid.D / 2) * s
				)
		)
	end
end

local function rubble(lot: Layout.Site, city: number, origin: CFrame, standing: Standing, emit: Emit)
	for _, site in Works.Covering(Planet.Cities[city].Seed, limit, lot.X, lot.Z) do
		local wreck = standing(site.X, site.Z)
		if not wreck or site.Kind ~= Works.Landmark then
			continue
		end
		local shift = Vector3.new(site.X - lot.X, 0, site.Z - lot.Z) * cell
		for piece = 1, site.Count do
			local x0, z0, x1, z1, y0, y1, support = Works.Box(site, piece)
			local mx, mz = shift.X + (x0 + x1) / 2, shift.Z + (z0 + z1) / 2
			local inside = math.abs(mx) <= cell / 2 and math.abs(mz) <= cell / 2
			if support < 0 or y0 > 1 or not inside or Works.Live(site, wreck.Mask, piece) then
				continue
			end
			local high = math.clamp((y1 - y0) * 0.12, 0.6, 4)
			local wide, deep = (x1 - x0) * 0.35, (z1 - z0) * 0.35
			local inset = math.min(high * 1.6, wide * 0.7, deep * 0.7)
			local ax, az, bx, bz = (mx - wide) * s, (mz - deep) * s, (mx + wide) * s, (mz + deep) * s
			local top, edge = high * s, inset * s
			emit(
				Vector3.new(bx - ax - edge * 2, top, bz - az - edge * 2):Max(Vector3.one * 0.3),
				origin * CFrame.new(mx * s, top / 2, mz * s)
			)
			local e, f = Vector3.new(ax + edge, top, az + edge), Vector3.new(ax + edge, top, bz - edge)
			local g, h = Vector3.new(bx - edge, top, bz - edge), Vector3.new(bx - edge, top, az + edge)
			slope(emit, origin, Vector3.new(ax, 0, az), Vector3.new(ax, 0, bz), f, e)
			slope(emit, origin, h, g, Vector3.new(bx, 0, bz), Vector3.new(bx, 0, az))
			slope(emit, origin, Vector3.new(ax, 0, az), e, h, Vector3.new(bx, 0, az))
			slope(emit, origin, f, Vector3.new(ax, 0, bz), Vector3.new(bx, 0, bz), g)
		end
	end
end

function Solids.Works(lot: Layout.Site, city: number, origin: CFrame, standing: Standing, emit: Emit)
	local seed = Planet.Cities[city].Seed
	local blocks = Footing.Blocks(lot)
	for at = 1, #blocks, 10 do
		local piece = blocks[at + 8]
		if piece > 0 then
			local ax, az = Works.Anchor(lot.X, lot.Z, blocks[at + 9])
			local site = Works.Find(seed, limit, ax, az)
			if site then
				local wreck = standing(site.X, site.Z)
				if wreck and not Works.Live(site, wreck.Mask, piece) then
					continue
				end
			end
		end
		local a = Vector3.new(blocks[at], blocks[at + 1], blocks[at + 2]) * s
		local b = Vector3.new(blocks[at + 3], blocks[at + 4], blocks[at + 5]) * s
		local thick = blocks[at + 7] * s
		local middle = (a + b) / 2
		emit(
			Vector3.new(blocks[at + 6] * s, thick, (b - a).Magnitude),
			origin * CFrame.lookAt(middle, b, Vector3.yAxis) * CFrame.new(0, -thick / 2, 0)
		)
	end
	rubble(lot, city, origin, standing, emit)
end

return Solids
