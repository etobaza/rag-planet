--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "WideBay",
	Socket = "Wall",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		for _, storey in base:Extrude(0.45):Split("V", { 0, 0 }) do
			local bands = storey:Split("V", { 0.7, 0.12, 1.85, 0.14, 0 })
			bands[1]:Inset(0.6, 0.16):Extrude(-0.06)
			bands[2]:Paint("Trim"):Extrude(0.1)
			local field = bands[3]:Split("U", { 0.6, 0, 0.6 })[2]:Extrude(-0.3):Paint("Trim"):Inset(0.08)
			local lights = field:Split("U", { 1.05, 0.07, 0, 0.07, 1.05 })
			Parts.Panes(lights[1], 1, 2, 0.06)
			lights[3]:Paint("Glass", 0.92)
			Parts.Panes(lights[5], 1, 2, 0.06)
			bands[4]:Paint("Trim"):Extrude(0.05)
		end
	end,
}

return module
