--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "BusShelter",
	Socket = "Street",
	Size = { 4.2, 0, 1.8 },
	Finish = {
		Metal = { Color = { 64, 70, 70 }, Material = "Metal" },
		Glass = { Color = { 150, 176, 186 }, Material = "Glass" },
		Trim = { Color = { 236, 226, 204 }, Material = "Neon" },
		Wall = { Color = { 124, 86, 52 }, Material = "Wood" },
	},
	Proxy = { { 0.05, 2.52, 0.05, 4.15, 2.6, 1.75, 64, 70, 70 } },
	Build = function(base)
		Mesh.Block(base, { 0, 2.5, 0 }, { 4.2, 2.62, 1.8 }, "Metal")
		for _, x in { 0.08, 4.12 } do
			Parts.Post(base, x, 0.08, 0.1, 0, 2.5, "Metal")
			Parts.Post(base, x, 1.5, 0.1, 0, 2.5, "Metal")
		end
		Mesh.Block(base, { 0.14, 0.3, 0.05 }, { 4.06, 2.4, 0.09 }, "Glass")
		Mesh.Block(base, { 4.06, 0.3, 0.14 }, { 4.1, 2.4, 1.44 }, "Trim")
		Mesh.Block(base, { 0.6, 0.45, 0.2 }, { 3.2, 0.52, 0.6 }, "Wall")
		Parts.Post(base, 0.8, 0.4, 0.07, 0, 0.45, "Metal")
		Parts.Post(base, 3, 0.4, 0.07, 0, 0.45, "Metal")
	end,
}

return module
