--!strict

local Mesh = require("../Mesh")

local slots = { "Wall", "Trim", "Metal" }
local tops = { 1.0, 0.92, 1.06 }

local function door(face: Mesh.Face, slot: string)
	local leaf = face:Split("V", { 0.05, 0, 0.05 })[2]:Split("U", { 0.03, 0, 0.03 })[2]:Extrude(0.02)
	local rows = leaf:Split("V", { 0.1, 0.035, 0.05, 0, 0.05 })
	rows[2]:Split("U", { 0.15, 0.1, 0 })[2]:Paint(slot, 0.55):Extrude(0.025)
	rows[4]:Split("U", { 0.04, 0, 0.04 })[2]:Extrude(-0.02):Paint("Glass")
end

local function coins(face: Mesh.Face)
	local row = face:Split("V", { 0.03, 0.045, 0 })[2]
	row:Split("U", { 0.07, 0.12, 0 })[2]:Extrude(-0.02):Paint("Glass")
end

local function box(base: Mesh.Face, x: number, top: number, slot: string)
	Mesh.Block(base, { x + 0.08, 0, 0.1 }, { x + 0.38, 0.03, 0.4 }, slot).Top:Paint(slot, 0.55)
	local post = Mesh.Block(base, { x + 0.18, 0.03, 0.18 }, { x + 0.28, 0.32, 0.32 }, slot)
	for _, face in { post.Front, post.Back, post.Left, post.Right } do
		face:Paint(slot, 0.6)
	end
	local body = Mesh.Block(base, { x, 0.32, 0.06 }, { x + 0.46, top, 0.44 }, slot)
	body.Front:Paint(slot, 0.9)
	body.Bottom:Paint(slot, 0.5)
	door(body.Front, slot)
	body.Top:Extrude(0.025, -0.012):Paint(slot, 0.95):Extrude(0.02, 0.025)
	local unit = Mesh.Block(base, { x + 0.06, top + 0.045, 0.24 }, { x + 0.4, top + 0.17, 0.42 }, slot)
	coins(unit.Front)
	unit.Top:Extrude(0.03, 0.02, 0.05):Paint(slot, 0.95)
end

local module: Mesh.Module = {
	Name = "NewsBox",
	Socket = "Street",
	Size = { 1.7, 0, 0.5 },
	Finish = {
		Wall = { Color = { 186, 40, 36 }, Material = "Metal" },
		Trim = { Color = { 36, 78, 150 }, Material = "Metal" },
		Metal = { Color = { 222, 180, 44 }, Material = "Metal" },
		Glass = { Color = { 40, 46, 52 }, Material = "Glass" },
	},
	Build = function(base)
		for index, slot in slots do
			box(base, 0.05 + (index - 1) * 0.57, tops[index], slot)
		end
	end,
}

return module
