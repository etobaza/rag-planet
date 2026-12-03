--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ledger = require(ReplicatedStorage.World.PropLedger)

local Downed = { Revision = 0, Count = 0 }
local where: { [number]: number } = {}
local taken: { [number]: number } = {}
local step, shift, wide = 64, 400000, 1000000

local function spot(x: number, z: number): number
	return (math.round(x * step) + shift) * wide + math.round(z * step) + shift
end

function Downed.Set(id: number, x: number, z: number): boolean
	if where[id] then
		return false
	end
	local key = spot(x, z)
	where[id] = key
	taken[key] = (taken[key] or 0) + 1
	Downed.Count += 1
	Downed.Revision += 1
	return true
end

function Downed.Clear(id: number): boolean
	local key = where[id]
	if not key then
		return false
	end
	where[id] = nil
	local count = taken[key] or 1
	if count > 1 then
		taken[key] = count - 1
	else
		taken[key] = nil
	end
	Downed.Count -= 1
	Downed.Revision += 1
	return true
end

function Downed.Is(id: number): boolean
	return where[id] ~= nil
end

function Downed.Has(x: number, z: number, index: number): boolean
	return Downed.Count > 0 and where[Ledger.Id(x, z, index)] ~= nil
end

function Downed.Gone(x: number, z: number): boolean
	return Downed.Count > 0 and taken[spot(x, z)] ~= nil
end

function Downed.Each(visit: (id: number) -> ())
	for id in where do
		visit(id)
	end
end

function Downed.Reset()
	table.clear(where)
	table.clear(taken)
	Downed.Count = 0
	Downed.Revision += 1
end

return Downed
