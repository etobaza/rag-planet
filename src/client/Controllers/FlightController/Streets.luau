--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Planet = require(ReplicatedStorage.Config.Planet)
local Config = require(ReplicatedStorage.Config.CityFolk)
local Layout = require(ReplicatedStorage.World.CityLayout)
local Cruising = require(ReplicatedStorage.Utils.Cruising)
local TowerBetween = require(ReplicatedStorage.Utils.TowerBetween)
local Footpaths = require(script.Parent.Footpaths)
local Heirs = require(script.Parent.Heirs)
local Mannequin = require(script.Parent.Mannequin)
local Pace = require(script.Parent.Pace)
local Pedestrian = require(script.Parent.Pedestrian)
local Tumble = require(script.Parent.Tumble)

export type Walker = Pedestrian.Walker
export type Traffic = Pedestrian.Traffic

local Streets = {}
local s = Planet.SurfaceScale
local cell = Planet.Cell
local hidden = CFrame.new(0, -300, 0)
local grounded = { Down = true, Dead = true, Held = true, Crawl = true, Frozen = true }

function Streets.Create(parent: Instance, closet: Instance): Traffic
	local seed = Planet.Cities[1].Seed
	return {
		Walkers = {},
		Close = {},
		Waiting = {},
		Wardrobe = {},
		Cloth = {},
		Sewn = 0,
		Tier = Pace.Tier(),
		Parent = parent,
		Closet = closet,
		Body = nil,
		Figure = nil,
		Book = Footpaths.Book(function(x: number, z: number)
			return Layout.Describe(x, z, seed, Planet.CityRadius, cell)
		end, false, 96),
		Wanted = {},
		Hides = {},
		Npcs = nil,
		Home = nil,
		Drift = Vector3.zero,
		Posts = {},
		Legs = {},
		Alarm = nil,
		AlarmUntil = 0,
		Parts = {},
		Frames = {},
		Walking = 0,
		Owing = 0,
		Seek = 0,
		Dress = 0,
		AskAt = 0,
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

local function route(
	traffic: Traffic,
	walker: Walker,
	paths: Footpaths.Paths,
	from: Footpaths.Node,
	at: Vector3?
): boolean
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
	if at then
		table.insert(points, at)
	end
	Footpaths.Trace(paths, from, link, other, target, walker.Side, function(to, x, y, z)
		table.insert(points, world(to, x, y, z))
	end)
	walker.Lead = nil
	walker.From, walker.Came, walker.Paths, walker.Node = paths, from, other, target
	walker.Leg, walker.Along = 1, 0
	return true
end

local function shared(traffic: Traffic, position: Vector3): boolean
	for _, centre in traffic.Hides do
		if (centre.X - position.X) ^ 2 + (centre.Z - position.Z) ^ 2 < Config.WalkerHide ^ 2 then
			return true
		end
	end
	return false
end

local function claimed(traffic: Traffic, position: Vector3): boolean
	local home = traffic.Home
	return (home ~= nil and (position.X - home.X) ^ 2 + (position.Z - home.Z) ^ 2 < Config.WalkerClose ^ 2)
		or shared(traffic, position)
end

local function faced(traffic: Traffic, position: Vector3): boolean
	local offset = position - traffic.Eye
	return offset:Dot(traffic.Look) >= offset.Magnitude * Config.FacedCosine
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
	spread: number,
	at: Vector3?
): boolean
	local random = traffic.Random
	walker.From, walker.Came = nil, nil
	walker.Side = random:NextNumber(Config.KeepRight[1], Config.KeepRight[2])
	if not route(traffic, walker, paths, start, at) then
		return false
	end
	local first = walker.Points[1]
	local span = walker.Points[2] - first
	walker.Along = math.max(0, span.Magnitude - 1) * spread
	walker.Position = first + span * (walker.Along / math.max(span.Magnitude, 1e-3))
	walker.Speed = random:NextNumber(Config.WalkerSpeed[1], Config.WalkerSpeed[2])
	walker.Gait = walker.Speed
	walker.Phase = random:NextNumber(0, math.pi * 2)
	walker.Heading = if span.Magnitude > 0.05 then span.Unit else walker.Heading
	walker.Shown, walker.Next = 1, 0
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
	if claimed(traffic, spot) or not (burst or unseen(traffic, spot)) then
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

local function tint(parts: { BasePart }, value: number)
	for _, part in parts do
		part.Transparency = value
	end
end

local function shade(walker: Walker, value: number)
	if walker.Faded == value or (math.abs(walker.Faded - value) < 0.04 and value > 0 and value < 1) then
		return
	end
	walker.Faded = value
	tint(walker.Parts, value)
	local suit = walker.Suit
	if suit then
		suit.Faded = value
		tint(suit.Parts, value)
	end
end

local function stow(traffic: Traffic, parts: { BasePart })
	for _, part in parts do
		table.insert(traffic.Parts, part)
		table.insert(traffic.Frames, hidden)
	end
end

local function undress(traffic: Traffic, walker: Walker)
	local suit = walker.Suit
	if suit then
		walker.Suit, walker.Next = nil, 0
		table.insert(traffic.Wardrobe, suit)
		stow(traffic, suit.Parts)
	end
end

local function park(traffic: Traffic, walker: Walker)
	walker.Paths, walker.Fall = nil, nil
	walker.Heir, walker.HeirAt, walker.Struck = 0, 0, 0
	undress(traffic, walker)
	if not walker.Parked then
		walker.Parked = true
		stow(traffic, walker.Parts)
	end
end

local function sew(traffic: Traffic)
	local figure = traffic.Figure
	if not figure or traffic.Sewn >= Config.Suits[traffic.Tier] then
		return
	end
	local cloth = traffic.Cloth
	for _ = 1, Config.SuitStitch do
		local source = figure.Parts[#cloth + 1]
		if not source then
			break
		end
		local copy = source:Clone()
		copy.CFrame = hidden
		copy.Parent = traffic.Closet
		table.insert(cloth, copy)
	end
	if #cloth == #figure.Parts then
		table.insert(traffic.Wardrobe, { Parts = cloth, Faded = 0 })
		traffic.Cloth = {}
		traffic.Sewn += 1
	end
end

local function dress(traffic: Traffic, walker: Walker)
	local suit = table.remove(traffic.Wardrobe)
	if not suit then
		return
	end
	if suit.Faded ~= walker.Faded then
		suit.Faded = walker.Faded
		tint(suit.Parts, suit.Faded)
	end
	walker.Suit, walker.Next = suit, 0
	stow(traffic, walker.Parts)
end

local function follow(walker: Walker, lead: Walker, gap: number)
	if gap < walker.Gap then
		walker.Lead, walker.Gap = lead, gap
	end
end

local function queue(traffic: Traffic)
	local legs = traffic.Legs
	table.clear(legs)
	for _, walker in traffic.Walkers do
		walker.Lead, walker.Gap = nil, Config.WalkerGap * 2
		local node = walker.Node
		if not walker.Paths or not node then
			continue
		end
		local other: Walker? = legs[node]
		walker.Beside, legs[node] = other, walker
		while other do
			local offset = other.Position - walker.Position
			local gap = offset:Dot(walker.Heading)
			local side = (offset - walker.Heading * gap).Magnitude
			if other.Came == walker.Came and side < Config.WalkerWidth then
				if gap > 0 then
					follow(walker, other, gap)
				else
					follow(other, walker, -gap)
				end
			end
			other = other.Beside
		end
	end
end

local function trail(walker: Walker, speed: number): number
	local lead = walker.Lead
	if not lead or lead.Node ~= walker.Node then
		return speed
	end
	local gap = (lead.Position - walker.Position):Dot(walker.Heading)
	if gap >= Config.WalkerGap * 1.5 then
		return speed
	end
	return math.min(speed, lead.Gait) * (if gap < Config.WalkerGap then 0.7 else 1)
end

local function alarmed(traffic: Traffic, position: Vector3): boolean
	local alarm = traffic.Alarm
	return alarm ~= nil and (position - alarm).Magnitude < Config.AlarmReach
end

local function pace(traffic: Traffic, walker: Walker, running: boolean): number
	if walker.Struck > 0 then
		return 0
	end
	local home = traffic.Home
	if home then
		local dx, dz = home.X - walker.Position.X, home.Z - walker.Position.Z
		local ahead = dx * walker.Heading.X + dz * walker.Heading.Z
		if ahead > 0 and dx * dx + dz * dz < Config.WalkerStop ^ 2 then
			return 0
		end
	end
	return trail(walker, walker.Speed * (if running then 2.6 else 1))
end

local function advance(traffic: Traffic, walker: Walker, distance: number): boolean
	local travel = distance
	local points = walker.Points
	while true do
		local from, to = points[walker.Leg], points[walker.Leg + 1]
		if not from or not to then
			return false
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
			if not paths or not node or not route(traffic, walker, paths, node, to) then
				walker.Leg -= 1
				walker.Along = length
				break
			end
		end
	end
	local from, to = points[walker.Leg], points[walker.Leg + 1]
	if not from or not to then
		return false
	end
	local direction = to - from
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude > 0.05 then
		walker.Heading = flat.Unit
	end
	walker.Position = from + direction * (walker.Along / math.max(direction.Magnitude, 1e-3))
	return true
end

local function draw(traffic: Traffic, walker: Walker, root: CFrame, reach: number)
	local moved, frames = traffic.Parts, traffic.Frames
	local suit, figure = walker.Suit, traffic.Figure
	if suit and figure then
		Mannequin.Stride(figure, suit.Parts, root, walker.Phase, reach, moved, frames)
	else
		local body = traffic.Body :: Mannequin.Body
		Mannequin.Swing(body, walker.Parts, root, math.sin(walker.Phase) * reach, moved, frames)
	end
end

local function topple(traffic: Traffic, walker: Walker, fall: Tumble.Fall, dt: number)
	if fall.Rested > Config.FallStill then
		return
	end
	Tumble.Step(fall, dt)
	walker.Position = Vector3.new(fall.X, fall.Y, fall.Z)
	walker.Phase += dt * 9
	local lift = (traffic.Body :: Mannequin.Body).Lift
	local centre = Vector3.new(fall.X, Tumble.Height(fall, lift), fall.Z)
	local axis = Vector3.new(fall.DZ, 0, -fall.DX)
	local root = CFrame.new(centre) * CFrame.fromAxisAngle(axis, fall.Angle)
	local reach = if fall.Y > fall.Floor then 0.9 else 0.35
	draw(traffic, walker, root * CFrame.lookAlong(Vector3.zero, walker.Heading), reach)
end

local function stride(traffic: Traffic, walker: Walker, dt: number, panic: boolean, focus: Vector3)
	local fall = walker.Fall
	if fall then
		topple(traffic, walker, fall, dt)
		return
	end
	local running = (panic and (walker.Position - focus).Magnitude < 140) or alarmed(traffic, walker.Position)
	local speed = pace(traffic, walker, running)
	walker.Gait = speed
	if not advance(traffic, walker, speed * dt) then
		park(traffic, walker)
		return
	end
	walker.Phase += dt * speed * 1.9
	if walker.Shown > 0 then
		walker.Shown = math.max(0, walker.Shown - dt / Config.Fade)
		shade(walker, walker.Shown)
	end
	local lift = (traffic.Body :: Mannequin.Body).Lift
	local sway = if speed > 0 then math.abs(math.cos(walker.Phase)) * 0.12 else 0
	local root = CFrame.lookAlong(walker.Position + Vector3.yAxis * (lift + sway), walker.Heading)
	if walker.Struck > 0 then
		root *= CFrame.Angles(Config.WalkerReel * math.sign(-walker.Push:Dot(walker.Heading)), 0, 0)
	end
	draw(traffic, walker, root, if speed <= 0 then 0.12 elseif running then 0.95 else 0.55)
end

local function crowd(traffic: Traffic, desired: number)
	local template = traffic.Body :: Mannequin.Body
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
			Suit = nil,
			Paths = nil,
			Node = nil,
			From = nil,
			Came = nil,
			Points = {},
			Leg = 1,
			Along = 0,
			Speed = Config.WalkerSpeed[1],
			Gait = Config.WalkerSpeed[1],
			Side = Config.KeepRight[1],
			Lead = nil,
			Gap = math.huge,
			Beside = nil,
			Phase = 0,
			Last = 0,
			Next = 0,
			Shown = 1,
			Faded = 0,
			Position = Vector3.zero,
			Heading = Vector3.zAxis,
			Parked = true,
			Far = 0,
			Asked = 0,
			Asks = 0,
			Heir = 0,
			HeirAt = 0,
			Spot = Vector3.zero,
			Struck = 0,
			Push = Vector3.zero,
			Fall = nil,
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
		if not faced(traffic, walker.Position) then
			far += Config.WalkerSpare
		end
		if far > gap and not walker.Suit then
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
	if not paths or not start or not walker then
		return
	end
	if walker.Paths then
		park(traffic, walker)
	end
	if begin(traffic, walker, paths, start, 0, at) then
		walker.Parked, walker.Shown, walker.Last = false, 0, workspace:GetServerTimeNow()
		shade(walker, 0)
	end
end

local function folk(traffic: Traffic)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local npcs = sandbox and sandbox:FindFirstChild("Npcs")
	local posts = traffic.Posts
	traffic.Npcs = npcs
	local function left(model: Instance)
		local spot = posts[model]
		posts[model] = nil
		if spot and (spot - traffic.Eye).Magnitude < Config.WalkerOpen then
			Streets.Appear(traffic, spot)
		end
	end
	for model in posts do
		if not model.Parent or model:GetAttribute("Despawn") == true then
			left(model)
		end
	end
	if not npcs then
		return
	end
	for _, model in npcs:GetChildren() do
		local root = if model:IsA("Model") then model.PrimaryPart else nil
		if not root or model:GetAttribute("City") ~= true or model:GetAttribute("Despawn") == true then
			continue
		elseif grounded[model:GetAttribute("Mode")] then
			posts[model] = nil
			continue
		end
		local spot = root.Position - Vector3.yAxis * root.Size.Y * 1.5
		local last = posts[model]
		if last and (spot - last).Magnitude > Config.WalkerJump then
			left(model)
		end
		posts[model] = spot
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
end

local function clean(traffic: Traffic, now: number)
	if now > traffic.AlarmUntil then
		traffic.Alarm = nil
	end
	for _, walker in traffic.Walkers do
		if not walker.Paths then
			continue
		end
		local fall = walker.Fall
		if fall then
			if fall.Rested > Config.FallStill and walker.Heir == 0 and unseen(traffic, walker.Position) then
				park(traffic, walker)
			end
		elseif shared(traffic, walker.Position) and unseen(traffic, walker.Position) then
			park(traffic, walker)
		end
	end
end

local function model(traffic: Traffic, dt: number): boolean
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
	if rig and rig:IsA("Model") then
		traffic.Body, traffic.Figure = Mannequin.Build(rig), Mannequin.Detail(rig)
	end
	return traffic.Body ~= nil
end

local function nearer(a: Walker, b: Walker): boolean
	return a.Far < b.Far
end

local function fit(traffic: Traffic)
	local close = traffic.Close
	table.clear(close)
	local also: { Walker } = {}
	local reach, limit = Config.SuitReach[traffic.Tier], Config.Suits[traffic.Tier]
	for _, walker in traffic.Walkers do
		if not walker.Paths then
			continue
		elseif walker.Fall then
			if walker.Fall.Rested <= Config.FallStill then
				table.insert(also, walker)
			end
			continue
		end
		local far = (walker.Position - traffic.Eye).Magnitude
		walker.Far = if walker.Suit then far * Config.SuitKeep else far
		if walker.Far < reach and (far < Config.SightClose or faced(traffic, walker.Position)) then
			table.insert(close, walker)
		elseif walker.Suit then
			undress(traffic, walker)
			table.insert(also, walker)
		end
	end
	table.sort(close, nearer)
	for index = #close, limit + 1, -1 do
		local walker = close[index]
		if walker.Suit then
			undress(traffic, walker)
			table.insert(also, walker)
		end
		close[index] = nil
	end
	for _, walker in close do
		if not walker.Suit then
			dress(traffic, walker)
		end
	end
	table.move(also, 1, #also, #close + 1, close)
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
	traffic.Drift = drift
	if traffic.Home then
		traffic.Home = focus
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
		if far > gap and walker.Heir == 0 then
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
	local tier = traffic.Tier
	local walkers = traffic.Walkers
	local count = if rush then Config.RushWalkers[tier] else #walkers
	local reach = if rush then Config.RushReach else Config.WalkerReach[tier]
	local burst = now < traffic.Burst
	local steps = Config.WalkerSteps[tier] * dt
	local owing = if burst then #walkers else traffic.Owing + steps
	local room = if burst then 16 else 2
	local pauses = Config.WalkerPause
	local near, middle = pauses.SuitNear[tier], pauses.SuitMid[tier]
	for _, walker in traffic.Close do
		if walker.Paths and now >= walker.Next then
			stride(traffic, walker, math.clamp(now - walker.Last, 0, 0.5), panic, focus)
			local far = if walker.Fall then 0 else walker.Far
			local rest = if far < Config.SuitNear
				then near
				elseif far < Config.SuitMid then middle
				else pauses.Near
			walker.Last, walker.Next = now, now + rest
			owing -= 1
		end
	end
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
				walker.Next = now + (if burst then pauses.Near else pauses.Retry)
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

local function refused(traffic: Traffic, walker: Walker)
	if not walker.Fall then
		Streets.Fell(traffic, walker, walker.Push * 4)
	end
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
	if not model(traffic, dt) then
		return
	end
	crowd(traffic, Config.Walkers[traffic.Tier])
	traffic.Seek -= dt
	if traffic.Seek <= 0 then
		traffic.Seek = 0.5
		traffic.Tier = Pace.Tier()
		hides(traffic)
		queue(traffic)
		clean(traffic, now)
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
	local most = (if rush then Config.RushReach else Config.WalkerReach[traffic.Tier]) * 0.6
	if lead.Magnitude > most then
		lead = lead.Unit * most
	end
	traffic.Centre = focus + lead
	sew(traffic)
	traffic.Dress -= dt
	if traffic.Dress <= 0 then
		traffic.Dress = Config.SuitTick
		folk(traffic)
		fit(traffic)
	end
	Heirs.Step(traffic, now, park, refused)
	walk(traffic, focus, rush, now, panic, dt)
end

function Streets.Fell(traffic: Traffic, walker: Walker, velocity: Vector3)
	local at, heading = walker.Position, walker.Heading
	local rise = math.max(velocity.Y, 0)
	local chest, span = at + Vector3.yAxis * 2, velocity * Vector3.new(1, 0, 1) * Tumble.Airtime(rise)
	local grip = if TowerBetween(chest, chest + span) then Config.FallWall else 1
	walker.Fall =
		Tumble.New(at.X, at.Y, at.Z, velocity.X * grip, rise, velocity.Z * grip, heading.X, heading.Z)
	if not table.find(traffic.Close, walker) then
		table.insert(traffic.Close, walker)
	end
end

local function turn(walker: Walker)
	local from, came = walker.From, walker.Came
	if not from or not came then
		return
	end
	local back = { walker.Position }
	for index = walker.Leg, 1, -1 do
		table.insert(back, walker.Points[index])
	end
	walker.Points, walker.Leg, walker.Along = back, 1, 0
	walker.From, walker.Came, walker.Paths, walker.Node = walker.Paths, walker.Node, from, came
	walker.Heading, walker.Lead = -walker.Heading, nil
end

function Streets.Alarm(traffic: Traffic, at: Vector3)
	traffic.Alarm, traffic.AlarmUntil = at, workspace:GetServerTimeNow() + Config.AlarmSeconds
	for _, walker in traffic.Walkers do
		local offset = at - walker.Position
		if
			walker.Paths
			and not walker.Fall
			and walker.Struck == 0
			and offset.Magnitude < Config.AlarmReach
			and offset:Dot(walker.Heading) > 0
		then
			turn(walker)
		end
	end
end

function Streets.Strike(
	traffic: Traffic,
	walker: Walker,
	cause: number,
	limb: number,
	count: number,
	point: Vector3,
	direction: Vector3
)
	Heirs.Strike(traffic, walker, workspace:GetServerTimeNow(), cause, limb, count, point, direction)
end

function Streets.Upright(walker: Walker): boolean
	return walker.Paths ~= nil and walker.Shown < 0.5 and walker.Fall == nil
end

function Streets.Falling(traffic: Traffic): number
	local count = 0
	for _, walker in traffic.Walkers do
		if walker.Fall and walker.Fall.Rested <= Config.FallStill then
			count += 1
		end
	end
	return count
end

function Streets.Ray(
	traffic: Traffic,
	origin: Vector3,
	direction: Vector3,
	reach: number,
	width: number
): (Walker?, number)
	local dx, dz = direction.X, direction.Z
	local run = dx * dx + dz * dz
	local best: Walker?, limit = nil, reach
	local girth = (Config.WalkerGirth + width) ^ 2
	if run < 1e-3 then
		return nil, reach
	end
	for _, walker in traffic.Walkers do
		if not Streets.Upright(walker) then
			continue
		end
		local at = walker.Position
		local ox, oz = at.X - origin.X, at.Z - origin.Z
		local along = (ox * dx + oz * dz) / run
		if along <= 0 or along >= limit then
			continue
		end
		local height = origin.Y + direction.Y * along - at.Y
		if
			(ox - dx * along) ^ 2 + (oz - dz * along) ^ 2 < girth
			and height > -width
			and height < Config.WalkerHeight + width
		then
			best, limit = walker, along
		end
	end
	return best, limit
end

function Streets.Box(traffic: Traffic, frame: CFrame, half: Vector3): Walker?
	local centre, reach = frame.Position, half.Magnitude + Config.WalkerHeight
	for _, walker in traffic.Walkers do
		if
			(walker.Position - centre).Magnitude < reach
			and walker.Struck == 0
			and Streets.Upright(walker)
		then
			local at = frame:PointToObjectSpace(walker.Position + Vector3.yAxis * 2)
			if math.abs(at.X) < half.X and math.abs(at.Y) < half.Y and math.abs(at.Z) < half.Z then
				return walker
			end
		end
	end
	return nil
end

function Streets.Ring(traffic: Traffic, centre: Vector3, radius: number): { Walker }
	local found: { Walker } = {}
	if (centre - traffic.Eye).Magnitude > radius + Config.WalkerOpen then
		return found
	end
	for _, walker in traffic.Walkers do
		walker.Far = (walker.Position - centre).Magnitude
		if Streets.Upright(walker) and walker.Far < radius then
			table.insert(found, walker)
		end
	end
	table.sort(found, nearer)
	return found
end

local function flush(traffic: Traffic)
	if #traffic.Parts > 0 then
		workspace:BulkMoveTo(traffic.Parts, traffic.Frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(traffic.Parts)
		table.clear(traffic.Frames)
	end
end

function Streets.Rest(traffic: Traffic)
	for _, walker in traffic.Walkers do
		undress(traffic, walker)
	end
	table.clear(traffic.Close)
	flush(traffic)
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
	people(traffic, east, south, now, panic, dt, drift)
	flush(traffic)
	debug.profileend()
end

return Streets
