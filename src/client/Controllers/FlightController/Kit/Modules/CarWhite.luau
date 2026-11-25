--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CarWhite",
	Socket = "Street",
	Size = { 2, 0, 4.6 },
	Finish = {
		Wall = { Color = { 226, 226, 220 }, Material = "SmoothPlastic" },
		Glass = { Color = { 24, 28, 34 }, Material = "SmoothPlastic" },
	},
	Proxy = {
		{ 0.06, 0.28, 0.1, 1.94, 0.94, 4.5, 226, 226, 220 },
		{ 0.22, 0.94, 1.34, 1.78, 1.5, 3.36, 30, 36, 44 },
	},
	Build = Parts.Car,
}

return module
