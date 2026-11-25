--!strict

local Mesh = require("../Mesh")

local function octagon(
	base: Mesh.Face,
	x: number,
	z: number,
	radius: number,
	low: number,
	high: number,
	slot: string
)
	local flat = radius * 0.4142
	local sides = Mesh.Block(base, { x - flat, low, z - radius }, { x + flat, high, z + radius }, slot)
	sides.Left:Extrude(radius - flat, radius - flat, 0)
	sides.Right:Extrude(radius - flat, radius - flat, 0)
end

local function lamp(base: Mesh.Face, x: number)
	Mesh.Block(base, { x - 0.085, 0, 0.265 }, { x + 0.085, 1.1, 0.435 }, "Metal").Top:Paint("Metal", 0.85)
	octagon(base, x, 0.35, 0.045, 1.1, 2.28, "Metal")
	octagon(base, x, 0.35, 0.15, 2.28, 2.58, "Glass")
	Mesh.Block(base, { x - 0.06, 2.58, 0.29 }, { x + 0.06, 2.68, 0.41 }, "Metal")
end

local function side(base: Mesh.Face, x: number)
	local panel = Mesh.Block(base, { x - 0.02, 0.29, 0.35 }, { x + 0.02, 0.86, 4.67 }, "Metal")
	local outer = if x < 1 then panel.Left else panel.Right
	local bays = outer:Split("U", { 0.3, 0, 0.25, 0, 0.3 })
	for _, index in { 2, 4 } do
		bays[index]:Extrude(-0.025):Paint("Metal", 0.72)
	end
	Mesh.Block(base, { x - 0.05, 0.9, 0.35 }, { x + 0.05, 0.96, 4.7 }, "Metal")
	for _, z in { 2.5, 4.65 } do
		Mesh.Block(base, { x - 0.055, 0.25, z - 0.055 }, { x + 0.055, 0.9, z + 0.055 }, "Metal")
	end
	lamp(base, x)
end

local module: Mesh.Module = {
	Name = "SubwayStair",
	Socket = "Street",
	Size = { 2.4, 0, 4.8 },
	Finish = {
		Metal = { Color = { 40, 84, 60 }, Material = "Metal" },
		Trim = { Color = { 150, 148, 142 }, Material = "Concrete" },
		Dark = { Color = { 34, 34, 36 }, Material = "Concrete" },
		Glass = { Color = { 150, 240, 170 }, Material = "Neon" },
	},
	Proxy = {
		{ 0, 0, 0.3, 0.3, 0.25, 4.8, 150, 148, 142 },
		{ 2.1, 0, 0.3, 2.4, 0.25, 4.8, 150, 148, 142 },
		{ 0.3, 0, 4.5, 2.1, 0.25, 4.8, 150, 148, 142 },
		{ 0.1, 0.9, 0.35, 0.2, 0.96, 4.7, 40, 84, 60 },
		{ 2.2, 0.9, 0.35, 2.3, 0.96, 4.7, 40, 84, 60 },
	},
	Build = function(base)
		for _, bounds in { { 0, 0.3, 0.3, 4.8 }, { 2.1, 2.4, 0.3, 4.8 }, { 0.3, 2.1, 4.5, 4.8 } } do
			local curb = Mesh.Block(base, { bounds[1], 0, bounds[3] }, { bounds[2], 0.25, bounds[4] }, "Trim")
			curb.Top:Paint("Trim", 0.9)
		end
		side(base, 0.15)
		side(base, 2.25)
		Mesh.Block(base, { 0.17, 0.29, 4.63 }, { 2.23, 0.86, 4.67 }, "Metal")
		Mesh.Block(base, { 0.2, 0.9, 4.6 }, { 2.2, 0.96, 4.7 }, "Metal")
		for step = 1, 3 do
			local z = 0.3 + (step - 1) * 0.32
			local tread = Mesh.Block(base, { 0.3, 0, z }, { 2.1, 0.16 - step * 0.04, z + 0.32 }, "Trim")
			tread.Top:Paint("Trim", 1 - step * 0.16)
			tread.Back:Paint("Trim", 0.7 - step * 0.14)
		end
		local well = Mesh.Block(base, { 0.3, 0, 1.26 }, { 2.1, 0.025, 4.5 }, "Dark")
		for index, band in well.Top:Split("V", { 0, 0.05, 0, 0.05, 0, 0.05, 0 }) do
			band:Paint(
				if index % 2 == 0 then "Trim" else "Dark",
				if index % 2 == 0 then 0.5 - index * 0.05 else 1
			)
		end
	end,
}

return module
