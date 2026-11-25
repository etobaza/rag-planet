--!strict

local Mesh = require("../Mesh")

local slots = { "Dark", "Wall", "Trim" }

local function wheel(base: Mesh.Face, x: number)
	local radius, flat = 0.1, 0.0414
	local hub = Mesh.Block(
		base,
		{ x, 0.1 - flat, 0.16 - radius },
		{ x + 0.06, 0.1 + flat, 0.16 + radius },
		"Dark"
	)
	hub.Top:Extrude(radius - flat, 0, radius - flat)
	hub.Bottom:Extrude(radius - flat, 0, radius - flat)
end

local function bin(base: Mesh.Face, x: number, slot: string)
	local tub = Mesh.Block(base, { x + 0.06, 0, 0.2 }, { x + 0.52, 0.12, 0.74 }, slot)
	tub.Front:Paint(slot, 0.92)
	tub.Back:Paint(slot, 0.7)
	local _, walls = tub.Top:Extrude(0.86, -0.04, -0.05)
	walls[1]:Paint(slot, 0.95)
	walls[3]:Paint(slot, 0.75)
	local lid = Mesh.Block(base, { x, 0.98, 0.06 }, { x + 0.58, 1.04, 0.83 }, slot)
	lid.Bottom:Paint(slot, 0.5)
	lid.Top:Paint(slot, 0.88):Extrude(0.02, 0.03, 0.03)
	Mesh.Block(base, { x + 0.08, 0.87, 0.78 }, { x + 0.5, 0.93, 0.83 }, slot).Bottom:Paint(slot, 0.6)
	Mesh.Block(base, { x + 0.1, 0.92, 0.03 }, { x + 0.48, 0.96, 0.12 }, slot).Bottom:Paint(slot, 0.6)
	wheel(base, x)
	wheel(base, x + 0.52)
	Mesh.Block(base, { x + 0.04, 0.08, 0.14 }, { x + 0.54, 0.12, 0.18 }, "Dark")
end

local module: Mesh.Module = {
	Name = "WheelieBins",
	Socket = "Street",
	Size = { 2.1, 0, 0.85 },
	Finish = {
		Dark = { Color = { 40, 42, 44 }, Material = "SmoothPlastic" },
		Wall = { Color = { 36, 78, 150 }, Material = "SmoothPlastic" },
		Trim = { Color = { 40, 110, 70 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		for index, slot in slots do
			bin(base, 0.06 + (index - 1) * 0.68, slot)
		end
	end,
}

return module
