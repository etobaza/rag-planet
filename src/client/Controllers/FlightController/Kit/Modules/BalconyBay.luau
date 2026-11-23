--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "BalconyBay",
	Socket = "Wall",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		for storey, strip in base:Extrude(0.45):Split("V", { 0, 0 }) do
			local bays = strip:Split("U", { 0, 0 })
			local door, head = Parts.Opening(bays[1], 1.5, 2.3, 0.1)
			Parts.Lintel(head, 1.9, 0.26, 0.06)
			Parts.Glazing(door, 0.28, 0.08, 2, 1)
			Parts.Window(bays[2], 1.5, 1.8, 0.8, 1, 2)
			local y = (storey - 1) * 3
			Mesh.Block(base, { 0.45, y, 0.45 }, { 2.55, y + 0.14, 1.3 }, "Trim")
			local rail = Mesh.Block(base, { 0.45, y + 0.14, 1.22 }, { 2.55, y + 1.12, 1.3 }, "Metal")
			rail.Front:Inset(0.12):Extrude(-0.03)
			Mesh.Block(base, { 0.45, y + 0.14, 0.45 }, { 0.53, y + 1.12, 1.22 }, "Metal")
			Mesh.Block(base, { 2.47, y + 0.14, 0.45 }, { 2.55, y + 1.12, 1.22 }, "Metal")
		end
	end,
}

return module
