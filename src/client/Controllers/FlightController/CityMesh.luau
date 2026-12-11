--!strict

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local Planet = require(ReplicatedStorage.Config.Planet)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Atlas = require(script.Parent.Atlas)
local Pace = require(script.Parent.Pace)
local Shell = require(script.Parent.Shell)
local Wrecks = require(script.Parent.Wrecks)
local Recipes = require(script.Parent.Kit.Recipes)
local Ground = require(script.Parent.Kit.Ground)
local Sheath = require(script.Parent.Kit.Sheath)
local Street = require(script.Parent.Kit.Street)
local Swatch = require(script.Parent.Kit.Swatch)

export type Sheet = { Points: { Vector3 }, Coords: { Vector2 }, Sides: { number }, Tints: { Color3 } }
export type Batch = Sheet & { Mesh: EditableMesh }
export type Keep = (owner: number, piece: number) -> boolean
local CityMesh = {}
local directions =
	{ -Vector3.xAxis, Vector3.zAxis, Vector3.xAxis, -Vector3.zAxis, Vector3.yAxis, -Vector3.yAxis }
local headings = 16
for step = 0, headings - 1 do
	local angle = step * 2 * math.pi / headings
	table.insert(directions, Vector3.new(math.cos(angle), 0, math.sin(angle)))
end
local outward = { 2, 3, 4, 1 }
local slice = 512
local quota = 9000
local white = Color3.new(1, 1, 1)
local simple = {
	CollisionFidelity = Enum.CollisionFidelity.Box,
	FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
}
local gravel = Color3.fromRGB(104, 106, 104)
local shadow = Color3.fromRGB(52, 50, 50)
local soot = Color3.fromRGB(20, 20, 22)
local wounds: { [number]: boolean } = {}
for name, column in Swatch.RuinColumns do
	wounds[column] = string.sub(name, 1, 5) == "Wound"
end
local plain = Vector2.new((Swatch.Blank * Swatch.Width + 12) / Swatch.Sheet, 0.5)
local glow = Color3.fromRGB(255, 195, 126)
local paving: { { Color3 } } = {}
for layer, tones in Ground.Tones do
	paving[layer] = {}
	for tone, color in tones do
		paving[layer][tone] = Color3.fromRGB(color[1], color[2], color[3])
	end
end
CityMesh.Quota = quota
CityMesh.Patch = 3000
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
	batch: Sheet,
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
	if bare then
		local rise = Vector3.new(0, high - low, 0)
		local a, b = pos + Vector3.new(x0, low, z1), pos + Vector3.new(x1, low, z1)
		local c, d = pos + Vector3.new(x1, low, z0), pos + Vector3.new(x0, low, z0)
		local e, f, g, h = a + rise, b + rise, c + rise, d + rise
		quad(batch, tint, 2, a, b, f, e, spot, spot, spot, spot)
		quad(batch, tint, 3, b, c, g, f, spot, spot, spot, spot)
		quad(batch, tint, 4, c, d, h, g, spot, spot, spot, spot)
		quad(batch, tint, 1, d, a, e, h, spot, spot, spot, spot)
		quad(batch, roof, 5, h, e, f, g, spot, spot, spot, spot)
		if low > 0 then
			quad(batch, shadow, 6, c, b, a, d, spot, spot, spot, spot)
		end
		return
	end
	local span = Layout.Span
	local xs, zs = { x0, x1, x1, x0, x0 }, { z1, z1, z0, z0, z1 }
	local rows = (high - low) / span
	for side = 1, 4 do
		local ax, az, bx, bz = xs[side], zs[side], xs[side + 1], zs[side + 1]
		local across = (math.abs(bx - ax) + math.abs(bz - az)) / span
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

function CityMesh.Crest(
	sheet: Sheet,
	pos: Vector3,
	w: number,
	h: number,
	d: number,
	noise: number,
	plan: Recipes.Plan,
	spot: Vector2
)
	if noise <= 0.81 or h <= 105 then
		return
	end
	local wall = CityMesh.Wall(plan)
	local metal = wall:Lerp(gravel, 0.5)
	local rise = math.clamp(h * 0.09, 7, 18)
	local x, z = w * 0.13, d * 0.155
	box(sheet, pos, -x, x, -z, z, h, h + rise, metal, metal:Lerp(shadow, 0.3), spot, true)
	box(sheet, pos, -0.33, 0.33, -0.33, 0.33, h + rise, h + rise + 10, wall, wall, spot, true)
	box(sheet, pos, -0.38, 0.38, -0.38, 0.38, h + rise + 10, h + rise + 10.75, glow, glow, spot, true)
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
	CityMesh.Crest(batch, pos, w, h, d, noise, plan, atlas.FarPlain)
end

function CityMesh.Plain(): Vector2
	return plain
end

function CityMesh.Ground(sheets: { Sheet }, pos: Vector3, cell: Ground.Cell, far: boolean)
	local emit: Ground.Emit = function(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		quad(
			sheets[if far then 1 else layer],
			paving[layer][tone],
			normal,
			pos + Vector3.new(ax, ay, az),
			pos + Vector3.new(bx, by, bz),
			pos + Vector3.new(cx, cy, cz),
			pos + Vector3.new(dx, dy, dz),
			plain,
			plain,
			plain,
			plain
		)
	end
	local lawn = Site.Lawn(cell.X, cell.Z)
	if far then
		Ground.Far(cell, emit, Site.Pits(cell.X, cell.Z), lawn)
	else
		Ground.Near(cell, emit, lawn)
	end
end

function CityMesh.Works(sheets: { Sheet }, pos: Vector3, cell: Ground.Cell, far: boolean, keep: Keep)
	local merged = #sheets == 1
	Ground.Works(
		cell,
		function(layer, tone, normal, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz, piece, owner)
			if piece > 0 and not keep(owner, piece) then
				return
			end
			quad(
				sheets[if merged then 1 else layer],
				paving[layer][tone],
				normal,
				pos + Vector3.new(ax, ay, az),
				pos + Vector3.new(bx, by, bz),
				pos + Vector3.new(cx, cy, cz),
				pos + Vector3.new(dx, dy, dz),
				plain,
				plain,
				plain,
				plain
			)
		end,
		not far
	)
end

local shades: { [number]: Color3 } = {}

local function shade(red: number, green: number, blue: number): Color3
	local key = (math.floor(red) * 256 + math.floor(green)) * 256 + math.floor(blue)
	local found = shades[key]
	if not found then
		found = Color3.fromRGB(red, green, blue)
		shades[key] = found
	end
	return found
end

local function heading(from: Vector3, to: Vector3): number
	local step = math.round(math.atan2(to.X - from.X, from.Z - to.Z) * headings / (2 * math.pi))
	return 7 + step % headings
end

local function aspect(normal: Vector3): number
	if math.abs(normal.Y) > 0.7 * normal.Magnitude then
		return if normal.Y > 0 then 5 else 6
	end
	return 7 + math.round(math.atan2(normal.Z, normal.X) * headings / (2 * math.pi)) % headings
end

local function chance(seed: number, k: number): number
	local value = math.sin(seed * 12.9898 + k * 78.233) * 43758.5453
	return value - math.floor(value)
end

local function mound(
	sheet: Sheet,
	pos: Vector3,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	low: number,
	high: number,
	inset: number,
	top: Color3,
	side: Color3
)
	local a, b = pos + Vector3.new(x0, low, z1), pos + Vector3.new(x1, low, z1)
	local c, d = pos + Vector3.new(x1, low, z0), pos + Vector3.new(x0, low, z0)
	local e = pos + Vector3.new(x0 + inset, high, z1 - inset)
	local f = pos + Vector3.new(x1 - inset, high, z1 - inset)
	local g = pos + Vector3.new(x1 - inset, high, z0 + inset)
	local h = pos + Vector3.new(x0 + inset, high, z0 + inset)
	quad(sheet, side, 2, a, b, f, e, plain, plain, plain, plain)
	quad(sheet, side, 3, b, c, g, f, plain, plain, plain, plain)
	quad(sheet, side, 4, c, d, h, g, plain, plain, plain, plain)
	quad(sheet, side, 1, d, a, e, h, plain, plain, plain, plain)
	quad(sheet, top, 5, h, e, f, g, plain, plain, plain, plain)
end

local function chunk(sheet: Sheet, frame: CFrame, half: Vector3, top: Color3, side: Color3)
	local function corner(x: number, y: number, z: number): Vector3
		return frame * Vector3.new(x * half.X, y * half.Y, z * half.Z)
	end
	local faces = {
		{ frame.UpVector, corner(-1, 1, -1), corner(-1, 1, 1), corner(1, 1, 1), corner(1, 1, -1) },
		{ -frame.LookVector, corner(-1, -1, 1), corner(1, -1, 1), corner(1, 1, 1), corner(-1, 1, 1) },
		{ frame.RightVector, corner(1, -1, 1), corner(1, -1, -1), corner(1, 1, -1), corner(1, 1, 1) },
		{ frame.LookVector, corner(1, -1, -1), corner(-1, -1, -1), corner(-1, 1, -1), corner(1, 1, -1) },
		{ -frame.RightVector, corner(-1, -1, -1), corner(-1, -1, 1), corner(-1, 1, 1), corner(-1, 1, -1) },
	}
	for index, face in faces do
		local tint = if index == 1 then top else side
		quad(sheet, tint, aspect(face[1]), face[2], face[3], face[4], face[5], plain, plain, plain, plain)
	end
end

function CityMesh.Rubble(
	sheet: Sheet,
	pos: Vector3,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	high: number,
	layer: number,
	tone: number,
	seed: number
)
	local wall = paving[layer][tone]
	local dust = gravel:Lerp(wall, 0.45)
	local side = dust:Lerp(shadow, 0.3)
	local inset = math.min(high * 1.6, (x1 - x0) * 0.35, (z1 - z0) * 0.35)
	mound(sheet, pos, x0, z0, x1, z1, 0, high, inset, dust, side)
	local wide, deep = x1 - x0 - inset * 2, z1 - z0 - inset * 2
	local lump = math.min(0.9, high * 0.25)
	local lw, ld = wide * 0.5, deep * 0.5
	local lx = x0 + inset + (wide - lw) * chance(seed, 1)
	local lz = z0 + inset + (deep - ld) * chance(seed, 2)
	mound(
		sheet,
		pos,
		lx,
		lz,
		lx + lw,
		lz + ld,
		high,
		high + lump,
		math.min(lump * 1.4, lw * 0.3, ld * 0.3),
		dust:Lerp(white, 0.12),
		side
	)
	for k = 1, 6 do
		local cx = x0 + (x1 - x0) * (0.12 + 0.76 * chance(seed, k * 3))
		local cz = z0 + (z1 - z0) * (0.12 + 0.76 * chance(seed, k * 3 + 1))
		local edge = math.min(cx - x0, x1 - cx, cz - z0, z1 - cz)
		local y = high * math.clamp(edge / math.max(inset, 0.01), 0, 1)
		local half = Vector3.new(0.7 + 1.3 * chance(seed, k * 5), 0.16, 0.5 + 0.9 * chance(seed, k * 7))
		local frame = CFrame.new(pos + Vector3.new(cx, y + 0.12, cz))
			* CFrame.Angles(0, chance(seed, k * 11) * 6.283, 0)
			* CFrame.Angles((chance(seed, k * 13) - 0.5) * 0.8, 0, (chance(seed, k * 17) - 0.5) * 0.8)
		local top = if k == 1
			then soot:Lerp(wall, 0.25)
			elseif k % 2 == 0 then wall
			else wall:Lerp(gravel, 0.4)
		chunk(sheet, frame, half, top, top:Lerp(shadow, 0.35))
	end
end

function CityMesh.Props(
	sheet: Sheet,
	pos: Vector3,
	cell: Ground.Cell,
	gone: (x: number, z: number) -> boolean
)
	Street.Far(cell, function(red, green, blue, low, high, ax, az, bx, bz, cx, cz, dx, dz)
		local side, top = shade(red * 0.82, green * 0.82, blue * 0.82), shade(red, green, blue)
		local a, b = pos + Vector3.new(ax, low, az), pos + Vector3.new(bx, low, bz)
		local c, d = pos + Vector3.new(cx, low, cz), pos + Vector3.new(dx, low, dz)
		local rise = Vector3.new(0, high - low, 0)
		local e, f, g, h = a + rise, b + rise, c + rise, d + rise
		quad(sheet, side, heading(a, b), a, b, f, e, plain, plain, plain, plain)
		quad(sheet, side, heading(b, c), b, c, g, f, plain, plain, plain, plain)
		quad(sheet, side, heading(c, d), c, d, h, g, plain, plain, plain, plain)
		quad(sheet, side, heading(d, a), d, a, e, h, plain, plain, plain, plain)
		quad(sheet, top, 5, h, e, f, g, plain, plain, plain, plain)
		if low > 0 then
			quad(sheet, shadow, 6, c, b, a, d, plain, plain, plain, plain)
		end
	end, function(red, green, blue, ax, ay, az, bx, by, bz, cx, cy, cz, dx, dy, dz)
		local a, b = pos + Vector3.new(ax, ay, az), pos + Vector3.new(bx, by, bz)
		local c, d = pos + Vector3.new(cx, cy, cz), pos + Vector3.new(dx, dy, dz)
		local side = aspect((b - a):Cross(d - a))
		quad(sheet, shade(red, green, blue), side, a, b, c, d, plain, plain, plain, plain)
	end, gone)
end

function CityMesh.Blank(): Sheet
	return { Points = {}, Coords = {}, Sides = {}, Tints = {} }
end

function CityMesh.Slice(sheet: Sheet, first: number, last: number): Sheet
	return {
		Points = table.move(sheet.Points, first * 4 - 3, last * 4, 1, {}),
		Coords = table.move(sheet.Coords, first * 4 - 3, last * 4, 1, {}),
		Sides = table.move(sheet.Sides, first, last, 1, {}),
		Tints = table.move(sheet.Tints, first, last, 1, {}),
	}
end

local function apron(room: number): number
	return if room >= 1 then math.min(4, room) else -0.5
end

function CityMesh.Ruin(
	batch: Batch,
	pos: Vector3,
	noise: number,
	plan: Recipes.Plan,
	atlas: Atlas.Atlas,
	wreck: Wrecks.Wreck,
	room: { number }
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
		local x0, x1 = -grid.W / 2 - apron(room[4]), grid.W / 2 + apron(room[2])
		local z0, z1 = -grid.D / 2 - apron(room[3]), grid.D / 2 + apron(room[1])
		box(batch, pos, x0, x1, z0, z1, 0, rise, dust:Lerp(shadow, 0.3), dust, atlas.FarPlain, true)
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

local function fill(batch: Batch, center: Vector3, importScale: number)
	local mesh, points, coords = batch.Mesh, batch.Points, batch.Coords
	local vertices: { number } = table.create(#points)
	local wraps: { number } = table.create(#points)
	local picks: { number } = table.create(#points)
	local unique: { Vector2 } = {}
	local seen: { [number]: number } = {}
	for first = 1, #points, slice do
		local last = math.min(#points, first + slice - 1)
		local moved = table.create(last - first + 1)
		for index = first, last do
			moved[index - first + 1] = (points[index] - center) * importScale
			local coord = coords[index]
			local key = (math.round(coord.X * 8192) + 33554432) * 67108864
				+ math.round(coord.Y * 8192)
				+ 33554432
			local slot = seen[key]
			if not slot then
				table.insert(unique, coord)
				slot = #unique
				seen[key] = slot
			end
			picks[index] = slot
		end
		local started = os.clock()
		local ids = mesh:BatchAdd(Enum.MeshAttribute.Vertex, moved)
		clocked("Vertex add", started, #moved)
		table.move(ids, 1, #ids, first, vertices)
		Pace.Pause(Planet.SkylineBudget)
	end
	local maps: { number } = table.create(#unique)
	for first = 1, #unique, slice / 4 do
		local last = math.min(#unique, first + slice / 4 - 1)
		local started = os.clock()
		local ids = mesh:BatchAdd(Enum.MeshAttribute.UV, table.move(unique, first, last, 1, {}))
		clocked("UV add", started, #ids)
		table.move(ids, 1, #ids, first, maps)
		Pace.Pause(Planet.SkylineBudget)
	end
	for first = 1, #points, slice * 4 do
		for index = first, math.min(#points, first + slice * 4 - 1) do
			wraps[index] = maps[picks[index]]
		end
		Pace.Pause(Planet.SkylineBudget)
	end
	local normals = mesh:BatchAdd(Enum.MeshAttribute.Normal, directions)
	local palette, alphas = {}, {}
	local slots: { [Color3]: number } = {}
	for index, tint in batch.Tints do
		if not slots[tint] then
			table.insert(palette, tint)
			table.insert(alphas, 1)
			slots[tint] = #palette
		end
		if index % (slice * 4) == 0 then
			Pace.Pause(Planet.SkylineBudget)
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
		Pace.Pause(Planet.SkylineBudget)
	end
end

function CityMesh.Bake(
	batch: Batch,
	parent: Instance?,
	origin: Vector3,
	district: { Active: boolean },
	renderScale: number,
	level: number,
	texture: Content?,
	shadows: boolean,
	material: Enum.Material?,
	reflectance: number?
): MeshPart?
	local points = batch.Points
	if #points == 0 then
		return nil
	end
	local low, high = points[1], points[1]
	for first = 1, #points, slice * 4 do
		for index = first, math.min(#points, first + slice * 4 - 1) do
			low, high = low:Min(points[index]), high:Max(points[index])
		end
		Pace.Pause(Planet.SkylineBudget)
	end
	local center, extent = (low + high) / 2, high - low
	fill(batch, center, math.min(1, 1800 / math.max(extent.X, extent.Y, extent.Z)))
	if not district.Active then
		return nil
	end
	local cooked, part = pcall(function()
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(batch.Mesh))
		assert(status == Enum.CreateContentResult.Success, "Skyline bake unavailable")
		return AssetService:CreateMeshPartAsync(content, simple)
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
	part.Material = material or Enum.Material.SmoothPlastic
	part.Reflectance = reflectance or 0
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
