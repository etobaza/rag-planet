--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Figures = require(script.Parent.Parent.Figures)
local Grade = require(script.Parent.Parent.Grade)
local Kit = require(script.Parent.Parent.Kit)
local Stage = require(script.Parent.Parent.Stage)
local Types = require(script.Parent.Parent.Types)

type Scene = Types.Scene
type Drop = EventPlan.Drop
type Item = { Part: BasePart, Emitters: { ParticleEmitter } }

local up = Vector3.yAxis
local palette = {
	Color3.fromRGB(255, 80, 110),
	Color3.fromRGB(255, 210, 70),
	Color3.fromRGB(90, 200, 255),
	Color3.fromRGB(150, 255, 130),
	Color3.fromRGB(200, 120, 255),
	Color3.fromRGB(255, 250, 240),
}

local function items(scene: Scene): { [number]: Item }
	local list = scene.Store.Items
	if not list then
		list = {}
		scene.Store.Items = list
	end
	return list
end

local function freeItem(scene: Scene, list: { [number]: Item }, index: number)
	local item = list[index]
	if not item then
		return
	end
	list[index] = nil
	for _, emitter in item.Emitters do
		Stage.Unemit(scene, emitter)
	end
	Stage.Drop(scene, item.Part)
end

local function rock(scene: Scene, diameter: number, color: Color3, trail: boolean): Item
	local part = Stage.Part(scene, "Ball", Vector3.one * diameter, color, Enum.Material.Neon)
	local fire = Stage.Emitter(scene, "Fire", part, 45)
	fire.EmissionDirection = Enum.NormalId.Back
	local emitters = { fire }
	if trail then
		local smoke = Stage.Emitter(scene, "Smoke", part, 16)
		smoke.EmissionDirection = Enum.NormalId.Back
		table.insert(emitters, smoke)
	end
	return { Part = part, Emitters = emitters }
end

local function fallers(
	scene: Scene,
	t: number,
	previous: number,
	fall: number,
	from: (Drop) -> Vector3,
	make: (Drop) -> Item,
	land: (Drop) -> ()
)
	local list = items(scene)
	for _, drop in scene.Store.Drops :: { Drop } do
		local start = drop.Time - fall
		if t >= start and t < drop.Time then
			local item = list[drop.Index]
			if not item then
				item = make(drop)
				list[drop.Index] = item
			end
			local origin = from(drop)
			local position = Stage.Fall(origin, drop.Point, (t - start) / fall)
			Kit.Move(item.Part, CFrame.lookAt(position, position + (drop.Point - origin).Unit))
		elseif list[drop.Index] then
			freeItem(scene, list, drop.Index)
		end
		if Seeded.Crossed(previous, t, drop.Time) then
			land(drop)
		end
	end
end

local function warn(scene: Scene, t: number, drop: Drop, lead: number, radius: number, color: Color3?)
	local key = "W" .. drop.Index
	Stage.Marker(scene, key, drop.Point, radius, t >= drop.Time - lead and t < drop.Time, color)
	Stage.Pulse(scene, key, t)
end

local Meteor: Types.Handler = {
	Start = function(scene)
		local tune = scene.Def.Tune
		scene.Store.Drops =
			EventPlan.Drops(scene.Frame, tune.Count, tune.From, tune.To, scene.Def.Radius, 101)
		scene.Store.Sky = EventPlan.Sky(scene.Frame)
	end,
	Step = function(scene, t, previous)
		local tune = scene.Def.Tune
		local sky: Vector3 = scene.Store.Sky
		for _, drop in scene.Store.Drops :: { Drop } do
			warn(scene, t, drop, 1.1, (tune.BaseRadius + 3 * (1 + 2 * drop.Size)) * 0.45)
		end
		fallers(scene, t, previous, tune.Fall, function(drop)
			return drop.Point + sky * tune.Height
		end, function(drop)
			local item = rock(scene, 2.4 + 2.2 * drop.Size, Color3.fromRGB(255, 150, 70), true)
			Kit.Play("Event/MeteorWhoosh", item.Part, 0.9)
			return item
		end, function(drop)
			local size = 1 + 2 * drop.Size
			Stage.Impact(drop.Point, size * 1.4, "Blast/Meteor", true)
			Kit.Burst("Smoke", Stage.Ground(drop.Point) + up * 3, 4)
			Kit.Burst("Embers", Stage.Ground(drop.Point) + up * 2, 10)
		end)
	end,
}

local FireStorm: Types.Handler = {
	Start = function(scene)
		local tune = scene.Def.Tune
		scene.Store.Drops =
			EventPlan.Drops(scene.Frame, tune.Count, tune.From, tune.To, scene.Def.Radius, 111)
		scene.Store.Sky = EventPlan.Sky(scene.Frame)
		scene.Store.Patches = {}
		local air = Stage.Part(scene, "Block", Vector3.new(160, 30, 160), Color3.new(), nil)
		air.Transparency = 1
		Stage.Emitter(scene, "Embers", air, 40)
		scene.Store.Air = air
	end,
	Step = function(scene, t, previous)
		local tune = scene.Def.Tune
		local sky: Vector3 = scene.Store.Sky
		local camera = Kit.Camera()
		Kit.Move(scene.Store.Air, CFrame.new(camera + up * 20))
		fallers(scene, t, previous, 1, function(drop)
			return drop.Point + sky * 320
		end, function()
			return rock(scene, 2.2, Color3.fromRGB(255, 120, 40), false)
		end, function(drop)
			Stage.Impact(drop.Point, 1.2, "Blast/Fireball", true)
			Stage.Sweep(scene, drop.Point, tune.BlastRadius, 30)
		end)
		local patches: { [number]: BasePart } = scene.Store.Patches
		for _, drop in scene.Store.Drops :: { Drop } do
			local burning = t >= drop.Time and t < drop.Time + tune.Patch
			local patch = patches[drop.Index]
			if burning and not patch then
				local made = Stage.Part(
					scene,
					"Block",
					Vector3.new(tune.PatchRadius * 1.6, 1, tune.PatchRadius * 1.6),
					Color3.new(),
					nil
				)
				made.Transparency = 1
				made.CFrame = CFrame.new(Stage.Ground(drop.Point) + up * 0.5)
				local flames = Stage.Emitter(scene, "Fire", made, 22)
				flames.Speed = NumberRange.new(2, 5)
				patches[drop.Index] = made
			elseif not burning and patch then
				patches[drop.Index] = nil
				for _, child in patch:GetChildren() do
					if child:IsA("ParticleEmitter") then
						Stage.Unemit(scene, child)
					end
				end
				Stage.Drop(scene, patch)
			end
		end
	end,
}

local function freeFigure(scene: Scene, list: { [number]: Figures.Figure }, index: number)
	local figure = list[index]
	if not figure then
		return
	end
	list[index] = nil
	local at = table.find(scene.Figures, figure)
	if at then
		table.remove(scene.Figures, at)
	end
	Figures.Free(figure)
end

local function shark(scene: Scene, drop: Drop, t: number, previous: number)
	local tune = scene.Def.Tune
	local falling: { [number]: Figures.Figure } = scene.Store.Falling
	local flop: { [number]: Figures.Figure } = scene.Store.Flop
	local speed = tune.SpeedMin + (tune.SpeedMax - tune.SpeedMin) * drop.Size
	local fall = 380 / speed
	local start = drop.Time - fall
	local ground = Stage.Ground(drop.Point)
	local yaw = Seeded.Range(scene.Frame.Seed, drop.Index, 122, 0, math.pi * 2)
	warn(scene, t, drop, 1, 7, Color3.fromRGB(90, 160, 255))
	if t >= start and t < drop.Time and not scene.Hidden then
		local figure = falling[drop.Index]
		if not figure then
			figure = Stage.Figure(scene, "Shark")
			falling[drop.Index] = figure
			Kit.Play("Event/SharkFall", ground + up * 120, 0.9)
		end
		local spot = ground + up * (380 * (1 - (t - start) / fall) + 4)
		local root = CFrame.lookAt(spot, spot - up) * CFrame.Angles(0, 0, t * 2.2 + yaw)
		Figures.Pose(figure :: Figures.Figure, root, t * 6, 0)
	else
		freeFigure(scene, falling, drop.Index)
	end
	if Seeded.Crossed(previous, t, drop.Time) then
		Stage.Impact(drop.Point, 2.4, "Blast/Splat", false)
		Kit.Burst("Splash", ground + up * 2, 16)
	end
	if t >= drop.Time and t < drop.Time + 4.2 and not scene.Hidden then
		local figure = flop[drop.Index]
		if not figure then
			figure = Stage.Figure(scene, "Shark")
			flop[drop.Index] = figure
		end
		local wiggle = math.sin(t * 13 + drop.Index) * 0.35
		local root = CFrame.new(ground + up * 1.4) * CFrame.Angles(0, yaw + wiggle, math.pi / 2)
		Figures.Pose(figure :: Figures.Figure, root, t * 22, 0)
	elseif flop[drop.Index] then
		freeFigure(scene, flop, drop.Index)
		Kit.Burst("Dust", ground + up, 5)
	end
end

local SharkRain: Types.Handler = {
	Start = function(scene)
		local tune = scene.Def.Tune
		scene.Store.Drops =
			EventPlan.Drops(scene.Frame, tune.Count, tune.From, tune.To, scene.Def.Radius, 121)
		scene.Store.Falling = {}
		scene.Store.Flop = {}
	end,
	Step = function(scene, t, previous)
		for _, drop in scene.Store.Drops :: { Drop } do
			shark(scene, drop, t, previous)
		end
	end,
}

local function chain(point: Vector3, reach: number, count: number)
	local bodies = Stage.Bodies()
	local picked: { Vector3 } = {}
	for _ = 1, count do
		local best, gap = nil, reach
		for _, body in bodies do
			local distance = (body - point).Magnitude
			if distance < gap and not table.find(picked, body) then
				best, gap = body, distance
			end
		end
		if best then
			table.insert(picked, best)
		end
	end
	local from = point + up * 2
	for _, target in picked do
		Kit.Bolt(from, target, 0.25, Color3.fromRGB(220, 200, 255), 0.4)
		Kit.Burst("Sparks", target, 10)
		from = target
	end
end

local Lightning: Types.Handler = {
	Start = function(scene)
		local tune = scene.Def.Tune
		scene.Store.Drops =
			EventPlan.Drops(scene.Frame, tune.Count, tune.From, tune.To, scene.Def.Radius, 141)
	end,
	Step = function(scene, t, previous)
		local tune = scene.Def.Tune
		for _, drop in scene.Store.Drops :: { Drop } do
			warn(scene, t, drop, 0.6, tune.Reach * 0.6, Color3.fromRGB(200, 220, 255))
			if Seeded.Crossed(previous, t, drop.Time) then
				local ground = Stage.Ground(drop.Point)
				local sky = ground
					+ Vector3.new(Seeded.Range(scene.Frame.Seed, drop.Index, 142, -60, 60), 420, 0)
				Kit.Bolt(sky, ground, 0.32, nil, 1.3)
				Kit.Bolt(sky:Lerp(ground, 0.4), ground + Vector3.new(14, 0, -10), 0.22, nil, 0.6)
				local near = 1 - math.clamp((Kit.Camera() - ground).Magnitude / 500, 0, 1)
				Grade.Flash(Color3.fromRGB(214, 226, 255), 0.35 + 0.6 * near, 4)
				Kit.Burst("Sparks", ground + up, 24)
				Stage.Impact(ground, 1, nil, false)
				Kit.Play("Event/Zap", ground, 1)
				local delay = (Kit.Camera() - ground).Magnitude / 1100
				task.delay(delay, function()
					Kit.Play("Event/Thunder", ground, 1)
				end)
				chain(ground, tune.ChainReach + tune.Reach, tune.Chain + 1)
				Stage.Sweep(scene, ground, tune.Reach * 1.5, 22)
			end
		end
	end,
}

local Fireworks: Types.Handler = {
	Start = function(scene)
		scene.Store.Drops = EventPlan.Shells(scene.Frame)
		local rack =
			Stage.Part(scene, "Block", Vector3.new(10, 3, 4), Color3.fromRGB(46, 50, 58), Enum.Material.Metal)
		rack.CFrame = CFrame.new(Stage.Ground(scene.Frame.Center) + up * 1.5)
	end,
	Step = function(scene, t, previous)
		local tune = scene.Def.Tune
		local list = items(scene)
		for _, drop in scene.Store.Drops :: { Drop } do
			local dud = EventPlan.Dud(scene.Frame, drop.Index)
			local ground = Stage.Ground(drop.Point)
			local apex = if dud
				then ground + up * 10 + scene.Frame.Right * 16
				else ground + up * tune.Height * (0.75 + 0.45 * drop.Size)
			local start = drop.Time - 1.4
			if t >= start and t < drop.Time then
				local item = list[drop.Index]
				if not item then
					local shell = Stage.Part(
						scene,
						"Ball",
						Vector3.one * 0.9,
						Color3.fromRGB(255, 230, 180),
						Enum.Material.Neon
					)
					local trail = Stage.Emitter(scene, "Sparks", shell, 40)
					trail.EmissionDirection = Enum.NormalId.Back
					trail.Speed = NumberRange.new(4, 10)
					item = { Part = shell, Emitters = { trail } }
					list[drop.Index] = item
					Kit.Play("Event/FireworkLaunch", ground, 0.7, 0.9 + drop.Size * 0.3)
				end
				local climb = (t - start) / 1.4
				local position = ground:Lerp(apex, 1 - (1 - climb) * (1 - climb))
				Kit.Move(item.Part, CFrame.lookAt(position, apex + up))
			elseif list[drop.Index] then
				freeItem(scene, list, drop.Index)
			end
			if Seeded.Crossed(previous, t, drop.Time) then
				if dud then
					Stage.Impact(apex, 1.4, "Blast/Small", true)
				else
					local color = palette[Seeded.Int(scene.Frame.Seed, drop.Index, 72, 1, #palette)]
					Kit.Burst("Shell", apex, math.round(90 + 60 * drop.Size), color)
					Kit.Burst("Glow", apex, 1, color, 4)
					if drop.Size > 0.5 then
						Kit.Burst("Shell", apex, 40, palette[6])
					end
					Grade.Flash(color, 0.12, 2)
					Kit.Play("Event/FireworkBurst", apex, 1, 0.85 + drop.Size * 0.3)
				end
			end
		end
	end,
}

local function jets(scene: Scene, t: number)
	local tune = scene.Def.Tune
	local span = tune.To - tune.From + 3
	local progress = (t - tune.From + 1.5) / span
	local list: { Figures.Figure } = scene.Store.Jets
	for index, figure in list do
		local side = (index - (#list + 1) / 2) * 30
		local along = (progress - 0.5) * 1000 - (index - 1) * 14
		local position = EventPlan.Point(scene.Frame, along, side, 150 + index * 10)
		if progress < -0.05 or progress > 1.05 then
			Figures.Hide(figure)
		else
			Figures.Pose(figure, CFrame.lookAt(position, position + scene.Frame.Forward), 0, 0)
		end
	end
	local lead: BasePart = scene.Store.Lead
	Kit.Move(lead, CFrame.new(EventPlan.Point(scene.Frame, (progress - 0.5) * 1000, 0, 160)))
end

local Airstrike: Types.Handler = {
	Start = function(scene)
		scene.Store.Drops = EventPlan.Bombs(scene.Frame)
		local list = {}
		for index = 1, scene.Def.Tune.Jets do
			list[index] = Stage.Figure(scene, "Jet")
		end
		scene.Store.Jets = list
		local lead = Stage.Part(scene, "Block", Vector3.new(4, 4, 30), Color3.new(), nil)
		lead.Transparency = 1
		local burner = Stage.Emitter(scene, "Fire", lead, 30)
		burner.EmissionDirection = Enum.NormalId.Back
		scene.Store.Lead = lead
		Stage.Loop(scene, "Event/JetLoop", lead, 1)
	end,
	Step = function(scene, t, previous)
		jets(scene, t)
		for _, drop in scene.Store.Drops :: { Drop } do
			warn(scene, t, drop, 1.6, 12)
		end
		local sky = scene.Frame.Forward * -0.5 + up
		fallers(scene, t, previous, 1.6, function(drop)
			return drop.Point + sky.Unit * 160
		end, function()
			local bomb = Stage.Part(
				scene,
				"Block",
				Vector3.new(1.4, 1.4, 3.4),
				Color3.fromRGB(44, 48, 52),
				Enum.Material.Metal
			)
			local smoke = Stage.Emitter(scene, "Smoke", bomb, 10)
			smoke.EmissionDirection = Enum.NormalId.Back
			return { Part = bomb, Emitters = { smoke } }
		end, function(drop)
			Stage.Impact(drop.Point, 3.2, "Blast/Big", true)
			Kit.Burst("Smoke", Stage.Ground(drop.Point) + up * 4, 6, nil, 2)
		end)
	end,
}

local function ring(scene: Scene, radius: number, segments: { BasePart }, height: number)
	local center = scene.Store.Zero :: Vector3
	local count = #segments
	local width = math.max(2, 2 * math.pi * radius / count + 1)
	for index, part in segments do
		local angle = (index - 1) / count * math.pi * 2
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		part.Size = Vector3.new(width, height, 2)
		Kit.Move(part, CFrame.lookAt(center + offset + up * height / 2, center + up * height / 2))
	end
end

local function nukeStart(scene: Scene)
	local zero = EventPlan.GroundZero(scene.Frame)
	scene.Store.Zero = zero
	local segments = {}
	for index = 1, Kit.Count(28) do
		local part = Stage.Part(
			scene,
			"Block",
			Vector3.new(2, 2, 2),
			Color3.fromRGB(255, 236, 214),
			Enum.Material.SmoothPlastic
		)
		part.Transparency = 0.55
		segments[index] = part
	end
	scene.Store.Segments = segments
	local dust = {}
	for index = 1, Kit.Count(10) do
		local anchor = Stage.Part(scene, "Block", Vector3.new(8, 2, 8), Color3.new(), nil)
		anchor.Transparency = 1
		local emitter = Stage.Emitter(scene, "Dust", anchor, 0)
		emitter.Size = NumberSequence.new(8, 22)
		dust[index] = { Part = anchor, Emitter = emitter }
	end
	scene.Store.Dust = dust
	local ball = Stage.Part(scene, "Ball", Vector3.one, Color3.fromRGB(255, 236, 190), Enum.Material.Neon)
	scene.Store.Ball = ball
	local stem = Stage.Part(scene, "Block", Vector3.new(26, 10, 26), Color3.new(), nil)
	stem.Transparency = 1
	local column = Stage.Emitter(scene, "Smoke", stem, 0)
	column.Size = NumberSequence.new(14, 30)
	column.Color = ColorSequence.new(Color3.fromRGB(200, 130, 80), Color3.fromRGB(110, 96, 90))
	scene.Store.Stem, scene.Store.Column = stem, column
	local cap = Stage.Part(scene, "Block", Vector3.new(110, 30, 110), Color3.new(), nil)
	cap.Transparency = 1
	local cloud = Stage.Emitter(scene, "Smoke", cap, 0)
	cloud.Size = NumberSequence.new(34, 70)
	cloud.Lifetime = NumberRange.new(5, 7)
	cloud.Color = ColorSequence.new(Color3.fromRGB(240, 150, 80), Color3.fromRGB(130, 112, 104))
	cloud.Transparency = NumberSequence.new(0.1, 1)
	scene.Store.Cap, scene.Store.Cloud = cap, cloud
end

local function nukeWarning(scene: Scene, t: number)
	local tune = scene.Def.Tune
	local warning: BasePart? = scene.Store.Warning
	if t < tune.Detonate then
		if not warning then
			local made =
				Stage.Disc(scene, tune.CoreRadius * 2, Color3.fromRGB(255, 60, 50), Enum.Material.Neon)
			made.CFrame = Stage.Flat(scene.Store.Zero, Stage.Lift(scene, 0.1))
			scene.Store.Warning = made
			scene.Store.Siren = Kit.Loop("Event/SirenLoop", nil, 0.9)
			warning = made
		end
		(warning :: BasePart).Transparency = 0.55 + 0.35 * (0.5 + 0.5 * math.sin(t * 8))
		Stage.Mood(scene, "Siren", 0.5 + 0.5 * math.sin(t * 6), 4)
		return
	end
	if warning then
		Stage.Drop(scene, warning)
		scene.Store.Warning = nil
		Stage.Unmood(scene, "Siren")
	end
	local siren = scene.Store.Siren
	if siren then
		siren()
		scene.Store.Siren = nil
	end
end

local function nukeCloud(scene: Scene, t: number)
	local tune = scene.Def.Tune
	local zero: Vector3 = scene.Store.Zero
	local since = t - tune.Detonate
	local ball: BasePart = scene.Store.Ball
	if since < 0 or since > 9 then
		Stage.Hide(ball)
	else
		local grow = Seeded.Smooth(since / 1.2)
		local rise = Seeded.Smooth(since / 9) * 160
		ball.Size = Vector3.one * (8 + 110 * grow)
		ball.Color = Color3.fromRGB(255, 240, 200):Lerp(Color3.fromRGB(200, 80, 40), math.min(1, since / 4))
		ball.Transparency = math.clamp((since - 2) / 7, 0, 1)
		Kit.Move(ball, CFrame.new(zero + up * (30 + rise)))
	end
	local rising = since > 0.4 and since < tune.Detonate + 14
	local height = 40 + 260 * Seeded.Smooth((since - 0.4) / 9)
	local cloud: ParticleEmitter = scene.Store.Cloud
	local column: ParticleEmitter = scene.Store.Column
	cloud.Rate = if rising then 34 * Kit.Scale() * (1 - Seeded.Smooth((since - 11) / 6)) else 0
	column.Rate = if rising then 26 * Kit.Scale() * (1 - Seeded.Smooth((since - 9) / 6)) else 0
	local stem: BasePart = scene.Store.Stem
	stem.Size = Vector3.new(26, math.max(10, height - 30), 26)
	Kit.Move(stem, CFrame.new(zero + up * (height - 30) / 2))
	Kit.Move(scene.Store.Cap, CFrame.new(zero + up * height))
end

local function nukeWave(scene: Scene, t: number, previous: number)
	local radius = EventPlan.Ring(scene.Frame, t)
	local last = EventPlan.Ring(scene.Frame, previous)
	local reach = scene.Def.Radius
	local segments: { BasePart } = scene.Store.Segments
	local dust = scene.Store.Dust
	local zero: Vector3 = scene.Store.Zero
	if radius > 0 and radius < reach then
		ring(scene, radius, segments, 10 + 18 * (1 - radius / reach))
		if Stage.Every(scene, "SweepAt", t, 0.25) then
			Stage.Sweep(scene, zero, radius, 90)
		end
		for _, part in segments do
			part.Transparency = 0.5 + 0.5 * (radius / reach)
		end
		for index, item in dust do
			local angle = (index - 1) / #dust * math.pi * 2
			Kit.Move(
				item.Part,
				CFrame.new(zero + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius + up)
			)
			item.Emitter.Rate = 30 * Kit.Scale()
		end
	elseif last < reach and radius >= reach then
		for _, part in segments do
			Stage.Hide(part)
		end
		for _, item in dust do
			item.Emitter.Rate = 0
		end
	end
	local distance = (Kit.Camera() - zero).Magnitude
	if last < distance and radius >= distance and distance < reach * 1.4 then
		local strength = 1 - distance / (reach * 1.4)
		Kit.Shake(0.5 + 0.7 * strength)
		Kit.Punch(4 + 6 * strength)
		Kit.Play("Event/ShockPass", nil, 0.6 + 0.4 * strength)
		if strength > 0.4 then
			Kit.Play("Event/EarRing", nil, strength)
		end
	end
end

local Nuke: Types.Handler = {
	Start = nukeStart,
	Step = function(scene, t, previous)
		local tune = scene.Def.Tune
		local zero: Vector3 = scene.Store.Zero
		nukeWarning(scene, t)
		if t >= tune.Detonate - 0.9 and t < tune.Detonate then
			local fall = (t - tune.Detonate + 0.9) / 0.9
			local bomb: BasePart? = scene.Store.Bomb
			if not bomb then
				bomb = Stage.Part(
					scene,
					"Block",
					Vector3.new(1.8, 1.8, 5),
					Color3.fromRGB(60, 64, 60),
					Enum.Material.Metal
				)
				scene.Store.Bomb = bomb
				Kit.Play("Event/BombWhistle", zero + up * 200, 1)
			end
			local position = Stage.Fall(zero + up * 300, zero, fall)
			Kit.Move(bomb :: BasePart, CFrame.lookAt(position, zero))
		elseif scene.Store.Bomb then
			Stage.Drop(scene, scene.Store.Bomb)
			scene.Store.Bomb = nil
		end
		if Seeded.Crossed(previous, t, tune.Detonate) then
			local near = 1 - math.clamp((Kit.Camera() - zero).Magnitude / 1200, 0, 1)
			Grade.Flash(Color3.new(1, 1, 1), 1.1 + near, 0.55)
			Kit.Play("Blast/Nuke", nil, 1)
			Kit.Burst("Glow", zero + up * 20, 3, nil, 4)
			Kit.Burst("Debris", zero + up * 4, 30, nil, 2)
			Stage.Crater(zero, tune.CoreRadius, 30)
			Kit.Shake(0.4 * near)
		end
		nukeCloud(scene, t)
		nukeWave(scene, t, previous)
	end,
	Stop = function(scene)
		local siren = scene.Store.Siren
		if siren then
			siren()
		end
	end,
}

return {
	Airstrike = Airstrike,
	MeteorRain = Meteor,
	FireStorm = FireStorm,
	SharkRain = SharkRain,
	Lightning = Lightning,
	Fireworks = Fireworks,
	Nuke = Nuke,
}
