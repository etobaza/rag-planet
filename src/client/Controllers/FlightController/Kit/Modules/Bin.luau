--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Bin",
	Socket = "Street",
	Size = { 0.7, 0, 0.7 },
	Finish = {
		Metal = { Color = { 52, 100, 72 }, Material = "Metal" },
		Dark = { Color = { 22, 24, 24 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		local can = Mesh.Block(base, { 0.1, 0, 0.1 }, { 0.6, 0.9, 0.6 }, "Metal")
		can.Top:Paint("Dark"):Extrude(-0.5, 0.05)
		Mesh.Block(base, { 0.07, 0.78, 0.07 }, { 0.1, 0.84, 0.63 }, "Metal")
		Mesh.Block(base, { 0.6, 0.78, 0.07 }, { 0.63, 0.84, 0.63 }, "Metal")
	end,
}

return module
