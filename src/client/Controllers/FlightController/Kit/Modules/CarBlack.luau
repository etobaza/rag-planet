--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CarBlack",
	Socket = "Street",
	Size = { 2.7, 0, 5.8 },
	Finish = {
		Wall = { Color = { 34, 36, 40 }, Material = "SmoothPlastic" },
		Glass = { Color = { 24, 28, 34 }, Material = "SmoothPlastic" },
	},
	Shell = Parts.CarShell({ 34, 36, 40 }),
	Build = Parts.Car,
}

return module
