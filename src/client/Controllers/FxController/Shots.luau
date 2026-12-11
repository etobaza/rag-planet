--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Ballistics = require(ReplicatedStorage.Sandbox.Ballistics)
local Combat = require(ReplicatedStorage.Sandbox.Combat)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Cues = require(script.Parent.Cues)
local Emitters = require(script.Parent.Emitters)
local Pieces = require(script.Parent.Pieces)
local Shapes = require(script.Parent.Shapes)
local Stuck = require(script.Parent.Stuck)
local Types = require(script.Parent.Types)

type Context = Types.Context
type Flight = Types.Flight

export type BeamStyle = "Laser" | "Water" | "Line" | "Freeze" | "Zap" | "Tether" | "Heal"

local Shots = {}
local streakSpeed = 1100
local streakLength = 5
local boltLife = 0.08
local boltFade = 0.12
local lightLife = 0.05
local maxFlights = 24
local maxStreaks = 32
local maxBolts = 64
local maxTrails = 6
local thrust = 160
local thrustCap = 180
local loopSpin = 25
local homeLift = Vector3.new(0, 1.2, 0)
local thrusted: { [string]: boolean } = { Rocket = true, Fireworks = true }
local random = Random.new()
local tracerColor = Color3.fromRGB(255, 222, 150)
local boltColor = Color3.fromRGB(196, 228, 255)
local flashColor = Color3.fromRGB(255, 214, 150)
local fireKeys: { [string]: string } = {}
local muzzleScale: { [string]: number } = {
	Pistol = 0.8,
	Revolver = 1.1,
	Rifle = 1,
	Shotgun = 1.3,
	Sniper = 1.45,
	Minigun = 1,
	HandCannon = 1.6,
	NailGun = 0.45,
	Rocket = 1.4,
	Crossbow = 0.4,
	Bow = 0.3,
	Harpoon = 0.7,
	Slingshot = 0.3,
	Fireworks = 1,
}
local ejects: { [string]: string } = {
	Pistol = "Casing",
	Rifle = "Casing",
	Sniper = "Casing",
	Minigun = "Casing",
	Shotgun = "Shell",
}
type Look = { Width: number, Color: Color3, Glow: number, Texture: string }

local function look(width: number, color: Color3, glow: number, texture: string): Look
	return table.freeze({ Width = width, Color = color, Glow = glow, Texture = texture })
end

local beamStyles: { [BeamStyle]: Look } = {
	Laser = look(0.12, Color3.fromRGB(170, 240, 255), 1, ""),
	Water = look(0.35, Color3.fromRGB(200, 228, 240), 0.2, Images.Effects.DustBeam),
	Line = look(0.04, Color3.fromRGB(220, 226, 230), 0, ""),
	Freeze = look(0.3, Color3.fromRGB(190, 225, 245), 0.6, Images.Effects.DustBeam),
	Zap = look(0.6, Color3.fromRGB(170, 210, 255), 1, Images.Effects.LightningBeam),
	Tether = look(0.08, Color3.fromRGB(150, 120, 80), 0, ""),
	Heal = look(0.25, Color3.fromRGB(150, 240, 180), 0.8, Images.Effects.SparkleBeam),
}

function Shots.New(): Types.Shots
	return {
		Flying = {},
		Streaks = {},
		Bolts = {},
		IdleStreaks = {},
		IdleBolts = {},
		Lights = {},
		LightUntil = {},
		LightNext = 1,
		Shapes = {},
		Trails = {},
		Beams = {},
		Clinks = {},
		Moved = {},
		Frames = {},
	}
end

function Shots.FireKey(key: string): string
	local cached = fireKeys[key]
	if not cached then
		cached = "Gun/" .. key
		fireKeys[key] = cached
	end
	return cached
end

local function neon(color: Color3): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	return part
end

function Shots.Flash(context: Context, position: Vector3, range: number, brightness: number)
	local state = context.Shots
	local index = state.LightNext
	state.LightNext = index % 4 + 1
	local light = state.Lights[index]
	if not light then
		local holder = Instance.new("Attachment")
		holder.Name = "Flash"
		holder.Parent = workspace.Terrain
		local made = Instance.new("PointLight")
		made.Shadows = false
		made.Color = flashColor
		made.Enabled = false
		made.Parent = holder
		state.Lights[index] = made
		light = made
	end
	local holder = light.Parent :: Attachment
	holder.WorldPosition = position
	light.Range = range
	light.Brightness = brightness
	light.Enabled = true
	state.LightUntil[index] = context.Now + lightLife
end

function Shots.Muzzle(context: Context, position: Vector3, direction: Vector3, key: string)
	if (position - context.Eye).Magnitude > 900 then
		return
	end
	local aim = if direction.Magnitude > 0.01 then direction.Unit else Vector3.zAxis
	local frame = CFrame.lookAt(position, position + aim)
	local scale = muzzleScale[key] or 1
	if (position - context.Eye).Magnitude < 70 then
		Emitters.Burst(context, "MuzzleNear", frame, 1, scale)
		Emitters.Burst(context, "GunSmoke", frame, 2, scale)
	else
		Emitters.Burst(context, "MuzzleFar", frame, 1, scale)
	end
	if scale >= 0.8 then
		Shots.Flash(context, position + aim * 0.5, 8 + 6 * scale, 2 + scale)
	end
	context.Audio:Play(Shots.FireKey(key), position)
	local eject = ejects[key]
	if eject then
		local right = aim:Cross(Vector3.yAxis)
		right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis
		local velocity = right * random:NextNumber(8, 12)
			+ Vector3.yAxis * random:NextNumber(6, 10)
			+ aim * random:NextNumber(-1, 1)
		local from = position - aim * 0.6 + right * 0.2
		if Pieces.Spawn(context, eject, from, velocity, 20) then
			table.insert(
				context.Shots.Clinks,
				{ At = context.Now + random:NextNumber(0.35, 0.5), Position = from }
			)
		end
	end
end

function Shots.Tracer(context: Context, from: Vector3, to: Vector3, _key: string)
	local state = context.Shots
	local offset = to - from
	local travel = offset.Magnitude
	if travel < 1 or #state.Streaks >= maxStreaks then
		return
	end
	if (from - context.Eye).Magnitude > 700 and (to - context.Eye).Magnitude > 700 then
		return
	end
	local part = table.remove(state.IdleStreaks) or neon(tracerColor)
	local length = math.min(streakLength, travel)
	part.Size = Vector3.new(0.07, 0.07, length)
	part.Transparency = 0.15
	part.CFrame = CFrame.lookAt(from + offset.Unit * (length * 0.5), to)
	part.Parent = context.Folder
	table.insert(state.Streaks, {
		Part = part,
		From = from,
		Direction = offset.Unit,
		Length = length,
		Travel = travel,
		Age = 0,
	})
end

function Shots.Bolt(context: Context, from: Vector3, to: Vector3)
	local state = context.Shots
	local offset = to - from
	local distance = offset.Magnitude
	if distance < 0.5 then
		return
	end
	local count = math.clamp(math.round(distance / 4), 4, 14)
	local side = offset.Unit:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	local lift = side:Cross(offset.Unit)
	local jitter = math.min(distance * 0.06, 3)
	local previous = from
	for index = 1, count do
		if #state.Bolts >= maxBolts then
			break
		end
		local point = if index == count
			then to
			else from
				+ offset * (index / count)
				+ side * random:NextNumber(-jitter, jitter)
				+ lift * random:NextNumber(-jitter, jitter)
		local part = table.remove(state.IdleBolts) or neon(boltColor)
		local span = (point - previous).Magnitude
		local width = random:NextNumber(0.1, 0.2)
		part.Size = Vector3.new(width, width, span)
		part.Transparency = 0
		part.CFrame = CFrame.lookAt((previous + point) * 0.5, point)
		part.Parent = context.Folder
		table.insert(state.Bolts, { Part = part, Until = context.Now + boltLife })
		previous = point
	end
	local hit = CFrame.new(to)
	Emitters.Burst(context, "Arc", hit, 2, 1.2)
	Emitters.Burst(context, "ArcSparks", hit, 10)
	Shots.Flash(context, to, 16, 3)
	context.Audio:Play(if distance > 40 then Cues.Thunder else Cues.Zap, to)
end

local function land(context: Context, flight: Flight, result: RaycastResult)
	local spec = Shapes.Spec(flight.Key)
	local shape = flight.Shape
	flight.Shape = nil
	if not shape then
		return
	end
	if spec.Group and result.Instance:IsA("BasePart") then
		local direction = if flight.Velocity.Magnitude > 0.01 then flight.Velocity.Unit else -result.Normal
		Stuck.Lodge(context, shape, spec, result.Instance, result.Position, direction)
	else
		Shapes.Give(context, shape)
	end
end

local function finish(context: Context, index: number)
	local flying = context.Shots.Flying
	local flight = flying[index]
	flying[index] = flying[#flying]
	flying[#flying] = nil
	for _, slot in flight.Streams do
		Emitters.Free(context, slot)
	end
	if flight.Shape then
		Shapes.Give(context, flight.Shape)
	end
end

local function circle(flight: Flight, loop: Types.Loop, dt: number): boolean
	flight.Age += dt
	local t = math.min(flight.Age / loop.Duration, 1)
	local home = flight.Home
	local root = home and home.PrimaryPart
	local back = if root then root.Position + homeLift else loop.Origin
	local at = Combat.Boomerang(loop.Origin, loop.Forward, loop.Right, loop.Distance, loop.Width, t, back)
	flight.Velocity = (at - flight.Position) / math.max(dt, 1e-3)
	flight.Position = at
	return t < 1
end

local function boost(flight: Flight, dt: number): Vector3
	local velocity = flight.Velocity
	local speed = velocity.Magnitude
	if flight.Thrust and speed > 0.1 and speed < thrustCap then
		return velocity.Unit * math.min(thrustCap, speed + thrust * dt)
	end
	return velocity
end

local function advance(context: Context, flight: Flight, dt: number): boolean
	local loop = flight.Loop
	if loop then
		return circle(flight, loop, dt)
	end
	local from = flight.Position
	local to, velocity = Ballistics.Step(from, boost(flight, dt), dt, flight.Key)
	local delta = to - from
	local result = if delta.Magnitude > 0 then workspace:Raycast(from, delta, flight.Params) else nil
	flight.Age += dt
	if flight.Stop and flight.Stop(from, if result then result.Position else to) then
		return false
	end
	if result and flight.Fuse > 0 then
		local normal = result.Normal
		flight.Position = result.Position + normal * 0.6
		flight.Velocity = (velocity - 1.6 * velocity:Dot(normal) * normal) * 0.45
	elseif result then
		flight.Velocity = velocity
		land(context, flight, result)
		return false
	else
		flight.Position, flight.Velocity = to, velocity
	end
	if flight.Fuse > 0 and flight.Age >= flight.Fuse then
		return false
	end
	return flight.Age <= 8
end

function Shots.Projectile(
	context: Context,
	key: string,
	origin: Vector3,
	velocity: Vector3,
	skip: number,
	ignore: Instance?,
	stop: ((from: Vector3, to: Vector3) -> Vector3?)?
)
	local state = context.Shots
	if #state.Flying >= (if context.Settings.Low then maxFlights // 2 else maxFlights) then
		finish(context, 1)
	end
	local spec = Shapes.Spec(key)
	local tool = Tools.ByKey[key]
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = if ignore then { ignore, context.Folder } else { context.Folder }
	local shape = Shapes.Take(context, key)
	shape.Root.CFrame = if velocity.Magnitude > 0.1
		then CFrame.lookAt(origin, origin + velocity)
		else CFrame.new(origin)
	local flight: Flight = {
		Key = key,
		Shape = shape,
		Position = origin,
		Velocity = velocity,
		Age = 0,
		Fuse = if tool then tool.Fuse else 0,
		Turn = CFrame.identity,
		Spin = spec.Spin,
		Faces = spec.Faces,
		Params = params,
		Streams = {},
		Loop = nil,
		Home = if ignore and ignore:IsA("Model") then ignore else nil,
		Thrust = thrusted[key] == true,
		Stop = stop,
	}
	if key == "Boomerang" and tool and velocity.Magnitude > 1 then
		local forward = velocity.Unit
		local right = forward:Cross(Vector3.yAxis)
		local distance = velocity.Magnitude
		local width, length = Combat.Loop(distance, tool.Range)
		flight.Loop = {
			Origin = origin,
			Forward = forward,
			Right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis,
			Distance = distance,
			Width = width,
			Duration = length / math.max(tool.Speed, 1),
		}
	end
	if spec.Tail then
		local tail = CFrame.new(0, 0, spec.Tail)
		table.insert(flight.Streams, Emitters.Hold(context, "Trail", shape.Root, tail))
		if spec.Fire then
			table.insert(flight.Streams, Emitters.Hold(context, "TrailFire", shape.Root, tail))
		end
	end
	local alive = true
	local remaining = math.clamp(skip, 0, 0.5)
	while remaining > 0 and alive do
		local dt = math.min(remaining, 1 / 30)
		remaining -= dt
		alive = advance(context, flight, dt)
	end
	table.insert(state.Flying, flight)
	if not alive then
		finish(context, #state.Flying)
	end
end

local function pose(flight: Flight, dt: number): CFrame
	local position = flight.Position
	if flight.Faces and flight.Velocity.Magnitude > 0.1 then
		return CFrame.lookAt(position, position + flight.Velocity)
	end
	if flight.Loop then
		flight.Turn *= CFrame.Angles(0, loopSpin * dt, 0)
	elseif flight.Spin > 0 then
		flight.Turn *= CFrame.Angles(flight.Spin * dt, flight.Spin * dt * 0.37, 0)
	end
	return CFrame.new(position) * flight.Turn
end

local function fly(context: Context, dt: number)
	local state = context.Shots
	local flying = state.Flying
	local moved, frames = state.Moved, state.Frames
	local count = 0
	for index = #flying, 1, -1 do
		local flight = flying[index]
		if not flight.Shape or not advance(context, flight, dt) then
			finish(context, index)
			continue
		end
		count += 1
		moved[count] = (flight.Shape :: Types.Shape).Root
		frames[count] = pose(flight, dt)
	end
	for index = #moved, count + 1, -1 do
		moved[index] = nil
		frames[index] = nil
	end
	if count > 0 then
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function streaks(context: Context, dt: number)
	local state = context.Shots
	local list = state.Streaks
	for index = #list, 1, -1 do
		local streak = list[index]
		streak.Age += dt
		local head = streak.Age * streakSpeed
		if head - streak.Length >= streak.Travel then
			streak.Part.Parent = nil
			table.insert(state.IdleStreaks, streak.Part)
			list[index] = list[#list]
			list[#list] = nil
			continue
		end
		local center =
			math.clamp(head - streak.Length * 0.5, streak.Length * 0.5, streak.Travel - streak.Length * 0.5)
		local point = streak.From + streak.Direction * center
		streak.Part.CFrame = CFrame.lookAt(point, point + streak.Direction)
	end
end

local function bolts(context: Context)
	local state = context.Shots
	local list = state.Bolts
	local now = context.Now
	for index = #list, 1, -1 do
		local spark = list[index]
		local over = now - spark.Until
		if over >= boltFade then
			spark.Part.Parent = nil
			table.insert(state.IdleBolts, spark.Part)
			list[index] = list[#list]
			list[#list] = nil
		elseif over > 0 then
			spark.Part.Transparency = over / boltFade
		end
	end
end

local function lights(context: Context)
	local state = context.Shots
	for index, light in state.Lights do
		if light.Enabled and context.Now >= state.LightUntil[index] then
			light.Enabled = false
		end
	end
	local clinks = state.Clinks
	for index = #clinks, 1, -1 do
		local clink = clinks[index]
		if context.Now >= clink.At then
			context.Audio:Play(Cues.Casing, clink.Position, 0.45)
			clinks[index] = clinks[#clinks]
			clinks[#clinks] = nil
		end
	end
end

function Shots.Trail(context: Context, part: BasePart, color: Color3?): () -> ()
	local state = context.Shots
	local trail = table.remove(state.Trails)
	if not trail then
		local made = Instance.new("Trail")
		made.Lifetime = 0.18
		made.MinLength = 0.05
		made.FaceCamera = true
		made.LightEmission = 0.3
		made.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		made.WidthScale =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "Trail0", "Trail1"
		made.Attachment0, made.Attachment1 = a0, a1
		trail = made
	end
	local used = trail :: Trail
	local a0, a1 = used.Attachment0 :: Attachment, used.Attachment1 :: Attachment
	local size = part.Size
	local axis = if size.Y >= size.X and size.Y >= size.Z
		then Vector3.yAxis * size.Y
		elseif size.X >= size.Z then Vector3.xAxis * size.X
		else Vector3.zAxis * size.Z
	a0.Position, a1.Position = axis * 0.05, axis * 0.48
	a0.Parent, a1.Parent = part, part
	used.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	used.Parent = part
	used.Enabled = true
	local done = false
	return function()
		if done then
			return
		end
		done = true
		if used.Parent == nil or a0.Parent == nil then
			return
		end
		used.Enabled = false
		used.Parent, a0.Parent, a1.Parent = nil, nil, nil
		if #state.Trails < maxTrails then
			table.insert(state.Trails, used)
		end
	end
end

function Shots.Beam(context: Context, from: Attachment, to: Attachment, style: BeamStyle): () -> ()
	local state = context.Shots
	local beam = table.remove(state.Beams) or Instance.new("Beam")
	local chosen = beamStyles[style]
	beam.Width0 = chosen.Width
	beam.Width1 = chosen.Width
	beam.Color = ColorSequence.new(chosen.Color)
	beam.LightEmission = chosen.Glow
	beam.LightInfluence = 1 - chosen.Glow
	beam.Texture = chosen.Texture
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 4
	beam.TextureSpeed = if chosen.Texture == "" then 0 else 2
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Parent = from
	beam.Enabled = true
	local done = false
	return function()
		if done then
			return
		end
		done = true
		if beam.Parent == nil then
			return
		end
		beam.Enabled = false
		beam.Attachment0, beam.Attachment1 = nil, nil
		beam.Parent = nil
		if #state.Beams < 8 then
			table.insert(state.Beams, beam)
		end
	end
end

function Shots.Step(context: Context, dt: number)
	fly(context, dt)
	streaks(context, dt)
	bolts(context)
	lights(context)
end

function Shots.Clear(context: Context)
	local state = context.Shots
	for index = #state.Flying, 1, -1 do
		finish(context, index)
	end
	for _, streak in state.Streaks do
		streak.Part:Destroy()
	end
	for _, spark in state.Bolts do
		spark.Part:Destroy()
	end
	for _, list in { state.IdleStreaks, state.IdleBolts } do
		for _, part in list do
			part:Destroy()
		end
	end
	for _, light in state.Lights do
		(light.Parent :: Instance):Destroy()
	end
	for _, shapes in state.Shapes do
		for _, shape in shapes do
			shape.Model:Destroy()
		end
	end
	table.clear(state.Streaks)
	table.clear(state.Bolts)
	table.clear(state.IdleStreaks)
	table.clear(state.IdleBolts)
	table.clear(state.Lights)
	table.clear(state.Shapes)
	table.clear(state.Clinks)
end

return table.freeze(Shots)
