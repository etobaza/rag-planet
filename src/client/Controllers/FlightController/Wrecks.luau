--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)
local ImpactWire = require(ReplicatedStorage.World.ImpactWire)

export type Wreck = {
	City: number,
	X: number,
	Z: number,
	Expires: number,
	Grid: Structure.Grid,
	Mask: buffer,
	Alive: number,
}
export type Registry = { [string]: Wreck }
local Wrecks = {}

function Wrecks.Grid(city: number, x: number, z: number): Structure.Grid
	local w, h, d = Layout.Tower(x, z, Planet.Cities[city].Seed)
	local nx, ny, nz = Layout.Cells(w, h, d)
	return Structure.Grid(w, h, d, nx, ny, nz)
end

function Wrecks.Standing(registry: Registry, city: number, x: number, z: number): Wreck?
	local wreck = registry[`{city}/{x}/{z}`]
	return if wreck and wreck.Expires > workspace:GetServerTimeNow() then wreck else nil
end

local function intact(city: number, x: number, z: number): Wreck
	local grid = Wrecks.Grid(city, x, z)
	return {
		City = city,
		X = x,
		Z = z,
		Expires = 0,
		Grid = grid,
		Mask = Structure.Full(grid),
		Alive = grid.Count,
	}
end

function Wrecks.Apply(
	registry: Registry,
	city: number,
	change: ImpactWire.Change,
	now: number,
	effects: boolean
): (Wreck?, buffer?)
	local x, z = change.X, change.Z
	local id = `{city}/{x}/{z}`
	if change.Kind == ImpactWire.Clear then
		registry[id] = nil
		return nil, nil
	end
	if change.Kind == ImpactWire.Snapshot then
		local snapshot = intact(city, x, z)
		snapshot.Mask = change.Mask or buffer.create(snapshot.Grid.Bytes)
		snapshot.Alive = Structure.Count(snapshot.Mask)
		snapshot.Expires = now + (change.Remaining or 0)
		registry[id] = snapshot
		return snapshot, nil
	end
	local standing = registry[id]
	local wreck = if standing and change.Kind == ImpactWire.Hit then standing else intact(city, x, z)
	registry[id] = wreck
	local shape = assert(change.Shape, "A hit needs a shape")
	local grid, mask = wreck.Grid, wreck.Mask
	local fallen = if effects then buffer.create(grid.Bytes) else nil
	local removed =
		Structure.Carve(grid, mask, shape[1], shape[2], shape[3], shape[4], shape[5], shape[6], shape[7])
	if removed > 0 then
		removed += Structure.Settle(grid, mask, Planet.CollapseStrength, fallen)
	end
	wreck.Alive -= removed
	wreck.Expires = now + Planet.RebuildSeconds
	return wreck, fallen
end

return Wrecks
