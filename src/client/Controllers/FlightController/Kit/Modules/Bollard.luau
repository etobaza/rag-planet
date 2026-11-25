--!strict

local Mesh = require("../Mesh")

local rings = {
	{ 0, 0.03, 0.13 },
	{ 0.03, 0.6, 0.09 },
	{ 0.6, 0.7, 0.09 },
	{ 0.7, 0.84, 0.09 },
	{ 0.84, 0.874, 0.1 },
	{ 0.874, 0.906, 0.07 },
}
local slots = { "Metal", "Metal", "Trim", "Metal", "Metal", "Metal" }

local function disc(base: Mesh.Face, low: number, high: number, radius: number, slot: string)
	local flat = radius * 0.4142
	local sides = Mesh.Block(
		base,
		{ 0.15 - flat, low, 0.15 - radius },
		{ 0.15 + flat, high, 0.15 + radius },
		slot
	)
	sides.Left:Extrude(radius - flat, radius - flat, 0)
	sides.Right:Extrude(radius - flat, radius - flat, 0)
end

local module: Mesh.Module = {
	Name = "Bollard",
	Socket = "Street",
	Size = { 0.3, 0, 0.3 },
	Finish = {
		Metal = { Color = { 46, 50, 54 }, Material = "Metal" },
		Trim = { Color = { 232, 194, 52 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		for index, ring in rings do
			disc(base, ring[1], ring[2], ring[3], slots[index])
		end
	end,
}

return module
