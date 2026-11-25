--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "LampTwin",
	Socket = "Street",
	Size = { 0.6, 0, 4.6 },
	Finish = {
		Metal = { Color = { 74, 76, 80 }, Material = "Metal" },
		Glass = { Color = { 255, 236, 196 }, Material = "Neon" },
	},
	Proxy = {
		{ 0.23, 0, 2.23, 0.37, 9.75, 2.37, 74, 76, 80 },
		{ 0.26, 9.56, 0.75, 0.34, 9.64, 3.85, 74, 76, 80 },
	},
	Build = function(base)
		Parts.Post(base, 0.3, 2.3, 0.44, 0, 1.1, "Metal")
		Parts.Post(base, 0.3, 2.3, 0.2, 1.1, 9.8, "Metal")
		Mesh.Beam(base, { 0.3, 9.6, 0.7 }, { 0.3, 9.6, 3.9 }, 0.12, 0.12, "Metal")
		for _, z in { 0.05, 3.85 } do
			Mesh.Block(base, { 0.1, 9.5, z }, { 0.5, 9.7, z + 0.7 }, "Metal")
			Mesh.Block(base, { 0.16, 9.43, z + 0.1 }, { 0.44, 9.5, z + 0.6 }, "Glass")
		end
	end,
}

return module
