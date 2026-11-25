--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Bench",
	Socket = "Street",
	Size = { 1.9, 0, 0.7 },
	Finish = {
		Wall = { Color = { 124, 86, 52 }, Material = "Wood" },
		Metal = { Color = { 64, 70, 70 }, Material = "Metal" },
	},
	Build = function(base)
		Mesh.Block(base, { 0.05, 0.42, 0.14 }, { 1.85, 0.5, 0.6 }, "Wall")
		Mesh.Block(base, { 0.05, 0.56, 0.06 }, { 1.85, 0.95, 0.12 }, "Wall")
		for _, x in { 0.15, 1.67 } do
			Mesh.Block(base, { x, 0, 0.06 }, { x + 0.08, 0.42, 0.6 }, "Metal")
			Mesh.Block(base, { x, 0.5, 0.01 }, { x + 0.08, 0.95, 0.06 }, "Metal")
		end
	end,
}

return module
