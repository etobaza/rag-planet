--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "PierBay",
	Socket = "Wall",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local columns = base:Extrude(0.45):Split("U", { 0.55, 0, 0.55 })
		for _, pier in { columns[1], columns[3] } do
			local rows = pier:Split("V", { 0.4, 0, 0.35 })
			rows[1]:Paint("Trim"):Extrude(0.2)
			rows[2]:Extrude(0.14)
			rows[3]:Paint("Trim"):Extrude(0.2)
		end
		for _, storey in columns[2]:Split("V", { 0, 0 }) do
			local bands = storey:Split("V", { 0.8, 0.12, 1.7, 0.16, 0 })
			bands[1]:Inset(0.3, 0.16):Paint("Trim", 0.94):Extrude(-0.07)
			bands[2]:Paint("Trim"):Extrude(0.1)
			local lights = bands[3]:Split("U", { 0.25, 0, 0.3, 0, 0.25 })
			Parts.Glazing(lights[2], 0.26, 0.07, 2, 1)
			Parts.Glazing(lights[4], 0.26, 0.07, 2, 1)
			bands[4]:Paint("Trim"):Extrude(0.05)
		end
	end,
}

return module
