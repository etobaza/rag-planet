--!strict

local Mesh = require("../Mesh")

local function column(
	base: Mesh.Face,
	x: number,
	z: number,
	radius: number,
	low: number,
	high: number
): Mesh.Sides
	local flat = radius * 0.4142
	local sides = Mesh.Block(base, { x - flat, low, z - radius }, { x + flat, high, z + radius }, "Metal")
	sides.Left:Extrude(radius - flat, radius - flat, 0)
	sides.Right:Extrude(radius - flat, radius - flat, 0)
	return sides
end

local function blade(face: Mesh.Face)
	face:Inset(0.015):Paint("Trim"):Inset(0.016):Paint("Wall")
end

local function arrow(face: Mesh.Face)
	local inner, frame = face:Extrude(0, 0.022, 0.022)
	for _, side in frame do
		side:Paint("Trim")
	end
	local columns = inner:Split("U", { 0.155, 0.36, 0.2, 0 })
	columns[2]:Split("V", { 0.09, 0.06, 0 })[2]:Paint("Trim")
	local _, head = columns[3]:Split("V", { 0.04, 0.16, 0 })[2]:Extrude(0, 0.09, 0.069)
	head[4]:Paint("Trim")
end

local module: Mesh.Module = {
	Name = "StreetSign",
	Socket = "Street",
	Size = { 0.9, 0, 0.9 },
	Finish = {
		Metal = { Color = { 112, 118, 116 }, Material = "Metal" },
		Wall = { Color = { 0, 98, 66 }, Material = "SmoothPlastic" },
		Trim = { Color = { 236, 236, 230 }, Material = "SmoothPlastic" },
		Dark = { Color = { 20, 20, 22 }, Material = "SmoothPlastic" },
	},
	Proxy = {
		{ 0.41, 0, 0.41, 0.49, 3.25, 0.49, 112, 118, 116 },
		{ 0.02, 3.3, 0.43, 0.88, 3.52, 0.47, 0, 98, 66 },
		{ 0.05, 2.5, 0.495, 0.85, 2.78, 0.528, 20, 20, 22 },
	},
	Build = function(base)
		column(base, 0.45, 0.45, 0.075, 0, 0.32).Top:Paint("Metal", 0.9)
		column(base, 0.45, 0.45, 0.045, 0.32, 3.25)
		local bracket = Mesh.Block(base, { 0.395, 3.25, 0.395 }, { 0.505, 3.78, 0.505 }, "Metal")
		bracket.Top:Extrude(0.03, 0.03):Extrude(0.045, -0.012):Extrude(0.02, 0.02)
		local along = Mesh.Block(base, { 0.02, 3.3, 0.43 }, { 0.88, 3.52, 0.47 }, "Wall")
		blade(along.Front)
		blade(along.Back)
		local across = Mesh.Block(base, { 0.43, 3.52, 0.02 }, { 0.47, 3.74, 0.88 }, "Wall")
		blade(across.Left)
		blade(across.Right)
		local plate = Mesh.Block(base, { 0.05, 2.5, 0.495 }, { 0.85, 2.78, 0.528 }, "Dark")
		plate.Back:Paint("Metal", 0.85)
		for _, face in { plate.Top, plate.Bottom, plate.Left, plate.Right } do
			face:Paint("Metal")
		end
		arrow(plate.Front)
	end,
}

return module
