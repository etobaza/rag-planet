--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Figures = require(script.Parent.Figures)
local Grade = require(script.Parent.Grade)
local Kit = require(script.Parent.Kit)
local Types = require(script.Parent.Types)

type Scene = Types.Scene

local Stage = {}

local hidden = CFrame.new(0, -20000, 0)
local bodies: { Vector3 } = {}
local bodiesAt = -1
local scorch = Color3.fromRGB(38, 32, 30)

function Stage.Part(
	scene: Scene,
	shape: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): BasePart
	local part = Kit.Part(shape, size, color, material)
	table.insert(scene.Parts, part)
	return part
end

function Stage.Drop(scene: Scene, part: BasePart)
	local index = table.find(scene.Parts, part)
	if index then
		table.remove(scene.Parts, index)
	end
	Kit.Free(part)
end

function Stage.Emitter(scene: Scene, preset: Kit.Preset, parent: Instance, rate: number): ParticleEmitter
	local emitter = Kit.Emitter(preset, parent, rate)
	table.insert(scene.Emitters, emitter)
	return emitter
end

function Stage.Unemit(scene: Scene, emitter: ParticleEmitter)
	local index = table.find(scene.Emitters, emitter)
	if index then
		table.remove(scene.Emitters, index)
	end
	Kit.Release(emitter)
end

function Stage.Figure(scene: Scene, name: string, scale: number?): Figures.Figure
	local figure = Figures.Build(name, scale)
	table.insert(scene.Figures, figure)
	return figure
end

function Stage.Loop(scene: Scene, key: string, at: (BasePart | Vector3)?, volume: number?)
	table.insert(scene.Stops, Kit.Loop(key, at, volume))
end

function Stage.Release(scene: Scene)
	for _, stop in scene.Stops do
		stop()
	end
	table.clear(scene.Stops)
	for _, emitter in scene.Emitters do
		Kit.Release(emitter)
	end
	table.clear(scene.Emitters)
	for _, figure in scene.Figures do
		Figures.Free(figure)
	end
	table.clear(scene.Figures)
	Kit.FreeAll(scene.Parts)
end

function Stage.Ground(point: Vector3): Vector3
	return EventPlan.Ground(point)
end

function Stage.Disc(scene: Scene, diameter: number, color: Color3, material: Enum.Material?): BasePart
	return Stage.Part(scene, "Cylinder", Vector3.new(0.2, diameter, diameter), color, material)
end

function Stage.Flat(point: Vector3, lift: number?): CFrame
	return CFrame.new(point + Vector3.new(0, lift or 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
end

function Stage.Crater(point: Vector3, radius: number, life: number?)
	local part = Kit.Part("Cylinder", Vector3.new(0.15, radius * 2, radius * 2), scorch)
	part.Transparency = 0.15
	part.CFrame = Stage.Flat(Stage.Ground(point), 0.06)
	Kit.Temp(part, life or 18)
end

function Stage.Impact(point: Vector3, size: number, sound: string?, fire: boolean?)
	local ground = Stage.Ground(point)
	Kit.Burst("Dust", ground + Vector3.new(0, 1, 0), math.round(6 + size), nil, if size > 2 then 2 else nil)
	Kit.Burst("Debris", ground + Vector3.new(0, 1, 0), math.round(5 + size * 2))
	Kit.Burst("Ring", ground + Vector3.new(0, 0.5, 0), 1, nil, if size > 2 then 2 else 1)
	if fire then
		Kit.Burst(
			"Fire",
			ground + Vector3.new(0, 2, 0),
			math.round(5 + size * 2),
			nil,
			if size > 2 then 2 else nil
		)
		Kit.Burst("Glow", ground + Vector3.new(0, 3, 0), 1, nil, if size > 2 then 2 else 1)
	end
	Stage.Crater(ground, 3 + size * 2.4)
	Kit.ShakeAt(ground, 0.25 + size * 0.12, 120 + size * 40)
	if sound then
		Kit.Play(sound, ground, math.clamp(0.5 + size * 0.15, 0.4, 1.2), 0.9 + math.random() * 0.2)
	end
end

function Stage.Marker(
	scene: Scene,
	key: string,
	point: Vector3,
	radius: number,
	show: boolean,
	color: Color3?
)
	local markers = scene.Store.Markers
	if not markers then
		markers = {}
		scene.Store.Markers = markers
	end
	local marker: BasePart? = markers[key]
	if show and not marker then
		local made = Stage.Disc(scene, radius * 2, color or Color3.fromRGB(255, 70, 60), Enum.Material.Neon)
		made.Transparency = 0.55
		made.CFrame = Stage.Flat(Stage.Ground(point), 0.12)
		markers[key] = made
	elseif not show and marker then
		markers[key] = nil
		Stage.Drop(scene, marker)
	end
end

function Stage.Pulse(scene: Scene, key: string, t: number)
	local markers = scene.Store.Markers
	local marker: BasePart? = markers and markers[key]
	if marker then
		marker.Transparency = 0.45 + 0.35 * (0.5 + 0.5 * math.sin(t * 14))
	end
end

function Stage.Mood(scene: Scene, mood: string, weight: number, order: number?)
	Grade.Set("Event" .. scene.Serial .. mood, Grade.Moods[mood], weight, order or 3)
end

function Stage.Unmood(scene: Scene, mood: string)
	Grade.Set("Event" .. scene.Serial .. mood, nil, 0, 0)
end

function Stage.Hide(part: BasePart)
	Kit.Move(part, hidden)
end

function Stage.Lift(scene: Scene, lift: number): number
	return if scene.Frame.Lane then lift + 0.55 else lift
end

function Stage.Every(scene: Scene, key: string, t: number, gap: number): boolean
	if t < (scene.Store[key] or -math.huge) then
		return false
	end
	scene.Store[key] = t + gap
	return true
end

function Stage.Alarm(scene: Scene)
	if scene.Frame.Lane then
		Kit.Service("CityFolkController"):Alarm(scene.Frame.Center)
	end
end

function Stage.Sweep(scene: Scene, at: Vector3, radius: number, speed: number): boolean
	return scene.Frame.Lane ~= nil and Kit.Service("CityFolkController"):Sweep(at, radius, speed)
end

function Stage.Bodies(): { Vector3 }
	local now = os.clock()
	if now - bodiesAt < 0.25 then
		return bodies
	end
	bodiesAt = now
	table.clear(bodies)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local folder = sandbox and sandbox:FindFirstChild("Npcs")
	if not folder then
		return bodies
	end
	for _, model in folder:GetChildren() do
		local root = if model:IsA("Model") then model.PrimaryPart else nil
		if root then
			table.insert(bodies, root.Position)
		end
	end
	return bodies
end

function Stage.Nearest(point: Vector3, reach: number): Vector3?
	local best, gap = nil, reach
	for _, body in Stage.Bodies() do
		local distance = (body - point).Magnitude
		if distance < gap then
			best, gap = body, distance
		end
	end
	return best
end

function Stage.Fall(from: Vector3, to: Vector3, progress: number): Vector3
	local clamped = math.clamp(progress, 0, 1)
	return from:Lerp(to, clamped * clamped * 0.35 + clamped * 0.65)
end

return Stage
