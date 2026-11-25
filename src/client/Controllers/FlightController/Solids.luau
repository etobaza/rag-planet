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

export type Emit = (size: Vector3, frame: CFrame) -> ()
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

function Solids.Tower(lot: Layout.Site, city: number, origin: CFrame, wreck: Wrecks.Wreck?, emit: Emit)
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
	local mound = Sheath.Mound({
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
	})
	for k = -1, if mound then grid.NZ else -2 do
		for i = -1, grid.NX do
			local inner = i >= 0 and k >= 0 and i < grid.NX and k < grid.NZ
			local heap = if mound
				then math.min(mound(i, k), mound(i, k + 1), mound(i + 1, k + 1), mound(i + 1, k))
				else 0
			if heap > 0.3 and not (inner and Structure.Live(grid, mask, i, 0, k)) then
				emit(
					Vector3.new(dx, heap, dz) * s,
					middle
						* CFrame.new(
							((i + 0.5) * dx - grid.W / 2) * s,
							heap / 2 * s,
							((k + 0.5) * dz - grid.D / 2) * s
						)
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
			emit(
				Vector3.new((x1 - x0) * 0.55, high, (z1 - z0) * 0.55) * s,
				origin * CFrame.new(mx * s, high / 2 * s, mz * s)
			)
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
