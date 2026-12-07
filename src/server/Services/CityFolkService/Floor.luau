--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Works = require(ReplicatedStorage.World.Works)
local PropLedger = require(ReplicatedStorage.World.PropLedger)
local Site = require(ReplicatedStorage.Sandbox.Site)
local downed = require(script.Parent.Parent.Parent.Utils.StreetLedger)
local Solids = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Solids)
local Wrecks = require(StarterPlayer.StarterPlayerScripts.Controllers.FlightController.Wrecks)

export type Ruin = (x: number, z: number) -> Wrecks.Wreck?
type Block = {
	Lot: Layout.Site,
	Origin: CFrame,
	Ground: { Part },
	Tower: { Part },
	Works: { Part },
	Names: { string },
	Spots: { number },
	Sign: string,
}
type Prop = { Parts: { Part }, Until: number }
export type Floor = {
	Root: Folder,
	Idle: { Part },
	Made: number,
	Live: number,
	Short: number,
	Blocks: { [number]: Block },
	Wanted: { [number]: number },
	Props: { [number]: Prop },
	Ruin: Ruin,
	Owed: boolean,
	Trimmed: number,
	Pending: boolean,
}

local Floor = { Group = "CityFloor" }
local s, cell, limit = Planet.SurfaceScale, Planet.Cell, Planet.CityRadius
local seed = Planet.Cities[1].Seed
local heapReserve, rebuilds = 500, 2

local function key(x: number, z: number): number
	return (x + limit + 1) * 1024 + z + limit + 1
end

local function fresh(floor: Floor): Part?
	if floor.Made >= Config.Parts then
		return nil
	end
	floor.Made += 1
	local part = Instance.new("Part")
	part.Name = "Floor"
	part.Anchored, part.Transparency, part.CastShadow = true, 1, false
	part.CanTouch, part.CanQuery = false, false
	part.CollisionGroup = Floor.Group
	part.Parent = floor.Root
	return part
end

local function take(floor: Floor, list: { Part }, size: Vector3, frame: CFrame)
	local part = table.remove(floor.Idle) or fresh(floor)
	if not part then
		floor.Short += 1
		return
	end
	part.Size, part.CFrame, part.CanCollide = size, frame, true
	floor.Live += 1
	table.insert(list, part)
end

local function release(floor: Floor, list: { Part })
	for _, part in list do
		part.CanCollide = false
		table.insert(floor.Idle, part)
	end
	floor.Live -= #list
	table.clear(list)
end

local function into(floor: Floor, list: { Part }): Solids.Emit
	return function(size, frame, detail)
		if detail and floor.Live >= Config.Parts - heapReserve then
			floor.Trimmed += 1
			return
		end
		take(floor, list, size, frame)
	end
end

local function sign(floor: Floor, lot: Layout.Site): string
	local wreck = floor.Ruin(lot.X, lot.Z)
	local marks = { if wreck then tostring(wreck.Alive) else "-" }
	for _, site in Works.Covering(seed, limit, lot.X, lot.Z) do
		local other = floor.Ruin(site.X, site.Z)
		table.insert(marks, if other then tostring(other.Alive) else "-")
	end
	return table.concat(marks, ",")
end

local function structure(floor: Floor, block: Block)
	release(floor, block.Tower)
	release(floor, block.Works)
	local lot = block.Lot
	Solids.Tower(lot, 1, block.Origin, floor.Ruin(lot.X, lot.Z), into(floor, block.Tower), true)
	Solids.Works(lot, 1, block.Origin, floor.Ruin, into(floor, block.Works))
	block.Sign = sign(floor, lot)
end

local function build(floor: Floor, x: number, z: number): Block
	local lot = Layout.Describe(x, z, seed, limit, cell)
	local block: Block = {
		Lot = lot,
		Origin = Solids.Origin(x, z),
		Ground = {},
		Tower = {},
		Works = {},
		Names = {},
		Spots = {},
		Sign = "",
	}
	if lot.Clear then
		Solids.Ground(lot, block.Origin, into(floor, block.Ground), Site.Lawn(x, z))
		return block
	end
	Solids.Ground(lot, block.Origin, into(floor, block.Ground))
	Solids.Spots(lot, block.Names, block.Spots)
	structure(floor, block)
	return block
end

local function drop(floor: Floor, id: number)
	local block = floor.Blocks[id]
	if block then
		release(floor, block.Ground)
		release(floor, block.Tower)
		release(floor, block.Works)
		floor.Blocks[id] = nil
	end
	for propId, prop in floor.Props do
		if propId // 512 == id then
			release(floor, prop.Parts)
			floor.Props[propId] = nil
		end
	end
end

function Floor.New(root: Folder, ruin: Ruin): Floor
	return {
		Root = root,
		Idle = {},
		Made = 0,
		Live = 0,
		Short = 0,
		Blocks = {},
		Wanted = {},
		Props = {},
		Ruin = ruin,
		Owed = false,
		Trimmed = 0,
		Pending = false,
	}
end

function Floor.Cell(position: Vector3): (number, number, number, number)
	local east, south = position.X / s, position.Z / s
	local x, z = math.round(east / cell), math.round(south / cell)
	return x, z, east - x * cell, south - z * cell
end

function Floor.Want(floor: Floor, x: number, z: number, expiry: number)
	if math.abs(x) <= limit and math.abs(z) <= limit then
		local id = key(x, z)
		floor.Wanted[id] = math.max(floor.Wanted[id] or 0, expiry)
	end
end

function Floor.Around(floor: Floor, position: Vector3, expiry: number)
	local x, z, ex, ez = Floor.Cell(position)
	local edge = cell / 2 - 24
	local dx = if ex > edge then 1 elseif ex < -edge then -1 else 0
	local dz = if ez > edge then 1 elseif ez < -edge then -1 else 0
	Floor.Want(floor, x, z, expiry)
	Floor.Want(floor, x + dx, z, expiry)
	Floor.Want(floor, x, z + dz, expiry)
	Floor.Want(floor, x + dx, z + dz, expiry)
end

function Floor.Ready(floor: Floor, x: number, z: number): boolean
	return floor.Blocks[key(x, z)] ~= nil
end

function Floor.Lot(floor: Floor, x: number, z: number): Layout.Site?
	local block = floor.Blocks[key(x, z)]
	return if block then block.Lot else nil
end

function Floor.Now(floor: Floor, x: number, z: number, expiry: number)
	Floor.Want(floor, x, z, expiry)
	local id = key(x, z)
	if floor.Wanted[id] and not floor.Blocks[id] then
		floor.Blocks[id] = build(floor, x, z)
	end
end

function Floor.Furnish(floor: Floor, position: Vector3, radius: number, expiry: number)
	if floor.Live > Config.Parts - Config.PropReserve then
		return
	end
	local cx, cz = Floor.Cell(position)
	local east, south = position.X / s, position.Z / s
	local wide = (radius + 3) ^ 2
	for x = cx - 1, cx + 1 do
		for z = cz - 1, cz + 1 do
			local id = key(x, z)
			local block = floor.Blocks[id]
			if not block then
				continue
			end
			local ex, ez = east - x * cell, south - z * cell
			local spots = block.Spots
			for index, name in block.Names do
				local at = index * 5 - 4
				if (spots[at] - ex) ^ 2 + (spots[at + 2] - ez) ^ 2 > wide then
					continue
				end
				local propId = id * 512 + index
				local prop = floor.Props[propId]
				if PropLedger.Has(downed, PropLedger.Id(x, z, index)) then
					continue
				elseif prop then
					prop.Until = math.max(prop.Until, expiry)
				else
					local made: Prop = { Parts = {}, Until = expiry }
					Solids.Furniture(
						Solids.Anchor(block.Origin, name, spots, at),
						name,
						into(floor, made.Parts)
					)
					floor.Props[propId] = made
				end
			end
		end
	end
end

local function extend(floor: Floor, now: number, near: (position: Vector3) -> number)
	local count = 0
	for _ in floor.Blocks do
		count += 1
	end
	local best, score, waiting = nil :: number?, math.huge, 0
	for id, expiry in floor.Wanted do
		if expiry < now then
			floor.Wanted[id] = nil
		elseif not floor.Blocks[id] then
			waiting += 1
			local x, z = id // 1024 - limit - 1, id % 1024 - limit - 1
			local gap = near(Vector3.new(x * cell * s, 0, z * cell * s))
			if gap < score then
				best, score = id, gap
			end
		end
	end
	floor.Pending = waiting > 1 and count < Config.Cells
	if best and count < Config.Cells then
		floor.Blocks[best] = build(floor, best // 1024 - limit - 1, best % 1024 - limit - 1)
	end
end

function Floor.Step(floor: Floor, now: number, near: (position: Vector3) -> number, refresh: boolean)
	for id in floor.Blocks do
		local expiry = floor.Wanted[id]
		if not expiry or expiry < now then
			drop(floor, id)
		end
	end
	for propId, prop in floor.Props do
		local id = propId // 512
		local fallen =
			PropLedger.Has(downed, PropLedger.Id(id // 1024 - limit - 1, id % 1024 - limit - 1, propId % 512))
		if prop.Until < now or fallen then
			release(floor, prop.Parts)
			floor.Props[propId] = nil
		end
	end
	extend(floor, now, near)
	if not refresh and not floor.Owed then
		return
	end
	local left = rebuilds
	floor.Owed = false
	for _, block in floor.Blocks do
		if not block.Lot.Clear and sign(floor, block.Lot) ~= block.Sign then
			if left <= 0 then
				floor.Owed = true
				return
			end
			left -= 1
			structure(floor, block)
		end
	end
end

function Floor.Clear(floor: Floor)
	for id in floor.Blocks do
		drop(floor, id)
	end
	table.clear(floor.Wanted)
end

return Floor
