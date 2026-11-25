--!strict

local Mesh = require("../Mesh")

local function ring(base: Mesh.Face, low: number, high: number, radius: number, shade: number)
	local flat = radius * 0.4142
	local sides = Mesh.Block(
		base,
		{ 0.3 - flat, low, 0.18 - radius },
		{ 0.3 + flat, high, 0.18 + radius },
		"Wall"
	)
	for _, face in { sides.Front, sides.Back, sides.Top, sides.Left, sides.Right } do
		face:Paint("Wall", shade)
	end
	sides.Left:Extrude(radius - flat, radius - flat, 0)
	sides.Right:Extrude(radius - flat, radius - flat, 0)
end

local function outlet(base: Mesh.Face, side: number)
	local function at(t: number): { number }
		return { 0.3 + side * (0.065 + 0.075 * t), 0.67, 0.22 + 0.16 * t }
	end
	Mesh.Beam(base, at(0), at(1), 0.1, 0.1, "Wall")
	Mesh.Beam(base, at(1), at(1.25), 0.1, 0.1, "Trim")
	Mesh.Beam(base, at(1.25), at(1.45), 0.036, 0.036, "Trim")
end

local module: Mesh.Module = {
	Name = "Standpipe",
	Socket = "Street",
	Size = { 0.6, 0, 0.5 },
	Finish = {
		Wall = { Color = { 176, 34, 30 }, Material = "Metal" },
		Trim = { Color = { 198, 160, 76 }, Material = "Metal" },
	},
	Build = function(base)
		ring(base, 0, 0.04, 0.13, 0.5)
		ring(base, 0.04, 0.52, 0.065, 1)
		ring(base, 0.52, 0.58, 0.1, 0.9)
		local head = Mesh.Block(base, { 0.18, 0.58, 0.1 }, { 0.42, 0.76, 0.26 }, "Wall")
		head.Top:Extrude(0.04, 0.05, 0.04)
		head.Bottom:Paint("Wall", 0.6)
		outlet(base, -1)
		outlet(base, 1)
	end,
}

return module
