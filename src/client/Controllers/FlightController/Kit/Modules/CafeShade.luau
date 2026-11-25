--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CafeShade",
	Socket = "Street",
	Size = { 2.4, 0, 2.4 },
	Free = true,
	Finish = {
		Metal = { Color = { 60, 62, 64 }, Material = "Metal" },
		Trim = { Color = { 226, 222, 212 }, Material = "SmoothPlastic" },
		Wall = { Color = { 232, 220, 188 }, Material = "Fabric" },
	},
	Proxy = {
		{ 0.45, 2.26, 0.45, 1.95, 2.32, 1.95, 232, 220, 188 },
		{ 0.85, 2.33, 0.85, 1.55, 2.6, 1.55, 232, 220, 188 },
	},
	Build = function(base)
		Parts.Cafe(base, { { 0.2, 0.98, 0 }, { 1.76, 0.98, 1 }, { 0.98, 0.2, 2 } }, true)
	end,
}

return module
