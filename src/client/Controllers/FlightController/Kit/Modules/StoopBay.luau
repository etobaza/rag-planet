--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "StoopBay",
	Socket = "Ground",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local columns = base:Extrude(0.45):Split("U", { 0.5, 1.5, 0.6, 0, 0.5 })
		for _, index in { 1, 3, 5 } do
			local zones = columns[index]:Split("V", { 1.1, 0, 0.16, 0.24 })
			Parts.Courses(zones[1]:Paint("Trim"), 3, 0.05)
			zones[3]:Paint("Trim"):Extrude(0.08)
		end
		local entry = columns[2]:Split("V", { 1.1, 2.5, 0.3, 0, 0.16, 0.24 })
		entry[1]:Paint("Trim", 0.9)
		local leaf = entry[2]:Extrude(-0.36):Paint("Metal"):Inset(0.08):Split("V", { 0.9, 0.08, 0 })
		leaf[1]:Paint("Metal", 0.8)
		leaf[3]:Paint("Glass")
		entry[3]:Paint("Trim"):Extrude(0.1)
		entry[5]:Paint("Trim"):Extrude(0.08)
		local bay = columns[4]:Split("V", { 1.1, 0.5, 1.9, 0, 0.16, 0.24 })
		local cellar = bay[1]:Paint("Trim"):Split("U", { 0, 1.1, 0 })
		cellar[2]:Inset(0.1, 0.3):Extrude(-0.12):Paint("Glass", 0.6)
		Parts.Sill(bay[2], 2, 0.14, 0.12)
		Parts.Glazing(bay[3]:Split("U", { 0, 1.7, 0 })[2], 0.26, 0.08, 2, 2)
		bay[5]:Paint("Trim"):Extrude(0.08)
		for step = 0, 4 do
			Mesh.Block(
				base,
				{ 0.54, step * 0.22, 0.48 },
				{ 1.96, (step + 1) * 0.22, 0.48 + (5 - step) * 0.27 },
				"Trim"
			)
		end
		for _, x in { 0.6, 1.9 } do
			Mesh.Beam(base, { x, 1.02, 1.74 }, { x, 2, 0.6 }, 0.05, 0.05, "Metal")
			Mesh.Block(base, { x - 0.06, 0.22, 1.67 }, { x + 0.06, 0.98, 1.79 }, "Metal")
			Mesh.Block(base, { x - 0.06, 1.1, 0.53 }, { x + 0.06, 1.96, 0.65 }, "Metal")
		end
	end,
}

return module
