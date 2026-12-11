--!strict

local fs = require("@lune/fs")
local Layout = require("../src/shared/World/CityLayout")
local Landmarks = require("../src/client/Controllers/FlightController/Kit/Landmarks")

local path = "src/shared/World/Works.luau"
local opening = "local shapes: { { { number } } } = {\n"
local closing = "\n}\n\nlocal cell, reach"

local function clean(value: number): number
	return if value == 0 then 0 else value
end

local blocks: { string } = {}
for id = 1, Layout.Landmarks do
	local boxes = Landmarks.Pieces(id)
	local rows: { string } = {}
	for at = 1, #boxes, 7 do
		assert(boxes[at] ~= math.huge, `landmark {id} piece {(at + 6) // 7} draws nothing`)
		local x0, z0 = math.floor(boxes[at] * 2 + 1e-6) / 2, math.floor(boxes[at + 1] * 2 + 1e-6) / 2
		local x1, z1 = math.ceil(boxes[at + 2] * 2 - 1e-6) / 2, math.ceil(boxes[at + 3] * 2 - 1e-6) / 2
		local y0, y1 = math.floor(boxes[at + 4] * 2 + 1e-6) / 2, math.ceil(boxes[at + 5] * 2 - 1e-6) / 2
		table.insert(
			rows,
			string.format(
				"\t{ %g, %g, %g, %g, %g, %g, %d },",
				clean(x0),
				clean(z0),
				clean(x1),
				clean(z1),
				clean(y0),
				clean(y1),
				boxes[at + 6]
			)
		)
	end
	table.insert(blocks, "\t{\n\t" .. table.concat(rows, "\n\t") .. "\n\t},")
end

local source = fs.readFile(path)
local start = assert(string.find(source, opening, 1, true), "table start not found")
local stop = assert(string.find(source, closing, start, true), "table end not found")
fs.writeFile(path, string.sub(source, 1, start + #opening - 1) .. table.concat(blocks, "\n") .. string.sub(source, stop))
print(`Rewrote the landmark pieces in {path}; run stylua on it`)
