--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "TreePlane",
	Socket = "Street",
	Organic = true,
	Size = { 5, 0, 5 },
	Finish = {
		Wall = { Color = { 122, 112, 94 }, Material = "Wood" },
		Trim = { Color = { 92, 128, 60 }, Material = "Grass" },
	},
	Proxy = {
		{ 2.33, 0, 2.33, 2.67, 4.6, 2.67, 122, 112, 94 },
		{ 1.35, 4.25, 1.35, 3.65, 8.55, 3.65, 98, 138, 66 },
		{ 0.805, 4.778, 1.878, 4.195, 8.022, 3.122, 107, 151, 72 },
		{ 1.878, 4.778, 0.805, 3.122, 8.022, 4.195, 90, 126, 60 },
		{ 1.95, 8.6, 1.95, 3.05, 10.15, 3.05, 108, 148, 70 },
	},
	Build = function(base)
		Mesh.Block(base, { 1.9, 0, 1.9 }, { 3.1, 0.04, 3.1 }, "Wall")
		Parts.Post(base, 2.5, 2.5, 0.62, 0.04, 1.4, "Wall")
		Parts.Post(base, 2.5, 2.5, 0.48, 1.4, 4.6, "Wall")
		Mesh.Beam(base, { 2.5, 3.4, 2.5 }, { 1.4, 4.9, 2.9 }, 0.18, 0.18, "Wall")
		Mesh.Beam(base, { 2.5, 3.7, 2.5 }, { 3.5, 5.1, 1.8 }, 0.18, 0.18, "Wall")
		Parts.Crown(base, { 1.3, 4.2, 1.3 }, { 3.7, 8.6, 3.7 }, "Trim", 0.55)
		Parts.Crown(base, { 1.9, 8.2, 1.9 }, { 3.1, 10.2, 3.1 }, "Trim", 0.35, 1.08)
		Parts.Crown(base, { 0.5, 4.8, 2 }, { 1.9, 6.6, 3.5 }, "Trim", 0.3, 0.9)
		Parts.Crown(base, { 3.1, 5.4, 0.9 }, { 4.5, 7.4, 2.4 }, "Trim", 0.3, 1.05)
		Parts.Crown(base, { 2.6, 4.5, 3.2 }, { 4.2, 6.2, 4.6 }, "Trim", 0.3, 0.94)
	end,
}

return module
