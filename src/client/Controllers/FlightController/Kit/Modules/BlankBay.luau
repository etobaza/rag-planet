--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "BlankBay",
	Socket = "Wall",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		for storey, strip in base:Extrude(0.45):Split("V", { 0, 0 }) do
			local bands = strip:Split("V", { 0.5, 1.9, 0, 0.14, 0.2 })
			local panels = bands[2]:Split("U", { 0.7, 0, 0.7, 0, 0.9 })
			local blind = panels[2]:Extrude(-0.1)
			panels[4]:Extrude(-0.1)
			if storey == 1 then
				Parts.Courses(blind:Inset(0.3, 0.5):Paint("Metal"), 6, -0.03)
			end
			bands[4]:Paint("Trim"):Extrude(0.06)
		end
		Mesh.Block(base, { 5.5, 0, 0.45 }, { 5.64, 6, 0.6 }, "Metal")
		for _, y in { 1.2, 4.2 } do
			Mesh.Block(base, { 5.44, y, 0.5 }, { 5.7, y + 0.08, 0.63 }, "Metal")
		end
	end,
}

return module
