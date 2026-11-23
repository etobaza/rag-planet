--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "ServiceBay",
	Socket = "Ground",
	Size = { 6, 6, 0.45 },
	Build = function(base)
		local zones = base:Extrude(0.45):Split("V", { 0.3, 3.8, 0, 0.16, 0.24 })
		zones[1]:Paint("Trim"):Extrude(0.05)
		local columns = zones[2]:Split("U", { 0.5, 3.2, 0.7, 1.1, 0.5 })
		for index, slat in columns[2]:Extrude(-0.22):Paint("Metal"):Split("V", table.create(14, 0)) do
			slat:Paint("Metal", if index % 2 == 0 then 0.8 else 1)
		end
		Mesh.Block(base, { 0.4, 3.75, 0.45 }, { 3.8, 4.1, 0.62 }, "Metal")
		local door = columns[4]:Split("V", { 2.3, 0 })[1]:Extrude(-0.18):Paint("Metal"):Inset(0.06)
		Parts.Courses(door:Split("V", { 0, 0.5, 0.25 })[2]:Inset(0.18, 0.05):Paint("Dark"), 5, 0.02)
		Mesh.Block(base, { 4.8, 2.6, 0.45 }, { 5.2, 2.72, 0.78 }, "Metal")
		Mesh.Block(base, { 4.9, 2.42, 0.5 }, { 5.1, 2.6, 0.72 }, "Trim")
		Mesh.Block(base, { 0.16, 0.3, 0.45 }, { 0.24, 5.6, 0.53 }, "Metal")
		zones[4]:Paint("Trim"):Extrude(0.08)
	end,
}

return module
