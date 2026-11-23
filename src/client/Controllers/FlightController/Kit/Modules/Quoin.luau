--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Quoin",
	Socket = "Corner",
	Size = { 0.45, 6, 0.45 },
	Build = function(base)
		local _, sides = base:Paint("Trim"):Extrude(6)
		Parts.Courses(sides[1], 6, 0.07)
		Parts.Courses(sides[2], 6, 0.07)
	end,
}

return module
