--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "WaterTank",
	Socket = "Roof",
	Size = { 6, 0, 6 },
	Build = function(base)
		for _, x in { 1.75, 4.05 } do
			for _, z in { 1.75, 4.05 } do
				Mesh.Block(base, { x, 0, z }, { x + 0.2, 2.5, z + 0.2 }, "Metal")
			end
		end
		Mesh.Beam(base, { 1.85, 0.3, 4.15 }, { 4.15, 2.3, 4.15 }, 0.08, 0.08, "Metal")
		Mesh.Beam(base, { 4.15, 0.3, 1.85 }, { 4.15, 2.3, 4.15 }, 0.08, 0.08, "Metal")
		Mesh.Beam(base, { 1.85, 2.3, 1.85 }, { 4.15, 0.3, 1.85 }, 0.08, 0.08, "Metal")
		Mesh.Beam(base, { 1.85, 2.3, 4.15 }, { 1.85, 0.3, 1.85 }, 0.08, 0.08, "Metal")
		Mesh.Block(base, { 1.5, 2.5, 1.5 }, { 4.5, 2.66, 4.5 }, "Metal")
		local tank = Mesh.Block(base, { 1.7, 2.66, 1.7 }, { 4.3, 5.3, 4.3 }, "Trim")
		for _, y in { 3.1, 4, 4.9 } do
			Mesh.Block(base, { 1.66, y, 1.66 }, { 4.34, y + 0.1, 4.34 }, "Metal")
		end
		tank.Top:Paint("Metal"):Extrude(0.12, -0.14):Extrude(0.8, 1.1):Extrude(0.25, 0.1)
		for _, z in { 2.75, 3.15 } do
			Mesh.Beam(base, { 4.42, 0, z }, { 4.42, 5.2, z }, 0.05, 0.05, "Metal")
		end
		for rung = 1, 6 do
			Mesh.Beam(base, { 4.42, rung * 0.8, 2.775 }, { 4.42, rung * 0.8, 3.125 }, 0.04, 0.04, "Metal")
		end
	end,
}

return module
