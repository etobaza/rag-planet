--!strict

local Mesh = require("../Mesh")

local module: Mesh.Module = {
	Name = "PhoneKiosk",
	Socket = "Street",
	Size = { 0.95, 0, 0.34 },
	Finish = {
		Metal = { Color = { 150, 154, 158 }, Material = "Metal" },
		Glass = { Color = { 232, 238, 240 }, Material = "Neon" },
		Dark = { Color = { 24, 24, 26 }, Material = "SmoothPlastic" },
	},
	Proxy = {
		{ 0.41, 0, 0.06, 0.54, 0.95, 0.18, 150, 154, 158 },
		{ 0.1, 0.95, 0.05, 0.85, 2.1, 0.09, 150, 154, 158 },
		{ 0.08, 2.1, 0.02, 0.87, 2.26, 0.34, 150, 154, 158 },
	},
	Build = function(base)
		Mesh.Block(base, { 0.36, 0, 0.02 }, { 0.59, 0.03, 0.22 }, "Metal").Top:Paint("Metal", 0.8)
		Mesh.Block(base, { 0.41, 0.03, 0.06 }, { 0.54, 0.95, 0.18 }, "Metal")
		local back = Mesh.Block(base, { 0.1, 0.95, 0.03 }, { 0.85, 2.1, 0.09 }, "Metal")
		back.Back:Inset(0.06):Paint("Metal", 0.75):Extrude(-0.02)
		back.Front:Paint("Metal", 0.55)
		for _, x in { 0.1, 0.82 } do
			local wing = Mesh.Block(base, { x, 0.95, 0.09 }, { x + 0.03, 2.1, 0.32 }, "Metal")
			local outer = if x < 0.5 then wing.Left else wing.Right
			outer:Inset(0.04):Paint("Metal", 0.7)
		end
		Mesh.Block(base, { 0.13, 1.06, 0.09 }, { 0.82, 1.1, 0.3 }, "Metal").Top:Paint("Metal", 0.9)
		local hood = Mesh.Block(base, { 0.08, 2.1, 0.02 }, { 0.87, 2.26, 0.34 }, "Metal")
		hood.Bottom:Paint("Metal", 0.55)
		hood.Front:Inset(0.025):Paint("Glass")
		hood.Top:Extrude(0.03, 0.03)
		local unit = Mesh.Block(base, { 0.33, 1.24, 0.09 }, { 0.62, 1.78, 0.19 }, "Metal")
		local rows = unit.Front:Split("V", { 0.08, 0.16, 0.06, 0.1, 0 })
		rows[2]:Split("U", { 0.08, 0, 0.08 })[2]:Paint("Dark"):Extrude(-0.025)
		rows[4]:Split("U", { 0.05, 0, 0.05 })[2]:Paint("Dark")
		Mesh.Block(base, { 0.27, 1.36, 0.1 }, { 0.33, 1.66, 0.17 }, "Dark")
	end,
}

return module
