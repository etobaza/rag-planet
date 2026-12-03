--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CarWhite",
	Socket = "Street",
	Size = { 2.7, 0, 5.8 },
	Finish = {
		Wall = { Color = { 226, 226, 220 }, Material = "SmoothPlastic" },
		Glass = { Color = { 24, 28, 34 }, Material = "SmoothPlastic" },
	},
	Shell = Parts.CarShell({ 226, 226, 220 }),
	Build = Parts.Car,
}

return module
