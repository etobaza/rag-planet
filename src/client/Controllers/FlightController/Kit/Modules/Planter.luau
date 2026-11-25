--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Planter",
	Socket = "Street",
	Size = { 1.6, 0, 1.6 },
	Finish = {
		Trim = { Color = { 168, 164, 156 }, Material = "Concrete" },
		Dark = { Color = { 72, 56, 42 }, Material = "Ground" },
		Wall = { Color = { 78, 122, 62 }, Material = "Grass" },
	},
	Build = function(base)
		local tub = Mesh.Block(base, { 0.1, 0, 0.1 }, { 1.5, 0.6, 1.5 }, "Trim")
		tub.Top:Paint("Dark"):Extrude(-0.08, 0.1)
		Parts.Crown(base, { 0.4, 0.6, 0.4 }, { 1.2, 1.1, 1.2 }, "Wall", 0.14)
	end,
}

return module
