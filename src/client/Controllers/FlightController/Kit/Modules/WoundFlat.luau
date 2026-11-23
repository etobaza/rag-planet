--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "WoundFlat",
	Socket = "Wound",
	Size = { 6, 6, 0.4 },
	Build = function(base)
		for index, room in base:Paint("Wall", 0.4):Extrude(0.06):Grid(3, 2) do
			room:Paint(if index % 2 == 0 then "Trim" else "Wall", 0.42 + 0.05 * ((index * 5) % 3))
		end
		Parts.Ledge(base, 0, 0.2, { 0.9, 1.6, 1.3, 0 })
		Parts.Ledge(base, 2.9, 3.14, { 1.5, 0.8, 1.9, 0 })
		Parts.Ledge(base, 5.82, 6, { 0.7, 1.9, 1.1, 0 })
		Mesh.Block(base, { 0.4, 0.2, 0.06 }, { 2, 0.65, 0.5 }, "Trim")
		Mesh.Block(base, { 0.4, 0.65, 0.06 }, { 2, 1.15, 0.2 }, "Trim").Front:Paint("Trim", 0.82)
		Mesh.Block(base, { 0.9, 1.7, 0.06 }, { 1.5, 2.15, 0.1 }, "Metal")
		Mesh.Block(base, { 2.6, 0.2, 0.06 }, { 3.6, 0.7, 0.34 }, "Metal")
		Mesh.Block(base, { 2.7, 0.8, 0.1 }, { 3.5, 1.35, 0.16 }, "Metal").Front:Paint("Metal", 0.6)
		Mesh.Block(base, { 3.9, 0.2, 0.06 }, { 4.04, 2.9, 0.5 }, "Wall")
		Mesh.Block(base, { 4.5, 0.2, 0.06 }, { 5.3, 2.25, 0.1 }, "Metal")
		Mesh.Block(base, { 0.3, 3.14, 0.06 }, { 2.4, 3.54, 0.56 }, "Trim")
		Mesh.Block(base, { 0.3, 3.54, 0.06 }, { 2.4, 4.14, 0.14 }, "Metal")
		local wardrobe = Mesh.Block(base, { 2.9, 3.14, 0.06 }, { 4.1, 5.24, 0.4 }, "Trim")
		wardrobe.Front:Split("U", { 0, 0.04, 0 })[2]:Paint("Metal", 0.7)
		Mesh.Block(base, { 4.4, 3.14, 0.06 }, { 5.8, 4.04, 0.46 }, "Trim").Front:Paint("Trim", 0.85)
		Mesh.Block(base, { 4.4, 4.7, 0.06 }, { 5.8, 5.3, 0.3 }, "Trim").Front:Paint("Trim", 0.75)
		Mesh.Beam(base, { 1.4, 5.82, 0.3 }, { 1.4, 5.3, 0.3 }, 0.04, 0.04, "Metal")
		Mesh.Block(base, { 1.25, 5.1, 0.2 }, { 1.55, 5.3, 0.4 }, "Trim")
	end,
}

return module
