--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Types = require(script.Parent.Types)

type Npc = Types.Npc

local Grid = {}
local cellSize = NpcConfig.GridCell
local cells: { [number]: { Npc } } = {}
local spare: { { Npc } } = {}

local function key(x: number, z: number): number
	return (x + 32768) * 65536 + (z + 32768)
end

function Grid.Rebuild(npcs: { Npc })
	for index, list in cells do
		table.clear(list)
		table.insert(spare, list)
		cells[index] = nil
	end
	for _, npc in npcs do
		local at = npc.Rig.Root.Position
		local id = key(at.X // cellSize, at.Z // cellSize)
		local list = cells[id]
		if not list then
			list = table.remove(spare) or {}
			cells[id] = list
		end
		table.insert(list, npc)
	end
end

function Grid.Near(at: Vector3, radius: number, into: { Npc }): { Npc }
	table.clear(into)
	local reach = math.ceil(radius / cellSize)
	local cx, cz = at.X // cellSize, at.Z // cellSize
	local limit = radius * radius
	for x = cx - reach, cx + reach do
		for z = cz - reach, cz + reach do
			local list = cells[key(x, z)]
			if list then
				for _, npc in list do
					local offset = npc.Rig.Root.Position - at
					if offset.X * offset.X + offset.Z * offset.Z <= limit then
						table.insert(into, npc)
					end
				end
			end
		end
	end
	return into
end

function Grid.Clear()
	table.clear(cells)
	table.clear(spare)
end

return Grid
