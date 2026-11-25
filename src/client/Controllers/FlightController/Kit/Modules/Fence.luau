--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Fence",
	Socket = "Street",
	Size = { 6, 0, 0.2 },
	Finish = { Metal = { Color = { 54, 56, 58 }, Material = "Metal" } },
	Build = function(base)
		for index = 0, 15 do
			local thick = if index % 5 == 0 then 0.17 else 0.03
			Parts.Post(
				base,
				0.09 + index * 0.388,
				0.1,
				thick,
				0,
				if index % 5 == 0 then 1.6 else 1.45,
				"Metal"
			)
		end
		Mesh.Beam(base, { 0.14, 1.3, 0.1 }, { 5.86, 1.3, 0.1 }, 0.1, 0.05, "Metal")
		Mesh.Beam(base, { 0.14, 0.2, 0.1 }, { 5.86, 0.2, 0.1 }, 0.1, 0.05, "Metal")
	end,
}

return module
