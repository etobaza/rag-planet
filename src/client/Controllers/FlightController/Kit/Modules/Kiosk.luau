--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "Kiosk",
	Socket = "Street",
	Size = { 3, 0, 2 },
	Finish = {
		Metal = { Color = { 40, 76, 58 }, Material = "Metal" },
		Dark = { Color = { 28, 26, 24 }, Material = "SmoothPlastic" },
		Wall = { Color = { 206, 66, 50 }, Material = "SmoothPlastic" },
		Trim = { Color = { 216, 206, 186 }, Material = "Wood" },
	},
	Proxy = {
		{ 0.15, 0, 0.85, 2.85, 2.33, 1.85, 40, 76, 58 },
		{ 0.05, 2.37, 0.05, 2.95, 2.48, 1.95, 34, 60, 48 },
	},
	Build = function(base)
		local body = Mesh.Block(base, { 0.1, 0, 0.3 }, { 2.9, 2.35, 1.9 }, "Metal")
		Mesh.Block(base, { 0, 2.35, 0 }, { 3, 2.5, 2 }, "Metal")
		local rows = body.Back:Split("V", { 0.9, 1.1, 0 })
		rows[2]:Inset(0.2, 0.06):Paint("Dark"):Extrude(-0.5)
		rows[1]:Inset(0.2, 0.1):Paint("Wall")
		Mesh.Block(base, { 0.15, 0.9, 0.05 }, { 2.85, 0.96, 0.3 }, "Trim")
	end,
}

return module
