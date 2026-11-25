--!strict

export type Zone = {
	Name: string,
	Kind: string,
	Module: string?,
	Model: string?,
	X: number,
	Z: number,
	W: number,
	D: number,
	Turn: number,
	Options: { [string]: any },
}

export type Point = { X: number, Z: number }
export type Lane = { From: Point, To: Point }

local Layout = {}

Layout.Width = 788
Layout.Depth = 537
Layout.Clearance = 2
Layout.Edge = 8

local zones: { Zone } = {}
local counts: { [string]: number } = {}

local function add(
	kind: string,
	module: string?,
	model: string?,
	x: number,
	z: number,
	w: number,
	d: number,
	turn: number?,
	options: { [string]: any }?
)
	local base = module or model or kind
	counts[base] = (counts[base] or 0) + 1
	table.insert(zones, {
		Name = base .. counts[base],
		Kind = kind,
		Module = module,
		Model = model,
		X = x,
		Z = z,
		W = w,
		D = d,
		Turn = (turn or 0) % 4,
		Options = options or {},
	})
end

local function toy(
	module: string,
	x: number,
	z: number,
	w: number,
	d: number,
	turn: number?,
	options: { [string]: any }?
)
	add("Toy", module, nil, x, z, w, d, turn, options)
end

local function hazard(
	module: string,
	x: number,
	z: number,
	w: number,
	d: number,
	turn: number?,
	options: { [string]: any }?
)
	add("Hazard", module, nil, x, z, w, d, turn, options)
end

local function structure(
	model: string,
	x: number,
	z: number,
	w: number,
	d: number,
	turn: number?,
	options: { [string]: any }?
)
	add("Structure", nil, model, x, z, w, d, turn, options)
end

local function prop(
	model: string,
	x: number,
	z: number,
	w: number,
	d: number,
	turn: number?,
	options: { [string]: any }?
)
	add("Prop", nil, model, x, z, w, d, turn, options)
end

local function breakable(model: string, x: number, z: number, w: number, d: number, turn: number?)
	add("Breakable", nil, model, x, z, w, d, turn, nil)
end

structure("SpawnPlaza", 0, -221, 60, 47, 2)
structure("Leaderboard", -46, -236, 17, 3, 3, { Board = "Height" })
structure("Leaderboard", -46, -206, 17, 3, 3, { Board = "Distance" })
structure("Leaderboard", 46, -236, 17, 3, 1, { Board = "Chain" })
structure("Leaderboard", 46, -206, 17, 3, 1, { Board = "Bones" })
structure("DisplayStand", -66, -238, 8, 8)
structure("DisplayStand", -66, -204, 8, 8)
structure("DisplayStand", 66, -238, 8, 8)
structure("DisplayStand", 66, -204, 8, 8)
structure("Bench", -22, -190, 7, 2.6, 2)
structure("Bench", 22, -190, 7, 2.6, 2)
structure("NewsBox", -36, -190, 2, 2, 2)
structure("NewsBox", 36, -190, 2, 2, 2)
structure("VehiclePad", 112, -210, 16, 28, 0, { Vehicle = "Car" })
structure("VehiclePad", 132, -210, 16, 28, 0, { Vehicle = "Truck" })
structure("VehiclePad", 152, -210, 16, 28, 0, { Vehicle = "Tank" })
structure("VehiclePad", 172, -210, 6, 10, 0, { Vehicle = "Bicycle" })
structure("VehiclePad", 182, -210, 6, 10, 0, { Vehicle = "Scooter" })
structure("VehiclePad", -100, -198, 4, 6, 0, { Vehicle = "Wheelchair" })
structure("VehiclePad", -107, -198, 4, 6, 0, { Vehicle = "Wheelchair" })
structure("VehiclePad", -114, -198, 4, 6, 0, { Vehicle = "Wheelchair" })
structure("Bleachers", 246, -218, 33, 16, 0)

toy("Train", -246, -246, 28, 280, 3)
toy("CrashCar", 246, -246, 28, 280, 3)

toy("Fan", -262, -152, 56, 236, 3)
toy("Trampoline", -120, -170, 18, 18)
toy("Trampoline", -98, -170, 18, 18)
toy("Trampoline", -76, -170, 18, 18)
toy("Seesaw", -98, -140, 8, 40, 1)
toy("Seesaw", -98, -124, 8, 40, 1)
toy("TargetBoard", -48, -132, 17, 5, 0)
prop("ExplosiveBarrels", -30, -168, 24, 20)
toy("Rocket", 40, -160, 24, 24)
toy("Cannon", 100, -170, 10, 18, 2)
toy("Catapult", 172, -170, 14, 26, 2)
toy("GyroCage", 222, -170, 30, 19)
toy("SpikeWall", 266, -164, 26, 26)
toy("Kennel", 316, -170, 30, 26)
toy("Slingshot", 378, -138, 30, 6, 1)

toy("SpinArm", -336, -58, 92, 92)
toy("Press", -256, -70, 48, 48)
toy("Shredder", -206, -82, 22, 18)
toy("Factory", -120, -36, 24, 176, 3)
toy("FightRing", 10, -70, 36, 36)
structure("Bleachers", 10, -36, 33, 16, 0, { Ring = true })
structure("Bleachers", 10, -104, 33, 16, 2, { Ring = true })
hazard("Lava", 64, -56, 34, 117)
hazard("Ice", 140, -84, 96, 40)
hazard("Acid", 116, -30, 54, 32)
structure("Bullseye", 172, -20, 30, 30)
hazard("Honey", 230, -80, 49, 50)
hazard("Quicksand", 290, -80, 48, 48)
toy("Elevator", 350, -80, 30, 30)

toy("Graveyard", -350, 40, 56, 64)
structure("Paddock", -262, 46, 80, 64, 0, { Animal = "Rex" })
structure("Pen", -262, 104, 48, 26, 0, { Animal = "Pen" })
hazard("SpiderPit", -160, 36, 88, 46, 0, { Hole = { 88, 46, 16 } })
hazard("SnakeTrench", -160, 84, 60, 14, 0, { Hole = { 60, 14, 8 } })
toy("Slide", -80, 50, 20, 100, 2)
toy("StairTower", -30, 20, 22, 22)
hazard("FoamPit", -30, 52, 24, 24, 0, { Hole = { 24, 24, 7 } })
toy("BounceCastle", 20, 40, 24, 24)
toy("Pyramid", 20, 86, 31, 22)
toy("Pavilion", 90, 60, 44, 32, 2)
toy("IceCream", 150, 50, 24, 40)
toy("Cliff", 340, 40, 60, 46, 1)
structure("BoulderRun", 268, 40, 94, 40)

breakable("BuildingFrame", -350, 226, 52, 40, 2)
toy("Crane", -290, 150, 16, 70, 1)
toy("WreckingBall", -220, 200, 24, 90)
toy("CrateSwing", -160, 200, 24, 40, 1)
toy("PipeRack", -120, 150, 24, 30, 2)
toy("Mixer", -110, 222, 10, 17, 1)
structure("SiteCabin", -272, 250, 21, 12, 2)
structure("Skip", -200, 254, 14, 7)
structure("Skip", -176, 254, 14, 7)
structure("SitePile", -300, 196, 13, 11)
structure("SitePile", -236, 135, 13, 11)
toy("Pinball", -40, 165, 64, 124)
structure("PinWall", -20, 255, 144, 6)
structure("Plinth", -70, 242, 8, 8)
structure("Plinth", -40, 242, 8, 8)
structure("Plinth", 0, 242, 8, 8)
structure("Plinth", 30, 242, 8, 8)
structure("Partition", -84, 226, 16, 4, 1)
structure("Partition", 50, 226, 16, 4, 1)
hazard("DeepPool", 100, 190, 64, 88, 0, { Hole = { 64, 88, 26 } })
toy("DiveTower", 40, 190, 16, 30, 3)
structure("Bleachers", 100, 250, 33, 16, 0)
toy("Tesla", 165, 150, 24, 24)
hazard("SharkTank", 236, 223, 70, 74)
hazard("CrocPit", 320, 200, 48, 64, 0, { Hole = { 48, 40, 8 } })
structure("Lookout", 378, 140, 16, 16)
toy("CarWash", 180, 108, 18, 42)
toy("Hydrant", -150, -110, 4, 4)
toy("Hydrant", 42, -122, 4, 4)
toy("Hydrant", 190, 70, 4, 4)
toy("SubwayGrate", 60, 120, 10, 6)

structure("Bench", -60, 30, 7, 2.6, 1)
structure("Bench", 50, 160, 7, 2.6, 1)
structure("Bench", 150, 236, 7, 2.6, 2)
structure("Bench", -318, 82, 7, 2.6, 2)
structure("Bench", -330, 0, 7, 2.6)
structure("Bench", -16, -46, 7, 2.6, 1)
structure("Bench", 36, -46, 7, 2.6, 3)
structure("Bench", 200, 30, 7, 2.6, 1)
structure("Bench", 120, 110, 7, 2.6, 2)
structure("Bench", -200, 120, 7, 2.6, 2)
structure("Bench", 260, 140, 7, 2.6, 2)
structure("Bench", 300, -20, 7, 2.6, 2)
structure("LogBench", 360, 110, 8, 2.4, 1)
structure("LogBench", -120, 100, 8, 2.4, 2)
structure("Bench", 250, 104, 7, 2.6, 2)
structure("Bench", -250, -110, 7, 2.6)

breakable("OldCar", 196, -204, 8, 14, 1)
breakable("OldCar", 330, -206, 8, 14, 1)
breakable("OldCar", 86, -196, 8, 14, 1)
breakable("Shed", -150, -214, 11, 9)
breakable("Shed", -86, -216, 11, 9)
breakable("Sign", -110, -214, 4, 1)
breakable("Sign", 240, -14, 4, 1)
breakable("IceBlock", 196, -40, 6, 6)
breakable("IceBlock", 206, -30, 6, 6)
breakable("Oak", -40, 88, 22, 22)
breakable("Oak", 270, 110, 22, 22)
breakable("Pine", -215, -112, 14, 14)
breakable("Pine", 120, 20, 14, 14)
breakable("Palm", 196, 160, 18, 18)
breakable("WoodFence", -300, -114, 12, 1)
breakable("WoodFence", -110, 30, 12, 1, 1)
breakable("StoneTower", -196, 150, 14, 14)
breakable("ConcreteWall", -220, 256, 21, 3)
breakable("BrickWall", 70, -132, 16, 1.6)
breakable("BrickWall", 330, -120, 16, 1.6)
breakable("Crate", -16, -140, 4, 4)
breakable("Crate", 214, -128, 4, 4)
breakable("Crate", 300, 70, 4, 4)
breakable("Crate", -260, 0, 4, 4)
prop("CrateStack", 120, -130, 10, 10)
prop("Pallets", -186, -112, 6, 6)
prop("Pallets", 160, -130, 6, 6)
prop("Pallets", -140, 140, 6, 6)
prop("Pallets", -104, 250, 6, 6)
prop("Pallets", 260, 70, 6, 6)
prop("Pallets", 40, 236, 6, 6)
prop("Barrel", -186, 120, 3, 3)
prop("Barrel", 200, -134, 3, 3)
prop("Cones", 186, -222, 20, 6)
prop("Cones", -60, -96, 6, 20)
prop("ExplosiveBarrel", 240, 134, 3, 3)
prop("ExplosiveBarrel", -200, -14, 3, 3)
prop("ExplosiveBarrel", 370, 20, 3, 3)

Layout.Zones = table.freeze(zones)

function Layout.Footprint(zone: Zone): (number, number, number, number)
	local odd = zone.Turn % 2 == 1
	local w = if odd then zone.D else zone.W
	local d = if odd then zone.W else zone.D
	return zone.X - w / 2, zone.X + w / 2, zone.Z - d / 2, zone.Z + d / 2
end

local function overlaps(a: Zone, b: Zone, gap: number): boolean
	local ax0, ax1, az0, az1 = Layout.Footprint(a)
	local bx0, bx1, bz0, bz1 = Layout.Footprint(b)
	return ax0 < bx1 + gap and bx0 < ax1 + gap and az0 < bz1 + gap and bz0 < az1 + gap
end

function Layout.Collisions(list: { Zone }): { string }
	local found = {}
	for i = 1, #list do
		for j = i + 1, #list do
			if overlaps(list[i], list[j], Layout.Clearance) then
				table.insert(found, list[i].Name .. " x " .. list[j].Name)
			end
		end
	end
	return found
end

function Layout.Outside(list: { Zone }, width: number, depth: number): { string }
	local found = {}
	local halfW, halfD = width / 2 - Layout.Edge, depth / 2 - Layout.Edge
	for _, zone in list do
		local x0, x1, z0, z1 = Layout.Footprint(zone)
		if x0 < -halfW or x1 > halfW or z0 < -halfD or z1 > halfD then
			table.insert(found, zone.Name)
		end
	end
	return found
end

function Layout.Free(list: { Zone }, x: number, z: number, margin: number): boolean
	for _, zone in list do
		local x0, x1, z0, z1 = Layout.Footprint(zone)
		if x > x0 - margin and x < x1 + margin and z > z0 - margin and z < z1 + margin then
			return false
		end
	end
	return true
end

function Layout.Open(list: { Zone }, width: number, depth: number, spacing: number, margin: number): { Point }
	local points: { Point } = {}
	local halfW, halfD = width / 2 - 20, depth / 2 - 20
	local x = -halfW
	while x <= halfW do
		local z = -halfD
		while z <= halfD do
			if Layout.Free(list, x, z, margin) then
				table.insert(points, { X = x, Z = z })
			end
			z += spacing
		end
		x += spacing
	end
	return points
end

function Layout.Pick(points: { Point }, count: number, offset: number): { Point }
	local picked: { Point } = {}
	if #points == 0 then
		return picked
	end
	local stride = #points / count
	for index = 0, count - 1 do
		local at = math.floor(index * stride + offset) % #points + 1
		table.insert(picked, points[at])
	end
	return picked
end

function Layout.Lanes(list: { Zone }, width: number, depth: number, count: number): { Lane }
	local runs: { Lane } = {}
	local halfW, halfD = width / 2 - 24, depth / 2 - 24
	local step = 12
	local z = -halfD
	while z <= halfD do
		local start: number? = nil
		local x = -halfW
		while x <= halfW + step do
			local free = x <= halfW and Layout.Free(list, x, z, 8)
			if free and not start then
				start = x
			elseif not free and start then
				if x - step - start >= 72 then
					table.insert(runs, { From = { X = start, Z = z }, To = { X = x - step, Z = z } })
				end
				start = nil
			end
			x += step
		end
		z += 24
	end
	table.sort(runs, function(a: Lane, b: Lane)
		return a.To.X - a.From.X > b.To.X - b.From.X
	end)
	local lanes: { Lane } = {}
	for index = 1, math.min(count, #runs) do
		lanes[index] = runs[index]
	end
	return lanes
end

export type Rect = { X0: number, X1: number, Z0: number, Z1: number, Depth: number }

function Layout.Holes(list: { Zone }): { Rect }
	local holes: { Rect } = {}
	for _, zone in list do
		local hole = zone.Options.Hole
		if hole then
			local odd = zone.Turn % 2 == 1
			local w = if odd then hole[2] else hole[1]
			local d = if odd then hole[1] else hole[2]
			table.insert(holes, {
				X0 = zone.X - w / 2,
				X1 = zone.X + w / 2,
				Z0 = zone.Z - d / 2,
				Z1 = zone.Z + d / 2,
				Depth = hole[3],
			})
		end
	end
	return holes
end

local function cuts(low: number, high: number, values: { number }): { number }
	local list = { low, high }
	for _, value in values do
		if value > low and value < high and not table.find(list, value) then
			table.insert(list, value)
		end
	end
	table.sort(list)
	return list
end

local function covered(holes: { Rect }, x: number, z: number): boolean
	for _, hole in holes do
		if x > hole.X0 and x < hole.X1 and z > hole.Z0 and z < hole.Z1 then
			return true
		end
	end
	return false
end

function Layout.Tiles(width: number, depth: number, holes: { Rect }): { Rect }
	local xValues, zValues = {}, {}
	for _, hole in holes do
		table.insert(xValues, hole.X0)
		table.insert(xValues, hole.X1)
		table.insert(zValues, hole.Z0)
		table.insert(zValues, hole.Z1)
	end
	local xs = cuts(-width / 2, width / 2, xValues)
	local zs = cuts(-depth / 2, depth / 2, zValues)
	local strips: { Rect } = {}
	for k = 1, #zs - 1 do
		local z0, z1 = zs[k], zs[k + 1]
		local start: number? = nil
		for i = 1, #xs do
			local open = i < #xs and not covered(holes, (xs[i] + xs[i + 1]) / 2, (z0 + z1) / 2)
			if open and not start then
				start = xs[i]
			elseif not open and start then
				table.insert(strips, { X0 = start, X1 = xs[i], Z0 = z0, Z1 = z1, Depth = 0 })
				start = nil
			end
		end
	end
	local merged: { Rect } = {}
	for _, strip in strips do
		local joined = false
		for _, tile in merged do
			if tile.X0 == strip.X0 and tile.X1 == strip.X1 and tile.Z1 == strip.Z0 then
				tile.Z1 = strip.Z1
				joined = true
				break
			end
		end
		if not joined then
			table.insert(merged, strip)
		end
	end
	return merged
end

local sunken: { Rect }? = nil

function Layout.Sunken(): { Rect }
	local cached = sunken
	if cached then
		return cached
	end
	local made = Layout.Holes(zones)
	sunken = made
	return made
end

function Layout.Count(kind: string, list: { Zone }?): number
	local total = 0
	for _, zone in list or zones do
		if zone.Kind == kind then
			total += 1
		end
	end
	return total
end

return table.freeze(Layout)
