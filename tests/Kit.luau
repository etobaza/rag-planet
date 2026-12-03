--!strict

local Mesh = require("../src/client/Controllers/FlightController/Kit/Mesh")
local Catalog = require("../src/client/Controllers/FlightController/Kit/Catalog")
local Recipes = require("../src/client/Controllers/FlightController/Kit/Recipes")
local Dress = require("../src/client/Controllers/FlightController/Kit/Dress")

local triangleBudget = 420
local pieceBudget = 4
local shortestEdge = 0.02
local clearance = 0.05
local nearestParallel = 0.03
local lowestBudget = 600
local problems: { string } = {}

local function defect(module: Mesh.Module, message: string)
	table.insert(problems, `[defect] Kit/Modules/{module.Name}.luau: {message}`)
end

local function flatten(quad: { number }, drop: number): { number }
	local points = {}
	for corner = 0, 3 do
		for axis = 1, 3 do
			if axis ~= drop then
				table.insert(points, quad[corner * 3 + axis])
			end
		end
	end
	return points
end

local function signedArea(points: { number }): number
	local total = 0
	for at = 1, #points, 2 do
		local after = (at + 1) % #points + 1
		total += points[at] * points[after + 1] - points[after] * points[at + 1]
	end
	return total / 2
end

local function clip(subject: { number }, window: { number }): { number }
	local output = subject
	local turn = if signedArea(window) < 0 then -1 else 1
	for at = 1, #window, 2 do
		local ax, ay = window[at], window[at + 1]
		local bx, by = window[(at + 1) % #window + 1], window[(at + 1) % #window + 2]
		local input = output
		output = {}
		for index = 1, #input, 2 do
			local px, py = input[index], input[index + 1]
			local qx, qy = input[(index + 1) % #input + 1], input[(index + 1) % #input + 2]
			local inside = ((bx - ax) * (py - ay) - (by - ay) * (px - ax)) * turn
			local ahead = ((bx - ax) * (qy - ay) - (by - ay) * (qx - ax)) * turn
			if inside >= 0 then
				table.insert(output, px)
				table.insert(output, py)
			end
			if (inside > 0 and ahead < 0) or (inside < 0 and ahead > 0) then
				local t = inside / (inside - ahead)
				table.insert(output, px + (qx - px) * t)
				table.insert(output, py + (qy - py) * t)
			end
		end
		if #output < 6 then
			return {}
		end
	end
	return output
end

local function contains(points: { number }, x: number, y: number): boolean
	local turn = if signedArea(points) < 0 then -1 else 1
	for at = 1, #points, 2 do
		local ax, ay = points[at], points[at + 1]
		local bx, by = points[(at + 1) % #points + 1], points[(at + 1) % #points + 2]
		if ((bx - ax) * (y - ay) - (by - ay) * (x - ax)) * turn < -1e-9 then
			return false
		end
	end
	return true
end

type Quad = { Corners: { number }, Normal: { number }, Offset: number, Slot: string }

local function quads(result: Mesh.Result): { Quad }
	local list: { Quad } = {}
	for slot, surface in result.Surfaces do
		for index = 0, #surface.Shades - 1 do
			local corners = table.move(surface.Quads, index * 12 + 1, index * 12 + 12, 1, {})
			local nx, ny, nz = Mesh.Normal(corners)
			table.insert(list, {
				Corners = corners,
				Normal = { nx, ny, nz },
				Offset = nx * corners[1] + ny * corners[2] + nz * corners[3],
				Slot = slot,
			})
		end
	end
	return list
end

local function checkShape(module: Mesh.Module, result: Mesh.Result, list: { Quad })
	local envelope = Mesh.Envelope(module)
	local pieces = 0
	for _ in result.Surfaces do
		pieces += 1
	end
	if result.Quads * 2 > triangleBudget then
		defect(
			module,
			`{result.Quads * 2} triangles exceeds the budget of {triangleBudget}. Remove relief or merge bands`
		)
	end
	if pieces > pieceBudget then
		defect(
			module,
			`{pieces} material slots exceeds {pieceBudget}; every slot is one more instance per placement`
		)
	end
	for axis = 1, 3 do
		if result.Low[axis] < -1e-6 or result.High[axis] > envelope[axis] + 1e-6 then
			defect(
				module,
				`axis {axis} spans {result.Low[axis]} to {result.High[axis]} but the socket allows 0 to {envelope[axis]}`
			)
		end
	end
	local flow = { 0, 0, 0 }
	for _, quad in list do
		local size = Mesh.Area(quad.Corners)
		for axis = 1, 3 do
			flow[axis] += quad.Normal[axis] * size
		end
		for corner = 0, 3 do
			local after = (corner + 1) % 4
			local length = 0
			for axis = 1, 3 do
				length += (quad.Corners[after * 3 + axis] - quad.Corners[corner * 3 + axis]) ^ 2
			end
			if math.sqrt(length) < shortestEdge then
				defect(
					module,
					`an edge near ({quad.Corners[1]}, {quad.Corners[2]}, {quad.Corners[3]}) is shorter than {shortestEdge}`
				)
				break
			end
		end
	end
	local open = if module.Socket == "Corner"
			or module.Socket == "Roof"
			or module.Socket == "Street"
		then 2
		else 3
	for axis = 1, 3 do
		if axis ~= open and math.abs(flow[axis]) > 1e-6 then
			defect(module, `the surface is not closed along axis {axis} (imbalance {flow[axis]})`)
		end
	end
end

local function checkOverlap(module: Mesh.Module, list: { Quad })
	for first = 1, #list do
		local a = list[first]
		local drop = 1
		for axis = 2, 3 do
			if math.abs(a.Normal[axis]) > math.abs(a.Normal[drop]) then
				drop = axis
			end
		end
		local flat = flatten(a.Corners, drop)
		for second = first + 1, #list do
			local b = list[second]
			local aligned = a.Normal[1] * b.Normal[1] + a.Normal[2] * b.Normal[2] + a.Normal[3] * b.Normal[3]
			if aligned < 0.9999 or math.abs(a.Offset - b.Offset) >= nearestParallel then
				continue
			end
			local shared = clip(flatten(b.Corners, drop), flat)
			if #shared >= 6 and math.abs(signedArea(shared)) > 1e-5 then
				defect(
					module,
					`two {a.Slot}/{b.Slot} faces overlap {math.abs(a.Offset - b.Offset)} apart near ({shared[1]}, {shared[2]}) and will flicker. Separate them by {nearestParallel} or merge them`
				)
				return
			end
		end
	end
end

local function checkCover(module: Mesh.Module, list: { Quad })
	if module.Socket ~= "Wall" and module.Socket ~= "Ground" and module.Socket ~= "Wound" then
		return
	end
	local facing = {}
	for _, quad in list do
		if quad.Normal[3] > 0.05 then
			table.insert(facing, { Flat = flatten(quad.Corners, 3), Quad = quad })
		elseif quad.Normal[3] > 1e-6 then
			continue
		end
	end
	for _, entry in facing do
		local c = entry.Quad.Corners
		if math.min(c[3], c[6], c[9], c[12]) < clearance - 1e-9 and entry.Quad.Normal[3] > 0.99 then
			defect(module, `a face sits {c[3]} from the wall, closer than the {clearance} clearance`)
			return
		end
	end
	local steps = 24
	for row = 0, steps - 1 do
		for column = 0, steps - 1 do
			local x = (column + 0.37) / steps * module.Size[1]
			local y = (row + 0.61) / steps * module.Size[2]
			local covered = false
			for _, entry in facing do
				if contains(entry.Flat, x, y) then
					covered = true
					break
				end
			end
			if not covered then
				defect(
					module,
					`the wall shows through at ({x}, {y}); every part of the socket must be covered`
				)
				return
			end
		end
	end
end

local function reach(
	list: { number },
	px: number,
	py: number,
	pz: number,
	dx: number,
	dy: number,
	dz: number
): number
	local best = math.huge
	for at = 1, #list, 12 do
		for _, corners in { { 0, 1, 2 }, { 0, 2, 3 } } do
			local a, b, c = at + corners[1] * 3, at + corners[2] * 3, at + corners[3] * 3
			local e1x, e1y, e1z = list[b] - list[a], list[b + 1] - list[a + 1], list[b + 2] - list[a + 2]
			local e2x, e2y, e2z = list[c] - list[a], list[c + 1] - list[a + 1], list[c + 2] - list[a + 2]
			local hx, hy, hz = dy * e2z - dz * e2y, dz * e2x - dx * e2z, dx * e2y - dy * e2x
			local det = e1x * hx + e1y * hy + e1z * hz
			if math.abs(det) < 1e-12 then
				continue
			end
			local sx, sy, sz = px - list[a], py - list[a + 1], pz - list[a + 2]
			local u = (sx * hx + sy * hy + sz * hz) / det
			local qx, qy, qz = sy * e1z - sz * e1y, sz * e1x - sx * e1z, sx * e1y - sy * e1x
			local v = (dx * qx + dy * qy + dz * qz) / det
			local t = (e2x * qx + e2y * qy + e2z * qz) / det
			if u >= -1e-6 and v >= -1e-6 and u + v <= 1 + 1e-6 and t > -1e-6 then
				best = math.min(best, t)
			end
		end
	end
	return best
end

local function checkProxy(module: Mesh.Module, result: Mesh.Result)
	local list: { number } = {}
	for _, surface in result.Surfaces do
		table.move(surface.Quads, 1, #surface.Quads, #list + 1, list)
	end
	for index, box in module.Proxy or {} do
		local inset = math.min(0.02, (box[4] - box[1]) / 4, (box[5] - box[2]) / 4, (box[6] - box[3]) / 4)
		local low = { box[1] + inset, if box[2] > 0 then box[2] + inset else 0, box[3] + inset }
		local high = { box[4] - inset, box[5] - inset, box[6] - inset }
		for axis = 1, 3 do
			local u, v = axis % 3 + 1, (axis + 1) % 3 + 1
			for _, sign in { -1, 1 } do
				if axis == 2 and sign < 0 and low[2] <= 1e-3 then
					continue
				end
				for i = 0, 3 do
					for j = 0, 3 do
						local point, direction = { 0, 0, 0 }, { 0, 0, 0 }
						point[axis] = if sign < 0 then low[axis] else high[axis]
						point[u] = low[u] + (high[u] - low[u]) * (0.04 + 0.92 * i / 3)
						point[v] = low[v] + (high[v] - low[v]) * (0.04 + 0.92 * j / 3)
						direction[axis] = sign
						local t = reach(
							list,
							point[1],
							point[2],
							point[3],
							direction[1],
							direction[2],
							direction[3]
						)
						if t > 2 or t < 0.003 then
							table.insert(
								problems,
								`[defect] Kit/Modules/{module.Name}.luau: far box {index} shows outside the model or sits on its surface`
							)
							return
						end
					end
				end
			end
		end
	end
	for index, face in module.Shell or {} do
		local ux, uy, uz = face[7] - face[4], face[8] - face[5], face[9] - face[6]
		local vx, vy, vz = face[13] - face[4], face[14] - face[5], face[15] - face[6]
		local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
		local length = math.sqrt(nx * nx + ny * ny + nz * nz)
		for i = 0, 3 do
			for j = 0, 3 do
				local u, v = 0.04 + 0.92 * i / 3, 0.04 + 0.92 * j / 3
				local point = { 0, 0, 0 }
				for axis = 1, 3 do
					local low = face[3 + axis] + (face[6 + axis] - face[3 + axis]) * u
					local high = face[12 + axis] + (face[9 + axis] - face[12 + axis]) * u
					point[axis] = low + (high - low) * v
				end
				local t = if length > 1e-9
					then reach(list, point[1], point[2], point[3], nx / length, ny / length, nz / length)
					else 0
				if t > 2 or t < 0.003 then
					table.insert(
						problems,
						`[defect] Kit/Modules/{module.Name}.luau: far face {index} shows outside the model or sits on its surface`
					)
					return
				end
			end
		end
	end
end

local sockets: { [string]: Mesh.Module } = {}
local pieceCount: { [string]: number } = {}
for _, module in Catalog do
	assert(not sockets[module.Name], `Two kit modules are named {module.Name}`)
	sockets[module.Name] = module
	local ok, result = pcall(Mesh.Build, module)
	if not ok then
		table.insert(
			problems,
			`[defect] Kit/Modules/{module.Name}.luau: {tostring(result):gsub("^%[defect%] ", "")}`
		)
		continue
	end
	local list = quads(result)
	checkShape(module, result, list)
	checkOverlap(module, list)
	checkCover(module, list)
	checkProxy(module, result)
	local pieces = 0
	for _ in result.Surfaces do
		pieces += 1
	end
	pieceCount[module.Name] = pieces
end

local allowed = { { Wall = true, Ground = true }, { Overlay = true }, { Corner = true }, { Roof = true } }
local shapes = { { 24, 12, 26 }, { 30.4, 60, 49.2 }, { 48.9, 504, 26.1 }, { 36, 96, 36 }, { 27.1, 18, 44.9 } }
local worst = 0
for trial = 1, 240 do
	local shape = shapes[trial % #shapes + 1]
	local w, h, d = shape[1], shape[2], shape[3]
	local shoulder = math.clamp(math.round(h / 6 * (if trial % 2 == 0 then 0.78 else 0.94)), 1, h / 6) * 6
	local plan = Recipes.Plan(trial * 7 - 300, trial * 13 - 800, 11 + trial % 5)
	local volumes = Dress.Volumes(w, h, d, shoulder, 0.84)
	local seen: { [number]: boolean } = {}
	local tiles, instances = 0, 0
	local site: Dress.Site = {
		Plan = plan,
		Volumes = volumes,
		EyeX = 0,
		EyeY = h / 2,
		EyeZ = d / 2 + 2000,
		Radius = 1e5,
		Alive = function()
			return true
		end,
		Visit = function(key, name, x, y, z, _turn, stretch)
			local module = sockets[name]
			assert(module, `Recipe asked for an unknown module {name}`)
			local kind = (key // (128 * 32 * 4) - 1) // 2
			assert(allowed[kind + 1][module.Socket], `{name} was placed in a socket of kind {kind}`)
			assert(not seen[key], `Two placements share key {key}`)
			seen[key] = true
			assert(stretch > 0.8 and stretch < 1.25, `{name} stretched by {stretch}`)
			assert(
				math.abs(x) <= w / 2 + 1 and math.abs(z) <= d / 2 + 1 and y >= 0 and y <= h,
				`{name} placed off its tower`
			)
			tiles += if kind == 0 then 1 else 0
			instances += pieceCount[name]
		end,
	}
	Dress.Visit(site)
	local expected = 0
	for _, volume in volumes do
		expected += math.max(1, math.round(volume.W / 6)) * math.round((volume.High - volume.Low) / 6)
	end
	assert(tiles == expected, `A facade of {expected} tiles was dressed with {tiles}`)
	instances = 0
	site.EyeY, site.EyeZ, site.Radius = math.min(h, 9), d / 2 + 8, 24
	table.clear(seen)
	Dress.Visit(site)
	worst = math.max(worst, instances)
end
if worst > lowestBudget then
	table.insert(
		problems,
		`[defect] Kit/Recipes.luau: {worst} instances at the smallest view exceeds the {lowestBudget} budget`
	)
end

if #problems > 0 then
	error("\n" .. table.concat(problems, "\n"), 0)
end
