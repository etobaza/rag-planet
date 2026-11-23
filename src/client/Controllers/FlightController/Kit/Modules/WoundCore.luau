--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local function flight(base: Mesh.Face, floor: number)
	Mesh.Beam(base, { 2.7, floor + 0.12, 0.32 }, { 5.5, floor + 1.3, 0.32 }, 0.44, 0.16, "Trim")
	Mesh.Block(base, { 5.3, floor + 1.3, 0.06 }, { 5.9, floor + 1.42, 0.58 }, "Trim")
	Mesh.Beam(base, { 5.3, floor + 1.5, 0.32 }, { 2.9, floor + 2.5, 0.32 }, 0.44, 0.16, "Trim")
	Mesh.Beam(base, { 2.7, floor + 0.95, 0.57 }, { 5.5, floor + 2.13, 0.57 }, 0.05, 0.05, "Metal")
end

local module: Mesh.Module = {
	Name = "WoundCore",
	Socket = "Wound",
	Size = { 6, 6, 0.4 },
	Build = function(base)
		local halves = base:Paint("Wall", 0.34):Extrude(0.06):Split("U", { 2.3, 0 })
		halves[1]:Paint("Metal", 0.55)
		halves[2]:Paint("Wall", 0.46)
		Parts.Ledge(base, 0, 0.24, { 2.1, 1.6, 0 })
		Parts.Ledge(base, 2.86, 3.14, { 1.2, 2.4, 0 })
		Parts.Ledge(base, 5.78, 6, { 2.6, 1.3, 0 })
		for _, floor in { 0.24, 3.14 } do
			flight(base, floor)
			local doors = Mesh.Block(base, { 0.4, floor, 0.06 }, { 1.9, floor + 2.1, 0.12 }, "Metal")
			doors.Front:Split("U", { 0, 0.05, 0 })[2]:Paint("Metal", 0.4)
		end
		Mesh.Block(base, { 2.24, 0.24, 0.06 }, { 2.42, 2.86, 0.5 }, "Wall")
		Mesh.Block(base, { 2.24, 3.14, 0.06 }, { 2.42, 5.78, 0.5 }, "Wall")
		Mesh.Beam(base, { 1.15, 2.86, 0.3 }, { 1.15, 2.3, 0.3 }, 0.05, 0.05, "Metal")
		Mesh.Beam(base, { 0.7, 5.78, 0.26 }, { 0.82, 5.1, 0.36 }, 0.05, 0.05, "Metal")
	end,
}

return module
