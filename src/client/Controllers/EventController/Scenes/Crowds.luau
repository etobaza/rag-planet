--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Grade = require(script.Parent.Parent.Grade)
local Kit = require(script.Parent.Parent.Kit)
local Stage = require(script.Parent.Parent.Stage)
local Types = require(script.Parent.Parent.Types)

type Scene = Types.Scene
type Drop = EventPlan.Drop

local up = Vector3.yAxis
local party = {
	Color3.fromRGB(255, 60, 150),
	Color3.fromRGB(60, 200, 255),
	Color3.fromRGB(255, 220, 60),
	Color3.fromRGB(140, 90, 255),
	Color3.fromRGB(60, 255, 150),
	Color3.fromRGB(255, 120, 40),
}

local function anchor(scene: Scene, size: Vector3): BasePart
	local part = Stage.Part(scene, "Block", size, Color3.new(), nil)
	part.Transparency = 1
	return part
end

local function discoStart(scene: Scene)
	local tune = scene.Def.Tune
	local center = Stage.Ground(scene.Frame.Center)
	local side = math.round(math.sqrt(tune.Tiles))
	local tiles = {}
	for row = 1, side do
		for column = 1, side do
			local tile = Stage.Part(scene, "Block", Vector3.new(7.6, 0.3, 7.6), party[1], Enum.Material.Neon)
			tile.Transparency = 0.2
			tile.CFrame = CFrame.new(
				center + Vector3.new((row - (side + 1) / 2) * 8, 0.16, (column - (side + 1) / 2) * 8)
			)
			table.insert(tiles, tile)
		end
	end
	scene.Store.Tiles = tiles
	local ball = Stage.Part(scene, "Ball", Vector3.one * 7, Color3.fromRGB(220, 224, 232), Enum.Material.Foil)
	ball.Reflectance = 0.5
	scene.Store.Ball = ball
	local glints = Stage.Emitter(scene, "Sparks", ball, 12)
	glints.Speed = NumberRange.new(30, 60)
	glints.Acceleration = Vector3.zero
	local light = Instance.new("PointLight")
	light.Range = 48
	light.Brightness = 2
	light.Shadows = false
	light.Parent = ball
	scene.Store.Light = light
	local hub = Instance.new("Attachment")
	hub.Parent = ball
	local beams = {}
	for index = 1, Kit.Count(tune.Beams) do
		local target = Instance.new("Attachment")
		target.Parent = workspace.Terrain
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = hub, target
		beam.Width0, beam.Width1 = 0.6, 9
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(0.35, 0.8)
		beam.Color = ColorSequence.new(party[(index - 1) % #party + 1])
		beam.Parent = ball
		beams[index] = { Beam = beam, Target = target }
	end
	scene.Store.Beams = beams
end

local function discoStep(scene: Scene, t: number, previous: number)
	local tune = scene.Def.Tune
	local center = Stage.Ground(scene.Frame.Center)
	local lift = Seeded.Smooth(t / 2.5) * (1 - Seeded.Smooth((t - scene.Def.Length + 2.5) / 2.5))
	local ballAt = center + up * (tune.Height + 30 * (1 - lift))
	Kit.Move(scene.Store.Ball, CFrame.new(ballAt) * CFrame.Angles(0, t * 1.2, 0))
	local beat = math.floor(t * 2)
	local beatBefore = math.floor(previous * 2)
	local dancing = t >= tune.From and t < tune.From + tune.Dance
	if beat ~= beatBefore then
		for index, tile in scene.Store.Tiles :: { BasePart } do
			tile.Color = party[Seeded.Int(scene.Frame.Seed, beat * 64 + index, 251, 1, #party)]
			tile.Transparency = if dancing then 0.1 else 0.5
		end
		local light: PointLight = scene.Store.Light
		light.Color = party[beat % #party + 1]
		if dancing then
			Grade.Flash(party[beat % #party + 1], 0.06, 3)
		end
	end
	for index, item in scene.Store.Beams do
		local angle = t * (0.9 + index * 0.13) + index * 0.8
		local reach = 14 + 16 * (0.5 + 0.5 * math.sin(t * 0.7 + index))
		item.Target.WorldPosition = center
			+ Vector3.new(math.cos(angle) * reach, 0.2, math.sin(angle) * reach)
		item.Beam.Enabled = lift > 0.3
	end
	if Seeded.Crossed(previous, t, tune.From) then
		Kit.Burst("Confetti", ballAt, 60)
	end
end

local function cloudStart(scene: Scene, height: number, color: Color3)
	local sky = anchor(scene, Vector3.new(200, 16, 200))
	sky.CFrame = CFrame.new(Stage.Ground(scene.Frame.Center) + up * height)
	local cloud = Stage.Emitter(scene, "Smoke", sky, 10)
	cloud.Size = NumberSequence.new(40, 70)
	cloud.Lifetime = NumberRange.new(6, 9)
	cloud.Speed = NumberRange.new(1, 3)
	cloud.Color = ColorSequence.new(color)
	cloud.Acceleration = Vector3.zero
	scene.Store.Cloud = cloud
end

local function rainStart(scene: Scene)
	local tune = scene.Def.Tune
	scene.Store.Drops = EventPlan.Drops(scene.Frame, tune.Count, tune.From, tune.To, scene.Def.Radius, 161)
	cloudStart(scene, tune.Height + 20, Color3.fromRGB(96, 100, 112))
end

local function rainStep(scene: Scene, t: number, previous: number)
	local tune = scene.Def.Tune
	local fall = math.sqrt(2 * tune.Height / 60)
	for _, drop in scene.Store.Drops :: { Drop } do
		local key = "R" .. drop.Index
		Stage.Marker(
			scene,
			key,
			drop.Point,
			4,
			t >= drop.Time and t < drop.Time + fall,
			Color3.fromRGB(255, 200, 80)
		)
		Stage.Pulse(scene, key, t)
		if Seeded.Crossed(previous, t, drop.Time) then
			local spot = Stage.Ground(drop.Point) + up * tune.Height
			Kit.Burst("Glow", spot, 1, nil, 2)
			Kit.Burst("Smoke", spot, 2)
			Kit.Play("Event/FallWhistle", spot, 0.8, 0.9 + drop.Size * 0.3)
		end
	end
	scene.Store.Cloud.Rate = 10 * Kit.Scale() * Seeded.Envelope(t, 1, scene.Def.Length - 3, 2)
end

local function crateStart(scene: Scene)
	local crate = Stage.Part(
		scene,
		"Block",
		Vector3.new(7, 7, 7),
		Color3.fromRGB(160, 116, 64),
		Enum.Material.WoodPlanks
	)
	scene.Store.Crate = crate
	scene.Store.Nest = Stage.Ground(EventPlan.Nest(scene.Frame))
end

local function crateStep(scene: Scene, t: number, previous: number)
	local tune = scene.Def.Tune
	local nest: Vector3 = scene.Store.Nest
	local crate: BasePart? = scene.Store.Crate
	if crate then
		if t < tune.Open then
			local fall = Seeded.Phase(t, 0, tune.Drop)
			local spot = Stage.Fall(nest + up * 220, nest + up * 3.5, fall)
			local wobble = if t > tune.Drop then math.sin(t * 30) * 0.06 * (t - tune.Drop) else 0
			Kit.Move(crate, CFrame.new(spot) * CFrame.Angles(wobble, t * 0.5, -wobble))
		else
			Stage.Drop(scene, crate)
			scene.Store.Crate = nil
		end
	end
	if Seeded.Crossed(previous, t, tune.Drop) then
		Stage.Impact(nest, 1.2, "Event/CrateLand", false)
	end
	if Seeded.Crossed(previous, t, tune.Open) then
		Kit.Burst("Confetti", nest + up * 4, 70)
		Kit.Burst("Debris", nest + up * 3, 16)
		Kit.Burst("Glow", nest + up * 4, 1, nil, 2)
		Kit.Play("Event/CratePop", nest, 1)
	end
end

local function giantRig(scene: Scene): Model?
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local source = rigs and rigs:FindFirstChild("Dummy")
	if not source or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
			item.Massless = true
			item.Anchored = item.Name == "HumanoidRootPart"
			item.CastShadow = item.Name == "UpperTorso" or item.Name == "LowerTorso"
		elseif item:IsA("Script") or item:IsA("LocalScript") then
			item:Destroy()
		end
	end
	model.Name = "EventGiant"
	model.Parent = workspace:FindFirstChild("EventFx") or workspace
	model:ScaleTo(scene.Def.Tune.Scale)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	end
	return model
end

local function clips(model: Model): { [string]: AnimationTrack }
	local tracks: { [string]: AnimationTrack } = {}
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local rigs = ReplicatedStorage:FindFirstChild("Rigs")
	local folder = rigs and rigs:FindFirstChild("Animations")
	if not humanoid or not folder then
		return tracks
	end
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	for _, name in { "Walk", "Idle", "Kick", "Throw", "SwingTwoHand", "Cheer" } do
		local clip = folder:FindFirstChild(name)
		if clip and clip:IsA("Animation") then
			local ok, track = pcall(animator.LoadAnimation, animator, clip)
			if ok and track then
				tracks[name] = track
			end
		end
	end
	return tracks
end

local function play(scene: Scene, name: string)
	local tracks: { [string]: AnimationTrack } = scene.Store.Tracks
	if scene.Store.Playing == name then
		return
	end
	local current = tracks[scene.Store.Playing]
	if current then
		current:Stop(0.25)
	end
	local track = tracks[name]
	if track then
		track:Play(0.25)
	end
	scene.Store.Playing = name
end

local function giantStart(scene: Scene)
	local model = giantRig(scene)
	if not model then
		return
	end
	scene.Store.Model = model
	scene.Store.Root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	scene.Store.Tracks = clips(model)
	scene.Store.Acts = EventPlan.Acts(scene.Frame)
	local root = scene.Store.Root :: BasePart?
	scene.Store.Lift = if root then root.Size.Y * 0.5 + 2 * scene.Def.Tune.Scale else 0
	scene.Store.StepAt = 0
end

local function giantStep(scene: Scene, t: number, previous: number)
	local root: BasePart? = scene.Store.Root
	if not root then
		return
	end
	local tune = scene.Def.Tune
	local frame = scene.Frame
	local function spot(at: number): Vector3
		return EventPlan.Stride(frame, at, tune.Walk)
	end
	local position = spot(t)
	local facing = EventPlan.Facing(spot, t, -frame.Forward)
	local speed = (spot(t + 0.1) - position).Magnitude * 10
	Kit.Move(root, CFrame.lookAt(position + up * scene.Store.Lift, position + up * scene.Store.Lift + facing))
	local acts: { [string]: { number } } = scene.Store.Acts
	local action = if EventPlan.Busy(acts.Stomp, t, 1.1) >= 0
		then "Kick"
		elseif EventPlan.Busy(acts.Throw, t, 1.3) >= 0 then "Throw"
		elseif EventPlan.Busy(acts.Sweep, t, 1.2) >= 0 then "SwingTwoHand"
		elseif speed > 2 then "Walk"
		else "Idle"
	play(scene, action)
	if speed > 2 and t - scene.Store.StepAt > 0.85 then
		scene.Store.StepAt = t
		Kit.ShakeAt(position, 0.3, 260)
		Kit.Burst("Dust", position + up, 6, nil, 2)
		Kit.Play("Event/GiantStep", position, 1)
		Stage.Sweep(scene, position, 16, 28)
	end
	for _, at in acts.Stomp do
		if Seeded.Crossed(previous, t, at + 0.55) then
			local foot = position + facing * 7
			Stage.Impact(foot, 5, "Event/GiantStomp", false)
			Kit.Burst("Ring", Stage.Ground(foot) + up, 1, nil, 4)
			Kit.Punch(3)
		end
	end
	for _, at in acts.Throw do
		if Seeded.Crossed(previous, t, at) then
			Kit.Play("Event/GiantThrow", position + up * 30, 1)
		end
	end
	for _, at in acts.Sweep do
		if Seeded.Crossed(previous, t, at + 0.5) then
			Stage.Sweep(scene, position, 40, 50)
		end
	end
end

local function giantStop(scene: Scene)
	local model: Model? = scene.Store.Model
	if model then
		Kit.Burst("Smoke", model:GetPivot().Position, 20, nil, 4)
		model:Destroy()
	end
end

local function zombieStart(scene: Scene)
	local mist = anchor(scene, Vector3.new(220, 3, 220))
	mist.CFrame = CFrame.new(Stage.Ground(scene.Frame.Center) + up * 2)
	local fog = Stage.Emitter(scene, "Smoke", mist, 6)
	fog.Color = ColorSequence.new(Color3.fromRGB(120, 160, 96), Color3.fromRGB(160, 176, 140))
	fog.Size = NumberSequence.new(24, 40)
	fog.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.88),
		NumberSequenceKeypoint.new(1, 1),
	})
	fog.Lifetime = NumberRange.new(8, 12)
	fog.Speed = NumberRange.new(1, 2)
	fog.Acceleration = Vector3.zero
	scene.Store.Fog = fog
end

local function zombieStep(scene: Scene, t: number, previous: number)
	local tune = scene.Def.Tune
	scene.Store.Fog.Rate = 3 * Kit.Scale() * Seeded.Envelope(t, 3, scene.Def.Length - 9, 6)
	if Seeded.Crossed(previous, t, 1) then
		Kit.Play("Event/Bell", nil, 1)
	end
	if Seeded.Crossed(previous, t, tune.Rise) then
		Grade.Flash(Color3.fromRGB(170, 255, 140), 0.35, 1.2)
		Kit.Play("Event/ZombieRise", nil, 1)
		Kit.ShakeAt(scene.Frame.Center, 0.35, 300)
	end
end

local function rescueStart(scene: Scene)
	local tune = scene.Def.Tune
	scene.Store.Drops = EventPlan.Drops(scene.Frame, tune.Count, tune.From, tune.To, scene.Def.Radius, 171)
	scene.Store.Beacons = {}
end

local function rescueStep(scene: Scene, t: number, previous: number)
	local tune = scene.Def.Tune
	Stage.Mood(scene, "Siren", 0.45 + 0.35 * math.sin(t * 5), 4)
	local beacons: { [number]: BasePart } = scene.Store.Beacons
	for _, drop in scene.Store.Drops :: { Drop } do
		local height = EventPlan.Height(scene.Frame, drop.Index)
		local fall = math.sqrt(2 * height / 60)
		local shown = t >= drop.Time - tune.Warn and t < drop.Time + fall
		local key = "S" .. drop.Index
		Stage.Marker(scene, key, drop.Point, 6, shown, Color3.fromRGB(255, 80, 70))
		Stage.Pulse(scene, key, t)
		local beacon = beacons[drop.Index]
		if shown and not beacon then
			local made = Stage.Part(
				scene,
				"Block",
				Vector3.new(1.2, 70, 1.2),
				Color3.fromRGB(255, 90, 80),
				Enum.Material.Neon
			)
			made.Transparency = 0.55
			made.CFrame = CFrame.new(Stage.Ground(drop.Point) + up * 35)
			beacons[drop.Index] = made
		elseif not shown and beacon then
			beacons[drop.Index] = nil
			Stage.Drop(scene, beacon)
		end
		if Seeded.Crossed(previous, t, drop.Time - tune.Warn) then
			Kit.Play("Event/RescueBeep", Stage.Ground(drop.Point), 1)
		end
		if Seeded.Crossed(previous, t, drop.Time) then
			Kit.Play("Event/FallScream", Stage.Ground(drop.Point) + up * height, 1)
		end
	end
end

local function discoStop(scene: Scene)
	for _, item in scene.Store.Beams do
		item.Beam:Destroy()
		item.Target:Destroy()
	end
	local light: PointLight? = scene.Store.Light
	if light then
		light:Destroy()
	end
end

return {
	Disco = { Start = discoStart, Step = discoStep, Stop = discoStop },
	DummyRain = { Start = rainStart, Step = rainStep },
	MiniDummies = { Start = crateStart, Step = crateStep },
	GiantDummy = { Start = giantStart, Step = giantStep, Stop = giantStop },
	ZombieOutbreak = { Start = zombieStart, Step = zombieStep },
	Rescue = { Start = rescueStart, Step = rescueStep },
} :: { [string]: Types.Handler }
