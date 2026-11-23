--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CorniceBay",
	Socket = "Wall",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local front, rim = base:Extrude(0.45)
		local zones = front:Split("V", { 3, 1.9, 0.2, 0.25, 0.2, 0.3, 0.15 })
		for _, bay in zones[1]:Split("U", { 0, 0 }) do
			Parts.Window(bay, 1.5, 1.8, 0.8, 1, 2)
		end
		for _, bay in zones[2]:Split("U", { 0, 0 }) do
			local opening, _, apron = Parts.Opening(bay, 1.2, 1.1, 0.45)
			Parts.Sill(apron, 1.5, 0.12, 0.1)
			Parts.Glazing(opening, 0.26, 0.07, 2, 1)
		end
		zones[3]:Paint("Trim"):Extrude(0.08)
		for index, dentil in zones[5]:Paint("Trim"):Split("U", table.create(16, 0)) do
			if index % 2 == 1 then
				dentil:Extrude(0.2)
			end
		end
		zones[6]:Paint("Trim"):Extrude(0.5)
		zones[7]:Paint("Trim"):Extrude(0.62)
		rim[3]:Extrude(0.7)
		Mesh.Block(base, { 0, 6.7, 0 }, { 6, 6.84, 0.53 }, "Trim")
	end,
}

return module
