--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Signal",
	Socket = "Street",
	Size = { 0.8, 0, 6.5 },
	Finish = {
		Metal = { Color = { 68, 72, 74 }, Material = "Metal" },
		Dark = { Color = { 210, 166, 40 }, Material = "SmoothPlastic" },
		Wall = { Color = { 255, 70, 48 }, Material = "Neon" },
		Glass = { Color = { 36, 44, 36 }, Material = "Glass" },
	},
	Proxy = {
		{ 0.32, 0, 0.32, 0.48, 6.45, 0.48, 68, 72, 74 },
		{ 0.35, 6.15, 0.5, 0.45, 6.25, 6.25, 68, 72, 74 },
		{ 0.26, 5.02, 3.05, 0.54, 6.03, 3.35, 210, 166, 40 },
		{ 0.26, 5.02, 5.55, 0.54, 6.03, 5.85, 210, 166, 40 },
	},
	Build = function(base)
		Parts.Post(base, 0.4, 0.4, 0.32, 0, 0.7, "Metal")
		Parts.Post(base, 0.4, 0.4, 0.22, 0.7, 6.5, "Metal")
		Mesh.Beam(base, { 0.4, 6.2, 0.4 }, { 0.4, 6.2, 6.3 }, 0.14, 0.14, "Metal")
		for _, z in { 3.2, 5.7 } do
			Mesh.Block(base, { 0.24, 5, z - 0.17 }, { 0.56, 6.05, z + 0.17 }, "Dark")
			Mesh.Block(base, { 0.17, 5.7, z - 0.11 }, { 0.24, 5.94, z + 0.11 }, "Wall")
			Mesh.Block(base, { 0.17, 5.4, z - 0.11 }, { 0.24, 5.64, z + 0.11 }, "Glass")
			Mesh.Block(base, { 0.17, 5.1, z - 0.11 }, { 0.24, 5.34, z + 0.11 }, "Glass")
		end
		Mesh.Block(base, { 0.24, 2.5, 0.52 }, { 0.56, 2.95, 0.72 }, "Dark")
		Mesh.Block(base, { 0.3, 2.56, 0.72 }, { 0.5, 2.89, 0.76 }, "Wall")
	end,
}

return module
