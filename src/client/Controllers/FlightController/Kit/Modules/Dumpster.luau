--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Dumpster",
	Socket = "Street",
	Size = { 2, 0, 1.2 },
	Finish = {
		Metal = { Color = { 50, 104, 76 }, Material = "Metal" },
		Dark = { Color = { 46, 48, 48 }, Material = "SmoothPlastic" },
	},
	Proxy = { { 0.1, 0.15, 0.1, 1.9, 1.18, 1.1, 50, 104, 76 } },
	Build = function(base)
		local bin = Mesh.Block(base, { 0.05, 0.15, 0.05 }, { 1.95, 1.2, 1.15 }, "Metal")
		bin.Front:Inset(0.15, 0.15):Paint("Metal", 0.85):Extrude(-0.04)
		Mesh.Block(base, { 0, 1.2, 0 }, { 2, 1.28, 1.2 }, "Dark")
		for _, x in { 0.15, 1.7 } do
			Mesh.Block(base, { x, 0, 0.1 }, { x + 0.15, 0.15, 0.3 }, "Dark")
			Mesh.Block(base, { x, 0, 0.9 }, { x + 0.15, 0.15, 1.1 }, "Dark")
		end
	end,
}

return module
