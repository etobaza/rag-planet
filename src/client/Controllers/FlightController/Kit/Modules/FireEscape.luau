--!strict

local Mesh = require("../Mesh")

local function platform(base: Mesh.Face, y: number)
	Mesh.Block(base, { 0.8, y, 0 }, { 5.2, y + 0.07, 1.05 }, "Metal")
	for _, level in { 0.55, 1.02 } do
		Mesh.Block(base, { 0.8, y + level, 0.99 }, { 5.2, y + level + 0.06, 1.05 }, "Metal")
		Mesh.Block(base, { 0.8, y + level, 0 }, { 0.86, y + level + 0.06, 0.99 }, "Metal")
		Mesh.Block(base, { 5.14, y + level, 0 }, { 5.2, y + level + 0.06, 0.99 }, "Metal")
	end
	for _, x in { 0.87, 2.25, 3.69, 5.07 } do
		Mesh.Block(base, { x, y + 0.07, 0.93 }, { x + 0.06, y + 1.02, 0.99 }, "Metal")
	end
	for _, x in { 1.2, 4.8 } do
		Mesh.Beam(base, { x, y - 0.24, 0.04 }, { x, y, 0.9 }, 0.06, 0.06, "Metal")
	end
end

local module: Mesh.Module = {
	Name = "FireEscape",
	Socket = "Overlay",
	Size = { 6, 6, 0 },
	Build = function(base)
		platform(base, 0.3)
		platform(base, 3.3)
		Mesh.Beam(base, { 1.3, 0.37, 0.3 }, { 3.5, 3.3, 0.3 }, 0.05, 0.16, "Metal")
		Mesh.Beam(base, { 1.3, 0.37, 0.8 }, { 3.5, 3.3, 0.8 }, 0.05, 0.16, "Metal")
		for step = 1, 6 do
			local x, y = 1.3 + 2.2 * step / 7, 0.37 + 2.93 * step / 7
			Mesh.Block(base, { x - 0.12, y, 0.325 }, { x + 0.12, y + 0.04, 0.775 }, "Metal")
		end
	end,
}

return module
