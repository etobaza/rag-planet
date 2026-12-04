--!strict

local Catalog = require("../src/client/Controllers/FlightController/Kit/Catalog")
local Mesh = require("../src/client/Controllers/FlightController/Kit/Mesh")
local Recipes = require("../src/client/Controllers/FlightController/Kit/Recipes")
local Sheath = require("../src/client/Controllers/FlightController/Kit/Sheath")
local Swatch = require("../src/client/Controllers/FlightController/Kit/Swatch")

local modules: { [string]: Mesh.Module } = {}
for _, module in Catalog do
	modules[module.Name] = module
end
local tiles = table.clone(Swatch.Tiles)
table.move(Swatch.RuinTiles, 1, #Swatch.RuinTiles, #tiles + 1, tiles)
for _, name in tiles do
	local module = modules[name]
	assert(module, `Swatch tile {name} is not in the catalog`)
	local raster = Swatch.Raster(module, Swatch.Width, Swatch.Height)
	local empty = 0
	for at = 0, Swatch.Width * Swatch.Height - 1 do
		empty += if buffer.readu8(raster.Slots, at) == 0 then 1 else 0
	end
	assert(
		empty <= Swatch.Width * 2,
		`[defect] Kit/Modules/{name}.luau: {empty} swatch pixels show nothing, so the far view would have holes`
	)
end
local u, v = Swatch.Calm(Swatch.Raster(modules.SashBay, 64, 64))
assert(u > 0 and u < 1 and v > 0 and v < 1, "The far tile needs a plain wall patch")

local function piles(tower: Sheath.Tower)
	local room = tower.Room or { 6, 6, 6, 6 }
	local w, depth = tower.W / 2, tower.D / 2
	Sheath.Heap(tower, function(_i, _k, x0, z0, x1, z1, a, b, c, d)
		assert(
			x0 >= -w - room[4] - 1e-6
				and x1 <= w + room[2] + 1e-6
				and z0 >= -depth - room[3] - 1e-6
				and z1 <= depth + room[1] + 1e-6,
			"Rubble spills out of its lot onto the street"
		)
		assert(
			math.min(math.abs(a), math.abs(b), math.abs(c), math.abs(d)) >= 0.3,
			"A rubble corner lies on the ground, so the heap would flicker against it"
		)
	end)
end

local shapes = { { 24, 12, 24 }, { 30, 60, 48 }, { 48, 504, 24 }, { 36, 96, 36 } }
local budget = 0
for trial = 1, 120 do
	local shape = shapes[trial % #shapes + 1]
	local w, h, d = shape[1], shape[2], shape[3]
	local nx, ny, nz = w // 6, h // 6, d // 6
	local shoulder = math.clamp(math.round(ny * (if trial % 2 == 0 then 0.78 else 0.94)), 1, ny) * 6
	local dead: { [number]: boolean } = {}
	local state = trial * 2654435761 % 4294967296
	local damaged = trial % 3 ~= 0
	if damaged then
		for _ = 1, nx * ny * nz // 5 do
			state = (state * 1664525 + 1013904223) % 4294967296
			dead[state // 65536 % (nx * ny * nz)] = true
		end
	end
	local function alive(i: number, j: number, k: number): boolean
		return not dead[i + nx * (k + nz * j)]
	end
	local tower: Sheath.Tower = {
		Plan = Recipes.Plan(trial * 5 - 200, trial * 11 - 400, 11),
		W = w,
		H = h,
		D = d,
		Shoulder = shoulder,
		Crown = 0.84,
		NX = nx,
		NY = ny,
		NZ = nz,
		Alive = if damaged then alive else nil,
	}
	local quads, facade, cut, roofs, floors, mounds = 0, 0, 0, 0, 0, 0
	local wounds = { Wound = true, WoundOffice = true, WoundFlat = true, WoundCore = true }
	local function emit(column, tone, normal, rows, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		quads += 1
		local ruin = Swatch.RuinTiles[column - Swatch.Ruin + 1]
		assert(normal >= 1 and normal <= 6 and tone >= 0 and tone <= 3, "Bad sheath quad")
		assert(ruin or (column >= 0 and column <= Swatch.Blank), "Unknown sheath column")
		local ex, ey, ez = bx - ax, by - ay, bz - az
		local fx, fy, fz = dx - ax, dy - ay, dz - az
		local nx2, ny2, nz2 = ey * fz - ez * fy, ez * fx - ex * fz, ex * fy - ey * fx
		local area = math.sqrt(nx2 * nx2 + ny2 * ny2 + nz2 * nz2)
		assert(area > 1, "A sheath quad has no area")
		local facing = ({ -nx2, nz2, nx2, -nz2, ny2, -ny2 })[normal]
		assert(facing > area * (if normal == 5 and ruin then 0.3 else 0.97), "A sheath quad faces away")
		assert(
			normal > 4 or math.abs(cx - bx) + math.abs(cz - bz) <= 0.19 * (cy - by) + 1e-6,
			"A wall leans too far"
		)
		assert(normal > 4 or math.abs(dy - cy) < 1e-6, "Skewed wall")
		if ruin and wounds[ruin] then
			cut += rows
		elseif ruin == "Floor" and normal == 5 and math.abs(by - ay) < 1e-6 and math.abs(cy - ay) < 1e-6 then
			floors += rows
		elseif ruin == "Rubble" or (ruin == "Scree" and normal == 5) then
			mounds += 1
		elseif column == Swatch.Blank then
			roofs += if tone == Sheath.Roof then area else 0
		elseif not ruin then
			facade += rows
		end
	end
	Sheath.Build(tower, emit)
	if damaged then
		local faces, open = 0, 0
		for j = 0, ny - 1 do
			for k = 0, nz - 1 do
				for i = 0, nx - 1 do
					if not alive(i, j, k) then
						continue
					end
					if j < ny - 1 and j + 1 ~= shoulder // 6 and not alive(i, j + 1, k) then
						open += 1
					end
					for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local ni, nk = i + step[1], k + step[2]
						if ni >= 0 and nk >= 0 and ni < nx and nk < nz and not alive(ni, j, nk) then
							faces += 1
						end
					end
				end
			end
		end
		assert(cut == faces, `Sheath drew {cut} cut faces for {faces} exposed ones`)
		assert(floors == open, `Sheath drew {floors} exposed floors for {open}`)
		Sheath.Rubble(tower, emit)
		assert(mounds >= 2 * (nx + nz) + 4, `A damaged tower left {mounds} rubble quads`)
		assert(Sheath.Mound(tower), "A damaged tower needs a mound")
		piles(tower)
		tower.Room = { trial % 4 * 3, 6, trial % 3 * 4, 0 }
		Sheath.Rubble(tower, emit)
		piles(tower)
	else
		local expected = 2 * (nx + nz) * (shoulder // 6)
		if shoulder < h then
			expected += 2 * (math.round(w * 0.84 / 6) + math.round(d * 0.84 / 6)) * ((h - shoulder) // 6)
		end
		assert(facade == expected, `Sheath drew {facade} facade tiles for {expected}`)
		assert(roofs >= w * d * 0.7, "An intact tower needs a roof")
		assert(not Sheath.Mound(tower), "An intact tower has no rubble")
		budget = math.max(budget, quads)
	end
end
assert(budget <= 260, `An intact tower took {budget} sheath quads`)
