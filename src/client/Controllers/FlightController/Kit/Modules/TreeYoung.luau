--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "TreeYoung",
	Socket = "Street",
	Organic = true,
	Size = { 3, 0, 3 },
	Finish = {
		Wall = { Color = { 86, 66, 48 }, Material = "Wood" },
		Trim = { Color = { 106, 142, 66 }, Material = "Grass" },
	},
	Proxy = {
		{ 1.43, 0, 1.43, 1.57, 2.2, 1.57, 86, 66, 48 },
		{ 0.85, 2.05, 0.85, 2.15, 3.65, 2.15, 112, 150, 70 },
		{ 0.485, 2.358, 1.158, 2.515, 3.342, 1.842, 123, 165, 77 },
		{ 1.158, 2.358, 0.485, 1.842, 3.342, 2.515, 103, 138, 64 },
	},
	Build = function(base)
		Mesh.Block(base, { 1.05, 0, 1.05 }, { 1.95, 0.04, 1.95 }, "Wall")
		Parts.Post(base, 1.5, 1.5, 0.2, 0.04, 2.2, "Wall")
		Parts.Crown(base, { 0.8, 2, 0.8 }, { 2.2, 3.7, 2.2 }, "Trim", 0.35)
		Parts.Crown(base, { 1.2, 3.3, 1.1 }, { 2.1, 4.4, 2 }, "Trim", 0.22, 1.08)
		Parts.Crown(base, { 0.4, 2.3, 1.3 }, { 1.2, 3.2, 2.2 }, "Trim", 0.18, 0.92)
	end,
}

return module
