--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "SteamStack",
	Socket = "Street",
	Size = { 0.9, 0, 0.9 },
	Finish = {
		Wall = { Color = { 228, 112, 40 }, Material = "SmoothPlastic" },
		Trim = { Color = { 238, 238, 232 }, Material = "SmoothPlastic" },
		Dark = { Color = { 24, 24, 26 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		Mesh.Block(base, { 0.2, 0, 0.2 }, { 0.7, 0.12, 0.7 }, "Wall")
		local stack = Mesh.Block(base, { 0.33, 0.12, 0.33 }, { 0.57, 1.5, 0.57 }, "Wall")
		for _, face in { stack.Front, stack.Back, stack.Left, stack.Right } do
			for index, band in face:Split("V", { 0, 0, 0, 0 }) do
				if index % 2 == 0 then
					band:Paint("Trim")
				end
			end
		end
		stack.Top:Paint("Dark"):Extrude(-0.2, 0.04)
	end,
}

return module
