--!strict

local Mesh = require("../Mesh")

local function slots(face: Mesh.Face)
	local columns = face:Split("U", { 0.42, 0.3, 0, 0.3, 0.42 })
	for _, index in { 2, 4 } do
		columns[index]:Extrude(-0.12):Paint("Dark", 0.7)
	end
end

local function holes(face: Mesh.Face)
	local columns = face:Split("U", { 0.62, 0.1, 0, 0.1, 0.62 })
	for _, index in { 2, 4 } do
		columns[index]:Split("V", { 0.29, 0.07, 0 })[2]:Extrude(-0.04):Paint("Dark", 0.6)
	end
end

local module: Mesh.Module = {
	Name = "JerseyBarrier",
	Socket = "Street",
	Size = { 3, 0, 0.62 },
	Finish = {
		Wall = { Color = { 178, 176, 170 }, Material = "Concrete" },
		Dark = { Color = { 48, 48, 50 }, Material = "Concrete" },
	},
	Build = function(base)
		local foot = Mesh.Block(base, { 0.035, 0, 0.005 }, { 2.965, 0.076, 0.615 }, "Wall")
		for _, face in { foot.Front, foot.Back, foot.Left, foot.Right } do
			face:Paint("Wall", 0.8)
		end
		local skirt, lower = foot.Top:Paint("Wall", 0.9):Extrude(0.254, 0, 0.178)
		local stem, upper = skirt:Paint("Wall", 1):Extrude(0.48, 0, 0.05)
		stem:Extrude(0.02, 0.02, 0.02):Paint("Wall", 0.95)
		lower[1]:Paint("Wall", 0.9)
		lower[3]:Paint("Wall", 0.9)
		slots(foot.Front)
		slots(foot.Back)
		holes(upper[1])
		holes(upper[3])
		for _, x in { 0, 2.965 } do
			Mesh.Block(base, { x, 0.36, 0.26 }, { x + 0.035, 0.62, 0.36 }, "Dark")
		end
	end,
}

return module
