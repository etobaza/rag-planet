--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Packets = require(ReplicatedStorage.Packets)
local Cruising = require(ReplicatedStorage.Utils.Cruising)
local TowerBetween = require(ReplicatedStorage.Utils.TowerBetween)
local Footpaths = require(script.Parent.Footpaths)
local Mannequin = require(script.Parent.Mannequin)
local Pace = require(script.Parent.Pace)

type Body = Mannequin.Body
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
	Eye: Vector3,
	Look: Vector3,
	Centre: Vector3,
	Last: Vector3?,
	Burst: number,
}

local Streets = {}
local s = Planet.SurfaceScale
local cell = Planet.Cell
local hidden = CFrame.new(0, -300, 0)
local swings = { 0, 0, 0, 1, -1, -1, 1 }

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
		Eye = Vector3.zero,
		Look = Vector3.zAxis,
		Centre = Vector3.zero,
		Last = nil,
		Burst = 0,
	}
end

local function world(paths: Footpaths.Paths, x: number, y: number, z: number): Vector3
	return Vector3.new((paths.X * cell + x) * s, Planet.RenderHeight + y * s, (paths.Z * cell + z) * s)
end

local function choose(
	traffic: Traffic,
	walker: Walker,
	paths: Footpaths.Paths,
	from: Footpaths.Node
): (Footpaths.Paths?, Footpaths.Node?, Footpaths.Link?)
	local book, random = traffic.Book, traffic.Random
	local other, target, link = Footpaths.Choose(book, paths, from, walker.Came, random, false, false)
	if other and target and random:NextNumber() < Config.WalkerPull then
		local here = (world(paths, from.X, from.Y, from.Z) - traffic.Centre).Magnitude
		local there = (world(other, target.X, target.Y, target.Z) - traffic.Centre).Magnitude
		if here > Config.WalkerHome and there > here then
			return Footpaths.Choose(book, paths, from, walker.Came, random, false, false)
		end
	end
	return other, target, link
end

local function route(traffic: Traffic, walker: Walker, paths: Footpaths.Paths, from: Footpaths.Node): boolean
	local other, target, link = choose(traffic, walker, paths, from)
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

local function faced(traffic: Traffic, position: Vector3): boolean
	local offset = position - traffic.Eye
	return offset:Dot(traffic.Look) >= offset.Magnitude * 0.4
end

local function unseen(traffic: Traffic, position: Vector3): boolean
	return (position - traffic.Eye).Magnitude > Config.WalkerOpen
		or not faced(traffic, position)
		or TowerBetween(traffic.Eye, position + Vector3.yAxis * 3)
end

local function wasted(traffic: Traffic, position: Vector3): boolean
	return (position - traffic.Eye).Magnitude > Config.WalkerOpen
		and TowerBetween(traffic.Eye, position + Vector3.yAxis * 3)
end

local function begin(
	traffic: Traffic,
	walker: Walker,
	paths: Footpaths.Paths,
	start: Footpaths.Node,
	spread: number
): boolean
	local random = traffic.Random
	walker.Came = nil
	if not route(traffic, walker, paths, start) then
		return false
	end
	local first = walker.Points[1]
	local span = walker.Points[2] - first
	walker.Along = math.max(0, span.Magnitude - 1) * spread
	walker.Position = first + span * (walker.Along / math.max(span.Magnitude, 1e-3))
	walker.Speed = random:NextNumber(Config.WalkerSpeed[1], Config.WalkerSpeed[2])
	walker.Phase = random:NextNumber(0, math.pi * 2)
	walker.Shown, walker.Leaving, walker.Next = 1, false, 0
	return true
end

local function place(traffic: Traffic, walker: Walker, reach: number, burst: boolean): boolean
	local random = traffic.Random
	local angle = if random:NextNumber() < Config.WalkerAhead
		then math.atan2(traffic.Look.Z, traffic.Look.X) + random:NextNumber(-0.7, 0.7)
		else random:NextNumber(0, math.pi * 2)
	local distance = Config.WalkerNear + (reach - Config.WalkerNear) * random:NextNumber() ^ Config.WalkerSkew
	local guess = traffic.Centre + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
	local x, z = math.round(guess.X / s / cell), math.round(guess.Z / s / cell)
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
	if not begin(traffic, walker, paths, start, random:NextNumber()) then
		return false
	end
	local spot = walker.Position
	if hiddenAt(traffic, spot) or not (burst or unseen(traffic, spot)) then
		return false
	elseif random:NextNumber() < Config.WalkerSeen and wasted(traffic, spot) then
		return false
	end
	if burst then
		walker.Shown = 0
	end
	walker.Parked = false
	return true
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

local function spareWalker(traffic: Traffic): Walker?
	local best: Walker?, gap = nil, Config.WalkerOpen
	for _, walker in traffic.Walkers do
		if not walker.Paths then
			return walker
		end
		local far = (walker.Position - traffic.Eye).Magnitude
		if far > gap then
			best, gap = walker, far
		end
	end
	return best
end

function Streets.Appear(traffic: Traffic, at: Vector3)
	local east, south = at.X / s, at.Z / s
	local x, z = math.round(east / cell), math.round(south / cell)
	local paths = Footpaths.Peek(traffic.Book, x, z)
	local start = if paths then Footpaths.Nearest(paths, east - x * cell, south - z * cell) else nil
	local walker = if start then spareWalker(traffic) else nil
	if paths and start and walker and begin(traffic, walker, paths, start, 0) then
		walker.Parked = false
	end
end

local function hides(traffic: Traffic)
	table.clear(traffic.Hides)
	traffic.Home = nil
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		if root and player:GetAttribute("Walking") == true and not Cruising(player, root) then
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
		if model:GetAttribute("Despawn") ~= true then
			gone[model] = nil
		elseif model:GetAttribute("City") == true and not gone[model] then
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
	local best: Walker?, least = nil, math.huge
	for _, walker in traffic.Walkers do
		if walker.Paths and not walker.Leaving and walker.Shown <= 0 and now - walker.Asked > 5 then
			local far = (walker.Position - home - traffic.Ahead).Magnitude
			local score = if faced(traffic, walker.Position) then far else far + Config.Promote
			if
				far < Config.Promote
				and score < least
				and (walker.Position - home).Magnitude < Config.Promote + 20
			then
				best, least = walker, score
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
		if ok and granted and chosen.Paths then
			chosen.Leaving = true
		end
	end)
end

local function dress(traffic: Traffic, dt: number): boolean
	if traffic.Body then
		return true
	end
	traffic.Seek -= dt
	if traffic.Seek > 0 then
		return false
	end
	traffic.Seek = 1
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local rig = rigs and rigs:FindFirstChild("Dummy")
	traffic.Body = if rig and rig:IsA("Model") then Mannequin.Build(rig) else nil
	return traffic.Body ~= nil
end

local function look(traffic: Traffic, focus: Vector3, drift: Vector3, dt: number, now: number)
	local camera = workspace.CurrentCamera
	if camera then
		traffic.Eye, traffic.Look = camera.CFrame.Position, camera.CFrame.LookVector
	end
	local last = traffic.Last
	traffic.Last = focus
	if not last or (focus - last).Magnitude > Config.BurstJump + drift.Magnitude * dt * 2 then
		traffic.Burst = now + Config.BurstSeconds
		table.clear(traffic.Wanted)
		local x, z = math.round(focus.X / s / cell), math.round(focus.Z / s / cell)
		for index = 0, 8 do
			table.insert(traffic.Wanted, Vector2.new(x + index // 3 - 1, z + index % 3 - 1))
		end
	end
	if traffic.Home then
		traffic.Home, traffic.Ahead = focus, drift * Config.WalkerDodge
	end
end

local function chart(traffic: Traffic, burst: boolean)
	for _ = 1, if burst then 4 else 1 do
		local wanted = table.remove(traffic.Wanted, 1)
		if wanted then
			Footpaths.Cell(traffic.Book, wanted.X, wanted.Y)
		end
	end
	if not burst or #traffic.Wanted > 64 then
		table.clear(traffic.Wanted)
	end
end

local function pause(traffic: Traffic, position: Vector3): number
	local pauses = Config.WalkerPause
	if not faced(traffic, position) then
		return pauses.Behind
	end
	local gap = (position - traffic.Eye).Magnitude
	return if gap < Config.WalkerMid
		then pauses.Near
		elseif gap < Config.WalkerFar then pauses.Mid
		else pauses.Far
end

local function rebalance(traffic: Traffic)
	local ahead = 0
	local best: Walker?, gap = nil, Config.WalkerSpare
	for _, walker in traffic.Walkers do
		if not walker.Paths or faced(traffic, walker.Position) then
			ahead += 1
			continue
		end
		local far = (walker.Position - traffic.Eye).Magnitude
		if far > gap then
			best, gap = walker, far
		end
	end
	if best and ahead < #traffic.Walkers * Config.WalkerAhead then
		park(traffic, best)
		return
	end
	local walker = traffic.Walkers[traffic.Random:NextInteger(1, #traffic.Walkers)]
	if walker.Paths and wasted(traffic, walker.Position) then
		park(traffic, walker)
	end
end

local function walk(traffic: Traffic, focus: Vector3, rush: boolean, now: number, panic: boolean, dt: number)
	local tier = Pace.Tier()
	local walkers = traffic.Walkers
	local count = if rush then Config.RushWalkers[tier] else #walkers
	local reach = if rush then Config.RushReach else Config.WalkerReach[tier]
	local burst = now < traffic.Burst
	local steps = Config.WalkerSteps[tier] * dt
	local owing = if burst then #walkers else traffic.Owing + steps
	local room = if burst then 16 else 2
	for _ = 1, #walkers do
		if owing < 1 then
			break
		end
		traffic.Walking = traffic.Walking % #walkers + 1
		local walker = walkers[traffic.Walking]
		if now < walker.Next then
			continue
		end
		owing -= 1
		if walker.Paths and (walker.Position - traffic.Centre).Magnitude > reach * 1.15 then
			park(traffic, walker)
		end
		if not walker.Paths then
			if room <= 0 or traffic.Walking > count or not place(traffic, walker, reach, burst) then
				park(traffic, walker)
				walker.Next = now + Config.WalkerPause.Near
				continue
			end
			room -= 1
			walker.Last = now
		end
		walker.Next = now + pause(traffic, walker.Position)
		stride(traffic, walker, math.clamp(now - walker.Last, 0, 0.5), panic, focus)
		walker.Last = now
	end
	traffic.Owing = math.clamp(owing, 0, steps)
end

local function people(
	traffic: Traffic,
	east: number,
	south: number,
	now: number,
	panic: boolean,
	dt: number,
	velocity: Vector3
)
	if not dress(traffic, dt) then
		return
	end
	crowd(traffic, Config.Walkers[Pace.Tier()])
	traffic.Seek -= dt
	if traffic.Seek <= 0 then
		traffic.Seek = 0.5
		hides(traffic)
		promote(traffic, now)
		for _ = 1, if traffic.Home then 4 else 0 do
			rebalance(traffic)
		end
	end
	local focus = Vector3.new(east * s, Planet.RenderHeight, south * s)
	local drift = velocity * Vector3.new(s, 0, s)
	look(traffic, focus, drift, dt, now)
	chart(traffic, now < traffic.Burst)
	local lead = drift * Config.WalkerLead
	local rush = not traffic.Home and drift.Magnitude > Config.RushSpeed
	local most = (if rush then Config.RushReach else Config.WalkerReach[Pace.Tier()]) * 0.6
	if lead.Magnitude > most then
		lead = lead.Unit * most
	end
	traffic.Centre = focus + lead
	walk(traffic, focus, rush, now, panic, dt)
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
