--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Lamp",
	Socket = "Street",
	Size = { 0.6, 0, 2.4 },
	Finish = {
		Metal = { Color = { 66, 74, 70 }, Material = "Metal" },
		Glass = { Color = { 255, 232, 180 }, Material = "Neon" },
	},
	Proxy = {
		{ 0.24, 0, 0.24, 0.36, 7.65, 0.36, 66, 74, 70 },
		{ 0.14, 7.54, 1.62, 0.46, 7.68, 2.28, 84, 90, 86 },
	},
	Build = function(base)
		Parts.Post(base, 0.3, 0.3, 0.36, 0, 0.9, "Metal")
		Parts.Post(base, 0.3, 0.3, 0.16, 0.9, 7.7, "Metal")
		Mesh.Beam(base, { 0.3, 7.6, 0.3 }, { 0.3, 7.6, 1.7 }, 0.1, 0.1, "Metal")
		Mesh.Block(base, { 0.12, 7.52, 1.6 }, { 0.48, 7.7, 2.3 }, "Metal")
		Mesh.Block(base, { 0.17, 7.45, 1.7 }, { 0.43, 7.52, 2.2 }, "Glass")
	end,
}

return module
