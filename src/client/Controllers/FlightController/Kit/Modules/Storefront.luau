--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Storefront",
	Socket = "Ground",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local halves = base:Extrude(0.45):Split("V", { 3.9, 0 })
		local columns = halves[1]:Split("U", { 0.4, 3.5, 0.3, 1.4, 0.4 })
		for _, index in { 1, 3, 5 } do
			Parts.Courses(columns[index]:Paint("Trim"), 6, 0.05)
		end
		local rows = columns[2]:Split("V", { 0.5, 2.8, 0 })
		rows[1]:Paint("Trim", 0.9):Inset(0.15, 0.1):Extrude(-0.04)
		Parts.Glazing(rows[2], 0.22, 0.07, 3, 1, "Metal")
		rows[3]:Paint("Metal", 0.85)
		local doorway = columns[4]:Split("V", { 2.6, 0 })
		local leaf = doorway[1]:Extrude(-0.38):Paint("Metal"):Inset(0.07):Split("V", { 0.55, 0.08, 0 })
		leaf[1]:Paint("Metal", 0.8)
		leaf[3]:Paint("Glass")
		Parts.Glazing(doorway[2], 0.22, 0.07, 1, 1, "Metal")
		local upper = halves[2]:Split("V", { 0.8, 0, 0.16, 0.24 })
		upper[1]:Paint("Metal"):Extrude(0.12):Inset(0.25, 0.14):Paint("Trim", 0.95):Extrude(-0.04)
		upper[3]:Paint("Trim"):Extrude(0.08)
		Mesh.Block(base, { 0.35, 3.3, 0.45 }, { 3.95, 3.9, 0.55 }, "Metal").Front:Extrude(1.15, 0, 0.26)
	end,
}

return module
