--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local function desk(base: Mesh.Face, x: number, floor: number)
	Mesh.Block(base, { x, floor + 0.7, 0.06 }, { x + 1.5, floor + 0.78, 0.5 }, "Trim")
	Mesh.Block(base, { x + 0.06, floor, 0.12 }, { x + 0.14, floor + 0.7, 0.44 }, "Metal")
	Mesh.Block(base, { x + 1.36, floor, 0.12 }, { x + 1.44, floor + 0.7, 0.44 }, "Metal")
	Mesh.Block(base, { x + 0.5, floor + 0.78, 0.2 }, { x + 1, floor + 1.16, 0.26 }, "Metal")
end

local module: Mesh.Module = {
	Name = "WoundOffice",
	Socket = "Wound",
	Size = { 6, 6, 0.4 },
	Build = function(base)
		local rooms = base:Paint("Wall", 0.4):Extrude(0.06):Grid(2, 2)
		rooms[1]:Paint("Trim", 0.46)
		rooms[2]:Paint("Wall", 0.52)
		rooms[3]:Paint("Wall", 0.44)
		rooms[4]:Paint("Trim", 0.52)
		Parts.Ledge(base, 0, 0.2, { 1.4, 0.9, 1.6, 0 })
		Parts.Ledge(base, 2.9, 3.14, { 0.8, 1.7, 1.2, 0 })
		Parts.Ledge(base, 5.82, 6, { 1.1, 1.5, 0.9, 0 })
		desk(base, 0.5, 0.2)
		Mesh.Block(base, { 2.6, 0.2, 0.06 }, { 3.2, 1.5, 0.42 }, "Metal")
		Mesh.Block(base, { 3.6, 0.2, 0.06 }, { 3.74, 2.9, 0.5 }, "Wall")
		Mesh.Block(base, { 4.4, 0.2, 0.06 }, { 5.2, 2.25, 0.1 }, "Metal")
		Mesh.Block(base, { 0.8, 2.81, 0.06 }, { 2.2, 2.9, 0.36 }, "Trim")
		desk(base, 3.7, 3.14)
		local shelf = Mesh.Block(base, { 0.4, 3.14, 0.06 }, { 1.7, 5.04, 0.3 }, "Trim")
		Parts.Courses(shelf.Front:Inset(0.06), 5, -0.08)
		Mesh.Block(base, { 3.9, 5.73, 0.06 }, { 5.3, 5.82, 0.36 }, "Trim")
		Mesh.Beam(base, { 2.4, 5.8, 0.3 }, { 2.7, 4.9, 0.42 }, 0.05, 0.05, "Metal")
		Mesh.Beam(base, { 2.0, 5.7, 0.3 }, { 3.0, 5.2, 0.34 }, 0.4, 0.04, "Trim")
	end,
}

return module
