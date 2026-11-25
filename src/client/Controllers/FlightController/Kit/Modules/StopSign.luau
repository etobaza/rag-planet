--!strict

local Mesh = require("../Mesh")

local radius, border = 0.38, 0.04
local flat = radius * 0.4142
local slant = border * math.sqrt(2)

local function trim(sides: { Mesh.Face })
	for _, side in sides do
		side:Paint("Trim")
	end
end

local function band(face: Mesh.Face)
	local inner, sides = face:Extrude(0, slant, 0)
	trim(sides)
	inner:Split("V", { 0, slant })[2]:Paint("Trim")
end

local module: Mesh.Module = {
	Name = "StopSign",
	Socket = "Street",
	Size = { 0.8, 0, 0.3 },
	Finish = {
		Metal = { Color = { 150, 154, 152 }, Material = "Metal" },
		Wall = { Color = { 178, 28, 30 }, Material = "SmoothPlastic" },
		Trim = { Color = { 238, 238, 232 }, Material = "SmoothPlastic" },
	},
	Proxy = {
		{ 0.375, 0, 0.13, 0.425, 2.95, 0.18, 150, 154, 152 },
		{ 0.06, 2.46, 0.184, 0.74, 2.74, 0.212, 178, 28, 30 },
		{ 0.26, 2.26, 0.184, 0.54, 2.94, 0.212, 178, 28, 30 },
	},
	Build = function(base)
		Mesh.Block(base, { 0.3, 0, 0.055 }, { 0.5, 0.025, 0.255 }, "Metal")
		Mesh.Block(base, { 0.36, 0.025, 0.115 }, { 0.44, 0.3, 0.195 }, "Metal").Top:Paint("Metal", 0.9)
		Mesh.Block(base, { 0.375, 0.3, 0.13 }, { 0.425, 2.94, 0.18 }, "Metal").Top:Extrude(0.02, 0.01)
		local plate = Mesh.Block(
			base,
			{ 0.4 - radius, 2.6 - flat, 0.184 },
			{ 0.4 + radius, 2.6 + flat, 0.212 },
			"Wall"
		)
		local top, upper = plate.Top:Extrude(radius - flat, radius - flat, 0)
		local bottom, lower = plate.Bottom:Extrude(radius - flat, radius - flat, 0)
		for _, face in { plate.Back, plate.Left, plate.Right, top, bottom, upper[2], upper[3], upper[4] } do
			face:Paint("Metal", 0.85)
		end
		for _, face in { lower[1], lower[2], lower[4] } do
			face:Paint("Metal", 0.85)
		end
		local _, frame = plate.Front:Extrude(0, border, 0)
		trim(frame)
		band(upper[1])
		band(lower[3])
	end,
}

return module
