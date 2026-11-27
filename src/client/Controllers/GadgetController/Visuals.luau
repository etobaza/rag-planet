--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Config.Gadgets)
local Gadgets = require(ReplicatedStorage.Sandbox.Gadgets)
local Images = require(ReplicatedStorage.Assets.Images)
local Types = require(script.Parent.Types)

type State = Types.State

local Visuals = {}
local far = CFrame.new(0, -1e5, 0)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
local idleCap = 12
local glowCap = 6
local solid = NumberSequence.new(0)
local fade = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.05),
	NumberSequenceKeypoint.new(0.8, 0.25),
	NumberSequenceKeypoint.new(1, 0.7),
})

local function attachment(name: string): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.Parent = workspace.Terrain
	return made
end

local function beam(from: Attachment, to: Attachment, parent: Instance): Beam
	local made = Instance.new("Beam")
	made.Attachment0, made.Attachment1 = from, to
	made.FaceCamera = true
	made.LightEmission = 1
	made.LightInfluence = 0
	made.Brightness = 2
	made.Segments = 1
	made.Enabled = false
	made.Parent = parent
	return made
end

function Visuals.Ray(state: State, key: string): Types.Ray
	local ray = table.remove(state.IdleRays)
	if not ray then
		local from, to = attachment("RayFrom"), attachment("RayTo")
		ray = {
			From = from,
			To = to,
			Main = beam(from, to, state.Folder),
			Core = beam(from, to, state.Folder),
			Key = "",
			Width = 0.4,
			Electric = false,
		}
	end
	local made = ray :: Types.Ray
	local spec = Gadgets.Beams[key] or Gadgets.Beams.Laser
	local color, width, kind = spec.Color, spec.Width, spec.Kind
	local main, core = made.Main, made.Core
	made.Key, made.Width, made.Electric = key, width, kind == 2
	main.Color = ColorSequence.new(color)
	main.Width0, main.Width1 = width * 0.6, width
	main.Transparency = if kind == 3 then solid else fade
	main.LightEmission = if kind == 3 then 0 else 1
	main.LightInfluence = if kind == 3 then 1 else 0
	main.Texture = if kind == 2
		then Images.Effects.LightningBeam
		elseif kind == 0 then Images.Effects.SmokeTrail
		else ""
	main.TextureMode = Enum.TextureMode.Wrap
	main.TextureLength = 4
	main.TextureSpeed = if kind == 2 then 3 else 1.5
	main.Segments = if kind == 2 then 8 else 1
	main.Enabled = true
	core.Color = ColorSequence.new(Color3.new(1, 1, 1))
	core.Width0, core.Width1 = width * 0.3, width * 0.3
	core.Transparency = fade
	core.Texture = ""
	core.Enabled = kind == 1
	return made
end

function Visuals.Aim(ray: Types.Ray, from: Vector3, to: Vector3, now: number)
	ray.From.Position = from
	ray.To.Position = to
	if ray.Electric then
		local wobble = math.noise(now * 9, ray.Width) * 2
		ray.Main.CurveSize0, ray.Main.CurveSize1 = wobble, -wobble * 0.6
		ray.Main.Width1 = ray.Width * (0.7 + 0.6 * math.abs(math.noise(now * 13, 3.1)))
	end
end

function Visuals.Free(state: State, ray: Types.Ray?)
	if not ray then
		return
	end
	ray.Main.Enabled = false
	ray.Core.Enabled = false
	if #state.IdleRays < idleCap then
		table.insert(state.IdleRays, ray)
	else
		ray.Main:Destroy()
		ray.Core:Destroy()
		ray.From:Destroy()
		ray.To:Destroy()
	end
end

function Visuals.Segment(state: State, from: Vector3, to: Vector3, width: number, color: Color3): BasePart?
	if state.Segments >= Config.Lightning.Segments then
		return nil
	end
	local part = table.remove(state.IdleSegments)
	if not part then
		local made = Instance.new("Part")
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
		made.CastShadow = false
		made.Material = Enum.Material.Neon
		made.Name = "Bolt"
		part = made
	end
	local segment = part :: BasePart
	local length = (to - from).Magnitude
	segment.Size = Vector3.new(width, width, length)
	segment.CFrame = CFrame.lookAt((from + to) * 0.5, to)
	segment.Color = color
	segment.Transparency = 0
	segment.Parent = state.Folder
	state.Segments += 1
	return segment
end

function Visuals.Unsegment(state: State, part: BasePart)
	part.Parent = nil
	state.Segments -= 1
	table.insert(state.IdleSegments, part)
end

function Visuals.Ball(
	state: State,
	color: Color3,
	size: Vector3,
	shape: Enum.PartType,
	material: Enum.Material
): BasePart
	local part = table.remove(state.IdleBalls)
	if not part then
		local made = Instance.new("Part")
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
		made.CastShadow = false
		made.Name = "Flight"
		part = made
	end
	local ball = part :: Part
	ball.Shape = shape
	ball.Size = size
	ball.Color = color
	ball.Material = material
	ball.Transparency = 0
	ball.Parent = state.Folder
	return ball
end

function Visuals.Unball(state: State, part: BasePart)
	part.Parent = nil
	part.CFrame = far
	if #state.IdleBalls < 24 then
		table.insert(state.IdleBalls, part)
	else
		part:Destroy()
	end
end

function Visuals.Fly(
	state: State,
	part: BasePart,
	position: Vector3,
	velocity: Vector3,
	fall: number,
	life: number,
	spin: number
)
	if #state.Flights >= 24 then
		local oldest = table.remove(state.Flights, 1)
		if oldest then
			Visuals.Unball(state, oldest.Part)
		end
	end
	part.CFrame = CFrame.lookAlong(position, if velocity.Magnitude > 0.01 then velocity else Vector3.zAxis)
	table.insert(state.Flights, {
		Part = part,
		Position = position,
		Velocity = velocity,
		Age = 0,
		Life = life,
		Fall = fall,
		Spin = spin,
	})
end

function Visuals.Ring(state: State, frame: CFrame, from: number, to: number, life: number, color: Color3)
	if #state.Rings >= 16 then
		return
	end
	local part = table.remove(state.IdleRings)
	if not part then
		local made = Instance.new("Part")
		made.Shape = Enum.PartType.Cylinder
		made.Anchored, made.CanCollide, made.CanQuery, made.CanTouch = true, false, false, false
		made.CastShadow = false
		made.Material = Enum.Material.Neon
		made.Name = "Ring"
		part = made
	end
	local ring = part :: BasePart
	ring.Color = color
	ring.Parent = state.Folder
	table.insert(state.Rings, {
		Part = ring,
		Born = state.Now,
		Life = life,
		From = from,
		To = to,
		Frame = frame * CFrame.Angles(0, math.pi / 2, 0),
	})
end

function Visuals.Glow(state: State, model: Instance, color: Color3, seconds: number)
	for _, glow in state.Glows do
		if glow.Highlight.Adornee == model then
			glow.Highlight.FillColor = color
			glow.Until = state.Now + seconds
			return
		end
	end
	if #state.Glows >= glowCap then
		return
	end
	local highlight = table.remove(state.IdleGlows) or Instance.new("Highlight")
	highlight.FillColor = color
	highlight.OutlineColor = color
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 0.4
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = model
	highlight.Parent = state.Folder
	table.insert(state.Glows, { Highlight = highlight, Until = state.Now + seconds })
end

function Visuals.Flash(state: State, peak: number, seconds: number)
	if
		peak
		>= state.FlashPeak
			* math.clamp((state.FlashUntil - state.Now) / math.max(state.FlashLength, 0.01), 0, 1)
	then
		state.FlashPeak, state.FlashLength, state.FlashUntil = peak, seconds, state.Now + seconds
	end
end

local function flights(state: State, dt: number)
	local list = state.Flights
	for index = #list, 1, -1 do
		local flight = list[index]
		flight.Age += dt
		local velocity = flight.Velocity - Vector3.yAxis * flight.Fall * dt
		local step = (flight.Velocity + velocity) * 0.5 * dt
		local hit = if step.Magnitude > 0 then workspace:Raycast(flight.Position, step, params) else nil
		flight.Velocity = velocity
		if hit or flight.Age >= flight.Life then
			table.remove(list, index)
			Visuals.Unball(state, flight.Part)
			continue
		end
		flight.Position += step
		local look = if velocity.Magnitude > 0.01 then velocity.Unit else Vector3.zAxis
		flight.Part.CFrame = CFrame.lookAlong(flight.Position, look)
			* CFrame.Angles(0, 0, flight.Age * flight.Spin)
	end
end

local function rings(state: State)
	local list = state.Rings
	for index = #list, 1, -1 do
		local ring = list[index]
		local t = (state.Now - ring.Born) / ring.Life
		if t >= 1 then
			table.remove(list, index)
			ring.Part.Parent = nil
			table.insert(state.IdleRings, ring.Part)
			continue
		end
		local eased = 1 - (1 - t) ^ 3
		local radius = ring.From + (ring.To - ring.From) * eased
		ring.Part.Size = Vector3.new(0.15, radius * 2, radius * 2)
		ring.Part.CFrame = ring.Frame
		ring.Part.Transparency = 0.35 + 0.65 * t
	end
end

local function bolts(state: State)
	local list = state.Bolts
	for index = #list, 1, -1 do
		local bolt = list[index]
		local age = state.Now - bolt.Born
		if age >= bolt.Life then
			table.remove(list, index)
			for _, part in bolt.Parts do
				Visuals.Unsegment(state, part)
			end
			continue
		end
		local reflash = (age > 0.1 and age < 0.13) or (age > 0.19 and age < 0.22)
		local alpha = if reflash then 0 else math.clamp(age / bolt.Life, 0, 1) ^ 0.6
		for slot, part in bolt.Parts do
			local visible = age >= (bolt.Width[slot] or 0)
			part.Transparency = if visible then alpha else 1
		end
	end
end

local function glows(state: State)
	local list = state.Glows
	for index = #list, 1, -1 do
		local glow = list[index]
		local left = glow.Until - state.Now
		if left <= 0 then
			table.remove(list, index)
			glow.Highlight.Adornee = nil
			glow.Highlight.Parent = nil
			table.insert(state.IdleGlows, glow.Highlight)
		elseif left < 0.3 then
			glow.Highlight.FillTransparency = 1 - left / 0.3 * 0.45
		end
	end
end

local function flash(state: State)
	local left = state.FlashUntil - state.Now
	local brightness = if left > 0 then state.FlashPeak * (left / state.FlashLength) ^ 2 else 0
	if state.Flash.Brightness ~= brightness then
		state.Flash.Brightness = brightness
		state.Flash.Enabled = brightness > 0
	end
end

function Visuals.Step(state: State, dt: number)
	if #state.Flights > 0 then
		local character = state.Player.Character
		params.FilterDescendantsInstances = if character
			then { state.Folder, character }
			else { state.Folder }
		flights(state, dt)
	end
	if #state.Rings > 0 then
		rings(state)
	end
	if #state.Bolts > 0 then
		bolts(state)
	end
	if #state.Glows > 0 then
		glows(state)
	end
	if state.FlashUntil > state.Now - 0.1 then
		flash(state)
	end
end

function Visuals.Clear(state: State)
	for _, flight in state.Flights do
		flight.Part:Destroy()
	end
	for _, ring in state.Rings do
		ring.Part:Destroy()
	end
	for _, bolt in state.Bolts do
		for _, part in bolt.Parts do
			part:Destroy()
		end
	end
	for _, glow in state.Glows do
		glow.Highlight:Destroy()
	end
	table.clear(state.Flights)
	table.clear(state.Rings)
	table.clear(state.Bolts)
	table.clear(state.Glows)
end

return Visuals
