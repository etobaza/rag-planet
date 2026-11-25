--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "ParkingMeter",
	Socket = "Street",
	Size = { 0.5, 0, 0.4 },
	Finish = {
		Metal = { Color = { 138, 142, 144 }, Material = "Metal" },
		Wall = { Color = { 58, 72, 94 }, Material = "Metal" },
		Glass = { Color = { 18, 24, 32 }, Material = "Glass" },
	},
	Proxy = { { 0.12, 0, 0.1, 0.38, 1.5, 0.25, 58, 72, 94 } },
	Build = function(base)
		Mesh.Block(base, { 0.1, 0, 0.08 }, { 0.4, 0.04, 0.32 }, "Metal").Top:Paint("Metal", 0.8)
		local body = Mesh.Block(base, { 0.13, 0.04, 0.11 }, { 0.37, 1.02, 0.29 }, "Wall")
		local door = body.Front:Split("V", { 0.12, 0.62, 0 })[2]:Split("U", { 0.03, 0, 0.03 })[2]
		local panel = door:Extrude(-0.02):Paint("Wall", 0.82)
		panel:Split("V", { 0.46, 0.05, 0 })[2]:Split("U", { 0.05, 0, 0.05 })[2]:Extrude(-0.03):Paint("Glass")
		local head = Mesh.Block(base, { 0.1, 1.02, 0.07 }, { 0.4, 1.52, 0.33 }, "Wall")
		head.Bottom:Paint("Wall", 0.6)
		local rows = head.Front:Split("V", { 0.06, 0.12, 0.05, 0.18, 0 })
		local keys = rows[2]:Split("U", { 0.05, 0.11, 0.04, 0.07, 0 })
		keys[2]:Paint("Metal"):Extrude(0.025):Paint("Metal", 0.9)
		keys[4]:Paint("Metal"):Extrude(0.03):Split("V", { 0, 0.025, 0.03 })[2]:Paint("Glass")
		rows[4]:Split("U", { 0.05, 0, 0.05 })[2]:Extrude(-0.025):Paint("Glass")
		rows[5]:Split("V", { 0, 0.04, 0.03 })[2]:Split("U", { 0.09, 0, 0.09 })[2]:Paint("Metal", 0.7)
		head.Top:Extrude(0.04, 0.02, 0.03)
		Mesh.Beam(base, { 0.25, 1.575, 0.1 }, { 0.25, 1.615, 0.3 }, 0.26, 0.03, "Glass")
	end,
}

return module
