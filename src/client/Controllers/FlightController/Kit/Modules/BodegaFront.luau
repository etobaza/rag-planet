--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "BodegaFront",
	Socket = "Ground",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local halves = base:Extrude(0.45):Split("V", { 3.6, 0 })
		local columns = halves[1]:Split("U", { 0.3, 1.3, 0.25, 0, 0.3 })
		Parts.Courses(columns[1]:Paint("Trim"), 6, 0.05)
		columns[3]:Paint("Trim")
		Parts.Courses(columns[5]:Paint("Trim"), 6, 0.05)
		local doorway = columns[2]:Split("V", { 2.5, 0 })
		local leaf = doorway[1]:Extrude(-0.36):Paint("Metal"):Inset(0.07):Split("V", { 0.5, 0.08, 0 })
		leaf[1]:Paint("Metal", 0.8)
		leaf[3]:Paint("Glass")
		doorway[2]:Paint("Metal", 0.85)
		local rows = columns[4]:Split("V", { 0.7, 0, 0.3 })
		rows[1]:Paint("Metal", 0.75):Inset(0.12, 0.1):Extrude(-0.04)
		Parts.Glazing(rows[2], 0.2, 0.06, 2, 2, "Metal")
		rows[3]:Paint("Metal", 0.85)
		local upper = halves[2]:Split("V", { 1.1, 0, 0.16, 0.24 })
		upper[1]:Paint("Trim", 0.95):Extrude(0.14):Inset(0.14, 0.12):Paint("Metal"):Extrude(-0.04)
		upper[3]:Paint("Trim"):Extrude(0.08)
		Mesh.Block(base, { 0.2, 2.98, 0.45 }, { 5.8, 3.58, 0.55 }, "Metal").Front:Extrude(1.3, 0, 0.26)
		Mesh.Block(base, { 2.3, 0, 0.5 }, { 3.6, 0.8, 1.2 }, "Metal")
		Mesh.Block(base, { 2.36, 0.8, 0.56 }, { 3.54, 0.96, 1.14 }, "Trim")
		Mesh.Block(base, { 4.1, 0, 0.5 }, { 5.3, 0.7, 1.1 }, "Metal")
	end,
}

return module
