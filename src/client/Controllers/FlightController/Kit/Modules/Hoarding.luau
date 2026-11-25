--!strict

local Mesh = require("../Mesh")

local function poster(sheet: Mesh.Face, low: number, high: number, margin: number, shade: number)
	local frame = sheet:Split("V", { low, high, 0 })[2]:Split("U", { margin, 0, margin })[2]
	local paper = frame:Paint("Trim", 0.9):Extrude(0.02):Inset(0.035):Extrude(-0.02):Paint("Dark")
	paper:Split("V", { 0, 0.42, 0.2 })[2]:Paint("Dark", shade)
end

local module: Mesh.Module = {
	Name = "Hoarding",
	Socket = "Street",
	Size = { 6, 0, 0.3 },
	Finish = {
		Wall = { Color = { 40, 88, 64 }, Material = "Wood" },
		Trim = { Color = { 170, 142, 102 }, Material = "Wood" },
		Dark = { Color = { 212, 204, 184 }, Material = "SmoothPlastic" },
	},
	Proxy = { { 0, 0.05, 0.24, 6, 2.44, 0.28, 40, 88, 64 } },
	Build = function(base)
		for _, x in { 0.06, 1.2, 2.4, 3.6, 4.8, 5.94 } do
			Mesh.Block(base, { x - 0.045, 0, 0.06 }, { x + 0.045, 2.44, 0.18 }, "Trim")
		end
		for _, y in { 0.3, 1.25, 2.2 } do
			Mesh.Block(base, { 0, y, 0.18 }, { 6, y + 0.09, 0.24 }, "Trim").Bottom:Paint("Trim", 0.7)
		end
		Mesh.Beam(base, { 1.2, 0.25, 0.025 }, { 2.4, 2.2, 0.025 }, 0.05, 0.09, "Trim")
		Mesh.Beam(base, { 4.8, 0.25, 0.025 }, { 3.6, 2.2, 0.025 }, 0.05, 0.09, "Trim")
		local panel = Mesh.Block(base, { 0, 0.05, 0.24 }, { 6, 2.44, 0.28 }, "Wall")
		panel.Back:Paint("Trim", 0.85)
		panel.Bottom:Paint("Wall", 0.6)
		local sheets = panel.Front:Split("U", { 0, 0, 0, 0, 0 })
		for index, sheet in sheets do
			sheet:Paint("Wall", if index % 2 == 0 then 0.93 else 1)
		end
		poster(sheets[2], 0.75, 1.25, 0.12, 0.55)
		poster(sheets[4], 0.75, 1.25, 0.12, 0.75)
		sheets[5]:Split("V", { 1.3, 0.42, 0 })[2]:Split("U", { 0.3, 0.6, 0 })[2]:Paint("Dark")
		Mesh.Block(base, { 0, 2.44, 0.17 }, { 6, 2.5, 0.29 }, "Trim").Front:Paint("Trim", 0.9)
	end,
}

return module
