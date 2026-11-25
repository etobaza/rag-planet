--!strict

local Mesh = require("../Mesh")
local Parts = require("../Parts")

local module: Mesh.Module = {
	Name = "Mailbox",
	Socket = "Street",
	Size = { 0.6, 0, 0.6 },
	Finish = {
		Wall = { Color = { 36, 70, 150 }, Material = "Metal" },
		Dark = { Color = { 24, 28, 40 }, Material = "Metal" },
	},
	Build = function(base)
		local box = Mesh.Block(base, { 0.08, 0.12, 0.1 }, { 0.52, 1.05, 0.5 }, "Wall")
		box.Top:Extrude(0.12, 0.05, 0.14)
		box.Front:Split("V", { 0.55, 0.14, 0 })[2]:Inset(0.06, 0.03):Paint("Dark"):Extrude(-0.03)
		for _, x in { 0.1, 0.44 } do
			Parts.Post(base, x + 0.03, 0.15, 0.06, 0, 0.12, "Dark")
			Parts.Post(base, x + 0.03, 0.45, 0.06, 0, 0.12, "Dark")
		end
	end,
}

return module
