--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "RoofUnit",
	Socket = "Roof",
	Size = { 6, 0, 6 },
	Build = function(base)
		Mesh.Block(base, { 1, 0, 1.3 }, { 1.2, 0.25, 3.7 }, "Trim")
		Mesh.Block(base, { 3, 0, 1.3 }, { 3.2, 0.25, 3.7 }, "Trim")
		local unit = Mesh.Block(base, { 0.8, 0.25, 1.2 }, { 3.4, 1.85, 3.8 }, "Metal")
		for _, fan in unit.Top:Split("U", { 0, 0 }) do
			fan:Inset(0.2):Paint("Dark"):Extrude(-0.14):Inset(0.35):Paint("Metal"):Extrude(0.1)
		end
		Parts.Courses(unit.Front:Inset(0.2, 0.25), 8, -0.03)
		Mesh.Block(base, { 3.4, 0.9, 2 }, { 5, 1.5, 2.8 }, "Metal")
		Mesh.Block(base, { 4.4, 0, 2 }, { 5, 0.9, 2.8 }, "Metal")
		Mesh.Block(base, { 5.2, 0, 4.6 }, { 5.45, 1.1, 4.85 }, "Metal")
		Mesh.Block(base, { 5.12, 1.1, 4.52 }, { 5.53, 1.2, 4.93 }, "Metal")
		Mesh.Block(base, { 3.9, 0, 3.9 }, { 5, 0.9, 5.2 }, "Trim").Top
			:Inset(0.15)
			:Paint("Dark")
			:Extrude(-0.08)
	end,
}

return module
