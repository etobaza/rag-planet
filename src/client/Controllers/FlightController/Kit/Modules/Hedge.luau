--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Hedge",
	Socket = "Street",
	Size = { 6, 0, 1 },
	Finish = { Wall = { Color = { 62, 104, 54 }, Material = "Grass" } },
	Proxy = { { 0.05, 0, 0.16, 5.95, 0.98, 0.84, 56, 94, 50 } },
	Build = function(base)
		local hedge = Mesh.Block(base, { 0, 0, 0.12 }, { 6, 1, 0.88 }, "Wall")
		hedge.Top:Extrude(0.12, 0.08, 0.14)
		hedge.Front:Paint("Wall", 0.9)
		hedge.Back:Paint("Wall", 0.78)
	end,
}

return module
