--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EventPlan = require(ReplicatedStorage.Sandbox.EventPlan)
local Seeded = require(ReplicatedStorage.Sandbox.Seeded)
local Figures = require(script.Parent.Parent.Figures)
local Kit = require(script.Parent.Parent.Kit)
local Stage = require(script.Parent.Parent.Stage)
local Types = require(script.Parent.Parent.Types)

type Scene = Types.Scene
type Locate = (frame: EventPlan.Frame, index: number, t: number) -> Vector3
type Member = {
	Figure: Figures.Figure,
	Distance: number,
	Last: Vector3?,
	Lunge: number,
	CheckAt: number,
	Beats: { number },
}
type Options = {
	Figure: string,
	Scale: number?,
	Locate: Locate,
	Stride: number,
	Every: number?,
	Busy: number?,
	Call: string?,
	Sweep: number?,
	Action: ((scene: Scene, member: Member, beat: number, position: Vector3) -> ())?,
	Lift: ((frame: EventPlan.Frame, index: number, t: number, position: Vector3) -> number)?,
}

local up = Vector3.yAxis

local function members(scene: Scene, options: Options): { Member }
	local list: { Member } = {}
	if scene.Hidden then
		return list
	end
	for index = 1, scene.Def.Tune.Count do
		list[index] = {
			Figure = Stage.Figure(scene, options.Figure, options.Scale),
			Distance = 0,
			Last = nil,
			Lunge = 0,
			CheckAt = 0,
			Beats = if options.Every then EventPlan.Beats(scene.Frame, index, options.Every) else {},
		}
	end
	return list
end

local function drive(scene: Scene, options: Options, t: number, previous: number, dt: number)
	local list: { Member } = scene.Store.Members
	local frame = scene.Frame
	local reach = scene.Def.Tune.Reach or scene.Def.Tune.Strike or 5
	local camera = Kit.Camera()
	local tick = (scene.Store.Tick or 0) + 1
	scene.Store.Tick = tick
	for index, member in list do
		local function spot(at: number): Vector3
			return options.Locate(frame, index, at)
		end
		local position = spot(t)
		local far = (position - camera).Magnitude > 320
		if far and (tick + index) % 3 ~= 0 then
			continue
		end
		local facing = EventPlan.Facing(spot, t, -frame.Forward)
		local last = member.Last
		if last then
			member.Distance += (position - last).Magnitude
		end
		member.Last = position
		if t >= member.CheckAt then
			member.CheckAt = t + 0.2
			local near = Stage.Nearest(position + facing * reach * 0.6, reach + 1)
			if near or (options.Sweep and Stage.Sweep(scene, position, reach + 1, options.Sweep)) then
				member.Lunge = 1
			end
		end
		member.Lunge = math.max(0, member.Lunge - dt * 3)
		local busy = EventPlan.Busy(member.Beats, t, options.Busy or 1.5)
		local action = math.max(member.Lunge, if busy >= 0 then math.sin(busy * math.pi) else 0)
		local lift = if options.Lift then options.Lift(frame, index, t, position) else 0
		local root = CFrame.lookAt(position + up * lift, position + up * lift + facing)
		Figures.Pose(
			member.Figure,
			root,
			member.Distance * options.Stride,
			action,
			if busy >= 0 and options.Figure == "Bear" then math.sin(busy * math.pi) else 0
		)
		for _, beat in member.Beats do
			if Seeded.Crossed(previous, t, beat) then
				if options.Call then
					Kit.Play(options.Call, position, 1, 0.88 + (index % 3) * 0.06)
				end
				if options.Action then
					options.Action(scene, member, beat, position)
				end
			end
		end
	end
end

local function pack(options: Options, extra: Types.Handler?): Types.Handler
	return {
		Start = function(scene)
			scene.Store.Members = members(scene, options)
			if extra and extra.Start then
				extra.Start(scene)
			end
		end,
		Step = function(scene, t, previous, dt)
			drive(scene, options, t, previous, dt)
			if extra then
				extra.Step(scene, t, previous, dt)
			end
		end,
	}
end

local function anchor(scene: Scene, size: Vector3): BasePart
	local part = Stage.Part(scene, "Block", size, Color3.new(), nil)
	part.Transparency = 1
	return part
end

local Bees: Types.Handler = {
	Start = function(scene)
		local hive = Stage.Part(
			scene,
			"Ball",
			Vector3.new(4, 5, 4),
			Color3.fromRGB(214, 160, 40),
			Enum.Material.SmoothPlastic
		)
		hive.CFrame = CFrame.new(Stage.Ground(EventPlan.Nest(scene.Frame)) + up * 2.5)
		local swarms = {}
		local bees: { Figures.Figure } = {}
		for index = 1, scene.Def.Tune.Swarms do
			if not scene.Hidden then
				bees[index] = Stage.Figure(scene, "Bees")
			end
			local part = anchor(scene, Vector3.one * 7)
			Stage.Emitter(scene, "Swarm", part, 70)
			swarms[index] = part
			if index <= 2 then
				Stage.Loop(scene, "Event/BeesLoop", part, 0.8)
			end
		end
		scene.Store.Swarms = swarms
		scene.Store.Bees = bees
		scene.Store.Hive = hive
	end,
	Step = function(scene, t, previous)
		local tune = scene.Def.Tune
		for index, part in scene.Store.Swarms :: { BasePart } do
			local position = EventPlan.Swarm(scene.Frame, index, t)
			Kit.Move(part, CFrame.new(position) * CFrame.Angles(0, t * 3, 0))
			local bees = (scene.Store.Bees :: { Figures.Figure })[index]
			if bees then
				Figures.Pose(bees, CFrame.new(position - up), 0, 0)
			end
			if t > tune.From and t < tune.To and Stage.Every(scene, "Sweep" .. index, t, tune.Every) then
				Stage.Sweep(scene, position, tune.Reach, 8)
			end
		end
		if Seeded.Crossed(previous, t, tune.From) then
			Kit.Burst("Debris", scene.Store.Hive.Position, 8)
			Kit.Play("Event/HiveBreak", scene.Store.Hive.Position, 1)
		end
	end,
}

local herd: Types.Handler = {
	Start = function(scene)
		local dust = {}
		for index = 1, 3 do
			local part = anchor(scene, Vector3.new(50, 2, 14))
			local emitter = Stage.Emitter(scene, "Dust", part, 26)
			emitter.Size = NumberSequence.new(6, 18)
			dust[index] = part
		end
		scene.Store.Dust = dust
		Stage.Loop(scene, "Event/HerdLoop", dust[2], 1)
	end,
	Step = function(scene, t, _previous, dt)
		local frame = scene.Frame
		for index, part in scene.Store.Dust :: { BasePart } do
			local ahead = 250 - scene.Def.Tune.Speed * t + 20
			local side = (index - 2) * 48
			Kit.Move(
				part,
				CFrame.lookAt(
					EventPlan.Point(frame, ahead, side, 1),
					EventPlan.Point(frame, ahead - 1, side, 1)
				)
			)
		end
		local front = 250 - scene.Def.Tune.Speed * t
		if Stage.Every(scene, "SweepAt", t, 0.3) then
			local width = scene.Def.Tune.Spread / 2 * EventPlan.Narrow(frame)
			Stage.Sweep(scene, EventPlan.Point(frame, front + 12, 0), width, 40)
		end
		local along = (Kit.Camera() - frame.Center):Dot(frame.Forward)
		local gap = math.abs(along - front - 40)
		if gap < 90 then
			Kit.Shake(dt * 1.4 * (1 - gap / 90))
		end
	end,
}

local pools: Types.Handler = {
	Start = function(scene)
		local list = {}
		for index = 1, scene.Def.Tune.Pools do
			local pool = Stage.Disc(scene, 1, Color3.fromRGB(96, 106, 70), Enum.Material.SmoothPlastic)
			pool.Transparency = 0.15
			list[index] = pool
		end
		scene.Store.Pools = list
	end,
	Step = function(scene, t, previous)
		local open = Seeded.Envelope(t, 1.5, scene.Def.Length - 4, 2.5)
		for index, pool in scene.Store.Pools :: { BasePart } do
			local center = Stage.Ground(EventPlan.Pool(scene.Frame, index))
			if open > 0.02 then
				pool.Size = Vector3.new(0.3, 28 * open, 28 * open)
				Kit.Move(pool, Stage.Flat(center, 0.1))
			else
				Stage.Hide(pool)
			end
			if Seeded.Crossed(previous, t, 1.5) then
				Kit.Burst("Splash", center + up, 14)
			end
		end
	end,
}

local function sink(frame: EventPlan.Frame, index: number, _t: number, position: Vector3): number
	local pool = EventPlan.Pool(frame, (index - 1) % frame.Def.Tune.Pools + 1)
	local out = ((position - pool) * Vector3.new(1, 0, 1)).Magnitude
	return -2.4 * (1 - math.clamp(out / 8, 0, 1))
end

local Snakes: Types.Handler = {
	Start = function(scene)
		local basket = Stage.Part(
			scene,
			"Cylinder",
			Vector3.new(4, 6, 6),
			Color3.fromRGB(170, 130, 70),
			Enum.Material.Fabric
		)
		basket.CFrame = CFrame.new(Stage.Ground(EventPlan.Nest(scene.Frame)) + up * 2)
			* CFrame.Angles(0, 0, math.pi / 2)
		local snakes: { Figures.Figure } = {}
		if not scene.Hidden then
			for index = 1, scene.Def.Tune.Count do
				snakes[index] = Stage.Figure(scene, "Snake", 0.3)
			end
		end
		scene.Store.Snakes = snakes
	end,
	Step = function(scene, t, previous)
		local frame = scene.Frame
		for index, figure in scene.Store.Snakes :: { Figures.Figure } do
			local at = Stage.Ground(EventPlan.Slither(frame, index, t)) + up * 0.3
			local ahead = Stage.Ground(EventPlan.Slither(frame, index, t + 0.12)) + up * 0.3
			local look = if (ahead - at).Magnitude > 0.05 then ahead else at + frame.Forward
			if Stage.Every(scene, "Sweep" .. index, t, 0.5) then
				Stage.Sweep(scene, at, scene.Def.Tune.Reach + 1, 8)
			end
			Figures.Pose(figure, CFrame.lookAt(at, look), 0, 0)
			if index <= 3 and math.floor(t / 3 + index * 0.3) ~= math.floor(previous / 3 + index * 0.3) then
				Kit.Play("Event/SnakeHiss", Stage.Ground(EventPlan.Slither(frame, index, t)), 0.8)
			end
		end
	end,
}

local web: Types.Handler = {
	Start = function(scene)
		local nest = Stage.Ground(EventPlan.Nest(scene.Frame))
		local sheet =
			Stage.Disc(scene, scene.Def.Tune.Web * 2, Color3.fromRGB(235, 235, 240), Enum.Material.Fabric)
		sheet.Transparency = 0.55
		sheet.CFrame = Stage.Flat(nest, 0.12)
		for index = 1, 6 do
			local angle = index / 6 * math.pi * 2
			local tip = nest + Vector3.new(math.cos(angle), 0, math.sin(angle)) * scene.Def.Tune.Web * 1.6
			local strand = Stage.Part(
				scene,
				"Block",
				Vector3.new(0.12, 0.12, (tip - nest).Magnitude),
				Color3.fromRGB(240, 240, 245),
				nil
			)
			strand.Transparency = 0.3
			strand.CFrame = CFrame.lookAt((nest + tip) / 2 + up * 0.4, tip + up * 0.4)
		end
	end,
	Step = function() end,
}

local function trexStart(scene: Scene)
	scene.Store.Rex = Stage.Figure(scene, "Trex")
	scene.Store.Acts = EventPlan.Acts(scene.Frame)
	scene.Store.StepAt = 0
	scene.Store.Distance = 0
end

local function trexStep(scene: Scene, t: number, previous: number)
	local frame = scene.Frame
	local tune = scene.Def.Tune
	local function spot(at: number): Vector3
		return EventPlan.Stride(frame, at, tune.Walk)
	end
	local position = spot(t)
	local facing = EventPlan.Facing(spot, t, -frame.Forward)
	local moved = (spot(t + 0.1) - position).Magnitude * 10
	scene.Store.Distance += moved * (t - previous)
	local acts: { [string]: { number } } = scene.Store.Acts
	local roar = EventPlan.Busy(acts.Roar, t, 1.8)
	local chomp = EventPlan.Busy(acts.Chomp, t, 1)
	local tail = EventPlan.Busy(acts.Tail, t, 1.4)
	local stomp = EventPlan.Busy(acts.Stomp, t, 0.9)
	local action = math.max(
		if roar >= 0 then math.sin(roar * math.pi) else 0,
		if chomp >= 0 then math.sin(chomp * math.pi) else 0
	)
	local turn = if tail >= 0 then math.sin(tail * math.pi * 2) * 1.1 else 0
	local rear = if stomp >= 0
		then math.sin(stomp * math.pi) * 0.25
		elseif roar >= 0 then math.sin(roar * math.pi) * -0.2
		else 0
	local root = CFrame.lookAt(position, position + facing) * CFrame.Angles(0, turn, 0)
	if scene.Store.Rex and not scene.Hidden then
		Figures.Pose(scene.Store.Rex, root, scene.Store.Distance * 0.18, action, rear)
	end
	if moved > 2 and t - scene.Store.StepAt > 1.1 then
		scene.Store.StepAt = t
		Kit.ShakeAt(position, 0.35, 300)
		Kit.Burst("Dust", position + up, 6, nil, 2)
		Kit.Play("Event/RexStep", position, 1)
		Stage.Sweep(scene, position, 16, 25)
	end
	for _, at in acts.Roar do
		if Seeded.Crossed(previous, t, at) then
			Kit.Play("Event/RexRoar", position + up * 24, 1)
			Kit.ShakeAt(position, 0.6, 400)
			Kit.Punch(4)
		end
	end
	for _, at in acts.Chomp do
		if Seeded.Crossed(previous, t, at + 0.4) then
			Kit.Play("Event/RexChomp", position + facing * 14 + up * 10, 1)
			Stage.Sweep(scene, position + facing * 14, 10, 45)
		end
	end
	for _, at in acts.Tail do
		if Seeded.Crossed(previous, t, at + 0.7) then
			Stage.Sweep(scene, position, tune.TailRadius, 50)
		end
	end
	for _, at in acts.Stomp do
		if Seeded.Crossed(previous, t, at + 0.45) then
			Stage.Impact(position + facing * 4, 4, "Event/GiantStomp", false)
			Kit.Burst("Ring", Stage.Ground(position) + up, 1, nil, 4)
		end
	end
end

local function pound(_scene: Scene, _member: Member, _beat: number, position: Vector3)
	task.delay(1.6, function()
		Stage.Impact(position, 2.5, "Event/GroundPound", false)
		Kit.Burst("Ring", Stage.Ground(position) + up, 1, nil, 2)
	end)
end

return {
	BeeSwarm = Bees,
	BullRun = pack({ Figure = "Bull", Locate = EventPlan.Charge, Stride = 0.55 }, herd),
	DogPack = pack({
		Figure = "Dog",
		Locate = EventPlan.Roam,
		Stride = 0.9,
		Every = 4,
		Busy = 0.6,
		Call = "Animal/DogBark",
		Sweep = 16,
	}),
	BearAttack = pack({
		Figure = "Bear",
		Locate = EventPlan.Roam,
		Stride = 0.45,
		Every = 7,
		Busy = 1.4,
		Call = "Animal/BearRoar",
		Sweep = 30,
	}),
	GorillaRampage = pack({
		Figure = "Gorilla",
		Locate = EventPlan.Roam,
		Stride = 0.5,
		Every = 6,
		Busy = 1.6,
		Call = "Animal/GorillaBeat",
		Sweep = 34,
		Action = pound,
	}),
	CrocRaid = pack(
		{ Figure = "Croc", Locate = EventPlan.Lurk, Stride = 0.7, Sweep = 14, Lift = sink },
		pools
	),
	SnakeNest = Snakes,
	SpiderNest = pack({
		Figure = "Spider",
		Locate = EventPlan.Roam,
		Stride = 0.8,
		Every = 5,
		Busy = 0.6,
		Call = "Animal/SpiderHiss",
		Sweep = 12,
	}, web),
	TRex = { Start = trexStart, Step = trexStep },
} :: { [string]: Types.Handler }
