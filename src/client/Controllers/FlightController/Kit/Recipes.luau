--!strict

local Recipes = {}

export type Palette = {
	Wall: { number },
	Trim: { number },
	Glass: { number },
	Metal: { number },
	Dark: { number },
	Masonry: string,
}
export type Plan = {
	Style: number,
	Front: number,
	Phase: number,
	Tone: number,
	Palette: Palette,
	Escape: boolean,
	Seed: number,
	Blind: number,
	Shops: number,
	District: number,
}

local sash, pier, wide, balcony = 0, 1, 2, 3
local dark = { 24, 24, 28 }
local palettes: { Palette } = {
	{
		Wall = { 134, 62, 48 },
		Trim = { 206, 196, 176 },
		Glass = { 38, 52, 66 },
		Metal = { 34, 44, 40 },
		Dark = dark,
		Masonry = "Brick",
	},
	{
		Wall = { 110, 70, 52 },
		Trim = { 188, 170, 140 },
		Glass = { 44, 58, 62 },
		Metal = { 40, 36, 34 },
		Dark = dark,
		Masonry = "Brick",
	},
	{
		Wall = { 176, 142, 100 },
		Trim = { 222, 214, 198 },
		Glass = { 40, 60, 76 },
		Metal = { 58, 48, 36 },
		Dark = dark,
		Masonry = "Brick",
	},
	{
		Wall = { 120, 122, 124 },
		Trim = { 204, 204, 198 },
		Glass = { 36, 50, 64 },
		Metal = { 26, 28, 30 },
		Dark = dark,
		Masonry = "Brick",
	},
	{
		Wall = { 198, 190, 170 },
		Trim = { 168, 158, 140 },
		Glass = { 42, 62, 80 },
		Metal = { 62, 52, 38 },
		Dark = dark,
		Masonry = "Limestone",
	},
	{
		Wall = { 96, 44, 40 },
		Trim = { 214, 206, 190 },
		Glass = { 34, 46, 58 },
		Metal = { 30, 32, 34 },
		Dark = dark,
		Masonry = "Brick",
	},
	{
		Wall = { 86, 96, 108 },
		Trim = { 150, 158, 164 },
		Glass = { 52, 88, 116 },
		Metal = { 40, 44, 48 },
		Dark = dark,
		Masonry = "Limestone",
	},
	{
		Wall = { 212, 208, 198 },
		Trim = { 178, 174, 166 },
		Glass = { 38, 54, 68 },
		Metal = { 70, 72, 76 },
		Dark = dark,
		Masonry = "Brick",
	},
}
local zoning: { { { number } } } = {
	{ { pier, wide, wide, pier }, { 7, 4, 5, 7, 8 } },
	{ { pier, wide, pier, sash }, { 5, 4, 7, 3, 8 } },
	{ { sash, balcony, sash, balcony }, { 1, 2, 3, 5, 8 } },
	{ { sash, sash, balcony, sash }, { 2, 6, 1, 6 } },
	{ { balcony, sash }, { 2 } },
	{ { wide, pier, wide, sash }, { 3, 4, 6, 8 } },
	{ { wide, pier, wide, wide }, { 6, 2, 4 } },
	{ { sash, sash, wide, balcony }, { 1, 3, 8, 2, 5 } },
}

Recipes.Palettes = palettes
Recipes.Dust = {
	Wall = { 214, 206, 196 },
	Trim = { 236, 232, 224 },
	Glass = { 84, 104, 120 },
	Metal = { 78, 80, 86 },
	Dark = dark,
	Masonry = "Dust",
} :: Palette

local function hash(a: number, b: number, c: number): number
	local bits =
		bit32.bxor(bit32.band(a * 73856093, 0xffffffff), bit32.band(b * 19349663, 0xffffffff), c * 83492791)
	bits = bit32.bxor(bits, bit32.rshift(bits, 16))
	bits = bit32.band(bit32.band(bits, 65535) * 40503 + bit32.lshift(bits, 9), 0xffffffff)
	return bit32.bxor(bits, bit32.rshift(bits, 13)) / 4294967296
end

function Recipes.Plan(
	x: number,
	z: number,
	seed: number,
	front: number?,
	blind: number?,
	shops: number?,
	district: number?
): Plan
	local style = math.floor(hash(x, z, seed + 101) * 4)
	local tone = math.floor(hash(x, z, seed + 401) * #palettes) + 1
	local zone = if district then zoning[district] else nil
	if zone then
		style = zone[1][math.floor(hash(x, z, seed + 101) * #zone[1]) + 1]
		tone = zone[2][math.floor(hash(x, z, seed + 401) * #zone[2]) + 1]
	end
	return {
		Style = style,
		Front = front or math.floor(hash(z, x, seed + 211) * 4),
		Phase = math.floor(hash(x, z, seed + 307) * 3),
		Tone = tone,
		Palette = palettes[tone],
		Escape = (style == sash or style == balcony) and hash(z, x, seed + 503) < 0.6,
		Seed = math.floor(hash(x, z, seed + 601) * 65536),
		Blind = blind or 0,
		Shops = shops or 15,
		District = district or 0,
	}
end

local function shop(plan: Plan, side: number, u: number): string
	local roll = hash(u, side, plan.Seed + 23)
	local district = plan.District
	if district == 4 then
		return if roll < 0.55 then "ShutterFront" elseif roll < 0.8 then "BodegaFront" else "Storefront"
	elseif district == 6 or district == 7 then
		return if roll < 0.5 then "ShutterFront" else "Storefront"
	elseif district == 3 or district == 5 or district == 8 then
		if plan.Seed % 10 < 7 then
			return "StoopBay"
		end
		return if roll < 0.4 then "BodegaFront" elseif roll < 0.55 then "ShutterFront" else "Storefront"
	end
	return if roll < 0.12 then "BodegaFront" else "Storefront"
end

local function ground(plan: Plan, side: number, u: number, across: number): string
	local facing = (side - plan.Front) % 4
	if facing ~= 0 and not bit32.btest(plan.Shops, bit32.lshift(1, side)) then
		if u == 0 then
			return "ServiceBay"
		end
		return if plan.Style == 1 then "PierBay" elseif plan.Style == 2 then "WideBay" else "SashBay"
	end
	if facing == 0 then
		return if u == across // 2 then "Entrance" else shop(plan, side, u)
	end
	if facing == 2 then
		return if u == 0 then "ServiceBay" else "BlankBay"
	end
	return if u == across - 1 then "ServiceBay" else shop(plan, side, u)
end

Recipes.Noise = hash

function Recipes.Wound(plan: Plan, i: number, k: number): string
	local roll = hash(i, k, plan.Seed + 17)
	if roll < 0.22 then
		return "WoundCore"
	end
	if roll < 0.4 then
		return "Wound"
	end
	return if plan.Style == pier or plan.Style == wide then "WoundOffice" else "WoundFlat"
end

function Recipes.Body(plan: Plan): string
	return if plan.Style == pier then "PierBay" elseif plan.Style == wide then "WideBay" else "SashBay"
end

function Recipes.Tile(
	plan: Plan,
	volume: number,
	side: number,
	u: number,
	v: number,
	across: number,
	layers: number
): string
	if volume == 1 and bit32.btest(plan.Blind, bit32.lshift(1, side)) then
		return "BlankBay"
	end
	if volume == 1 and v == 0 then
		return ground(plan, side, u, across)
	end
	if v == layers - 1 then
		return "CorniceBay"
	end
	local back = (side - plan.Front) % 4 == 2
	if plan.Style == pier then
		return "PierBay"
	end
	if plan.Style == wide then
		return if back and u % 2 == 1 then "BlankBay" else "WideBay"
	end
	if plan.Style == balcony and not back and (u + plan.Phase) % 3 == 1 then
		return "BalconyBay"
	end
	return if back and u % 2 == 0 then "BlankBay" else "SashBay"
end

function Recipes.Overlay(
	plan: Plan,
	volume: number,
	side: number,
	u: number,
	v: number,
	across: number,
	layers: number
): string?
	if not plan.Escape or volume ~= 1 or layers > 14 or v == 0 or v >= layers - 1 then
		return nil
	end
	if bit32.btest(plan.Blind, bit32.lshift(1, side)) then
		return nil
	end
	if (side - plan.Front) % 4 ~= 1 or across < 2 then
		return nil
	end
	local column = if (plan.Phase % 3) == 1 then 1 else 0
	return if u == column then "FireEscape" else nil
end

function Recipes.Corner(_plan: Plan, v: number, layers: number): string
	return if v == layers - 1 then "QuoinCap" else "Quoin"
end

function Recipes.Roof(plan: Plan, column: number, row: number, columns: number, rows: number): string?
	local cells = columns * rows
	local index = column + row * columns
	local tank = plan.Seed % cells
	local stairs = (plan.Seed // 7 + 1 + tank) % cells
	if index == tank then
		return "WaterTank"
	end
	if index == stairs then
		return "Bulkhead"
	end
	return if hash(column, row, plan.Seed) < 0.3 then "RoofUnit" else nil
end

return Recipes
