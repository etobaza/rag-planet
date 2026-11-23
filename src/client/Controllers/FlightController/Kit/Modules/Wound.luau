--!strict

local Mesh = require("../Mesh")

local function slab(base: Mesh.Face, low: number, high: number)
	local block = Mesh.Block(base, { 0, low, 0.06 }, { 6, high, 0.2 }, "Trim")
	for index, tooth in block.Front:Split("U", { 0.7, 1.3, 0.5, 1.1, 0.9, 0.6, 0 }) do
		tooth:Extrude(0.04 + ((index * 5) % 4) * 0.07)
	end
end

local module: Mesh.Module = {
	Name = "Wound",
	Socket = "Wound",
	Size = { 6, 6, 0.4 },
	Build = function(base)
		for index, room in base:Paint("Dark"):Extrude(0.06):Grid(3, 2) do
			if index % 2 == 0 then
				room:Paint("Wall", 0.34 + 0.08 * ((index * 7) % 3))
			else
				room:Paint("Trim", 0.3 + 0.07 * ((index * 5) % 3))
			end
		end
		slab(base, 0, 0.2)
		slab(base, 2.9, 3.14)
		slab(base, 5.82, 6)
		Mesh.Block(base, { 1.9, 0.2, 0.06 }, { 2.12, 2.1, 0.42 }, "Wall")
		Mesh.Block(base, { 3.6, 0.2, 0.06 }, { 3.8, 1.3, 0.35 }, "Wall")
		Mesh.Block(base, { 4.2, 3.14, 0.06 }, { 4.42, 5.82, 0.3 }, "Wall")
		Mesh.Block(base, { 4.6, 2.5, 0.06 }, { 5.6, 2.8, 0.34 }, "Metal")
		for _, x in { 0.6, 1.1, 2.9, 5.2 } do
			Mesh.Beam(base, { x, 2.9, 0.24 }, { x + 0.15, 2.35, 0.38 }, 0.05, 0.05, "Metal")
		end
	end,
}

return module
