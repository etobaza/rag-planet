--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CarBlue",
	Socket = "Street",
	Size = { 2.7, 0, 5.8 },
	Finish = {
		Wall = { Color = { 40, 70, 128 }, Material = "SmoothPlastic" },
		Glass = { Color = { 24, 28, 34 }, Material = "SmoothPlastic" },
	},
	Shell = Parts.CarShell({ 40, 70, 128 }),
	Build = Parts.Car,
}

return module
