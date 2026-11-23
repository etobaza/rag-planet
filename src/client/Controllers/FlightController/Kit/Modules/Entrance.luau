--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Entrance",
	Socket = "Ground",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local halves = base:Extrude(0.45):Split("V", { 4.5, 0, 0.16, 0.24 })
		local columns = halves[1]:Paint("Trim"):Split("U", { 1.5, 0, 1.5 })
		Parts.Courses(columns[1], 9, 0.06)
		Parts.Courses(columns[3], 9, 0.06)
		local rows = columns[2]:Split("V", { 3.2, 0.25, 0 })
		local leaves = rows[1]:Extrude(-0.4):Paint("Metal"):Inset(0.1):Split("V", { 2.4, 0.08, 0 })
		for index, leaf in leaves[1]:Split("U", { 0, 0.06, 0 }) do
			if index ~= 2 then
				local parts = leaf:Split("V", { 0.7, 0.08, 0 })
				parts[1]:Paint("Metal", 0.82)
				parts[3]:Inset(0.14, 0.12):Paint("Glass")
			end
		end
		Parts.Panes(leaves[3], 3, 1, 0.05)
		rows[2]:Extrude(0.1)
		rows[3]:Inset(0.5, 0.25):Paint("Metal", 0.9):Extrude(-0.05)
		halves[3]:Paint("Trim"):Extrude(0.08)
		Mesh.Block(base, { 1.55, 3.3, 0.45 }, { 4.45, 3.5, 1.75 }, "Metal")
		for _, x in { 1.7, 4.3 } do
			Mesh.Beam(base, { x, 3.45, 1.6 }, { x, 4.4, 0.47 }, 0.05, 0.05, "Metal")
		end
		for _, x in { 0.6, 5.1 } do
			Mesh.Block(base, { x, 2.3, 0.51 }, { x + 0.3, 2.42, 0.78 }, "Metal")
			Mesh.Block(base, { x + 0.05, 2.02, 0.56 }, { x + 0.25, 2.3, 0.76 }, "Glass")
		end
		Mesh.Block(base, { 1.5, 0, 0.45 }, { 4.5, 0.16, 1.25 }, "Trim")
		Mesh.Block(base, { 1.7, 0.16, 0.45 }, { 4.3, 0.32, 0.9 }, "Trim")
	end,
}

return module
