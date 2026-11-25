--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Hoop",
	Socket = "Street",
	Size = { 1.9, 0, 1.7 },
	Finish = {
		Metal = { Color = { 54, 58, 62 }, Material = "Metal" },
		Trim = { Color = { 236, 236, 232 }, Material = "SmoothPlastic" },
		Wall = { Color = { 226, 96, 40 }, Material = "SmoothPlastic" },
	},
	Proxy = {
		{ 0.89, 0, 0.09, 1.01, 3.35, 0.21, 54, 58, 62 },
		{ 0.08, 2.78, 0.91, 1.82, 3.77, 0.94, 230, 230, 226 },
	},
	Build = function(base)
		Parts.Post(base, 0.95, 0.15, 0.18, 0, 3.4, "Metal")
		Mesh.Beam(base, { 0.95, 3.3, 0.15 }, { 0.95, 3.3, 0.9 }, 0.1, 0.1, "Metal")
		local board = Mesh.Block(base, { 0.05, 2.75, 0.9 }, { 1.85, 3.8, 0.95 }, "Trim")
		board.Front:Inset(0.55, 0.3):Paint("Wall"):Inset(0.06):Paint("Trim")
		for _, x in { 0.72, 1.14 } do
			Mesh.Beam(base, { x, 3.05, 0.95 }, { x, 3.05, 1.4 }, 0.04, 0.04, "Wall")
		end
		Mesh.Beam(base, { 0.7, 3.05, 1.42 }, { 1.16, 3.05, 1.42 }, 0.04, 0.04, "Wall")
	end,
}

return module
