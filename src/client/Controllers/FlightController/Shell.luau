--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(ReplicatedStorage.World.CityLayout)
local Structure = require(ReplicatedStorage.World.Structure)

local Shell = {}

function Shell.Boxes(grid: Structure.Grid, mask: buffer, shoulder: number, out: { number }): number
	local cells: { number } = {}
	local count = Structure.Boxes(grid, mask, cells)
	table.clear(out)
	local total = 0
	local function emit(at: number, low: number, high: number, scale: number)
		local base = total * 6
		out[base + 1] = (cells[at + 1] * grid.SX - grid.W / 2) * scale
		out[base + 2] = (cells[at + 2] * grid.SX - grid.W / 2) * scale
		out[base + 3], out[base + 4] = low, high
		out[base + 5] = (cells[at + 5] * grid.SZ - grid.D / 2) * scale
		out[base + 6] = (cells[at + 6] * grid.SZ - grid.D / 2) * scale
		total += 1
	end
	for index = 0, count - 1 do
		local at = index * 6
		local low, high = cells[at + 3] * grid.SY, cells[at + 4] * grid.SY
		if low < shoulder then
			emit(at, low, math.min(high, shoulder), 1)
		end
		if high > shoulder then
			emit(at, math.max(low, shoulder), high, Layout.Crown)
		end
	end
	return total
end

return Shell
