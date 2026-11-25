--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "SignPole",
	Socket = "Street",
	Size = { 0.7, 0, 0.3 },
	Finish = {
		Metal = { Color = { 120, 124, 126 }, Material = "Metal" },
		Trim = { Color = { 232, 232, 226 }, Material = "SmoothPlastic" },
		Wall = { Color = { 196, 44, 40 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		Parts.Post(base, 0.35, 0.15, 0.06, 0, 3, "Metal")
		local plate = Mesh.Block(base, { 0.05, 2.15, 0.19 }, { 0.65, 2.9, 0.23 }, "Trim")
		plate.Front:Split("V", { 0.1, 0.2, 0 })[2]:Paint("Wall")
		plate.Back:Split("V", { 0.1, 0.2, 0 })[2]:Paint("Wall")
	end,
}

return module
