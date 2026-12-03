--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Packets = require(ReplicatedStorage.Packets)
local Footpaths = require(script.Parent.Footpaths)
local Pace = require(script.Parent.Pace)

type Body = { Parts: { BasePart }, Offsets: { CFrame }, Pivots: { Vector3 }, Lift: number }
type Walker = {
	Parts: { BasePart },
	Paths: Footpaths.Paths?,
	Node: Footpaths.Node?,
	Came: Footpaths.Node?,
	Points: { Vector3 },
	Leg: number,
	Along: number,
	Speed: number,
	Phase: number,
	Last: number,
	Next: number,
	Shown: number,
	Faded: number,
	Position: Vector3,
	Heading: Vector3,
	Parked: boolean,
	Leaving: boolean,
	Asked: number,
}
type Traffic = {
	Walkers: { Walker },
	Parent: Instance,
	Body: Body?,
	Book: Footpaths.Book,
	Wanted: { Vector2 },
	Hides: { Vector3 },
	Home: Vector3?,
	Ahead: Vector3,
	Gone: { [Instance]: boolean },
	Asking: boolean,
	Parts: { BasePart },
	Frames: { CFrame },
	Walking: number,
	Owing: number,
	Seek: number,
	City: number,
	Random: Random,
}

local Streets = {}
local s = Planet.SurfaceScale
local cell = Planet.Cell
local hidden = CFrame.new(0, -300, 0)
local limbs = {
	LeftArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	RightArm = { "RightUpperArm", "RightLowerArm", "RightHand" },
	LeftLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	RightLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
}
local pieces = { "Head", "UpperTorso", "LowerTorso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local swings = { 0, 0, 0, 1, -1, -1, 1 }

local function corners(base: CFrame, part: BasePart, visit: (point: Vector3) -> ())
	local half = part.Size / 2
	for _, sign in
		{ Vector3.new(1, 1, 1), Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, 1, -1) }
	do
		visit(base:PointToObjectSpace((part.CFrame * CFrame.new(half * sign)).Position))
	end
end

local function body(rig: Model): Body?
	local root = rig:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local base = root.CFrame
	local made: Body = { Parts = {}, Offsets = {}, Pivots = {}, Lift = 0 }
	local lowest = 0
	for _, name in pieces do
		local chain = limbs[name] or { name }
		local first = rig:FindFirstChild(chain[1])
		if not first or not first:IsA("BasePart") then
			return nil
		end
		local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, member in chain do
			local part = rig:FindFirstChild(member)
			if part and part:IsA("BasePart") then
				corners(base, part, function(point)
					low, high = low:Min(point), high:Max(point)
				end)
			end
		end
		lowest = math.min(lowest, low.Y)
		local copy = first:Clone()
		for _, child in copy:GetChildren() do
			if not (child:IsA("SurfaceAppearance") or child:IsA("Decal") or child:IsA("DataModelMesh")) then
				child:Destroy()
			end
		end
		copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
		copy.CastShadow = false
		if limbs[name] then
			local middle = (low + high) / 2
			copy.Size = Vector3.new(first.Size.X, high.Y - low.Y, first.Size.Z)
			table.insert(made.Offsets, CFrame.new(middle))
			table.insert(made.Pivots, Vector3.new(middle.X, high.Y - first.Size.X * 0.4, middle.Z))
		else
			table.insert(made.Offsets, base:ToObjectSpace(first.CFrame))
			table.insert(made.Pivots, Vector3.zero)
		end
		table.insert(made.Parts, copy)
	end
	made.Lift = -lowest
	return made
end

function Streets.Create(parent: Instance): Traffic
	local seed = Planet.Cities[1].Seed
	return {
		Walkers = {},
		Parent = parent,
		Body = nil,
		Book = Footpaths.Book(function(x: number, z: number)
			return Layout.Describe(x, z, seed, Planet.CityRadius, cell)
		end, false, 96),
		Wanted = {},
		Hides = {},
		Home = nil,
		Ahead = Vector3.zero,
		Gone = {},
		Asking = false,
		Parts = {},
		Frames = {},
		Walking = 0,
		Owing = 0,
		Seek = 0,
		City = 1,
		Random = Random.new(),
	}
end

local function world(paths: Footpaths.Paths, x: number, y: number, z: number): Vector3
	return Vector3.new((paths.X * cell + x) * s, Planet.RenderHeight + y * s, (paths.Z * cell + z) * s)
end

local function route(traffic: Traffic, walker: Walker, paths: Footpaths.Paths, from: Footpaths.Node): boolean
	local other, target, link =
		Footpaths.Choose(traffic.Book, paths, from, walker.Came, traffic.Random, false, false)
	for _, option in from.Links do
		local port = option.Port
		if port and not Footpaths.Peek(traffic.Book, paths.X + port.DX, paths.Z + port.DZ) then
			table.insert(traffic.Wanted, Vector2.new(paths.X + port.DX, paths.Z + port.DZ))
		end
	end
	if not other or not target or not link then
		return false
	end
	local points = walker.Points
	table.clear(points)
	table.insert(points, world(paths, from.X, from.Y, from.Z))
	local bend = link.Bend
	if bend then
		for index = 1, #bend, 3 do
			table.insert(points, world(paths, bend[index], bend[index + 1], bend[index + 2]))
		end
	end
	table.insert(points, world(other, target.X, target.Y, target.Z))
	walker.Came, walker.Paths, walker.Node = from, other, target
	walker.Leg, walker.Along = 1, 0
	return true
end

local function hiddenAt(traffic: Traffic, position: Vector3): boolean
	local home = traffic.Home
	if home then
		local ahead = traffic.Ahead
		local dx, dz = position.X - home.X, position.Z - home.Z
		local along = math.clamp((dx * ahead.X + dz * ahead.Z) / math.max(ahead:Dot(ahead), 1e-3), 0, 1)
		if (dx - ahead.X * along) ^ 2 + (dz - ahead.Z * along) ^ 2 < Config.WalkerClose ^ 2 then
			return true
		end
	end
	for _, centre in traffic.Hides do
		if (centre.X - position.X) ^ 2 + (centre.Z - position.Z) ^ 2 < Config.WalkerHide ^ 2 then
			return true
		end
	end
	return false
end

local function unseen(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return true
	end
	local offset = position - camera.CFrame.Position
	local gap = offset.Magnitude
	return gap > Config.WalkerOpen or offset:Dot(camera.CFrame.LookVector) < gap * 0.4
end

local function begin(traffic: Traffic, walker: Walker, paths: Footpaths.Paths, start: Footpaths.Node): boolean
	local random = traffic.Random
	walker.Came = nil
	if not route(traffic, walker, paths, start) then
		return false
	end
	local first = walker.Points[1]
	walker.Along = random:NextNumber(0, math.max(0, (walker.Points[2] - first).Magnitude - 1))
	walker.Speed = random:NextNumber(Config.WalkerSpeed[1], Config.WalkerSpeed[2])
	walker.Phase = random:NextNumber(0, math.pi * 2)
	walker.Position, walker.Shown, walker.Parked, walker.Leaving = first, 1, false, false
	return true
end

local function place(traffic: Traffic, walker: Walker, focus: Vector3): boolean
	local random = traffic.Random
	local angle = random:NextNumber(0, math.pi * 2)
	local reach = Config.WalkerNear + (Config.WalkerReach - Config.WalkerNear) * random:NextNumber()
	local guess = focus + Vector3.new(math.cos(angle), 0, math.sin(angle)) * reach
	local east, south = guess.X / s, guess.Z / s
	local x, z = math.round(east / cell), math.round(south / cell)
	local paths = Footpaths.Peek(traffic.Book, x, z)
	if not paths then
		table.insert(traffic.Wanted, Vector2.new(x, z))
		return false
	end
	local count = #paths.Nodes
	if count == 0 then
		return false
	end
	local start = paths.Nodes[random:NextInteger(1, count)]
	if start.Kind == Footpaths.Seat or #start.Links == 0 then
		return false
	end
	local spot = world(paths, start.X, start.Y, start.Z)
	if hiddenAt(traffic, spot) or not unseen(spot) then
		return false
	end
	return begin(traffic, walker, paths, start)
end

local function shade(walker: Walker, value: number)
	if walker.Faded == value or (math.abs(walker.Faded - value) < 0.04 and value > 0 and value < 1) then
		return
	end
	walker.Faded = value
	for _, part in walker.Parts do
		part.Transparency = value
	end
end

local function park(traffic: Traffic, walker: Walker)
	walker.Paths = nil
	if walker.Parked then
		return
	end
	walker.Parked = true
	for _, part in walker.Parts do
		table.insert(traffic.Parts, part)
		table.insert(traffic.Frames, hidden)
	end
end

local function stride(traffic: Traffic, walker: Walker, dt: number, panic: boolean, focus: Vector3)
	local speed = walker.Speed
	local near = (walker.Position - focus).Magnitude
	if panic and near < 140 then
		speed *= 2.6
	end
	local travel = speed * dt
	local points = walker.Points
	while true do
		local from, to = points[walker.Leg], points[walker.Leg + 1]
		if not from or not to then
			break
		end
		local length = (to - from).Magnitude
		if walker.Along + travel < length then
			walker.Along += travel
			break
		end
		travel -= length - walker.Along
		walker.Leg += 1
		walker.Along = 0
		if walker.Leg >= #points then
			local paths, node = walker.Paths, walker.Node
			if not paths or not node or not route(traffic, walker, paths, node) then
				park(traffic, walker)
				return
			end
		end
	end
	local from, to = points[walker.Leg], points[walker.Leg + 1]
	if not from or not to then
		park(traffic, walker)
		return
	end
	local direction = to - from
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude > 0.05 then
		walker.Heading = flat.Unit
	end
	walker.Position = from + direction * (walker.Along / math.max(direction.Magnitude, 1e-3))
	walker.Phase += dt * speed * 1.9
	local target = if walker.Leaving or hiddenAt(traffic, walker.Position) then 1 else 0
	walker.Shown += math.clamp(target - walker.Shown, -dt / Config.Fade, dt / Config.Fade)
	shade(walker, walker.Shown)
	if walker.Shown >= 1 then
		if walker.Leaving then
			park(traffic, walker)
		end
		return
	end
	local frame = traffic.Body :: Body
	local swing = math.sin(walker.Phase) * (if panic and near < 140 then 0.95 else 0.55)
	local lift = frame.Lift + math.abs(math.cos(walker.Phase)) * 0.12
	local root = CFrame.lookAlong(walker.Position + Vector3.yAxis * lift, walker.Heading)
	local moved, frames = traffic.Parts, traffic.Frames
	for index, part in walker.Parts do
		local offset = frame.Offsets[index]
		local turn = swings[index]
		table.insert(moved, part)
		if turn ~= 0 then
			local pivot = frame.Pivots[index]
			table.insert(
				frames,
				root * CFrame.new(pivot) * CFrame.Angles(swing * turn, 0, 0) * CFrame.new(-pivot) * offset
			)
		else
			table.insert(frames, root * offset)
		end
	end
end

local function crowd(traffic: Traffic, desired: number)
	local template = traffic.Body :: Body
	while #traffic.Walkers < desired do
		local parts: { BasePart } = {}
		for _, source in template.Parts do
			local copy = source:Clone()
			copy.CFrame = hidden
			copy.Parent = traffic.Parent
			table.insert(parts, copy)
		end
		table.insert(traffic.Walkers, {
			Parts = parts,
			Paths = nil,
			Node = nil,
			Came = nil,
			Points = {},
			Leg = 1,
			Along = 0,
			Speed = Config.WalkerSpeed[1],
			Phase = 0,
			Last = 0,
			Next = 0,
			Shown = 1,
			Faded = 0,
			Position = Vector3.zero,
			Heading = Vector3.zAxis,
			Parked = true,
			Leaving = false,
			Asked = 0,
		})
	end
end

function Streets.Appear(traffic: Traffic, at: Vector3)
	local east, south = at.X / s, at.Z / s
	local x, z = math.round(east / cell), math.round(south / cell)
	local paths = Footpaths.Peek(traffic.Book, x, z)
	local start = if paths then Footpaths.Nearest(paths, east - x * cell, south - z * cell) else nil
	if not paths or not start then
		return
	end
	for _, walker in traffic.Walkers do
		if not walker.Paths then
			begin(traffic, walker, paths, start)
			return
		end
	end
end

local function hides(traffic: Traffic)
	table.clear(traffic.Hides)
	traffic.Home = nil
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and player:GetAttribute("Walking") == true then
			if player == Players.LocalPlayer then
				traffic.Home = root.Position
			else
				table.insert(traffic.Hides, root.Position)
			end
		end
	end
	local sandbox = workspace:FindFirstChild("Sandbox")
	local npcs = sandbox and sandbox:FindFirstChild("Npcs")
	local gone = traffic.Gone
	for model in gone do
		if not model.Parent then
			gone[model] = nil
		end
	end
	if not npcs then
		return
	end
	for _, model in npcs:GetChildren() do
		if
			model:GetAttribute("Despawn") == true
			and model:GetAttribute("City") == true
			and not gone[model]
		then
			gone[model] = true
			local root = if model:IsA("Model") then model.PrimaryPart else nil
			if root then
				Streets.Appear(traffic, root.Position - Vector3.yAxis * root.Size.Y * 1.5)
			end
		end
	end
end

local function promote(traffic: Traffic, now: number)
	local home = traffic.Home
	if not home or traffic.Asking then
		return
	end
	local best: Walker? = nil
	local gap = Config.Promote
	for _, walker in traffic.Walkers do
		if walker.Paths and not walker.Leaving and walker.Shown <= 0 and now - walker.Asked > 5 then
			local far = (walker.Position - home).Magnitude
			if far < gap then
				best, gap = walker, far
			end
		end
	end
	local chosen = best
	if not chosen then
		return
	end
	chosen.Asked = now
	traffic.Asking = true
	task.spawn(function()
		local ok, granted = pcall(function()
			return Packets.FolkPromote:Fire(chosen.Position)
		end)
		traffic.Asking = false
		if ok and granted ~= nil and chosen.Paths then
			chosen.Leaving = true
		end
	end)
end

local function people(
	traffic: Traffic,
	east: number,
	south: number,
	now: number,
	panic: boolean,
	dt: number,
	drift: Vector3
)
	if not traffic.Body then
		traffic.Seek -= dt
		if traffic.Seek > 0 then
			return
		end
		traffic.Seek = 1
		local rigs = ReplicatedStorage:FindFirstChild("Rigs")
		local rig = rigs and rigs:FindFirstChild("Dummy")
		traffic.Body = if rig and rig:IsA("Model") then body(rig) else nil
		if not traffic.Body then
			return
		end
	end
	crowd(traffic, Config.Walkers[Pace.Tier()])
	traffic.Seek -= dt
	if traffic.Seek <= 0 then
		traffic.Seek = 0.5
		hides(traffic)
		promote(traffic, now)
	end
	local wanted = table.remove(traffic.Wanted, 1)
	if wanted then
		table.clear(traffic.Wanted)
		Footpaths.Cell(traffic.Book, wanted.X, wanted.Y)
	end
	local focus = Vector3.new(east * s, Planet.RenderHeight, south * s)
	if traffic.Home then
		traffic.Home, traffic.Ahead = focus, drift * Vector3.new(s, 0, s)
	end
	local ahead = drift * Vector3.new(s, 0, s) * Config.WalkerLead
	if ahead.Magnitude > Config.WalkerReach * 0.6 then
		ahead = ahead.Unit * Config.WalkerReach * 0.6
	end
	local centre = focus + ahead
	local walkers = traffic.Walkers
	local placed = 0
	traffic.Owing = math.min(#walkers, traffic.Owing + #walkers * Config.WalkerRate * dt)
	local due = math.floor(traffic.Owing)
	traffic.Owing -= due
	for _ = 1, due do
		traffic.Walking = traffic.Walking % #walkers + 1
		local walker = walkers[traffic.Walking]
		if walker.Paths and (walker.Position - focus).Magnitude > Config.WalkerReach * 1.15 then
			park(traffic, walker)
		end
		if not walker.Paths then
			if placed >= 2 or not place(traffic, walker, centre) then
				park(traffic, walker)
				continue
			end
			placed += 1
			walker.Last = now
		end
		if now < walker.Next then
			continue
		end
		local far = (walker.Position - focus).Magnitude > 700
		walker.Next = now + (if far then 0.12 else 0)
		stride(traffic, walker, math.clamp(now - walker.Last, 0, 0.5), panic, focus)
		walker.Last = now
	end
end

function Streets.Update(
	traffic: Traffic,
	east: number,
	south: number,
	now: number,
	panic: boolean,
	dt: number,
	drift: Vector3
)
	debug.profilebegin("Sandbox Streets update")
	table.clear(traffic.Parts)
	table.clear(traffic.Frames)
	people(traffic, east, south, now, panic, dt, drift)
	if #traffic.Parts > 0 then
		workspace:BulkMoveTo(traffic.Parts, traffic.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	debug.profileend()
end

return Streets
