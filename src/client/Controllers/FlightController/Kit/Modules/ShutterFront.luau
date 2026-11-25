--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "ShutterFront",
	Socket = "Ground",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local halves = base:Extrude(0.45):Split("V", { 3.9, 0 })
		local columns = halves[1]:Split("U", { 0.4, 0, 0.4 })
		Parts.Courses(columns[1]:Paint("Trim"), 6, 0.05)
		Parts.Courses(columns[3]:Paint("Trim"), 6, 0.05)
		local rows = columns[2]:Split("V", { 0.12, 0, 0.5 })
		rows[1]:Paint("Trim", 0.85)
		for index, slat in rows[2]:Extrude(-0.16):Paint("Metal"):Split("V", table.create(16, 0)) do
			slat:Paint("Metal", if index % 2 == 0 then 0.82 else 1)
		end
		rows[3]:Paint("Metal", 0.7):Extrude(0.1)
		local upper = halves[2]:Split("V", { 0.9, 0, 0.16, 0.24 })
		upper[1]:Paint("Dark"):Extrude(0.1):Inset(0.2, 0.14):Paint("Trim", 0.92):Extrude(-0.03)
		upper[3]:Paint("Trim"):Extrude(0.08)
		Mesh.Block(base, { 2.85, 0.12, 0.3 }, { 3.15, 0.3, 0.42 }, "Dark")
	end,
}

return module
