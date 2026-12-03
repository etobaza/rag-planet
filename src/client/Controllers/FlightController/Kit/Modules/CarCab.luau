--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CarCab",
	Socket = "Street",
	Size = { 2.7, 0, 5.8 },
	Finish = {
		Wall = { Color = { 232, 178, 40 }, Material = "SmoothPlastic" },
		Glass = { Color = { 24, 28, 34 }, Material = "SmoothPlastic" },
	},
	Shell = Parts.CarShell({ 232, 178, 40 }),
	Build = Parts.Car,
}

return module
