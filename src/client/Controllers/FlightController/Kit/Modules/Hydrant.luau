--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Hydrant",
	Socket = "Street",
	Size = { 0.5, 0, 0.5 },
	Finish = { Wall = { Color = { 178, 40, 34 }, Material = "Metal" } },
	Build = function(base)
		Parts.Post(base, 0.25, 0.25, 0.2, 0, 0.6, "Wall")
		Parts.Post(base, 0.25, 0.25, 0.27, 0.6, 0.68, "Wall")
		Parts.Post(base, 0.25, 0.25, 0.14, 0.68, 0.8, "Wall")
		Mesh.Beam(base, { 0.05, 0.44, 0.25 }, { 0.45, 0.44, 0.25 }, 0.1, 0.1, "Wall")
		Mesh.Beam(base, { 0.25, 0.36, 0.25 }, { 0.25, 0.36, 0.47 }, 0.13, 0.13, "Wall")
	end,
}

return module
