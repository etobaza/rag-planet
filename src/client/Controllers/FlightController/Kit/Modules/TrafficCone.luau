--!strict

local Mesh = require("../Mesh")

local function taper(face: Mesh.Face, height: number, half: number, shrink: number): Mesh.Face
	local top, sides = face:Extrude(height, shrink, shrink)
	local bulge = (half - shrink / 2) * 0.4142
	for _, side in sides do
		side:Extrude(bulge, bulge, 0)
	end
	return top
end

local module: Mesh.Module = {
	Name = "TrafficCone",
	Socket = "Street",
	Size = { 0.4, 0, 0.4 },
	Finish = {
		Wall = { Color = { 236, 92, 26 }, Material = "SmoothPlastic" },
		Trim = { Color = { 238, 238, 232 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		local foot = Mesh.Block(base, { 0.02, 0, 0.02 }, { 0.38, 0.035, 0.38 }, "Wall")
		for _, face in { foot.Front, foot.Back, foot.Left, foot.Right } do
			face:Paint("Wall", 0.62)
		end
		local ring = foot.Top:Paint("Wall", 0.78):Extrude(0.02, 0.03)
		local seat = ring:Split("U", { 0, 0.2, 0 })[2]:Split("V", { 0, 0.2, 0 })[2]:Paint("Wall")
		local band = taper(seat, 0.3, 0.1, 0.034):Paint("Trim")
		local upper = taper(band, 0.14, 0.066, 0.0184):Paint("Wall")
		taper(upper, 0.2, 0.0476, 0.0216):Extrude(-0.02, 0.01):Paint("Wall", 0.3)
	end,
}

return module
