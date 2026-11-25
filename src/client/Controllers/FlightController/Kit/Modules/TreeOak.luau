--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "TreeOak",
	Socket = "Street",
	Organic = true,
	Size = { 5, 0, 5 },
	Finish = {
		Wall = { Color = { 86, 66, 48 }, Material = "Wood" },
		Trim = { Color = { 70, 112, 54 }, Material = "Grass" },
	},
	Proxy = {
		{ 2.36, 0, 2.36, 2.64, 3.2, 2.64, 86, 66, 48 },
		{ 1.15, 2.95, 1.15, 3.85, 5.55, 3.85, 78, 124, 60 },
		{ 0.605, 3.566, 1.766, 4.395, 4.934, 3.234, 85, 136, 66 },
		{ 1.766, 3.566, 0.605, 3.234, 4.934, 4.395, 71, 114, 55 },
		{ 1.85, 5.6, 1.55, 3.45, 6.85, 3.15, 86, 134, 64 },
	},
	Build = function(base)
		Mesh.Block(base, { 1.9, 0, 1.9 }, { 3.1, 0.04, 3.1 }, "Wall")
		Parts.Post(base, 2.5, 2.5, 0.56, 0.04, 1.1, "Wall")
		Parts.Post(base, 2.5, 2.5, 0.42, 1.1, 3.2, "Wall")
		Mesh.Beam(base, { 2.5, 2.3, 2.5 }, { 1.5, 3.5, 2.1 }, 0.16, 0.16, "Wall")
		Mesh.Beam(base, { 2.5, 2.5, 2.5 }, { 3.5, 3.6, 3.1 }, 0.16, 0.16, "Wall")
		Parts.Crown(base, { 1.1, 2.9, 1.1 }, { 3.9, 5.6, 3.9 }, "Trim", 0.55)
		Parts.Crown(base, { 1.8, 5.3, 1.5 }, { 3.5, 6.9, 3.2 }, "Trim", 0.4, 1.08)
		Parts.Crown(base, { 0.4, 3.3, 1.7 }, { 1.9, 4.8, 3.3 }, "Trim", 0.3, 0.9)
		Parts.Crown(base, { 3, 3.6, 0.5 }, { 4.5, 5.1, 2.1 }, "Trim", 0.3, 1.05)
		Parts.Crown(base, { 2.7, 3.2, 3.1 }, { 4.4, 4.6, 4.6 }, "Trim", 0.3, 0.94)
	end,
}

return module
