--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Pallets",
	Socket = "Street",
	Size = { 1.4, 0, 1.4 },
	Finish = {
		Wall = { Color = { 150, 120, 80 }, Material = "Wood" },
		Trim = { Color = { 176, 142, 98 }, Material = "Cardboard" },
	},
	Build = function(base)
		Mesh.Block(base, { 0.05, 0, 0.05 }, { 1.3, 0.16, 1.3 }, "Wall")
		Mesh.Block(base, { 0.12, 0.16, 0.1 }, { 1.2, 0.95, 1.15 }, "Trim").Front
			:Inset(0.1, 0.1)
			:Paint("Trim", 0.88)
		Mesh.Block(base, { 0.3, 0.95, 0.3 }, { 0.95, 1.5, 0.9 }, "Trim")
	end,
}

return module
