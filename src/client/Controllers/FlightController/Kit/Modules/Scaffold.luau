--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Scaffold",
	Socket = "Street",
	Size = { 6, 0, 2.6 },
	Finish = {
		Wall = { Color = { 44, 96, 72 }, Material = "SmoothPlastic" },
		Metal = { Color = { 132, 136, 140 }, Material = "Metal" },
	},
	Proxy = {
		{ 0.05, 4.22, 0.05, 5.95, 4.36, 2.55, 40, 86, 64 },
		{ 0.05, 4.4, 2.52, 5.95, 5.38, 2.58, 44, 96, 72 },
	},
	Build = function(base)
		for _, x in { 0.1, 5.9 } do
			Parts.Post(base, x, 0.1, 0.1, 0, 4.2, "Metal")
			Parts.Post(base, x, 2.5, 0.1, 0, 4.2, "Metal")
			Mesh.Beam(base, { x, 0.5, 0.1 }, { x, 4, 2.5 }, 0.03, 0.03, "Metal")
		end
		Mesh.Beam(base, { 0.15, 4, 2.5 }, { 5.85, 4, 2.5 }, 0.03, 0.06, "Metal")
		Mesh.Block(base, { 0, 4.2, 0 }, { 6, 4.38, 2.6 }, "Wall")
		Mesh.Block(base, { 0, 4.38, 2.5 }, { 6, 5.4, 2.6 }, "Wall").Front:Inset(0.3, 0.2):Paint("Wall", 0.86)
	end,
}

return module
