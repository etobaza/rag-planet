--!strict

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Planet = require(ReplicatedStorage.Config.Planet)
local Effects = require(script.Parent.Effects)
local Geometry = require(script.Parent.Geometry)
local Pace = require(script.Parent.Pace)

type Shard = {
	Part: Part,
	Trail: Trail,
	Origin: CFrame,
	Velocity: Vector3,
	Axis: Vector3,
	Rate: number,
	Age: number,
	Life: number,
	Busy: boolean,
	Loose: boolean,
	Lands: boolean,
}
type Cue = { At: number, Kind: string, Frame: CFrame, Count: number, Tint: Color3? }
type Site = { At: Vector3, Born: number, Until: number }
type Piece = {
	Part: MeshPart?,
	Failed: boolean,
	Gone: boolean,
	Home: CFrame,
	Foot: Vector3,
	Tall: number,
	Width: number,
	Depth: number,
	Rest: number,
	Ground: boolean,
	Mass: number,
	Wall: Color3,
	Fresh: () -> boolean,
	Held: number,
	Age: number,
	Beat: number,
	Landed: boolean,
	Axis: Vector3,
	Lean: number,
}
export type Fall = {
	Origin: Vector3,
	Width: number,
	Depth: number,
	Low: number,
	High: number,
	Rest: number,
	Whole: boolean,
	Wall: Color3,
	Carve: (done: (part: MeshPart?) -> ()) -> (),
	Fresh: () -> boolean,
}
export type Pool = {
	Root: Folder,
	Bank: Effects.Bank,
	Random: Random,
	Shards: { Shard },
	Next: number,
	Cues: { Cue },
	Pieces: { Piece },
	Sites: { Site },
	Queue: { () -> () },
	Head: number,
	Crashes: { Sound },
	Thuds: { Sound },
	Voice: number,
	Parts: { BasePart },
	Frames: { CFrame },
	Clock: number,
	Tick: number,
	Eye: Vector3,
	Jolt: number,
	Murk: number,
	Wake: number,
	Probe: RaycastParams,
	Group: boolean?,
	Afoot: boolean,
	Wet: ((x: number, z: number) -> boolean)?,
}
local Collapse = {}
local rubbleGroup = "SandboxRubble"
local settled = 7
local sea = Planet.RenderHeight + Planet.SeaLevel * Planet.SurfaceScale
local light = PhysicalProperties.new(0.35, 0.8, 0.1)
local stone = Color3.fromRGB(150, 146, 140)
local smoke = Color3.fromRGB(196, 188, 176)
local floor = Planet.RenderHeight
local parked = CFrame.new(0, -4000, 0)
local gravity = 70
local pull = 120
local fade = 0.7
local ring = {
	Vector2.new(1, 0),
	Vector2.new(1, 1),
	Vector2.new(0, 1),
	Vector2.new(-1, 1),
	Vector2.new(-1, 0),
	Vector2.new(-1, -1),
	Vector2.new(0, -1),
	Vector2.new(1, -1),
}

local function sound(parent: Instance, name: string, file: string): Sound
	local audio = Instance.new("Sound")
	audio.Name = name
	audio.SoundId = file
	audio.Parent = parent
	return audio
end

function Collapse.New(parent: Instance): Pool
	local root = Instance.new("Folder")
	root.Name = "StructuralFailure"
	root.Parent = parent
	local crashes, thuds = {}, {}
	for index = 1, 3 do
		crashes[index] = sound(root, "Crash", "rbxasset://sounds/impact_explosion_03.mp3")
		thuds[index] = sound(root, "Thud", "rbxasset://sounds/action_jump_land.mp3")
	end
	local probe = RaycastParams.new()
	probe.FilterType = Enum.RaycastFilterType.Include
	probe.RespectCanCollide = true
	return {
		Probe = probe,
		Group = nil,
		Afoot = false,
		Wet = nil,
		Root = root,
		Bank = Effects.Create(root),
		Random = Random.new(),
		Shards = {},
		Next = 1,
		Cues = {},
		Pieces = {},
		Sites = {},
		Queue = {},
		Head = 0,
		Crashes = crashes,
		Thuds = thuds,
		Voice = 0,
		Parts = {},
		Frames = {},
		Clock = 0,
		Tick = 0,
		Eye = Vector3.zero,
		Jolt = 0,
		Murk = 0,
		Wake = 0,
	}
end

function Collapse.Prepare(pool: Pool)
	if #pool.Shards >= 24 then
		return
	end
	local part = Geometry.Part(pool.Root, "Debris", Vector3.one, stone, parked, Enum.Material.Concrete)
	part.Transparency = 1
	local high, low = Instance.new("Attachment"), Instance.new("Attachment")
	high.Position, low.Position = Vector3.new(0, 1.6, 0), Vector3.new(0, -1.6, 0)
	high.Parent, low.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = high, low
	trail.Texture = Images.Effects.SmokeTrail
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.Lifetime = 0.8
	trail.FaceCamera = true
	trail.LightInfluence = 0.7
	trail.Color = ColorSequence.new(smoke)
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.WidthScale = NumberSequence.new(1, 3.2)
	trail.Enabled = false
	trail.Parent = part
	table.insert(pool.Shards, {
		Part = part,
		Trail = trail,
		Origin = parked,
		Velocity = Vector3.zero,
		Axis = Vector3.yAxis,
		Rate = 0,
		Age = 0,
		Life = 0,
		Busy = false,
		Loose = false,
		Lands = false,
	})
end

function Collapse.Ground(pool: Pool, solid: { Instance }, wet: (x: number, z: number) -> boolean)
	pool.Probe.FilterDescendantsInstances = solid
	pool.Wet = wet
end

local function still(shard: Shard)
	if shard.Loose then
		shard.Loose = false
		shard.Part.Anchored, shard.Part.CanCollide = true, false
	end
end

local function landing(pool: Pool, origin: Vector3, velocity: Vector3): (number, boolean)
	local drop = math.max(0, origin.Y - floor)
	local life = (velocity.Y + math.sqrt(velocity.Y ^ 2 + 2 * pull * drop)) / pull
	local level, found = floor, false
	local x, z = origin.X + velocity.X * life, origin.Z + velocity.Z * life
	if pool.Afoot then
		local top = math.min(origin.Y, floor + 160)
		local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, floor - 12 - top, 0), pool.Probe)
		if hit and hit.Position.Y < origin.Y - 2 then
			level, found = hit.Position.Y, true
		end
	end
	local wet = pool.Wet
	if not found and wet and wet(x, z) then
		level = sea
	end
	if level ~= floor then
		drop = math.max(0, origin.Y - level)
		life = (velocity.Y + math.sqrt(velocity.Y ^ 2 + 2 * pull * drop)) / pull
	end
	return life, found
end

local function aim(at: Vector3, toward: Vector3): CFrame
	local steep = math.abs(toward.Y) > 0.98 * toward.Magnitude
	return CFrame.lookAlong(at, toward, if steep then Vector3.xAxis else Vector3.yAxis)
end

local function cue(pool: Pool, delay: number, kind: string, frame: CFrame, count: number, tint: Color3?)
	if #pool.Cues < 160 then
		table.insert(
			pool.Cues,
			{ At = pool.Clock + delay, Kind = kind, Frame = frame, Count = count, Tint = tint }
		)
	end
end

local function voice(pool: Pool, crash: boolean, volume: number, pitch: number)
	if volume < 0.03 then
		return
	end
	pool.Voice = pool.Voice % 3 + 1
	local audio = (if crash then pool.Crashes else pool.Thuds)[pool.Voice]
	audio.Volume, audio.PlaybackSpeed = math.min(volume, 1), pitch
	audio:Play()
end

local function strike(pool: Pool, at: Vector3, power: number): number
	local gap = (at - pool.Eye).Magnitude
	local near = math.clamp(1 - gap / 1500, 0, 1)
	local close = math.clamp(1 - gap / 500, 0, 1)
	pool.Jolt = math.max(pool.Jolt, power * near * near)
	pool.Murk = math.max(pool.Murk, math.min(1, power * close * close))
	return near
end

local function mark(pool: Pool, at: Vector3, seconds: number)
	local sites = pool.Sites
	if #sites >= 8 then
		local oldest = 1
		for index, site in sites do
			if site.Until < sites[oldest].Until then
				oldest = index
			end
		end
		table.remove(sites, oldest)
	end
	table.insert(sites, { At = at, Born = pool.Clock, Until = pool.Clock + seconds })
end

local function throw(
	pool: Pool,
	at: Vector3,
	toward: Vector3,
	count: number,
	wall: Color3,
	slow: number,
	fast: number,
	trail: boolean
)
	local random = pool.Random
	for _ = 1, math.round(count * pool.Bank.Scale) do
		local shard = pool.Shards[pool.Next]
		if not shard then
			return
		end
		pool.Next = pool.Next % #pool.Shards + 1
		local velocity = (toward + random:NextUnitVector() * 0.6).Unit * random:NextNumber(slow, fast)
			+ Vector3.yAxis * random:NextNumber(10, 60)
		local origin = CFrame.new(at + random:NextUnitVector() * 6)
			* CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
		still(shard)
		shard.Origin, shard.Velocity = origin, velocity
		shard.Axis, shard.Rate = random:NextUnitVector(), random:NextNumber(1.5, 5)
		shard.Age, shard.Busy = 0, true
		shard.Life, shard.Lands = landing(pool, origin.Position, velocity)
		shard.Part.Size =
			Vector3.new(random:NextNumber(2, 7), random:NextNumber(1.5, 5), random:NextNumber(2, 6))
		shard.Part.Color = wall
		shard.Part.Transparency = 0
		shard.Part.CFrame = origin
		shard.Trail:Clear()
		shard.Trail.Enabled = trail
	end
end

local function burst(
	pool: Pool,
	from: Vector3,
	to: Vector3,
	radius: number,
	amount: number,
	wall: Color3,
	shock: boolean
)
	local path = to - from
	local toward = if path.Magnitude > 0.5 then path.Unit else Vector3.yAxis
	local heavy = math.clamp(amount / 14, 0.35, 1.6)
	cue(pool, 0, "Flash", CFrame.new(to), 1)
	cue(pool, 0, "Dust", aim(to, toward), 5 * heavy)
	cue(pool, 0, "Chunks", aim(to, toward), 12 * heavy, wall)
	cue(pool, 0, "Glass", aim(to, toward), 8 * heavy)
	cue(pool, 0, "Sparks", aim(to, toward), 9 * heavy)
	cue(pool, 0.05, "Dust", aim(from, -toward), 3 * heavy)
	cue(pool, 0.05, "Glass", aim(from, -toward), 5 * heavy)
	cue(pool, 0.12, "Dust", aim(to + toward * radius * 0.6, toward), 3 * heavy)
	if shock then
		cue(pool, 0, "Blast", CFrame.new(to), 1)
	end
	throw(pool, to, toward, 3 * heavy, wall, 60, 150, true)
	if amount >= 6 then
		mark(pool, to, 25)
	end
	local near = strike(pool, to, 0.5 * heavy)
	voice(pool, false, 0.6 * near, pool.Random:NextNumber(0.62, 0.86))
	voice(pool, true, 0.3 * near * heavy, pool.Random:NextNumber(1.3, 1.8))
	if near > 0.8 then
		pool.Wake = 0.9
	end
end

local function edge(pool: Pool, piece: Piece): (Vector3, Vector3)
	local random = pool.Random
	local side, along = random:NextInteger(0, 3), random:NextNumber(-0.5, 0.5)
	if side % 2 == 0 then
		return Vector3.new(along * piece.Width, 0, (side - 1) * piece.Depth / 2), Vector3.new(0, 0, side - 1)
	end
	return Vector3.new((side - 2) * piece.Width / 2, 0, along * piece.Depth), Vector3.new(side - 2, 0, 0)
end

local function land(pool: Pool, piece: Piece)
	local center = Vector3.new(piece.Foot.X, piece.Rest, piece.Foot.Z)
	local mass = piece.Mass
	for index, corner in ring do
		local out = Vector3.new(corner.X, 0, corner.Y).Unit
		local at = center + Vector3.new(corner.X * piece.Width / 2, 5, corner.Y * piece.Depth / 2)
		if piece.Ground then
			cue(
				pool,
				index * 0.03,
				"Surge",
				aim(at + Vector3.yAxis * 24, out + Vector3.yAxis * 0.35),
				2 * mass
			)
		else
			cue(pool, index * 0.03, "Dust", aim(at, out + Vector3.yAxis * 0.2), 3 * mass)
		end
		cue(pool, index * 0.03, "Chunks", aim(at, out + Vector3.yAxis * 0.5), 6 * mass, piece.Wall)
	end
	if piece.Ground then
		cue(pool, 0, "Ring", aim(center + Vector3.yAxis * 2, Vector3.yAxis), 1)
		cue(pool, 0.15, "Paper", aim(center + Vector3.yAxis * 25, Vector3.yAxis), 14 * mass)
	end
	throw(pool, center + Vector3.yAxis * 8, Vector3.yAxis, 6 * mass, piece.Wall, 70, 170, true)
	local near = strike(pool, center, 0.7 + 0.5 * mass)
	voice(pool, true, (0.5 + 0.4 * mass) * near, pool.Random:NextNumber(0.36, 0.48))
end

local function shed(pool: Pool, piece: Piece, bottom: number)
	local at, out = edge(pool, piece)
	if piece.Landed then
		local level = Vector3.new(piece.Foot.X, piece.Rest + 4, piece.Foot.Z) + at
		if piece.Ground then
			cue(pool, 0, "Surge", aim(level + Vector3.yAxis * 24, out + Vector3.yAxis * 0.35), 1)
		else
			cue(pool, 0, "Dust", aim(level, out + Vector3.yAxis * 0.3), 2)
		end
		cue(pool, 0, "Chunks", aim(level, out + Vector3.yAxis * 0.7), 4, piece.Wall)
		return
	end
	local level = Vector3.new(piece.Foot.X, bottom, piece.Foot.Z) + at
	cue(pool, 0, "Chunks", aim(level, out - Vector3.yAxis * 0.4), 3, piece.Wall)
	cue(pool, 0, "Dust", aim(level, out), 1)
end

local function finish(pool: Pool, piece: Piece)
	local center = Vector3.new(piece.Foot.X, piece.Rest, piece.Foot.Z)
	cue(pool, 0, "Haze", aim(center + Vector3.yAxis * 18, Vector3.yAxis), 3 * piece.Mass)
	if piece.Ground then
		cue(pool, 0, "Surge", aim(center + Vector3.yAxis * 40, Vector3.yAxis), 2 * piece.Mass)
	end
	mark(pool, center + Vector3.yAxis * 8, 50)
	piece.Gone = true
	if piece.Part then
		piece.Part:Destroy()
	end
end

local function fall(pool: Pool, request: Fall)
	local random = pool.Random
	local base = request.Origin
	local ground = request.Rest < 3
	local turn = random:NextNumber(0, math.pi * 2)
	local piece: Piece = {
		Part = nil,
		Failed = false,
		Gone = false,
		Home = CFrame.identity,
		Foot = base + Vector3.yAxis * request.Low,
		Tall = request.High - request.Low,
		Width = request.Width,
		Depth = request.Depth,
		Rest = base.Y + request.Rest,
		Ground = ground,
		Mass = math.clamp((request.High - request.Low) * request.Width * request.Depth / 2.5e6, 0.4, 1.6),
		Wall = request.Wall,
		Fresh = request.Fresh,
		Held = 0,
		Age = -1,
		Beat = 0,
		Landed = false,
		Axis = Vector3.new(math.cos(turn), 0, math.sin(turn)),
		Lean = if ground then random:NextNumber(0.008, 0.03) else 0,
	}
	if request.Whole then
		local heart = base + Vector3.yAxis * request.High * 0.35
		cue(pool, 0, "Blast", CFrame.new(heart), 2)
		cue(pool, 0, "Flash", CFrame.new(heart), 1)
	end
	if #pool.Pieces >= 5 then
		land(pool, piece)
		finish(pool, piece)
		return
	end
	table.insert(pool.Pieces, piece)
	request.Carve(function(part)
		if piece.Gone then
			if part then
				part:Destroy()
			end
			return
		end
		if not part then
			piece.Failed = true
			return
		end
		piece.Part, piece.Home, piece.Tall = part, part.CFrame, part.Size.Y
		piece.Foot = part.Position - Vector3.yAxis * (part.Size.Y / 2)
		if not piece.Ground then
			part.Size *= Vector3.new(0.985, 1, 0.985)
		end
	end)
	for index = 1, 4 do
		local at, out = edge(pool, piece)
		cue(pool, index * 0.04, "Dust", aim(piece.Foot + at, out), 2)
	end
	voice(pool, true, 0.45 * strike(pool, piece.Foot, 0.3), 0.8)
end

local function sink(pool: Pool, piece: Piece, part: MeshPart, dt: number): boolean
	piece.Age += dt
	local age = piece.Age
	local drop = 0.5 * gravity * age * age
	local foot = piece.Foot
	local bottom = foot.Y - drop
	if bottom + piece.Tall <= piece.Rest - 2 or not part.Parent then
		return false
	end
	part.CFrame = CFrame.new(foot.X, foot.Y - drop, foot.Z)
		* CFrame.fromAxisAngle(piece.Axis, piece.Lean * math.min(age, 2.5) ^ 2)
		* CFrame.new(-foot)
		* piece.Home
	if not piece.Landed and bottom <= piece.Rest then
		piece.Landed = true
		land(pool, piece)
	end
	if age >= piece.Beat then
		piece.Beat = age + (if piece.Landed then 0.11 else 0.16)
		shed(pool, piece, bottom)
	end
	return true
end

local function topple(pool: Pool, dt: number)
	local pieces = pool.Pieces
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local part = piece.Part
		local alive = not piece.Failed
		if piece.Age >= 0 and part then
			alive = sink(pool, piece, part, dt)
		elseif alive then
			piece.Held += dt
			alive = part ~= nil or piece.Held < 2
			if part and (piece.Held > 0.9 or piece.Fresh()) then
				piece.Age = 0
			end
		end
		if not alive then
			if not piece.Landed then
				land(pool, piece)
			end
			finish(pool, piece)
			pieces[index] = pieces[#pieces]
			pieces[#pieces] = nil
		end
	end
end

local function tumble(pool: Pool, shard: Shard)
	local part = shard.Part
	local speed = shard.Velocity - Vector3.yAxis * (pull * shard.Life)
	shard.Loose = true
	if pool.Group == nil then
		pool.Group = PhysicsService:IsCollisionGroupRegistered(rubbleGroup)
	end
	if pool.Group then
		part.CollisionGroup = rubbleGroup
	end
	part.CustomPhysicalProperties = light
	part.CanCollide, part.Anchored = true, false
	part.AssemblyLinearVelocity = Vector3.new(speed.X * 0.45, math.max(speed.Y * -0.2, 0), speed.Z * 0.45)
	part.AssemblyAngularVelocity = shard.Axis * shard.Rate
end

local function hurl(pool: Pool, dt: number)
	local parts, frames = pool.Parts, pool.Frames
	table.clear(parts)
	table.clear(frames)
	for _, shard in pool.Shards do
		if not shard.Busy then
			continue
		end
		shard.Age += dt
		local age = shard.Age
		local rest = if shard.Lands then settled else 0
		if age >= shard.Life + rest + fade then
			shard.Busy = false
			shard.Part.Transparency = 1
			still(shard)
			table.insert(parts, shard.Part)
			table.insert(frames, parked)
		elseif age > shard.Life + rest then
			shard.Part.Transparency = (age - shard.Life - rest) / fade
		elseif age > shard.Life then
			if shard.Trail.Enabled then
				shard.Trail.Enabled = false
			end
			if shard.Lands and not shard.Loose then
				tumble(pool, shard)
			end
		else
			table.insert(parts, shard.Part)
			table.insert(
				frames,
				CFrame.new(
					shard.Origin.Position + shard.Velocity * age - Vector3.yAxis * (0.5 * pull * age * age)
				)
					* CFrame.fromAxisAngle(shard.Axis, shard.Rate * age)
					* shard.Origin.Rotation
			)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function smoulder(pool: Pool)
	local sites, eye, clock = pool.Sites, pool.Eye, pool.Clock
	for index = #sites, 1, -1 do
		if sites[index].Until < clock then
			table.remove(sites, index)
		end
	end
	table.sort(sites, function(a, b)
		return (a.At - eye).Magnitude < (b.At - eye).Magnitude
	end)
	local shown = Pace.Tier()
	for slot = 1, 3 do
		local site = sites[slot]
		local plume: CFrame?, flame: CFrame? = nil, nil
		if site and slot <= shown and (site.At - eye).Magnitude < 1100 then
			plume = aim(site.At, Vector3.yAxis)
			if clock - site.Born < 22 then
				flame = aim(site.At - Vector3.yAxis * 3, Vector3.yAxis)
			end
		end
		Effects.Stream(pool.Bank, "Plume", slot, plume)
		Effects.Stream(pool.Bank, "Fire", slot, flame)
		Effects.Stream(pool.Bank, "Embers", slot, flame)
	end
end

local function later(pool: Pool, run: () -> ())
	if #pool.Queue - pool.Head < 40 then
		table.insert(pool.Queue, run)
	end
end

function Collapse.Burst(
	pool: Pool,
	from: Vector3,
	to: Vector3,
	radius: number,
	amount: number,
	wall: Color3,
	shock: boolean
)
	later(pool, function()
		burst(pool, from, to, radius, amount, wall, shock)
	end)
end

function Collapse.Fall(pool: Pool, request: Fall)
	later(pool, function()
		fall(pool, request)
	end)
end

function Collapse.Puff(pool: Pool, kind: string, frame: CFrame, count: number, tint: Color3?, delay: number?)
	cue(pool, delay or 0, kind, frame, count, tint)
end

function Collapse.Wound(pool: Pool, at: Vector3, toward: Vector3, power: number)
	local frame = aim(at, toward)
	pool.Murk = math.max(pool.Murk, Planet.BreachMurk * power)
	cue(pool, 0.05, "Glass", frame, 6 * power)
	cue(pool, 0.12, "Dust", frame, 3 * power)
	cue(pool, 0.3, "Paper", frame, 4 * power)
	cue(pool, 0.5, "Dust", frame, 2 * power)
end

function Collapse.Hurl(pool: Pool, at: Vector3, toward: Vector3, count: number, wall: Color3, speed: number)
	throw(pool, at, toward, count, wall, speed * 0.6, speed * 1.15, false)
end

function Collapse.Shock(pool: Pool, at: Vector3, radius: number)
	cue(pool, 0, "Flash", CFrame.new(at), 1)
	if at.Y - floor < radius then
		cue(pool, 0, "Ring", aim(Vector3.new(at.X, floor + 2, at.Z), Vector3.yAxis), 1)
	end
end

function Collapse.Splash(pool: Pool, at: Vector3, reach: number)
	cue(pool, 0, "Splash", aim(at, Vector3.yAxis), 10)
	for index = 1, 6 do
		local turn = index * math.pi / 3
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		cue(pool, 0.05 + index * 0.03, "Spray", aim(at + out * reach, out + Vector3.yAxis * 1.4), 7)
	end
end

function Collapse.Skim(pool: Pool, at: Vector3?, rate: number)
	Effects.Stream(pool.Bank, "Skim", 1, if at then aim(at, Vector3.yAxis) else nil, rate)
end

function Collapse.Update(pool: Pool, dt: number, eye: Vector3, hero: Vector3)
	pool.Clock += dt
	pool.Eye = eye
	Effects.Step(pool.Bank)
	local queue = pool.Queue
	for _ = 1, 3 do
		if pool.Head >= #queue then
			break
		end
		pool.Head += 1
		queue[pool.Head]()
	end
	if pool.Head > 0 and pool.Head >= #queue then
		table.clear(queue)
		pool.Head = 0
	end
	local cues = pool.Cues
	for index = #cues, 1, -1 do
		local item = cues[index]
		if
			item.At <= pool.Clock
			and Effects.Burst(pool.Bank, item.Kind, item.Frame, item.Count, item.Tint)
		then
			cues[index] = cues[#cues]
			cues[#cues] = nil
		end
	end
	topple(pool, dt)
	hurl(pool, dt)
	pool.Murk *= math.exp(-dt / 5)
	if pool.Wake > 0 then
		pool.Wake -= dt
		Effects.Stream(pool.Bank, "Wake", 1, if pool.Wake > 0 then CFrame.new(hero) else nil, 45 * pool.Wake)
	end
	pool.Tick += dt
	if pool.Tick >= 0.5 then
		pool.Tick = 0
		smoulder(pool)
	end
end

function Collapse.Destroy(pool: Pool)
	pool.Root:Destroy()
end

return Collapse
