--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Manhole",
	Socket = "Street",
	Size = { 0.76, 0, 0.76 },
	Finish = { Metal = { Color = { 106, 104, 100 }, Material = "Metal" } },
	Build = function(base)
		for column, strip in base:Split("U", { 0.2, 0, 0.2 }) do
			for row, patch in strip:Split("V", { 0.2, 0, 0.2 }) do
				if column == 2 and row == 2 then
					patch:Paint("Metal"):Extrude(0.03):Inset(0.07):Paint("Metal", 0.8)
				elseif column == 2 or row == 2 then
					patch:Paint("Metal", 0.92):Extrude(0.03)
				end
			end
		end
	end,
}

return module
