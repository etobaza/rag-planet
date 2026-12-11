--!strict

local Boats = require("../Config/Boats")
local Planet = require("../Config/Planet")
local Vehicles = require("../Config/Vehicles")
local Layout = require("./CityLayout")

export type Berth = { Along: number, Out: number, Kind: string, Paint: number }
export type Dock = {
	Side: number,
	Sign: number,
	Inner: number,
	Tip: number,
	Pier: { number },
	Landing: { number },
	Gangway: { number },
	Pontoon: { number },
	Berths: { Berth },
}

local Marina = {}
local spec = Boats.Marina
local hash = Layout.Hash
local harbor = spec.Harbor
local scale = Planet.SurfaceScale
local radius = Planet.CityRadius

local function home(site: Layout.Site): boolean
	return site.X == harbor[1] and site.Z == harbor[2]
end

function Marina.Pier(site: Layout.Site): (number?, number, number, number)
	if site.Kind ~= "Water" or site.Landmark > 0 or site.Shore > 0 then
		return nil, 0, 0, 0
	end
	local found: number? = nil
	for side = 0, 3 do
		if site.Half[side + 1] > 0 then
			if found or site.Open[side + 1] then
				return nil, 0, 0, 0
			end
			found = side
		end
	end
	local roll = hash(site.X, site.Z, site.Seed + 151)
	if home(site) then
		roll = math.min(roll, spec.Roll)
	end
	if not found or roll > spec.Roll then
		return nil, 0, 0, 0
	end
	return found, (hash(site.Z, site.X, site.Seed + 153) - 0.5) * 30, 14 + roll * 14, 40 + roll * 40
end

function Marina.Run(): number
	return -spec.Top / math.tan(math.rad(spec.Slope))
end

local function rank(x: number, z: number, seed: number, size: number): number
	if Layout.Kind(x, z, seed, radius) ~= "Water" then
		return 0
	end
	local site = Layout.Describe(x, z, seed, radius, size)
	local side, _, _, long = Marina.Pier(site)
	return if not side then 0 elseif home(site) then math.huge else long
end

function Marina.Of(site: Layout.Site): Dock?
	local side, centre, wide, long = Marina.Pier(site)
	if not side then
		return nil
	end
	local own = if home(site) then math.huge else long
	for dx = -spec.Space, spec.Space do
		for dz = -spec.Space, spec.Space do
			if (dx ~= 0 or dz ~= 0) and rank(site.X + dx, site.Z + dz, site.Seed, site.Size) > own then
				return nil
			end
		end
	end
	local inner = site.Size / 2 - site.Half[side + 1] - site.Walk[side + 1]
	local tip = inner - long
	local sign = if hash(site.Z, site.X, site.Seed + 159) < 0.5 then 1 else -1
	local edge = centre + sign * wide / 2
	local function across(from: number, to: number): (number, number)
		local a, b = edge + sign * from, edge + sign * to
		return math.min(a, b), math.max(a, b)
	end
	local top = inner - spec.Landing[2]
	local foot = top - Marina.Run()
	local l0, l1 = across(0, spec.Gap + spec.Walk)
	local g0, g1 = across(spec.Gap, spec.Gap + spec.Walk)
	local p0, p1 = across(spec.Gap, spec.Gap + spec.Width)
	local finish = foot + 2.5
	local start = math.min(tip + 1.5, finish - 2 * spec.Pitch)
	local count = math.min(spec.Most, math.floor((finish - start) / spec.Pitch))
	local berths: { Berth } = {}
	for index = 1, count do
		local roll = hash(site.X * 8 + index, site.Z, site.Seed + 161)
		local kind = spec.Kinds[math.floor(roll * #spec.Kinds) + 1]
		local half = Boats.Hulls[Vehicles.Rows[kind].Hull or "Runabout"].Beam / scale / 2
		table.insert(berths, {
			Along = edge + sign * (spec.Gap + spec.Width + spec.Clear + half),
			Out = start + spec.Pitch * (index - 0.5),
			Kind = kind,
			Paint = math.floor(hash(site.Z, site.X * 8 + index, site.Seed + 163) * 6) + 1,
		})
	end
	return {
		Side = side,
		Sign = sign,
		Inner = inner,
		Tip = tip,
		Pier = { centre - wide / 2, tip, centre + wide / 2, inner },
		Landing = { l0, inner - spec.Landing[2], l1, inner - spec.Landing[1] },
		Gangway = { g0, foot, g1, top },
		Pontoon = { p0, start, p1, finish },
		Berths = berths,
	}
end

function Marina.Place(site: Layout.Site, side: number, along: number, out: number, y: number): Vector3
	local x, z = Layout.Turn(side, along, out)
	return Vector3.new(
		(site.X * site.Size + x) * scale,
		Planet.RenderHeight + y * scale,
		(site.Z * site.Size + z) * scale
	)
end

function Marina.Bow(side: number): Vector3
	local x, z = Layout.Turn(side, 0, -1)
	return Vector3.new(x, 0, z)
end

return Marina
