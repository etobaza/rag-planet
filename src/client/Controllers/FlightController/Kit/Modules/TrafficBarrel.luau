--!strict

local Mesh = require("../Mesh")

local rings = {
	{ 0, 0.07, 0.29 },
	{ 0.07, 0.2, 0.252 },
	{ 0.2, 0.34, 0.258 },
	{ 0.34, 0.47, 0.248 },
	{ 0.47, 0.61, 0.254 },
	{ 0.61, 0.74, 0.244 },
	{ 0.74, 0.86, 0.25 },
	{ 0.86, 0.93, 0.236 },
	{ 0.93, 0.97, 0.19 },
}
local slots = { "Dark", "Wall", "Trim", "Wall", "Trim", "Wall", "Trim", "Wall", "Wall" }

local function drum(base: Mesh.Face, low: number, high: number, radius: number, slot: string)
	local flat = radius * 0.4142
	local sides = Mesh.Block(
		base,
		{ 0.3 - flat, low, 0.3 - radius },
		{ 0.3 + flat, high, 0.3 + radius },
		slot
	)
	sides.Left:Extrude(radius - flat, radius - flat, 0)
	sides.Right:Extrude(radius - flat, radius - flat, 0)
end

local module: Mesh.Module = {
	Name = "TrafficBarrel",
	Socket = "Street",
	Size = { 0.6, 0, 0.6 },
	Finish = {
		Wall = { Color = { 236, 92, 26 }, Material = "SmoothPlastic" },
		Trim = { Color = { 238, 238, 232 }, Material = "SmoothPlastic" },
		Dark = { Color = { 26, 26, 28 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		for index, ring in rings do
			drum(base, ring[1], ring[2], ring[3], slots[index])
		end
		Mesh.Block(base, { 0.19, 0.97, 0.27 }, { 0.41, 1.03, 0.33 }, "Wall").Top:Paint("Wall", 0.9)
	end,
}

return module
