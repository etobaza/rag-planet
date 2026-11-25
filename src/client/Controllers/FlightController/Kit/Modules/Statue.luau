--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Statue",
	Socket = "Street",
	Size = { 3, 0, 3 },
	Finish = {
		Trim = { Color = { 172, 168, 160 }, Material = "Granite" },
		Metal = { Color = { 74, 112, 98 }, Material = "Metal" },
	},
	Proxy = {
		{ 0.75, 0, 0.75, 2.25, 1.58, 2.25, 172, 168, 160 },
		{ 1.2, 1.6, 1.2, 1.8, 5.15, 1.8, 74, 112, 98 },
	},
	Build = function(base)
		Mesh.Block(base, { 0.3, 0, 0.3 }, { 2.7, 0.35, 2.7 }, "Trim")
		local plinth = Mesh.Block(base, { 0.7, 0.35, 0.7 }, { 2.3, 1.6, 2.3 }, "Trim")
		plinth.Front:Inset(0.25, 0.2):Paint("Trim", 0.86):Extrude(-0.05)
		Mesh.Block(base, { 1.15, 1.6, 1.15 }, { 1.85, 5.2, 1.85 }, "Metal").Top:Extrude(0.9, 0.3)
	end,
}

return module
