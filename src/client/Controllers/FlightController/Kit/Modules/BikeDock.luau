--!strict

local Mesh = require("../Mesh")

local function wheel(base: Mesh.Face, x: number, z: number)
	local radius, flat = 0.3, 0.124
	local tyre = Mesh.Block(
		base,
		{ x - 0.015, 0.3 - flat, z - radius },
		{ x + 0.015, 0.3 + flat, z + radius },
		"Dark"
	)
	tyre.Top:Extrude(radius - flat, 0, radius - flat)
	tyre.Bottom:Extrude(radius - flat, 0, radius - flat)
end

local function bike(base: Mesh.Face, x: number)
	wheel(base, x, 0.62)
	wheel(base, x, 1.56)
	Mesh.Beam(base, { x, 0.86, 0.72 }, { x, 0.34, 1.12 }, 0.07, 0.07, "Wall")
	Mesh.Beam(base, { x - 0.055, 0.34, 1.12 }, { x - 0.055, 0.96, 1.26 }, 0.03, 0.04, "Wall")
	Mesh.Beam(base, { x + 0.055, 0.3, 0.62 }, { x + 0.055, 1.05, 0.7 }, 0.03, 0.04, "Wall")
	Mesh.Beam(base, { x + 0.055, 0.34, 1.12 }, { x + 0.055, 0.3, 1.56 }, 0.03, 0.03, "Wall")
	Mesh.Block(base, { x - 0.28, 1.04, 0.66 }, { x + 0.28, 1.08, 0.72 }, "Dark")
	Mesh.Block(base, { x - 0.105, 0.96, 1.18 }, { x + 0.105, 1.01, 1.4 }, "Dark")
	Mesh.Block(base, { x - 0.16, 0.84, 0.36 }, { x + 0.16, 0.9, 0.62 }, "Wall").Top:Paint("Wall", 0.8)
end

local module: Mesh.Module = {
	Name = "BikeDock",
	Socket = "Street",
	Size = { 4.4, 0, 1.9 },
	Finish = {
		Metal = { Color = { 128, 132, 136 }, Material = "Metal" },
		Wall = { Color = { 58, 116, 92 }, Material = "SmoothPlastic" },
		Dark = { Color = { 26, 26, 28 }, Material = "SmoothPlastic" },
		Glass = { Color = { 190, 224, 255 }, Material = "Neon" },
	},
	Proxy = { { 3.98, 0, 0.12, 4.28, 1.75, 0.42, 128, 132, 136 } },
	Build = function(base)
		Mesh.Block(base, { 0.05, 0, 0.08 }, { 3.9, 0.05, 0.46 }, "Metal").Top:Paint("Metal", 0.7)
		for dock = 0, 3 do
			local x = 0.45 + dock * 0.98
			local post = Mesh.Block(base, { x - 0.07, 0, 0.14 }, { x + 0.07, 0.78, 0.36 }, "Metal")
			post.Top:Paint("Wall"):Extrude(0.05, 0, 0.06)
			if dock % 2 == 0 then
				bike(base, x)
			end
		end
		local pylon = Mesh.Block(base, { 3.98, 0, 0.12 }, { 4.28, 1.75, 0.42 }, "Metal")
		local face = pylon.Front:Split("V", { 0.95, 0.12, 0.08, 0.42, 0 })
		face[2]:Split("U", { 0.08, 0, 0.08 })[2]:Paint("Dark"):Extrude(0.03)
		face[4]:Split("U", { 0.04, 0, 0.04 })[2]:Extrude(-0.025):Paint("Glass")
		pylon.Back:Split("V", { 0.3, 0, 0.3 })[2]:Paint("Metal", 0.7)
		pylon.Top:Paint("Metal", 0.8)
		Mesh.Beam(base, { 4.13, 1.82, 0.08 }, { 4.13, 1.9, 0.46 }, 0.34, 0.03, "Dark")
	end,
}

return module
