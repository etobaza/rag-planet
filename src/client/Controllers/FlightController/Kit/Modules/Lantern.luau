--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Lantern",
	Socket = "Street",
	Size = { 0.6, 0, 0.6 },
	Finish = {
		Metal = { Color = { 60, 66, 64 }, Material = "Metal" },
		Glass = { Color = { 255, 236, 190 }, Material = "Neon" },
	},
	Proxy = {
		{ 0.26, 0, 0.26, 0.34, 3.4, 0.34, 60, 66, 64 },
		{ 0.17, 3.42, 0.17, 0.43, 3.88, 0.43, 250, 232, 190 },
	},
	Build = function(base)
		Parts.Post(base, 0.3, 0.3, 0.26, 0, 0.6, "Metal")
		Parts.Post(base, 0.3, 0.3, 0.11, 0.6, 3.4, "Metal")
		Mesh.Block(base, { 0.15, 3.4, 0.15 }, { 0.45, 3.9, 0.45 }, "Glass")
		Mesh.Block(base, { 0.08, 3.9, 0.08 }, { 0.52, 3.97, 0.52 }, "Metal").Top:Extrude(0.22, 0.17)
	end,
}

return module
