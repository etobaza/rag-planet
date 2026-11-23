--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Rubble",
	Socket = "Roof",
	Size = { 6, 0, 6 },
	Build = function(base)
		for index, patch in base:Paint("Trim", 0.7):Extrude(0.1):Grid(3, 3) do
			patch:Paint("Trim", 0.62 + 0.06 * ((index * 5) % 4))
		end
		Mesh.Beam(base, { 0.9, 0.5, 1.3 }, { 4.6, 1.5, 2.1 }, 2, 0.22, "Trim")
		Mesh.Beam(base, { 1.2, 0.45, 4.6 }, { 3.6, 1.05, 4.2 }, 1.5, 0.2, "Trim")
		Mesh.Beam(base, { 0.6, 0.3, 5.3 }, { 5.3, 0.95, 3.5 }, 0.3, 0.3, "Metal")
		Mesh.Beam(base, { 4.7, 0.3, 0.7 }, { 5.3, 2.1, 1.5 }, 0.26, 0.26, "Metal")
		Mesh.Block(base, { 0.4, 0.1, 2.9 }, { 1.5, 0.85, 3.8 }, "Wall")
		Mesh.Block(base, { 3.9, 0.1, 4.5 }, { 5, 0.7, 5.5 }, "Wall")
		Mesh.Block(base, { 3.3, 0.1, 0.4 }, { 4.2, 0.6, 1 }, "Wall")
		Mesh.Block(base, { 4.5, 0.1, 2.6 }, { 5.6, 0.95, 3.3 }, "Trim")
		Mesh.Block(base, { 0.3, 0.1, 0.3 }, { 0.9, 0.5, 0.9 }, "Wall")
		Mesh.Block(base, { 2.2, 0.1, 5.2 }, { 2.9, 0.45, 5.8 }, "Trim")
		Mesh.Beam(base, { 2, 0.9, 3.5 }, { 2.5, 1.9, 3.7 }, 0.05, 0.05, "Metal")
		Mesh.Beam(base, { 3.4, 1.3, 1.8 }, { 3.9, 2.2, 1.6 }, 0.05, 0.05, "Metal")
		Mesh.Beam(base, { 1.1, 0.8, 3.3 }, { 0.8, 1.5, 3 }, 0.05, 0.05, "Metal")
	end,
}

return module
