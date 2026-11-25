--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CafeTable",
	Socket = "Street",
	Size = { 2.4, 0, 2.4 },
	Free = true,
	Finish = {
		Metal = { Color = { 60, 62, 64 }, Material = "Metal" },
		Trim = { Color = { 226, 222, 212 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		Parts.Cafe(base, { { 0.2, 0.98, 0 }, { 1.76, 0.98, 1 }, { 0.98, 1.76, 3 } }, false)
	end,
}

return module
