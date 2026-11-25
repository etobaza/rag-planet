--!strict

local Mesh = require("../Mesh")

local tones = { 1, 0.86, 0.74, 0.9 }

local function bag(base: Mesh.Face, low: { number }, high: { number }, slot: string, swell: { number })
	local rise = high[2] - low[2]
	local reach = math.min(high[1] - low[1], high[3] - low[3]) * 0.16
	local puffs = { reach * swell[1], reach * swell[2], reach * swell[3], reach * swell[4] }
	local body = Mesh.Block(
		base,
		{ low[1] + puffs[4], low[2], low[3] + puffs[3] },
		{ high[1] - puffs[2], low[2] + rise * 0.6, high[3] - puffs[1] },
		slot
	)
	local width = high[1] - low[1] - puffs[2] - puffs[4]
	local depth = high[3] - low[3] - puffs[1] - puffs[3]
	for index, side in { body.Front, body.Right, body.Back, body.Left } do
		side:Paint(slot, tones[index] * swell[5])
			:Extrude(puffs[index], math.min(width, depth) * 0.22, rise * 0.2)
	end
	local crown = body.Top:Paint(slot, 0.92 * swell[5]):Extrude(rise * 0.24, width * 0.2, depth * 0.2)
	local neck =
		crown:Paint(slot, 0.84 * swell[5]):Extrude(rise * 0.12, width * 0.3 - 0.03, depth * 0.3 - 0.03)
	neck:Extrude(0.045, -0.025, -0.012):Paint(slot, 0.7 * swell[5])
end

local module: Mesh.Module = {
	Name = "TrashBags",
	Socket = "Street",
	Size = { 1.8, 0, 1.1 },
	Finish = {
		Dark = { Color = { 30, 30, 34 }, Material = "SmoothPlastic" },
		Wall = { Color = { 150, 182, 204 }, Material = "SmoothPlastic" },
		Trim = { Color = { 226, 226, 220 }, Material = "SmoothPlastic" },
	},
	Build = function(base)
		bag(base, { 0.04, 0, 0.08 }, { 0.78, 0.64, 0.7 }, "Dark", { 1.2, 0.9, 1, 1.1, 1 })
		bag(base, { 0.78, 0, 0.02 }, { 1.44, 0.58, 0.62 }, "Dark", { 1, 1.1, 0.8, 1, 0.85 })
		bag(base, { 1.1, 0, 0.6 }, { 1.78, 0.52, 1.08 }, "Wall", { 1.1, 0.9, 1, 1.2, 1 })
		bag(base, { 0.24, 0, 0.66 }, { 1.02, 0.48, 1.08 }, "Dark", { 1.2, 1, 1, 0.9, 0.92 })
		bag(base, { 0.46, 0.4, 0.18 }, { 1.08, 0.84, 0.7 }, "Dark", { 1, 1.1, 1, 1.2, 0.96 })
		bag(base, { 1.42, 0, 0.06 }, { 1.78, 0.38, 0.56 }, "Trim", { 1, 0.8, 1, 0.9, 1 })
	end,
}

return module
