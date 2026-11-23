--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Scree",
	Socket = "Roof",
	Size = { 6, 0, 6 },
	Build = function(base)
		for index, patch in base:Paint("Trim", 0.7):Extrude(0.06):Grid(4, 4) do
			patch:Paint("Trim", 0.6 + 0.05 * ((index * 7) % 5))
		end
		Mesh.Block(base, { 0.5, 0.06, 0.6 }, { 1.2, 0.4, 1.2 }, "Wall")
		Mesh.Block(base, { 2.3, 0.06, 0.4 }, { 2.7, 0.25, 0.9 }, "Trim")
		Mesh.Block(base, { 4.3, 0.06, 1 }, { 5.3, 0.5, 1.7 }, "Wall")
		Mesh.Block(base, { 1.4, 0.06, 2.5 }, { 2.4, 0.3, 3.4 }, "Trim")
		Mesh.Block(base, { 3.4, 0.06, 2.9 }, { 3.9, 0.36, 3.3 }, "Wall")
		Mesh.Block(base, { 0.4, 0.06, 4.4 }, { 1, 0.3, 5.2 }, "Wall")
		Mesh.Block(base, { 2.6, 0.06, 4.6 }, { 3.5, 0.45, 5.4 }, "Trim")
		Mesh.Block(base, { 4.7, 0.06, 4.1 }, { 5.5, 0.34, 4.7 }, "Wall")
		Mesh.Beam(base, { 1.6, 0.14, 1.6 }, { 3.6, 0.14, 2.2 }, 0.08, 0.08, "Metal")
		Mesh.Beam(base, { 3.9, 0.14, 5.5 }, { 5.4, 0.3, 3.4 }, 0.07, 0.07, "Metal")
	end,
}

return module
