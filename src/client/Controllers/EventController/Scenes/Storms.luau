--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Grade = require(script.Parent.Parent.Grade)
local Kit = require(script.Parent.Parent.Kit)
local Stage = require(script.Parent.Parent.Stage)
local Types = require(script.Parent.Parent.Types)

type Scene = Types.Scene
type Layer = { Part: BasePart, Emitter: ParticleEmitter, Height: number, Radius: number, Spin: number }
type Chunk = { Part: BasePart, Radius: number, Height: number, Speed: number, Phase: number }

local up = Vector3.yAxis
local tau = math.pi * 2

local function anchor(scene: Scene, size: Vector3): BasePart
	local part = Stage.Part(scene, "Block", size, Color3.new(), nil)
	part.Transparency = 1
	return part
end

local function tornadoStart(scene: Scene)
	local tune = scene.Def.Tune
	local layers: { Layer } = {}
	local count = Kit.Count(10)
	for index = 1, count do
		local level = index / count
		local radius = 5 + (tune.Width * 0.62 - 5) * level ^ 1.7
		local part = anchor(scene, Vector3.new(radius * 2, 3, radius * 2))
		local emitter = Stage.Emitter(scene, "Smoke", part, 0)
		emitter.Shape = Enum.ParticleEmitterShape.Cylinder
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emitter.LockedToPart = true
		emitter.Speed = NumberRange.new(1, 3)
		emitter.Size = NumberSequence.new(6 + radius * 0.35, 12 + radius * 0.5)
		emitter.Color = ColorSequence.new(Color3.fromRGB(116, 108, 100), Color3.fromRGB(150, 146, 140))
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Lifetime = NumberRange.new(1.4, 2)
		emitter.Acceleration = Vector3.new(0, 6, 0)
		layers[index] = {
			Part = part,
			Emitter = emitter,
			Height = level * tune.Height,
			Radius = radius,
			Spin = 2.6 + (1 - level) * 2.2,
		}
	end
	scene.Store.Layers = layers
	local chunks: { Chunk } = {}
	for index = 1, Kit.Count(14) do
		local size = Vector3.new(
			Seeded.Range(scene.Frame.Seed, index, 201, 1, 4),
			Seeded.Range(scene.Frame.Seed, index, 202, 0.4, 1.5),
			Seeded.Range(scene.Frame.Seed, index, 203, 1, 5)
		)
		local part = Stage.Part(scene, "Block", size, Color3.fromRGB(110, 84, 60), Enum.Material.Wood)
		chunks[index] = {
			Part = part,
			Radius = Seeded.Range(scene.Frame.Seed, index, 204, 10, tune.Width * 0.5),
			Height = Seeded.Range(scene.Frame.Seed, index, 205, 4, tune.Height * 0.8),
			Speed = Seeded.Range(scene.Frame.Seed, index, 206, 1.6, 3.2),
			Phase = Seeded.Range(scene.Frame.Seed, index, 207, 0, tau),
		}
	end
	scene.Store.Chunks = chunks
	local skirt = anchor(scene, Vector3.new(34, 2, 34))
	local dust = Stage.Emitter(scene, "Dust", skirt, 0)
	dust.Shape = Enum.ParticleEmitterShape.Cylinder
	dust.Speed = NumberRange.new(16, 30)
	scene.Store.Skirt, scene.Store.SkirtDust = skirt, dust
	local cell = anchor(scene, Vector3.new(260, 10, 260))
	local clouds = Stage.Emitter(scene, "Smoke", cell, 0)
	clouds.Size = NumberSequence.new(50, 80)
	clouds.Lifetime = NumberRange.new(6, 8)
	clouds.Color = ColorSequence.new(Color3.fromRGB(70, 74, 84))
	clouds.Speed = NumberRange.new(2, 4)
	scene.Store.Cell, scene.Store.Clouds = cell, clouds
	Stage.Loop(scene, "Event/TornadoLoop", skirt, 1)
end

local function tornadoStep(scene: Scene, t: number, _previous: number, dt: number)
	local tune = scene.Def.Tune
	local base = EventPlan.Tornado(scene.Frame, t)
	local strength = EventPlan.Funnel(scene.Frame, t)
	local forming = Seeded.Smooth((t - tune.Form + 1) / 3)
	local scale = Kit.Scale()
	for _, layer in scene.Store.Layers :: { Layer } do
		local reveal = math.clamp(forming * 1.3 - (1 - layer.Height / tune.Height) * 0.3, 0, 1)
		layer.Emitter.Rate = 16 * scale * reveal * math.max(strength, 0.15 * forming)
		local sway = math.sin(t * 0.8 + layer.Height * 0.03) * layer.Height * 0.08
		local spot = base + up * layer.Height + Vector3.new(sway, 0, sway * 0.6)
		Kit.Move(layer.Part, CFrame.new(spot) * CFrame.Angles(0, t * layer.Spin, 0))
	end
	for _, chunk in scene.Store.Chunks :: { Chunk } do
		if strength < 0.2 then
			Stage.Hide(chunk.Part)
			continue
		end
		local angle = chunk.Phase + t * chunk.Speed
		local radius = chunk.Radius * (0.6 + 0.4 * strength)
		local spot = base
			+ Vector3.new(math.cos(angle) * radius, chunk.Height * strength, math.sin(angle) * radius)
		Kit.Move(chunk.Part, CFrame.new(spot) * CFrame.Angles(angle * 2, angle, angle * 0.5))
	end
	Kit.Move(scene.Store.Skirt, CFrame.new(Stage.Ground(base) + up))
	scene.Store.SkirtDust.Rate = 40 * scale * strength
	Kit.Move(scene.Store.Cell, CFrame.new(scene.Frame.Center + up * (tune.Height + 50)))
	scene.Store.Clouds.Rate = 6 * scale * Seeded.Envelope(t, 3, scene.Def.Length - 7, 4)
	if strength > 0.2 and Stage.Every(scene, "SweepAt", t, 0.5) then
		Stage.Sweep(scene, base, tune.Width * 0.45, 55 * strength)
	end
	local distance = (Kit.Camera() - base).Magnitude
	if distance < 220 then
		Kit.Shake(dt * 1.2 * strength * (1 - distance / 220))
	end
end

local function holeStart(scene: Scene)
	local hole = EventPlan.Hole(scene.Frame)
	scene.Store.Hole = hole
	local core = Stage.Part(scene, "Ball", Vector3.one, Color3.new(0, 0, 0), Enum.Material.SmoothPlastic)
	local lens =
		Stage.Part(scene, "Ball", Vector3.one, Color3.fromRGB(150, 120, 255), Enum.Material.SmoothPlastic)
	lens.Transparency = 0.82
	local outer = Stage.Disc(scene, 1, Color3.fromRGB(150, 80, 255), Enum.Material.Neon)
	local inner = Stage.Disc(scene, 1, Color3.fromRGB(255, 150, 70), Enum.Material.Neon)
	outer.Transparency, inner.Transparency = 0.35, 0.25
	local intake = anchor(scene, Vector3.one * 150)
	local streams = Stage.Emitter(scene, "Sparks", intake, 0)
	streams.Shape = Enum.ParticleEmitterShape.Sphere
	streams.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	streams.Speed = NumberRange.new(50, 75)
	streams.Lifetime = NumberRange.new(1.1, 1.4)
	streams.Acceleration = Vector3.zero
	streams.Drag = 0
	streams.Color = ColorSequence.new(Color3.fromRGB(190, 150, 255), Color3.fromRGB(255, 170, 90))
	scene.Store.Core, scene.Store.Lens = core, lens
	scene.Store.Outer, scene.Store.Inner = outer, inner
	scene.Store.Intake, scene.Store.Streams = intake, streams
	Stage.Loop(scene, "Event/BlackHoleLoop", hole, 1)
end

local function holeStep(scene: Scene, t: number, previous: number, dt: number)
	local tune = scene.Def.Tune
	local hole: Vector3 = scene.Store.Hole
	local grow = Seeded.Smooth(t / tune.Grow)
	local live = t < tune.Burst
	local size = if live then grow * (1 + 0.15 * math.sin(t * 9)) else 0
	local core: BasePart = scene.Store.Core
	local lens: BasePart = scene.Store.Lens
	local outer: BasePart = scene.Store.Outer
	local inner: BasePart = scene.Store.Inner
	if size > 0.01 then
		core.Size = Vector3.one * 12 * size
		lens.Size = Vector3.one * 30 * size
		outer.Size = Vector3.new(0.3, 54 * size, 54 * size)
		inner.Size = Vector3.new(0.4, 30 * size, 30 * size)
		local tilt = CFrame.new(hole) * CFrame.Angles(0.35, 0, 0)
		Kit.Move(core, CFrame.new(hole))
		Kit.Move(lens, CFrame.new(hole))
		Kit.Move(outer, tilt * CFrame.Angles(0, t * 2.5, math.pi / 2))
		Kit.Move(inner, tilt * CFrame.Angles(0, -t * 4, math.pi / 2))
	else
		Stage.Hide(core)
		Stage.Hide(lens)
		Stage.Hide(outer)
		Stage.Hide(inner)
	end
	Kit.Move(scene.Store.Intake, CFrame.new(hole))
	scene.Store.Streams.Rate = if live then 90 * Kit.Scale() * grow else 0
	if live then
		Stage.Mood(scene, "Void", grow, 3)
		if t > tune.Grow and Stage.Every(scene, "SweepAt", t, 1) then
			Stage.Sweep(scene, Stage.Ground(hole), scene.Def.Radius * 0.5, 25)
		end
		local distance = (Kit.Camera() - hole).Magnitude
		if distance < scene.Def.Radius then
			Kit.Shake(dt * 0.8 * grow * (1 - distance / scene.Def.Radius))
		end
	end
	if Seeded.Crossed(previous, t, tune.Burst) then
		Stage.Unmood(scene, "Void")
		Grade.Flash(Color3.fromRGB(230, 210, 255), 1.2, 1.3)
		Kit.Burst("Glow", hole, 2, Color3.fromRGB(210, 170, 255), 4)
		Kit.Burst("Sparks", hole, 140, Color3.fromRGB(200, 160, 255), 4)
		Kit.Burst("Ring", Stage.Ground(hole) + up, 1, nil, 4)
		Kit.ShakeAt(hole, 1, 400)
		Kit.Punch(6)
		Kit.Play("Blast/BlackHoleBurst", hole, 1)
	end
end

local function gravityStart(scene: Scene)
	local motes = anchor(scene, Vector3.new(90, 40, 90))
	local emitter = Stage.Emitter(scene, "Glow", motes, 0)
	emitter.Size = NumberSequence.new(0.25, 0.15)
	emitter.Lifetime = NumberRange.new(5, 7)
	emitter.Speed = NumberRange.new(0.5, 2)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	scene.Store.Motes, scene.Store.MoteEmitter = motes, emitter
end

local function gravityStep(scene: Scene, t: number, previous: number)
	local tune = scene.Def.Tune
	local low = 1 - EventPlan.Gravity(scene.Frame, t)
	Kit.Move(scene.Store.Motes, CFrame.new(Kit.Camera()))
	scene.Store.MoteEmitter.Rate = 30 * Kit.Scale() * low
	if Seeded.Crossed(previous, t, tune.Fall) then
		Kit.Play("Event/GravityDown", nil, 1)
		Grade.Flash(Color3.fromRGB(200, 210, 255), 0.25, 1)
	end
	if Seeded.Crossed(previous, t, tune.Float) then
		Kit.Play("Event/GravityUp", nil, 1)
		Kit.Shake(0.25)
	end
end

local function waveStart(scene: Scene)
	local tune = scene.Def.Tune
	local wall = Stage.Part(
		scene,
		"Block",
		Vector3.new(560, 1, 26),
		Color3.fromRGB(70, 150, 185),
		Enum.Material.SmoothPlastic
	)
	wall.Transparency = 0.2
	local face = Stage.Part(
		scene,
		"Wedge",
		Vector3.new(560, 1, 24),
		Color3.fromRGB(90, 170, 200),
		Enum.Material.SmoothPlastic
	)
	face.Transparency = 0.25
	local crest = anchor(scene, Vector3.new(540, 2, 8))
	local foam = Stage.Emitter(scene, "Splash", crest, 0)
	foam.EmissionDirection = Enum.NormalId.Front
	foam.Speed = NumberRange.new(14, 30)
	foam.Size = NumberSequence.new(4, 10)
	local flood = Stage.Part(
		scene,
		"Block",
		Vector3.new(560, 1, 1),
		Color3.fromRGB(84, 146, 172),
		Enum.Material.SmoothPlastic
	)
	flood.Transparency = 0.35
	scene.Store.Wall, scene.Store.Face, scene.Store.Crest = wall, face, crest
	scene.Store.Foam, scene.Store.Flood = foam, flood
	scene.Store.Peak = tune.Height
	Stage.Loop(scene, "Event/WaveLoop", crest, 1)
end

local function waveStep(scene: Scene, t: number, _previous: number, dt: number)
	local tune = scene.Def.Tune
	local frame = scene.Frame
	local front = EventPlan.Front(frame, t)
	local length = scene.Def.Length
	local height = tune.Height
		* Seeded.Envelope(t, 2, length - 6.5, 2.5)
		* (0.6 + 0.4 * Seeded.Smooth(1 - front / tune.Start))
	local floor = frame.Center.Y
	local look = CFrame.lookAt(frame.Center, frame.Center - frame.Forward)
	local wall: BasePart = scene.Store.Wall
	local face: BasePart = scene.Store.Face
	local origin = frame.Center + frame.Forward * front
	if height > 0.5 and front > -tune.Finish then
		wall.Size = Vector3.new(560, height, 26)
		face.Size = Vector3.new(560, height, 24)
		local lift = Vector3.new(0, floor + height / 2 - origin.Y, 0)
		Kit.Move(wall, look.Rotation + origin + frame.Forward * 25 + lift)
		Kit.Move(face, look.Rotation + origin + lift)
		Kit.Move(
			scene.Store.Crest,
			look.Rotation + origin + frame.Forward * 12 + lift + Vector3.new(0, height / 2, 0)
		)
		scene.Store.Foam.Rate = 140 * Kit.Scale()
	else
		Stage.Hide(wall)
		Stage.Hide(face)
		scene.Store.Foam.Rate = 0
	end
	local level = tune.Flood * Seeded.Envelope(t - 2, 2, length - 8, 3)
	local flood: BasePart = scene.Store.Flood
	local back = tune.Start + 40
	local span = back - front
	if level > 0.2 and span > 1 then
		flood.Size = Vector3.new(560, level, span)
		local middle = frame.Center + frame.Forward * (front + span / 2)
		Kit.Move(flood, look.Rotation + Vector3.new(middle.X, floor + level / 2, middle.Z))
	else
		Stage.Hide(flood)
	end
	local camera = Kit.Camera()
	local along = (camera - frame.Center):Dot(frame.Forward)
	local gap = math.abs(along - front)
	if height > 4 and front > -tune.Finish and Stage.Every(scene, "SweepAt", t, 0.25) then
		local side = math.clamp((camera - frame.Center):Dot(frame.Right), -200, 200)
		Stage.Sweep(scene, EventPlan.Point(frame, front, side), 40, 45)
	end
	if gap < 60 and height > 4 then
		Kit.Shake(dt * 2 * (1 - gap / 60))
	end
	Stage.Mood(scene, "Wave", if along > front and camera.Y < floor + level + 1 then 1 else 0, 4)
end

local function quakeStart(scene: Scene)
	scene.Store.Cracks = EventPlan.Cracks(scene.Frame)
	scene.Store.Jolts = EventPlan.Jolts(scene.Frame)
	scene.Store.Lines = {}
	local haze = anchor(scene, Vector3.new(160, 4, 160))
	local dust = Stage.Emitter(scene, "Dust", haze, 0)
	dust.Size = NumberSequence.new(6, 16)
	scene.Store.Haze, scene.Store.HazeDust = haze, dust
end

local function crack(scene: Scene, drop: EventPlan.Drop, open: number): { BasePart }
	local lines: { [number]: { BasePart } } = scene.Store.Lines
	local parts = lines[drop.Index]
	if not parts then
		local made = {}
		for index = 1, 5 do
			made[index] =
				Stage.Part(scene, "Block", Vector3.one, Color3.fromRGB(28, 22, 18), Enum.Material.Slate)
		end
		lines[drop.Index] = made
		parts = made
	end
	local outward = (drop.Point - scene.Frame.Center) * Vector3.new(1, 0, 1)
	local direction = if outward.Magnitude > 1 then outward.Unit else Vector3.xAxis
	local side = direction:Cross(up)
	local point = Stage.Ground(drop.Point)
	local length = 34 * drop.Size
	for index, part in parts do
		local jag = Seeded.Range(scene.Frame.Seed, drop.Index * 8 + index, 85, -4, 4)
		local next_ = point + direction * (length / 5) + side * jag
		part.Size = Vector3.new(0.4 + 2.6 * open * drop.Size, 0.25, (next_ - point).Magnitude + 1)
		Kit.Move(part, CFrame.lookAt((point + next_) / 2 + up * 0.08, next_ + up * 0.08))
		point = next_
	end
	return parts
end

local function quakeStep(scene: Scene, t: number, previous: number, dt: number)
	local frame = scene.Frame
	local strength = EventPlan.Quake(frame, t)
	if (Kit.Camera() - frame.Center).Magnitude < scene.Def.Radius * 1.5 then
		Kit.Shake(dt * 1.6 * strength)
	end
	Kit.Move(scene.Store.Haze, CFrame.new(Stage.Ground(Kit.Camera()) + up * 2))
	scene.Store.HazeDust.Rate = 14 * Kit.Scale() * strength
	for _, at in scene.Store.Jolts :: { number } do
		if Seeded.Crossed(previous, t, at) then
			Kit.ShakeAt(frame.Center, 0.9, scene.Def.Radius * 1.6)
			Stage.Sweep(scene, frame.Center, scene.Def.Radius * 0.6, 16)
			Kit.Punch(3)
			Kit.Play("Event/QuakeJolt", nil, 1)
		end
	end
	local closing = Seeded.Smooth((t - scene.Def.Length + 2) / 2)
	for _, drop in scene.Store.Cracks :: { EventPlan.Drop } do
		if t >= drop.Time then
			local open = Seeded.Smooth((t - drop.Time) / 0.7) * (1 - closing)
			local parts = crack(scene, drop, open)
			if Seeded.Crossed(previous, t, drop.Time) then
				for _, part in parts do
					Kit.Burst("Dust", part.Position + up, 3)
				end
				Kit.Play("Event/GroundCrack", Stage.Ground(drop.Point), 0.9)
			end
		end
	end
end

type Spike = { Part: BasePart, Point: Vector3, Size: number, Yaw: number }

local function freezeStart(scene: Scene)
	local spikes: { Spike } = {}
	for index = 1, Kit.Count(36) do
		local x, z = Seeded.Disc(scene.Frame.Seed, index, 231, scene.Def.Radius * 0.9)
		local part = Stage.Part(scene, "Wedge", Vector3.one, Color3.fromRGB(196, 230, 255), Enum.Material.Ice)
		part.Transparency = 0.25
		spikes[index] = {
			Part = part,
			Point = Stage.Ground(EventPlan.Fit(scene.Frame, scene.Frame.Center + Vector3.new(x, 0, z))),
			Size = Seeded.Range(scene.Frame.Seed, index, 232, 2, 6),
			Yaw = Seeded.Range(scene.Frame.Seed, index, 233, 0, tau),
		}
	end
	scene.Store.Spikes = spikes
	local sheet = Stage.Disc(scene, 1, Color3.fromRGB(206, 234, 255), Enum.Material.Ice)
	sheet.Transparency = 0.45
	scene.Store.Sheet = sheet
end

local function freezeStep(scene: Scene, t: number, previous: number)
	local tune = scene.Def.Tune
	local frame = scene.Frame
	local radius = math.min(EventPlan.Freeze(frame, t), scene.Def.Radius)
	local thaw = tune.Wave + tune.Spread + tune.Hold
	local melt = Seeded.Smooth((t - thaw) / 2)
	local sheet: BasePart = scene.Store.Sheet
	if radius > 1 and melt < 1 then
		sheet.Size = Vector3.new(0.2, radius * 2, radius * 2)
		sheet.Transparency = 0.45 + 0.55 * melt
		Kit.Move(sheet, Stage.Flat(Stage.Ground(frame.Center), Stage.Lift(scene, 0.05)))
	else
		Stage.Hide(sheet)
	end
	for _, spike in scene.Store.Spikes :: { Spike } do
		local distance = (spike.Point - frame.Center).Magnitude
		local grown = if radius >= distance then Seeded.Smooth((radius - distance) / 18) else 0
		local height = spike.Size * grown * (1 - melt)
		if height > 0.1 then
			spike.Part.Size = Vector3.new(spike.Size * 0.5, height, spike.Size * 0.4)
			Kit.Move(spike.Part, CFrame.new(spike.Point + up * height / 2) * CFrame.Angles(0, spike.Yaw, 0))
		else
			Stage.Hide(spike.Part)
		end
		if Seeded.Crossed(previous, t, thaw) and grown > 0 and Kit.Scale() >= 1 then
			Kit.Burst("Frost", spike.Point + up * 2, 4)
		end
	end
	if Seeded.Crossed(previous, t, tune.Wave) then
		Kit.Play("Event/FreezeWave", nil, 1)
		Grade.Flash(Color3.fromRGB(220, 240, 255), 0.5, 1.5)
		Kit.Burst("Frost", Stage.Ground(frame.Center) + up * 3, 30)
		Stage.Sweep(scene, frame.Center, scene.Def.Radius * 0.8, 8)
	end
	if Seeded.Crossed(previous, t, thaw) then
		Kit.Play("Event/IceShatter", nil, 1)
	end
end

return {
	Tornado = { Start = tornadoStart, Step = tornadoStep },
	BlackHole = { Start = holeStart, Step = holeStep },
	ZeroGravity = { Start = gravityStart, Step = gravityStep },
	Tsunami = { Start = waveStart, Step = waveStep },
	Earthquake = { Start = quakeStart, Step = quakeStep },
	FlashFreeze = { Start = freezeStart, Step = freezeStep },
} :: { [string]: Types.Handler }
