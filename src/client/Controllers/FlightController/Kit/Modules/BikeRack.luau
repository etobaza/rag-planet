--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "BikeRack",
	Socket = "Street",
	Size = { 2.6, 0, 0.5 },
	Finish = { Metal = { Color = { 150, 154, 158 }, Material = "Metal" } },
	Build = function(base)
		for _, x in { 0.2, 1.1, 2 } do
			Parts.Post(base, x, 0.25, 0.05, 0, 0.85, "Metal")
			Parts.Post(base, x + 0.4, 0.25, 0.05, 0, 0.85, "Metal")
			Mesh.Beam(base, { x + 0.025, 0.8, 0.25 }, { x + 0.375, 0.8, 0.25 }, 0.05, 0.05, "Metal")
		end
	end,
}

return module
