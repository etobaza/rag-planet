--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "CarGrey",
	Socket = "Street",
	Size = { 2.7, 0, 5.8 },
	Finish = {
		Wall = { Color = { 128, 132, 138 }, Material = "SmoothPlastic" },
		Glass = { Color = { 24, 28, 34 }, Material = "SmoothPlastic" },
	},
	Shell = Parts.CarShell({ 128, 132, 138 }),
	Build = Parts.Car,
}

return module
