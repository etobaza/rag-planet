--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local bands =
	{ { 4.9, 5.1, 0.08 }, { 5.35, 5.55, 0.2 }, { 5.55, 5.85, 0.5 }, { 5.85, 6, 0.62 }, { 6.7, 6.84, 0.08 } }

local module: Mesh.Module = {
	Name = "QuoinCap",
	Socket = "Corner",
	Size = { 0.45, 6, 0.45 },
	Build = function(base)
		local _, sides = base:Paint("Trim"):Extrude(6.7)
		Parts.Courses(sides[1]:Split("V", { 4.9, 0 })[1], 5, 0.07)
		Parts.Courses(sides[2]:Split("V", { 4.9, 0 })[1], 5, 0.07)
		for _, band in bands do
			local reach = 0.45 + band[3]
			Mesh.Block(base, { 0, band[1], 0.45 }, { reach, band[2], reach }, "Trim")
			Mesh.Block(base, { 0.45, band[1], 0 }, { reach, band[2], 0.45 }, "Trim")
		end
	end,
}

return module
