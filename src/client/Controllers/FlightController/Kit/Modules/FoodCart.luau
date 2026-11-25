--!strict

local Mesh = require("../Mesh")

local function wheel(base: Mesh.Face, z0: number, z1: number)
	local radius, flat = 0.3, 0.124
	local tyre = Mesh.Block(base, { 1.1 - radius, 0.3 - flat, z0 }, { 1.1 + radius, 0.3 + flat, z1 }, "Metal")
	for _, face in { tyre.Front, tyre.Back, tyre.Left, tyre.Right } do
		face:Paint("Metal", 0.22)
	end
	tyre.Top:Paint("Metal", 0.22):Extrude(radius - flat, radius - flat, 0)
	tyre.Bottom:Paint("Metal", 0.22):Extrude(radius - flat, radius - flat, 0)
	local hub = if z0 > 1 then z1 else z0 - 0.035
	Mesh.Block(base, { 1.03, 0.23, hub }, { 1.17, 0.37, hub + 0.035 }, "Metal")
end

local function valance(face: Mesh.Face)
	for index, flap in face:Split("U", { 0, 0, 0, 0, 0, 0 }) do
		flap:Paint(if index % 2 == 0 then "Trim" else "Wall")
	end
end

local module: Mesh.Module = {
	Name = "FoodCart",
	Socket = "Street",
	Size = { 2.2, 0, 2.2 },
	Finish = {
		Metal = { Color = { 186, 190, 192 }, Material = "Metal" },
		Glass = { Color = { 150, 176, 186 }, Material = "Glass" },
		Wall = { Color = { 196, 44, 40 }, Material = "Fabric" },
		Trim = { Color = { 236, 230, 214 }, Material = "Fabric" },
	},
	Proxy = {
		{ 0.3, 0.42, 0.72, 1.9, 1.34, 1.52, 186, 190, 192 },
		{ 0.1, 2.3, 0.1, 2.1, 2.42, 2.1, 196, 44, 40 },
	},
	Build = function(base)
		wheel(base, 1.52, 1.6)
		wheel(base, 0.6, 0.68)
		local body = Mesh.Block(base, { 0.3, 0.42, 0.68 }, { 1.9, 1.3, 1.52 }, "Metal")
		body.Bottom:Paint("Metal", 0.5)
		for _, face in { body.Front, body.Left, body.Right } do
			face:Split("V", { 0, 0.12, 0.06 })[2]:Paint("Wall")
		end
		local rows = body.Back:Split("V", { 0.06, 0.5, 0, 0.12, 0.06 })
		rows[4]:Paint("Wall")
		local doors = rows[2]:Split("U", { 0.1, 0, 0.04, 0, 0.1 })
		for _, index in { 2, 4 } do
			doors[index]:Extrude(-0.02):Paint("Metal", 0.82)
		end
		Mesh.Block(base, { 0.25, 1.3, 0.62 }, { 1.95, 1.34, 1.58 }, "Metal").Bottom:Paint("Metal", 0.6)
		Mesh.Block(base, { 0.4, 1.34, 0.72 }, { 1.25, 1.62, 1.0 }, "Glass").Top:Paint("Metal")
		Mesh.Block(base, { 0.45, 1.34, 1.16 }, { 1.35, 1.4, 1.48 }, "Metal").Top:Paint("Metal", 0.3)
		Mesh.Block(base, { 1.45, 1.34, 0.8 }, { 1.8, 1.5, 1.3 }, "Metal").Top:Paint("Metal", 0.85)
		for _, z in { 0.78, 1.42 } do
			Mesh.Block(base, { 0.38, 0, z - 0.025 }, { 0.43, 0.42, z + 0.025 }, "Metal")
		end
		Mesh.Block(base, { 0.12, 1.02, 0.86 }, { 0.16, 1.06, 1.34 }, "Metal")
		for _, z in { 0.86, 1.3 } do
			Mesh.Block(base, { 0.16, 1.02, z }, { 0.3, 1.06, z + 0.04 }, "Metal")
		end
		Mesh.Block(base, { 1.9, 0.12, 0.88 }, { 2.18, 0.16, 1.32 }, "Metal")
		local tank = Mesh.Block(base, { 1.986, 0.16, 0.97 }, { 2.094, 0.64, 1.23 }, "Trim")
		tank.Left:Extrude(0.076, 0.076, 0)
		tank.Right:Extrude(0.076, 0.076, 0)
		Mesh.Block(base, { 2.0, 0.64, 1.06 }, { 2.08, 0.72, 1.14 }, "Metal")
		Mesh.Block(base, { 1.07, 1.34, 1.07 }, { 1.13, 2.3, 1.13 }, "Metal")
		local cover = Mesh.Block(base, { 0.1, 2.3, 0.1 }, { 2.1, 2.42, 2.1 }, "Wall")
		cover.Bottom:Paint("Wall", 0.55)
		for _, face in { cover.Front, cover.Back, cover.Left, cover.Right } do
			valance(face)
		end
		local peak, panels = cover.Top:Extrude(0.5, 0.95)
		panels[2]:Paint("Trim")
		panels[4]:Paint("Trim")
		peak:Paint("Metal"):Extrude(0.08, 0.02)
	end,
}

return module
