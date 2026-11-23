--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Floor",
	Socket = "Roof",
	Size = { 6, 0, 6 },
	Build = function(base)
		for index, zone in base:Paint("Trim", 0.7):Extrude(0.05):Grid(3, 3) do
			zone:Paint(if index % 3 == 1 then "Wall" else "Trim", 0.62 + 0.06 * ((index * 3) % 4))
		end
		Mesh.Block(base, { 0.3, 0.05, 2.9 }, { 3.3, 0.85, 3.05 }, "Wall")
		Mesh.Block(base, { 3.3, 0.05, 0.3 }, { 3.45, 1.25, 3.05 }, "Wall")
		Mesh.Block(base, { 3.45, 0.05, 4.6 }, { 5.7, 0.5, 4.75 }, "Wall")
		Mesh.Block(base, { 0.6, 0.05, 0.7 }, { 2.2, 0.8, 1.5 }, "Trim")
		Mesh.Block(base, { 1.1, 0.8, 0.95 }, { 1.7, 1.2, 1.03 }, "Metal")
		Mesh.Block(base, { 1.1, 0.05, 1.8 }, { 1.6, 0.5, 2.3 }, "Metal")
		Mesh.Block(base, { 4.1, 0.05, 0.9 }, { 5.5, 0.55, 1.5 }, "Metal")
		Mesh.Block(base, { 0.5, 0.05, 3.7 }, { 2.1, 0.5, 5.5 }, "Trim")
		Mesh.Block(base, { 0.5, 0.5, 5.2 }, { 2.1, 0.75, 5.5 }, "Trim")
		Mesh.Block(base, { 2.5, 0.05, 3.5 }, { 3.2, 0.1, 4.6 }, "Trim")
		Mesh.Block(base, { 4.2, 0.05, 2.1 }, { 5.3, 0.1, 3.4 }, "Trim")
		Mesh.Block(base, { 4.6, 0.05, 5.1 }, { 5.2, 0.45, 5.6 }, "Wall")
		Mesh.Block(base, { 2.6, 0.05, 1.9 }, { 3, 0.3, 2.4 }, "Wall")
		Mesh.Beam(base, { 3.7, 0.14, 3.5 }, { 5.6, 0.14, 4.3 }, 0.08, 0.08, "Metal")
		Mesh.Beam(base, { 2.4, 0.14, 5.6 }, { 4.2, 0.4, 5.1 }, 0.07, 0.07, "Metal")
	end,
}

return module
