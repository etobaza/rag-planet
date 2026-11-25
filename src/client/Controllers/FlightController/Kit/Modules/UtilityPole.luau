--!strict

local Mesh = require("../Mesh")

local function shaft(base: Mesh.Face, low: number, high: number, shade: number)
	local radius, flat = 0.14, 0.058
	local sides = Mesh.Block(
		base,
		{ 1.2 - flat, low, 0.3 - radius },
		{ 1.2 + flat, high, 0.3 + radius },
		"Wall"
	)
	sides.Front:Paint("Wall", shade)
	sides.Back:Paint("Wall", shade * 0.8)
	sides.Left:Paint("Wall", shade * 0.9):Extrude(radius - flat, radius - flat, 0)
	sides.Right:Paint("Wall", shade):Extrude(radius - flat, radius - flat, 0)
end

local function guy(t: number): { number }
	return { 1.32 + 0.98 * t, 8.85 - 8.8 * t, 0.45 + 0.17 * t }
end

local function insulator(base: Mesh.Face, x: number, y: number, z: number)
	local body = Mesh.Block(base, { x - 0.035, y, z - 0.035 }, { x + 0.035, y + 0.13, z + 0.035 }, "Trim")
	body.Top:Extrude(0.03, 0.015)
end

local module: Mesh.Module = {
	Name = "UtilityPole",
	Socket = "Street",
	Size = { 2.4, 0, 0.7 },
	Finish = {
		Wall = { Color = { 96, 76, 58 }, Material = "Wood" },
		Metal = { Color = { 136, 140, 142 }, Material = "Metal" },
		Trim = { Color = { 176, 178, 170 }, Material = "SmoothPlastic" },
	},
	Proxy = {
		{ 1.115, 0, 0.215, 1.285, 10.6, 0.385, 96, 76, 58 },
		{ 0.05, 9.9, 0.44, 2.35, 10.02, 0.56, 90, 70, 54 },
		{ 1.48, 7.45, 0.18, 1.72, 8.25, 0.42, 136, 140, 142 },
	},
	Build = function(base)
		shaft(base, 0, 1.4, 0.62)
		shaft(base, 1.4, 10.6, 1)
		insulator(base, 1.2, 10.6, 0.3)
		Mesh.Block(base, { 0.05, 9.9, 0.44 }, { 2.35, 10.02, 0.56 }, "Wall").Bottom:Paint("Wall", 0.6)
		for _, x in { 0.2, 0.75, 2.2 } do
			insulator(base, x, 10.02, 0.5)
		end
		Mesh.Block(base, { 0.5, 8.9, 0.44 }, { 1.9, 9, 0.54 }, "Wall").Bottom:Paint("Wall", 0.6)
		for _, x in { 0.62, 1.78 } do
			insulator(base, x, 9, 0.49)
		end
		Mesh.Beam(base, { 1.1, 9.35, 0.5 }, { 0.6, 9.88, 0.5 }, 0.05, 0.05, "Metal")
		Mesh.Beam(base, { 1.3, 9.35, 0.5 }, { 1.8, 9.88, 0.5 }, 0.05, 0.05, "Metal")
		local half = 0.141
		local can = Mesh.Block(
			base,
			{ 1.6 - half, 7.4, 0.3 - half },
			{ 1.6 + half, 8.3, 0.3 + half },
			"Metal"
		)
		for _, side in { can.Front, can.Back, can.Left, can.Right } do
			side:Extrude(0.0586, 0.0586, 0)
		end
		can.Bottom:Paint("Metal", 0.6)
		can.Top:Paint("Metal", 0.9):Extrude(0.05, 0.04)
		for _, z in { 0.22, 0.38 } do
			insulator(base, 1.64, 8.35, z)
		end
		Mesh.Block(base, { 1.34, 7.65, 0.24 }, { 1.4, 8.1, 0.36 }, "Metal")
		local riser = Mesh.Block(base, { 1.17, 0, 0.12 }, { 1.23, 7.3, 0.16 }, "Metal")
		for _, face in { riser.Front, riser.Back, riser.Left, riser.Right, riser.Top } do
			face:Paint("Metal", 0.45)
		end
		for index, y in { 2.8, 3.3, 3.8, 4.3 } do
			local x = if index % 2 == 0 then 0.92 else 1.34
			Mesh.Block(base, { x, y, 0.2875 }, { x + 0.14, y + 0.025, 0.3125 }, "Metal")
		end
		Mesh.Beam(base, guy(0), guy(1), 0.022, 0.022, "Metal")
		Mesh.Beam(base, guy(0.733), guy(0.99), 0.09, 0.09, "Trim")
		Mesh.Block(base, { 2.25, 0, 0.58 }, { 2.35, 0.06, 0.66 }, "Metal")
	end,
}

return module
