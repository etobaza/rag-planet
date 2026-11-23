--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Atlas = require(script.Parent.Atlas)
local Shell = require(script.Parent.Shell)
local Wrecks = require(script.Parent.Wrecks)
local Recipes = require(script.Parent.Kit.Recipes)
local Sheath = require(script.Parent.Kit.Sheath)
local Swatch = require(script.Parent.Kit.Swatch)

export type Sheet = { Points: { Vector3 }, Coords: { Vector2 }, Sides: { number }, Tints: { Color3 } }
export type Batch = Sheet & { Mesh: EditableMesh }
local CityMesh = {}
local directions =
	{ -Vector3.xAxis, Vector3.zAxis, Vector3.xAxis, -Vector3.zAxis, Vector3.yAxis, -Vector3.yAxis }
local outward = { 2, 3, 4, 1 }
local slice = 1024
local quota = 9000
local white = Color3.new(1, 1, 1)
local gravel = Color3.fromRGB(104, 106, 104)
local shadow = Color3.fromRGB(52, 50, 50)
local soot = Color3.fromRGB(20, 20, 22)
local wounds: { [number]: boolean } = {}
for name, column in Swatch.RuinColumns do
	wounds[column] = string.sub(name, 1, 5) == "Wound"
end
local plain = Vector2.new((Swatch.Blank * Swatch.Width + 12) / Swatch.Sheet, 0.5)
local slowCall = 0.05
local reportEvery = 25
local bakes, slowest = 0, 0

local function clocked(call: string, started: number, items: number)
	local elapsed = os.clock() - started
	slowest = math.max(slowest, elapsed)
	if elapsed >= slowCall then
		warn(
			string.format(
				"[CityMesh] %s took %.0f ms for %d items after %d bakes, %.0f MB in use",
				call,
				elapsed * 1000,
				items,
				bakes,
				Stats:GetTotalMemoryUsageMb()
			)
		)
	end
end

local function quad(
	target: Sheet,
	tint: Color3,
	side: number,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	ua: Vector2,
	ub: Vector2,
	uc: Vector2,
	ud: Vector2
)
	local points, coords = target.Points, target.Coords
	local at = #points
	points[at + 1], points[at + 2], points[at + 3], points[at + 4] = a, b, c, d
	coords[at + 1], coords[at + 2], coords[at + 3], coords[at + 4] = ua, ub, uc, ud
	table.insert(target.Sides, side)
	table.insert(target.Tints, tint)
end

local function box(
	batch: Batch,
	pos: Vector3,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	low: number,
	high: number,
	tint: Color3,
	roof: Color3,
	spot: Vector2,
	bare: boolean
)
	local span = Layout.Span
	local xs, zs = { x0, x1, x1, x0, x0 }, { z1, z1, z0, z0, z1 }
	local rows = (high - low) / span
	for side = 1, 4 do
		local ax, az, bx, bz = xs[side], zs[side], xs[side + 1], zs[side + 1]
		local across = (math.abs(bx - ax) + math.abs(bz - az)) / span
		if bare then
			quad(
				batch,
				tint,
				outward[side],
				pos + Vector3.new(ax, low, az),
				pos + Vector3.new(bx, low, bz),
				pos + Vector3.new(bx, high, bz),
				pos + Vector3.new(ax, high, az),
				spot,
				spot,
				spot,
				spot
			)
			continue
		end
		quad(
			batch,
			tint,
			outward[side],
			pos + Vector3.new(ax, low, az),
			pos + Vector3.new(bx, low, bz),
			pos + Vector3.new(bx, high, bz),
			pos + Vector3.new(ax, high, az),
			Vector2.new(0, rows),
			Vector2.new(across, rows),
			Vector2.new(across, 0),
			Vector2.zero
		)
	end
	quad(
		batch,
		roof,
		5,
		pos + Vector3.new(x0, high, z0),
		pos + Vector3.new(x0, high, z1),
		pos + Vector3.new(x1, high, z1),
		pos + Vector3.new(x1, high, z0),
		spot,
		spot,
		spot,
		spot
	)
	if low > 0 then
		quad(
			batch,
			shadow,
			6,
			pos + Vector3.new(x1, low, z0),
			pos + Vector3.new(x1, low, z1),
			pos + Vector3.new(x0, low, z1),
			pos + Vector3.new(x0, low, z0),
			spot,
			spot,
			spot,
			spot
		)
	end
end

function CityMesh.Wall(plan: Recipes.Plan): Color3
	local wall = plan.Palette.Wall
	return Color3.fromRGB(wall[1], wall[2], wall[3])
end

function CityMesh.Roof(plan: Recipes.Plan): Color3
	return CityMesh.Wall(plan):Lerp(gravel, 0.7)
end

local function distant(plan: Recipes.Plan, atlas: Atlas.Atlas): Color3
	local tone = atlas.Tones[plan.Tone][Swatch.Columns[Recipes.Body(plan)] + 1]
	local level = atlas.FarLevel
	return Color3.new(math.min(1, tone.R / level), math.min(1, tone.G / level), math.min(1, tone.B / level))
end

function CityMesh.Far(
	batch: Batch,
	pos: Vector3,
	w: number,
	h: number,
	d: number,
	noise: number,
	plan: Recipes.Plan,
	atlas: Atlas.Atlas
)
	local shoulder = Layout.Shoulder(h, noise)
	local tint, roof = distant(plan, atlas), CityMesh.Roof(plan)
	box(batch, pos, -w / 2, w / 2, -d / 2, d / 2, 0, shoulder, tint, roof, atlas.FarPlain, false)
	if shoulder < h then
		local x, z = w * Layout.Crown / 2, d * Layout.Crown / 2
		box(batch, pos, -x, x, -z, z, shoulder, h, tint, roof, atlas.FarPlain, false)
	end
end

function CityMesh.Ruin(
	batch: Batch,
	pos: Vector3,
	noise: number,
	plan: Recipes.Plan,
	atlas: Atlas.Atlas,
	wreck: Wrecks.Wreck
)
	local tint, roof = distant(plan, atlas), CityMesh.Roof(plan)
	local grid = wreck.Grid
	local boxes: { number } = {}
	for index = 0, Shell.Boxes(grid, wreck.Mask, Layout.Shoulder(grid.H, noise), boxes) - 1 do
		local at = index * 6
		box(
			batch,
			pos,
			boxes[at + 1],
			boxes[at + 2],
			boxes[at + 5],
			boxes[at + 6],
			boxes[at + 3],
			boxes[at + 4],
			tint,
			roof,
			atlas.FarPlain,
			false
		)
	end
	local rise = Sheath.Peak(grid.Count - wreck.Alive) * 0.7
	if rise > 0 then
		local dust = gravel:Lerp(CityMesh.Wall(plan), 0.3)
		local x, z = grid.W / 2 + 4, grid.D / 2 + 4
		box(batch, pos, -x, x, -z, z, 0, rise, dust:Lerp(shadow, 0.3), dust, atlas.FarPlain, true)
	end
end

function CityMesh.Sheath(tower: Sheath.Tower, loose: boolean): (Sheet, Sheet)
	local sheet: Sheet = { Points = {}, Coords = {}, Sides = {}, Tints = {} }
	local ruin: Sheet = { Points = {}, Coords = {}, Sides = {}, Tints = {} }
	local roof = CityMesh.Roof(tower.Plan)
	local dust = white:Lerp(CityMesh.Wall(tower.Plan), 0.4)
	local tones = { dust, dust:Lerp(soot, 0.15), dust:Lerp(soot, 0.3), dust:Lerp(soot, 0.5) }
	local width, full = Swatch.Width, Swatch.Sheet
	local emit: Sheath.Emit = function(
		column,
		tone,
		normal,
		rows,
		ax,
		ay,
		az,
		bx,
		by,
		bz,
		cx,
		cy,
		cz,
		dx,
		dy,
		dz
	)
		local a, b = Vector3.new(ax, ay, az), Vector3.new(bx, by, bz)
		local c, d = Vector3.new(cx, cy, cz), Vector3.new(dx, dy, dz)
		local target, tint = sheet, white
		if column >= Swatch.Ruin then
			if not loose then
				target, tint, column = ruin, tones[tone + 1], column - Swatch.Ruin
			elseif wounds[column] then
				column = Swatch.Columns.Wound
			else
				column, tone = Swatch.Blank, if normal == 5 then Sheath.Roof else Sheath.Under
			end
		end
		if column == Swatch.Blank then
			local flat = if tone == Sheath.Roof then roof else shadow
			quad(target, flat, normal, a, b, c, d, plain, plain, plain, plain)
			return
		end
		local u0, u1 = (column * width + 0.5) / full, ((column + 1) * width - 0.5) / full
		quad(
			target,
			tint,
			normal,
			a,
			b,
			c,
			d,
			Vector2.new(u0, rows),
			Vector2.new(u1, rows),
			Vector2.new(u1, 0),
			Vector2.new(u0, 0)
		)
	end
	Sheath.Build(tower, emit)
	if not loose then
		Sheath.Rubble(tower, emit)
	end
	return sheet, ruin
end

function CityMesh.Append(batch: Batch, pos: Vector3, sheet: Sheet): boolean
	if #batch.Sides + #sheet.Sides > quota then
		return false
	end
	local points = batch.Points
	local first = #points
	for index, point in sheet.Points do
		points[first + index] = point + pos
	end
	table.move(sheet.Coords, 1, #sheet.Coords, first + 1, batch.Coords)
	table.move(sheet.Sides, 1, #sheet.Sides, #batch.Sides + 1, batch.Sides)
	table.move(sheet.Tints, 1, #sheet.Tints, #batch.Tints + 1, batch.Tints)
	return true
end

function CityMesh.New(): Batch?
	local ok, mesh = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not mesh then
		return nil
	end
	return { Mesh = mesh, Points = {}, Coords = {}, Sides = {}, Tints = {} }
end

local function pause(deadline: number): number
	if os.clock() < deadline then
		return deadline
	end
	task.wait()
	return os.clock() + Planet.SkylineBudget
end

local function fill(batch: Batch, center: Vector3, importScale: number)
	local mesh, points, coords = batch.Mesh, batch.Points, batch.Coords
	local deadline = os.clock() + Planet.SkylineBudget
	local vertices: { number } = table.create(#points)
	local wraps: { number } = table.create(#points)
	for first = 1, #points, slice do
		local last = math.min(#points, first + slice - 1)
		local moved = table.create(last - first + 1)
		for index = first, last do
			moved[index - first + 1] = (points[index] - center) * importScale
		end
		local started = os.clock()
		local ids = mesh:BatchAdd(Enum.MeshAttribute.Vertex, moved)
		clocked("Vertex add", started, #moved)
		table.move(ids, 1, #ids, first, vertices)
		started = os.clock()
		local maps = mesh:BatchAdd(Enum.MeshAttribute.UV, table.move(coords, first, last, 1, {}))
		clocked("UV add", started, #maps)
		table.move(maps, 1, #maps, first, wraps)
		deadline = pause(deadline)
	end
	local normals = mesh:BatchAdd(Enum.MeshAttribute.Normal, directions)
	local palette, alphas = {}, {}
	local slots: { [Color3]: number } = {}
	for _, tint in batch.Tints do
		if not slots[tint] then
			table.insert(palette, tint)
			table.insert(alphas, 1)
			slots[tint] = #palette
		end
	end
	local colors = (mesh :: any):BatchAdd(Enum.MeshAttribute.Color, palette, alphas)
	local facings, shadings = {}, {}
	for side, normal in normals do
		facings[side] = { normal, normal, normal, normal }
	end
	for slot, color in colors do
		shadings[slot] = { color, color, color, color }
	end
	local count = #batch.Sides
	for first = 1, count, slice / 4 do
		local corners, facing, shading, mapping = {}, {}, {}, {}
		for index = first, math.min(count, first + slice / 4 - 1) do
			local at = (index - 1) * 4
			table.insert(corners, { vertices[at + 1], vertices[at + 2], vertices[at + 3], vertices[at + 4] })
			table.insert(mapping, { wraps[at + 1], wraps[at + 2], wraps[at + 3], wraps[at + 4] })
			table.insert(facing, facings[batch.Sides[index]])
			table.insert(shading, shadings[slots[batch.Tints[index]]])
		end
		local started = os.clock()
		local ids = mesh:BatchAdd(Enum.MeshAttribute.Face, corners)
		mesh:BatchSetFaceAttributes(ids, facing)
		mesh:BatchSetFaceAttributes(ids, shading)
		mesh:BatchSetFaceAttributes(ids, mapping)
		clocked("Face add", started, #corners)
		deadline = pause(deadline)
	end
end

function CityMesh.Bake(
	batch: Batch,
	parent: Instance,
	origin: Vector3,
	district: { Active: boolean },
	renderScale: number,
	level: number,
	texture: Content?,
	shadows: boolean
): MeshPart?
	local points = batch.Points
	if #points == 0 then
		return nil
	end
	local low, high = points[1], points[1]
	for _, point in points do
		low, high = low:Min(point), high:Max(point)
	end
	local center, extent = (low + high) / 2, high - low
	fill(batch, center, math.min(1, 1800 / math.max(extent.X, extent.Y, extent.Z)))
	if not district.Active then
		return nil
	end
	local cooked, part = pcall(function()
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(batch.Mesh))
		assert(status == Enum.CreateContentResult.Success, "Skyline bake unavailable")
		return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not cooked then
		return nil
	end
	if not district.Active then
		part:Destroy()
		return nil
	end
	part.Name = "CityMesh"
	part.Anchored, part.CanTouch, part.CanQuery, part.CanCollide, part.CastShadow =
		true, false, false, false, shadows
	part.Color = white
	part.Material = Enum.Material.SmoothPlastic
	if texture then
		part.TextureContent = texture
	end
	part.Size = extent * renderScale
	part.CFrame = CFrame.new((origin + center) * renderScale + Vector3.yAxis * level)
	part.Parent = parent
	bakes += 1
	if bakes % reportEvery == 0 then
		print(
			string.format(
				"[CityMesh] %d bakes, slowest call %.1f ms, %.0f MB in use, %.0f MB Luau",
				bakes,
				slowest * 1000,
				Stats:GetTotalMemoryUsageMb(),
				gcinfo() / 1024
			)
		)
		slowest = 0
	end
	return part
end

return CityMesh
