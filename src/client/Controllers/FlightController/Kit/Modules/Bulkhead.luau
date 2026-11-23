--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Bulkhead",
	Socket = "Roof",
	Size = { 6, 0, 6 },
	Build = function(base)
		local house = Mesh.Block(base, { 1, 0, 1.4 }, { 4.2, 2.9, 5 }, "Wall")
		local door = house.Front:Split("U", { 0.9, 1.1, 0 })[2]:Split("V", { 2.2, 0 })[1]
		door:Extrude(-0.12)
			:Paint("Metal")
			:Inset(0.06)
			:Split("V", { 0, 0.5, 0.3 })[2]
			:Inset(0.2, 0.1)
			:Paint("Glass")
		house.Top:Paint("Trim"):Extrude(0.14, -0.12)
		Mesh.Block(base, { 1.95, 2.35, 5 }, { 2.45, 2.5, 5.2 }, "Metal")
		Mesh.Block(base, { 4.6, 0, 2 }, { 4.8, 1.6, 2.2 }, "Metal")
		Mesh.Block(base, { 4.5, 0, 3.2 }, { 5.7, 0.35, 5 }, "Trim").Top
			:Inset(0.1)
			:Paint("Glass")
			:Extrude(0.25, 0.3)
	end,
}

return module
