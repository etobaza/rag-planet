--!strict

local Planet = require("../Config/Planet")
local CityLayout = require("./CityLayout")

export type Curb = { Road: CFrame, Path: { Vector3 } }
export type Site = {
	Name: string,
	Kind: string,
	Landmark: number,
	Center: Vector3,
	Door: CFrame,
	Bays: { CFrame },
	Pad: CFrame?,
	Curb: Curb,
	Exit: Curb,
	Wait: { CFrame },
	Reach: number,
}
export type Plan = {
	Name: string,
	Kind: string,
	Landmark: number,
	Center: { number },
	Door: { number },
	Bays: { { number } },
	Pad: { number }?,
	Curb: { { number } },
	Exit: { { number } },
	Wait: { { number } },
	Reach: number,
}

local scale, cell, floor = Planet.SurfaceScale, Planet.Cell, Planet.RenderHeight

local plans: { Plan } = {
	{
		Name = "Reach General",
		Kind = "Hospital",
		Landmark = 7,
		Center = { 90.5, 48 },
		Door = { 43, 0, 44.4, 0 },
		Bays = { { 30.5, 0, 48.5, 1 }, { 42, 0, 48.5, 1 }, { 53.5, 0, 48.5, 1 } },
		Pad = { 134, 40.2, 47, 2 },
		Curb = { { 3.03, -0.15, 55, 0 }, { 12, 0, 55 }, { 22, 0, 55 } },
		Exit = {
			{ 69.5, -0.15, 92.97, 1 },
			{ 66.5, 0, 55 },
			{ 69.5, 0, 60 },
			{ 69.5, 0, 74 },
			{ 69.5, 0, 84 },
		},
		Wait = {
			{ 36.2, 0, 44.6, 0 },
			{ 38, 0, 44.6, 0 },
			{ 77.5, 0, 38, 3 },
			{ 77.5, 0, 43, 3 },
			{ 114, 0, 22.6, 2 },
			{ 124, 0, 22.6, 2 },
		},
		Reach = 80,
	},
}

local function heading(facing: number): Vector3
	local angle = facing * math.pi / 2
	return Vector3.new(math.sin(angle), 0, math.cos(angle))
end

local function site(plan: Plan): Site
	local x, z = CityLayout.Origin(plan.Landmark)
	local ox, oz = x * cell - cell / 2, z * cell - cell / 2
	local function point(spot: { number }): Vector3
		return Vector3.new((ox + spot[1]) * scale, floor + spot[2] * scale, (oz + spot[3]) * scale)
	end
	local function frame(spot: { number }): CFrame
		return CFrame.lookAlong(point(spot), heading(spot[4]))
	end
	local function frames(spots: { { number } }): { CFrame }
		local list = {}
		for index, spot in spots do
			list[index] = frame(spot)
		end
		return list
	end
	local function path(spots: { { number } }, from: number, to: number): { Vector3 }
		local list = {}
		for index = from, to do
			table.insert(list, point(spots[index]))
		end
		return list
	end
	local pad = plan.Pad
	return table.freeze({
		Name = plan.Name,
		Kind = plan.Kind,
		Landmark = plan.Landmark,
		Center = point({ plan.Center[1], 0, plan.Center[2] }),
		Door = frame(plan.Door),
		Bays = table.freeze(frames(plan.Bays)),
		Pad = if pad then frame(pad) else nil,
		Curb = table.freeze({
			Road = frame(plan.Curb[1]),
			Path = table.freeze(path(plan.Curb, 2, #plan.Curb)),
		}),
		Exit = table.freeze({
			Road = frame(plan.Exit[1]),
			Path = table.freeze(path(plan.Exit, 2, #plan.Exit)),
		}),
		Wait = table.freeze(frames(plan.Wait)),
		Reach = plan.Reach * scale,
	})
end

local sites: { Site } = {}
for index, plan in plans do
	sites[index] = site(plan)
end

local Hospital = {
	Plans = table.freeze(plans),
	Sites = table.freeze(sites),
}

function Hospital.Nearest(position: Vector3): (Site, number)
	local best, gap = sites[1], math.huge
	for _, candidate in sites do
		local offset = candidate.Center - position
		local distance = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
		if distance < gap then
			best, gap = candidate, distance
		end
	end
	return best, gap
end

return table.freeze(Hospital)
