--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "SashBay",
	Socket = "Wall",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		for _, bay in base:Extrude(0.45):Grid(2, 2) do
			Parts.Window(bay, 1.5, 1.8, 0.8, 1, 2)
		end
	end,
}

return module
