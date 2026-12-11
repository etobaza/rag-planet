--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Boats = require(ReplicatedStorage.Config.Boats)
local Packets = require(ReplicatedStorage.Packets)
local Planet = require(ReplicatedStorage.Config.Planet)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Marina = require(ReplicatedStorage.World.Marina)
local Sail = require(ReplicatedStorage.Sandbox.Sail)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Geometry = require(script.Parent.Geometry)
local Pace = require(script.Parent.Pace)

type Berth = {
	Key: string,
	Index: number,
	Kind: string,
	Paint: Color3,
	Keel: CFrame,
	Copy: Model?,
	Parts: { BasePart },
	Offsets: { CFrame },
	Stand: { BasePart },
	Hidden: boolean,
}
type Site = { Folder: Folder, Berths: { Berth }, Fresh: boolean, Level: number, Whole: boolean }
type Spot = { Dock: Marina.Dock, Site: Layout.Site, Centre: Vector3 }

local Moorings = {}
local spec = Boats.Marina
local s = Planet.SurfaceScale
local cell, seed, radius = Planet.Cell, Planet.Cities[1].Seed, Planet.CityRadius
local painted = { Body = true, Bow = true, SideL = true, SideR = true, Transom = true }
local deck = Color3.fromRGB(150, 118, 84)
local fascia = Color3.fromRGB(86, 66, 48)
local float = Color3.fromRGB(70, 76, 86)
local steel = Color3.fromRGB(168, 174, 180)
local plate = Color3.fromRGB(128, 134, 142)
local dark = Color3.fromRGB(40, 42, 48)
local gel = Color3.fromRGB(214, 216, 214)
local glass = Color3.fromRGB(150, 180, 196)
local glow = Color3.fromRGB(255, 226, 170)
local quarter = math.pi / 2

local function axes(side: number): (Vector3, Vector3)
	local ax, az = Layout.Turn(side, 1, 0)
	local ox, oz = Layout.Turn(side, 0, 1)
	return Vector3.new(ax, 0, az), Vector3.new(ox, 0, oz)
end

local function slab(
	folder: Folder,
	site: Layout.Site,
	side: number,
	box: { number },
	top: number,
	thick: number,
	color: Color3,
	material: Enum.Material
): Part
	local along, out = axes(side)
	local middle = Marina.Place(site, side, (box[1] + box[3]) / 2, (box[2] + box[4]) / 2, top - thick / 2)
	local size = Vector3.new(box[3] - box[1], thick, box[4] - box[2]) * s
	return Geometry.Part(
		folder,
		"Deck",
		size,
		color,
		CFrame.fromMatrix(middle, along, Vector3.yAxis, out),
		material
	)
end

local function tube(folder: Folder, from: Vector3, to: Vector3, wide: number, color: Color3): Part
	local part = Geometry.Part(
		folder,
		"Rail",
		Vector3.new((to - from).Magnitude, wide * s, wide * s),
		color,
		CFrame.lookAlong((from + to) / 2, to - from) * CFrame.Angles(0, quarter, 0),
		Enum.Material.Metal
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function ramp(folder: Folder, site: Layout.Site, side: number, dock: Marina.Dock, whole: boolean)
	local box = dock.Gangway
	local middle = (box[1] + box[3]) / 2
	local high = Marina.Place(site, side, middle, box[4], 0)
	local low = Marina.Place(site, side, middle, box[2], spec.Top)
	local along = axes(side)
	local run = (low - high).Unit
	local up = along:Cross(run)
	up = if up.Y < 0 then -up else up
	local length = (low - high).Magnitude
	local frame = CFrame.fromMatrix((high + low) / 2, along, up)
	local width = (box[3] - box[1]) * s
	local walk = Geometry.Part(
		folder,
		"Gangway",
		Vector3.new(width, 0.2 * s, length),
		plate,
		frame * CFrame.new(0, -0.1 * s, 0),
		Enum.Material.DiamondPlate
	)
	walk.CanCollide = true
	if not whole then
		return
	end
	local half = width / 2
	for _, sign in { -1, 1 } do
		local edge = along * (sign * half)
		Geometry.Part(
			folder,
			"Stringer",
			Vector3.new(0.12 * s, 0.34 * s, length),
			dark,
			frame * CFrame.new(sign * half, -0.12 * s, 0),
			Enum.Material.Metal
		)
		local guard = Geometry.Part(
			folder,
			"Guard",
			Vector3.new(0.1 * s, 1.1 * s, length - 0.5 * s),
			dark,
			frame * CFrame.new(sign * half, 0.55 * s, -math.sign(frame:PointToObjectSpace(low).Z) * 0.25 * s)
		)
		guard.Transparency, guard.CanCollide = 1, true
		for _, rise in { 0.55, 1.05 } do
			tube(folder, high + edge + up * (rise * s), low + edge + up * (rise * s), 0.06, steel)
		end
		local posts = math.max(2, math.round(length / (2.2 * s)))
		for index = 0, posts do
			local foot = high:Lerp(low, index / posts) + edge
			tube(folder, foot, foot + up * (1.05 * s), 0.05, steel)
		end
		tube(
			folder,
			low + edge - up * (0.2 * s) - along * (sign * 0.1 * s),
			low + edge - up * (0.2 * s) + along * (sign * 0.1 * s),
			0.3,
			dark
		)
	end
	Geometry.Part(
		folder,
		"Hinge",
		Vector3.new(width + 0.3 * s, 0.08 * s, 0.5 * s),
		dark,
		CFrame.fromMatrix(high + Vector3.new(0, 0.04 * s, 0), along, Vector3.yAxis),
		Enum.Material.Metal
	)
end

local function fence(folder: Folder, from: Vector3, to: Vector3)
	for _, rise in { 0.55, 1.05 } do
		local lift = Vector3.new(0, rise * s, 0)
		tube(folder, from + lift, to + lift, 0.06, steel)
	end
	local posts = math.max(1, math.round((to - from).Magnitude / (1.6 * s)))
	for index = 0, posts do
		local foot = from:Lerp(to, index / posts)
		tube(folder, foot, foot + Vector3.new(0, 1.05 * s, 0), 0.05, steel)
	end
end

local function quay(folder: Folder, site: Layout.Site, dock: Marina.Dock)
	local side, sign = dock.Side, dock.Sign
	local p, l = dock.Pontoon, dock.Landing
	local face = (if sign > 0 then p[1] else p[3]) - sign * (spec.Gap - 0.06)
	local low = Planet.SeaLevel - 1.5
	local count = math.max(2, math.round((p[4] - p[2]) / 3))
	for index = 0, count do
		local reach = p[2] + (p[4] - p[2]) * index / count
		tube(
			folder,
			Marina.Place(site, side, face, reach, low),
			Marina.Place(site, side, face, reach, -0.5),
			0.3,
			fascia
		).Material =
			Enum.Material.Wood
	end
	for _, level in { -1.2, spec.Top + 1.6 } do
		slab(
			folder,
			site,
			side,
			{ face - 0.1, p[2] - 0.4, face + 0.1, p[4] + 0.4 },
			level,
			0.24,
			fascia,
			Enum.Material.Wood
		)
	end
	local outer = if sign > 0 then l[3] else l[1]
	local near, far = Marina.Place(site, side, outer, l[4], 0), Marina.Place(site, side, outer, l[2], 0)
	fence(folder, near, far)
	fence(folder, near, Marina.Place(site, side, if sign > 0 then l[1] else l[3], l[4], 0))
	for _, reach in { l[2] + 0.3, l[4] - 0.3 } do
		tube(
			folder,
			Marina.Place(site, side, outer - sign * 0.2, reach, low),
			Marina.Place(site, side, outer - sign * 0.2, reach, -0.4),
			0.34,
			fascia
		).Material =
			Enum.Material.Wood
	end
end

local function prop(folder: Folder, name: string, frame: CFrame): boolean
	local holder = ReplicatedStorage:FindFirstChild("BoatModels")
	local template = holder and holder:FindFirstChild(name)
	local main = template and template:FindFirstChild(name)
	if not template or not main or not main:IsA("BasePart") then
		return false
	end
	local centre = spec.Props[name]
	local base = frame * CFrame.new(centre[1], centre[2], centre[3]) * main.CFrame:Inverse()
	local copy = template:Clone()
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			local lamp = string.find(item.Name, "_Lamp", 1, true) ~= nil
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
			item.CastShadow = false
			item.Material = if lamp then Enum.Material.Neon else Enum.Material.SmoothPlastic
			item.Color = if lamp then glow else Color3.new(1, 1, 1)
			item.CFrame = base * item.CFrame
		end
	end
	copy.Parent = folder
	return true
end

local function standin(folder: Folder, berth: Berth, tier: number)
	local hull = Boats.Hulls[Vehicles.Rows[berth.Kind].Hull or "Runabout"]
	local long, beam, deep = hull.Length, hull.Beam, hull.Depth
	local function piece(size: Vector3, at: Vector3, color: Color3)
		table.insert(berth.Stand, Geometry.Part(folder, "Moored", size, color, berth.Keel * CFrame.new(at)))
	end
	piece(
		Vector3.new(beam * 0.92, deep * 0.9, long * 0.8),
		Vector3.new(0, deep * 0.6, long * 0.13),
		berth.Paint
	)
	piece(Vector3.new(beam * 0.84, deep * 0.16, long * 0.92), Vector3.new(0, deep * 1.12, long * 0.05), gel)
	if tier >= 2 then
		piece(
			Vector3.new(beam * 0.58, deep * 0.8, long * 0.3),
			Vector3.new(0, deep * 0.68, -long * 0.4),
			berth.Paint
		)
		piece(
			Vector3.new(beam * 0.62, deep * 0.45, long * 0.1),
			Vector3.new(0, deep * 1.42, -long * 0.12),
			dark
		)
	end
end

local function dress(model: Model, paint: Color3): (BasePart?, { BasePart }, { CFrame })
	local body: BasePart? = nil
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and string.match(item.Name, "_(%a+)$") == "Body" then
			body = item
		end
	end
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	if not body then
		return nil, parts, offsets
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local name = string.match(item.Name, "_(%a+)$") or item.Name
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, item == body
			item.Material = Enum.Material.SmoothPlastic
			item.Color = if painted[name]
				then paint
				elseif string.find(name, "Glass") then glass
				else Color3.new(1, 1, 1)
			item.Transparency = if string.find(name, "Glass") then 0.5 else 0
			table.insert(parts, item)
			table.insert(offsets, body.CFrame:ToObjectSpace(item.CFrame))
		end
	end
	return body, parts, offsets
end

local function take(x: number, z: number, index: number)
	task.spawn(function()
		Packets.BoatTake:Fire(x, z, index)
	end)
end

local function moor(berth: Berth, site: Layout.Site, folder: Folder): Model?
	local holder = ReplicatedStorage:FindFirstChild("BoatModels")
	local template = holder and holder:FindFirstChild(berth.Kind)
	if not template or not template:IsA("Model") then
		return nil
	end
	local copy = template:Clone()
	local body, parts, offsets = dress(copy, berth.Paint)
	if not body then
		copy:Destroy()
		return nil
	end
	local row = Vehicles.Rows[berth.Kind]
	local anchor = row.Anchor or { 0, 0, 0 }
	local centre = CFrame.new(anchor[1], anchor[2], anchor[3])
	for index, offset in offsets do
		offsets[index] = centre * offset
		parts[index].CFrame = berth.Keel * offsets[index]
	end
	local holderAttachment = Instance.new("Attachment")
	holderAttachment.Parent = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Take"
	prompt.ActionText = "Take boat"
	prompt.ObjectText = row.Label
	prompt.HoldDuration = 0.3
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = (spec.Reach + Boats.Hulls[row.Hull or "Runabout"].Beam / s / 2) * s
	prompt.Triggered:Connect(function()
		take(site.X, site.Z, berth.Index)
	end)
	prompt.Parent = holderAttachment
	berth.Parts, berth.Offsets = parts, offsets
	copy.Parent = folder
	return copy
end

local function furnish(folder: Folder, site: Layout.Site, dock: Marina.Dock, tier: number): boolean
	local side, sign = dock.Side, dock.Sign
	local along, out = axes(side)
	local water = along * sign
	local p = dock.Pontoon
	local pier = if sign > 0 then p[1] else p[3]
	local sea = if sign > 0 then p[3] else p[1]
	local middle = (p[1] + p[3]) / 2
	local function at(across: number, reach: number): Vector3
		return Marina.Place(site, side, across, reach, spec.Top)
	end
	local whole = true
	local function place(name: string, where: Vector3, facing: Vector3)
		whole = prop(folder, name, CFrame.lookAlong(where, facing)) and whole
	end
	place("DockPile", at(middle, p[2] - 0.5), out)
	place("DockPile", at(sea - sign * 0.5, p[4] + 0.5), -out)
	local wall = pier + sign * 0.14
	local clear = dock.Gangway[2] - 4
	place("DockLifebuoy", at(wall, p[2] + 1.2), water)
	local lamps = { p[2] + 3, math.max(p[2] + 5, dock.Gangway[2] - 7) }
	for _, reach in lamps do
		place("DockLamp", at(wall, reach), water)
	end
	for index, berth in dock.Berths do
		for _, step in { -0.3, 0.3 } do
			place("DockCleat", at(sea - sign * 0.28, berth.Out + step * spec.Pitch), water)
		end
		if tier >= 2 then
			for _, step in { -0.14, 0.14 } do
				place("DockFender", at(sea, berth.Out + step * spec.Pitch) + Vector3.new(0, 0.02, 0), water)
			end
			local reach = berth.Out + 0.5 * spec.Pitch - 0.6
			local lit = math.min(math.abs(reach - lamps[1]), math.abs(reach - lamps[2])) < 1.5
			if index % 2 == 1 and reach < clear and not lit then
				place("DockPedestal", at(wall, reach), water)
			end
		end
	end
	if tier >= 2 then
		place("DockLadder", at(middle + sign * 1, p[2]), -out)
	end
	return whole
end

local function build(parent: Instance, site: Layout.Site, dock: Marina.Dock, level: number): Site
	local folder = Instance.new("Folder")
	folder.Name = `Marina{site.X},{site.Z}`
	local side, tier = dock.Side, Pace.Tier()
	local near = level == 2
	local p = dock.Pontoon
	local whole = true
	local landing = slab(folder, site, side, dock.Landing, 0, 0.4, deck, Enum.Material.WoodPlanks)
	local top = slab(folder, site, side, p, spec.Top, 0.25, deck, Enum.Material.WoodPlanks)
	local body = { p[1] + 0.18, p[2] + 0.18, p[3] - 0.18, p[4] - 0.18 }
	slab(folder, site, side, body, spec.Top - 0.25, spec.Thick - 0.25, float, Enum.Material.SmoothPlastic)
	landing.CanCollide, top.CanCollide = true, true
	ramp(folder, site, side, dock, near)
	if near then
		for _, edge in { p[1], p[3] } do
			local strip = { edge - 0.06, p[2] - 0.06, edge + 0.06, p[4] + 0.06 }
			slab(folder, site, side, strip, spec.Top + 0.02, 0.34, fascia, Enum.Material.Wood)
		end
		for _, edge in { p[2], p[4] } do
			local strip = { p[1], edge - 0.06, p[3], edge + 0.06 }
			slab(folder, site, side, strip, spec.Top + 0.02, 0.34, fascia, Enum.Material.Wood)
		end
		local l = dock.Landing
		for _, edge in { l[1], l[3] } do
			slab(
				folder,
				site,
				side,
				{ edge - 0.08, l[2], edge + 0.08, l[4] },
				0.14,
				0.14,
				fascia,
				Enum.Material.Wood
			)
		end
		quay(folder, site, dock)
		whole = furnish(folder, site, dock, tier)
	end
	local berths: { Berth } = {}
	for index, berth in dock.Berths do
		local row = Vehicles.Rows[berth.Kind]
		local hull = Boats.Hulls[row.Hull or "Runabout"]
		local paint = row.Paints[(berth.Paint - 1) % #row.Paints + 1]
		local spot = Marina.Place(site, side, berth.Along, berth.Out, Planet.SeaLevel)
		local entry: Berth = {
			Key = `{site.X},{site.Z},{index}`,
			Index = index,
			Kind = berth.Kind,
			Paint = Color3.fromRGB(paint[1], paint[2], paint[3]),
			Keel = CFrame.lookAlong(
				spot - Vector3.new(0, hull.Draft + hull.Points[1][2], 0),
				Marina.Bow(side)
			),
			Copy = nil,
			Parts = {},
			Offsets = {},
			Stand = {},
			Hidden = false,
		}
		if not near then
			standin(folder, entry, tier)
		end
		table.insert(berths, entry)
	end
	folder.Parent = parent
	return { Folder = folder, Berths = berths, Fresh = true, Level = level, Whole = whole }
end

local function ready(): boolean
	local holder = ReplicatedStorage:FindFirstChild("BoatModels")
	if not holder then
		return false
	end
	for name in spec.Props do
		if not holder:FindFirstChild(name) then
			return false
		end
	end
	return true
end

local function taken(): { [string]: boolean }
	local found: { [string]: boolean } = {}
	local sandbox = workspace:FindFirstChild("Sandbox")
	local folder = sandbox and sandbox:FindFirstChild("Vehicles")
	if not folder then
		return found
	end
	for _, model in folder:GetChildren() do
		local key = model:GetAttribute("Berth")
		if type(key) == "string" then
			found[key] = true
		end
	end
	return found
end

function Moorings.Create(parent: Instance, cleanup: typeof(Trove.new())): (eye: Vector3) -> ()
	local root = Instance.new("Folder")
	root.Name = "Moorings"
	root.Parent = parent
	cleanup:Add(root)
	local spots: { [number]: Spot } = {}
	local looked: { [number]: boolean } = {}
	local shown: { [number]: Site } = {}
	local tick, bob = 0, 0
	local span = math.ceil(spec.Far / (cell * s)) + 1
	local ring: { { number } } = {}
	for dx = -span, span do
		for dz = -span, span do
			table.insert(ring, { dx, dz, dx * dx + dz * dz })
		end
	end
	table.sort(ring, function(a, b)
		return a[3] < b[3]
	end)
	local function scan(cx: number, cz: number)
		local budget = spec.Scan
		for _, offset in ring do
			local x, z = cx + offset[1], cz + offset[2]
			local key = (x + radius + span + 1) * 4096 + z + radius + span + 1
			if not looked[key] then
				looked[key] = true
				local site = Layout.Describe(x, z, seed, radius, cell)
				local dock = if site.Kind == "Water" then Marina.Of(site) else nil
				if dock then
					local p = dock.Pontoon
					spots[key] = {
						Dock = dock,
						Site = site,
						Centre = Marina.Place(
							site,
							dock.Side,
							(p[1] + p[3]) / 2,
							(p[2] + p[4]) / 2,
							spec.Top
						),
					}
				end
				budget -= 1
				if budget <= 0 then
					return
				end
			end
		end
	end
	local function reconcile(eye: Vector3)
		scan(math.round(eye.X / s / cell), math.round(eye.Z / s / cell))
		local busy = taken()
		local stocked = ready()
		for key, spot in spots do
			local gap = (spot.Centre - eye).Magnitude
			local place: Site? = shown[key]
			local held = if place then place.Level else 0
			local level = if gap < spec.Show + (if held == 2 then 60 else 0)
				then 2
				elseif gap < spec.Far + (if held > 0 then 200 else 0) then 1
				else 0
			if place and (level ~= held or (held == 2 and not place.Whole and stocked)) then
				place.Folder:Destroy()
				shown[key] = nil
				place = nil
			end
			if not place and level > 0 then
				place = build(root, spot.Site, spot.Dock, level)
				shown[key] = place
			end
			if place and place.Level == 2 then
				for _, berth in place.Berths do
					local far = (berth.Keel.Position - eye).Magnitude > spec.Hide
					if busy[berth.Key] and berth.Copy then
						berth.Copy:Destroy()
						berth.Copy, berth.Parts, berth.Offsets = nil, {}, {}
					elseif not busy[berth.Key] and not berth.Copy and (place.Fresh or far) then
						berth.Copy = moor(berth, spot.Site, place.Folder)
					end
				end
				place.Fresh = false
			elseif place then
				for _, berth in place.Berths do
					local hidden = busy[berth.Key] == true
					if hidden ~= berth.Hidden then
						berth.Hidden = hidden
						for _, part in berth.Stand do
							part.Transparency = if hidden then 1 else 0
						end
					end
				end
			end
		end
	end
	return function(eye: Vector3)
		local now = os.clock()
		if now - tick >= 0.5 then
			tick = now
			reconcile(eye)
		end
		if next(shown) == nil or now - bob < (if Pace.Tier() == 1 then 0.1 else 0.05) then
			return
		end
		bob = now
		local clock = workspace:GetServerTimeNow()
		local parts: { BasePart }, frames: { CFrame } = {}, {}
		for _, place in shown do
			for _, berth in place.Berths do
				if berth.Copy then
					local at = berth.Keel.Position
					local rise = Sail.Swell(at.X, at.Z, clock)
					local roll = math.sin(clock * 0.8 + berth.Index) * math.rad(1.5)
					local keel = berth.Keel * CFrame.new(0, rise, 0) * CFrame.Angles(0, 0, roll)
					for index, part in berth.Parts do
						table.insert(parts, part)
						table.insert(frames, keel * berth.Offsets[index])
					end
				end
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

return Moorings
