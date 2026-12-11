--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Crumple = require(ReplicatedStorage.Sandbox.Crumple)
local Dented = require(ReplicatedStorage.Config.Crumple)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local CrashCar = {}

local top = 130
local accel = 60
local windup = 1.1
local crashHold = 2.5
local returnSpeed = 30
local crashGap = 0.65
local carLength = 19.7
local wallDepth = 7
local tileLength = 32
local colors = Shape.Colors
local metal = Enum.Material.Metal
local parts = {
	"Body",
	"Roof",
	"Hood",
	"Sills",
	"Trim",
	"Glass",
	"FrontGlass",
	"Seats",
	"Fittings",
	"Lamps",
	"Tail",
	"WheelFL",
	"WheelFR",
	"WheelRL",
	"WheelRR",
}

type Rider = { Model: Model?, Player: Player?, Release: () -> () }

type Plan = { Segments: { Glide.Segment }, Crash: number, Return: number, Finish: number }

local function plan(travel: number): Plan
	local sprint = math.min(travel, top * top / (2 * accel))
	local rise = math.sqrt(2 * sprint / accel)
	local peak = accel * rise
	local cruise = if peak > 0 then (travel - sprint) / peak else 0
	local gapAt = math.max(travel - crashGap, 0)
	local hit = if gapAt <= sprint
		then math.sqrt(2 * gapAt / accel)
		else rise + (gapAt - sprint) / math.max(peak, 1e-3)
	local crashAt = windup + hit
	local arrive = windup + rise + cruise
	local back = crashAt + crashHold
	local home = travel / returnSpeed
	return {
		Segments = {
			Glide.Hold(windup, 0),
			Glide.Fall(rise, 0, sprint, 0),
			Glide.Ease("Linear", cruise, sprint, travel),
			Glide.Hold(math.max(back - arrive, 0), travel),
			Glide.Ease("Linear", home, travel, 0),
		},
		Crash = crashAt,
		Return = back,
		Finish = back + home,
	}
end

local function seatedBody(character: Model, player: boolean): () -> ()
	local flags: { [BasePart]: { boolean } } = {}
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			flags[part] = { part.CanCollide, part.Massless }
			part.CanCollide, part.Massless = false, true
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rotate, evaluate, sit = false, false, false
	local track: AnimationTrack? = nil
	if humanoid then
		rotate, evaluate, sit = humanoid.AutoRotate, humanoid.EvaluateStateMachine, humanoid.Sit
		humanoid.AutoRotate, humanoid.EvaluateStateMachine, humanoid.Sit = false, false, true
		if player then
			local animator = humanoid:FindFirstChildOfClass("Animator")
			local animate = character:FindFirstChild("Animate")
			local folder = animate and animate:FindFirstChild("sit")
			local animation = folder and folder:FindFirstChildOfClass("Animation")
			if animator and animation then
				local pose = animator:LoadAnimation(animation)
				pose.Priority, pose.Looped = Enum.AnimationPriority.Action3, true
				pose:Play(0.1)
				track = pose
			end
		end
	end
	return function()
		if track then
			track:Stop(0)
			track:Destroy()
		end
		if humanoid and humanoid.Parent then
			humanoid.AutoRotate, humanoid.EvaluateStateMachine, humanoid.Sit = rotate, evaluate, sit
		end
		for part, old in flags do
			if part.Parent then
				part.CanCollide, part.Massless = old[1], old[2]
			end
		end
	end
end

local function railStandIn(length: number): (model: Model) -> ()
	return function(model: Model)
		Shape.Part(
			model,
			"Bed",
			Vector3.new(12, 0.4, length),
			CFrame.new(0, 0.2, 0),
			colors.Dark,
			Enum.Material.Concrete
		)
		for _, x in { -5.6, 5.6 } do
			Shape.Part(
				model,
				"Guide",
				Vector3.new(0.6, 0.8, length),
				CFrame.new(x, 0.8, 0),
				colors.Yellow,
				metal
			)
		end
		Shape.Marker(model, "Start", CFrame.new(0, 0.4, length / 2))
		Shape.Marker(model, "End", CFrame.new(0, 0.4, -length / 2))
	end
end

local function wallStandIn(model: Model)
	Shape.Part(
		model,
		"Block",
		Vector3.new(26, 10, 6),
		CFrame.new(0, 5, 0.5),
		colors.Concrete,
		Enum.Material.Concrete
	)
	Shape.Part(
		model,
		"Pad",
		Vector3.new(22, 7, 1),
		CFrame.new(0, 4.5, -3),
		colors.Orange,
		Enum.Material.Rubber
	)
	Shape.Part(model, "Stripes", Vector3.new(26, 1, 0.2), CFrame.new(0, 9.4, -2.6), colors.Yellow, nil, false)
	Shape.Marker(model, "Face", CFrame.new(0, 4.5, -3.5))
end

local function carStandIn(model: Model)
	Shape.Part(model, "Body", Vector3.new(8.8, 2.6, 19.4), CFrame.new(0, 2.2, 0), colors.Yellow, metal)
	Shape.Part(model, "Roof", Vector3.new(7.6, 0.35, 5.2), CFrame.new(0, 6.25, 0.9), colors.Yellow, metal)
	Shape.Part(model, "Trim", Vector3.new(8.8, 0.6, 19.7), CFrame.new(0, 1.87, 0), colors.Dark, nil, false)
	Shape.Part(
		model,
		"Seats",
		Vector3.new(7.4, 2.8, 2.2),
		CFrame.new(0, 2.9, -0.4),
		colors.Dark,
		Enum.Material.Fabric,
		false
	)
	local panes = {
		{ Name = "FrontGlass", Z = -2.31, Tilt = 38.5 },
		{ Name = "Glass", Z = 4.12, Tilt = -34.8 },
	}
	for _, pane in panes do
		local glass = Shape.Part(
			model,
			pane.Name,
			Vector3.new(7.4, 2.3, 0.2),
			CFrame.new(0, 5.12, pane.Z) * CFrame.Angles(math.rad(pane.Tilt), 0, 0),
			colors.Glass,
			Enum.Material.SmoothPlastic,
			false
		)
		glass.Transparency = 0.4
	end
	local wheels: { [string]: Vector3 } = {
		WheelFL = Vector3.new(-3.9, 1.53, -5.8),
		WheelFR = Vector3.new(3.9, 1.53, -5.8),
		WheelRL = Vector3.new(-3.9, 1.53, 5.8),
		WheelRR = Vector3.new(3.9, 1.53, 5.8),
	}
	for name, at in wheels do
		local wheel = Shape.Cylinder(
			model,
			name,
			1.02,
			3.06,
			CFrame.new(at),
			colors.Rubber,
			Enum.Material.Rubber,
			false
		)
		Shape.Moving(wheel, "Spin", Vector3.xAxis, 0, wheel.CFrame)
	end
	Shape.Marker(model, "Seat", CFrame.new(-2.08, 1.81, -0.6))
	Shape.Marker(model, "Board", CFrame.new(-7.45, 1.35, -0.6) * CFrame.Angles(0, -math.pi / 2, 0))
	Shape.Marker(
		model,
		"Windscreen",
		CFrame.lookAt(Vector3.new(-2.08, 5.1, -2.32), Vector3.new(-2.08, 5.38, -3.28))
	)
	Shape.Marker(model, "Front", CFrame.new(0, 1.9, -9.9))
end

local function present(model: Model, names: { string }): { string }
	local list = {}
	for _, name in names do
		if Shape.Find(model, name) then
			table.insert(list, name)
		end
	end
	return list
end

local function lay(context: Types.Context, place: CFrame, from: number, to: number, parent: Model)
	local kit = context.Kit
	if kit and kit.Has("CrashRail") then
		local count = math.ceil((from - to) / tileLength)
		local span = (from - to) / count
		for index = 0, count - 1 do
			local z = from - span / 2 - index * span
			local tile = Shape.Spawn(
				context,
				"CrashRail",
				place * CFrame.new(0, 0, z),
				parent,
				railStandIn(tileLength)
			)
			tile:ScaleTo(span / tileLength)
		end
	else
		Shape.Spawn(
			context,
			"CrashRail",
			place * CFrame.new(0, 0, (from + to) / 2),
			parent,
			railStandIn(from - to)
		)
	end
end

function CrashCar.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Model(zone.Name, place)
	model.Parent = context.Root
	local wallZ = -zone.D / 2 + wallDepth / 2
	lay(context, place, zone.D / 2, wallZ + wallDepth / 2, model)
	local wall = Shape.Spawn(
		context,
		"CrashWall",
		place * CFrame.new(0, 0, wallZ) * CFrame.Angles(0, math.pi, 0),
		model,
		wallStandIn
	)
	local face = Shape.At(wall, "Face")
	local restZ = zone.D / 2 - carLength / 2 - 6
	local guideHeight = if context.Kit and context.Kit.Has("CrashRail") then 0.505 else 0.405
	local car = Shape.Spawn(context, "CrashCar", place * CFrame.new(0, guideHeight, restZ), model, carStandIn)
	local core = Shape.Need(car, "Body")
	local nose = Shape.Follow(car, "Front", core)
	local screenMarker = Shape.Follow(car, "Windscreen", core)
	local seat = Shape.Follow(car, "Seat", core)
	if not Shape.Attachment(car, "Board") then
		Shape.Marker(car, "Board", CFrame.new(-7.45, 1.35, -0.6) * CFrame.Angles(0, -math.pi / 2, 0))
	end
	local approach = Shape.Follow(car, "Board", core)
	local glass = Shape.Find(car, "FrontGlass") or Shape.Find(car, "Glass")
	local glassAlpha = if glass then glass.Transparency else 1
	core:SetAttribute("Axis", Vector3.new(0, 0, -1))
	CollectionService:AddTag(car, Dented.Tag)
	local group = Motion.Group(car, present(car, parts))
	Motion.RollWheels(group)
	local carRig = GlideRig.Group(group, false)
	local harness = Shape.Part(
		car,
		"Harness",
		Vector3.one,
		Shape.Root(car).CFrame:ToObjectSpace(core.CFrame),
		colors.Dark,
		nil,
		false
	)
	harness.Transparency = 1
	local harnessRig =
		GlideRig.new(harness, group.Pivot, carRig.Axis, false, group.Pivot:ToObjectSpace(harness.CFrame))
	local noseOffset = nose.CFrame
	local frontStart = nose.WorldCFrame
	local travel = math.max(0, (face.Position - frontStart.Position):Dot(frontStart.LookVector) - 0.15)
	local route = plan(travel)
	local startedAt = 0
	local previous = frontStart
	local token = 0
	local phase: string = "Ready"
	local speed = 0
	local rider: Rider? = nil
	local operator: Player? = nil
	local job: Types.Job? = nil
	local cooldown: { [Instance]: number } = {}
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local sendPrompt: ProximityPrompt
	local ridePrompt: ProximityPrompt
	local drivePrompt: ProximityPrompt

	local function prompts(on: boolean)
		sendPrompt.Enabled = on and rider == nil
		local riderWaiting = rider ~= nil and rider.Player ~= nil
		ridePrompt.Enabled = on and (rider == nil or riderWaiting)
		ridePrompt.ActionText = if riderWaiting then "Get out" else "Ride"
		drivePrompt.Enabled = on and riderWaiting
	end

	local function unload(): Rider?
		local current = rider
		rider = nil
		if current then
			current.Release()
		end
		return current
	end

	local function settle(offset: number)
		GlideRig.Apply(carRig, offset)
		GlideRig.Apply(harnessRig, offset)
	end

	local function finish()
		GlideRig.Snap(carRig, 0)
		GlideRig.Snap(harnessRig, 0)
		car:SetAttribute("RailRunning", false)
		previous = nose.WorldCFrame
		if glass then
			glass.Transparency = glassAlpha
		end
		phase = "Ready"
		speed = 0
		car:SetAttribute(Dented.Attribute, nil)
		Sfx.Loop(context, core, "World", "Engine", false)
		control.Enable(true)
		prompts(true)
	end

	local function ram(front: CFrame)
		local now = os.clock()
		local reach = (front.Position - previous.Position).Magnitude + 3
		local box = previous:Lerp(front, 0.5)
		previous = front
		local models, people = Crowd.Query(context, box, Vector3.new(9, 7, reach), true)
		for index, body in models do
			local torso = Crowd.Torso(body)
			local seated = rider and rider.Model == body
			if index > 8 or not torso or seated or (cooldown[body] or 0) > now then
				continue
			end
			cooldown[body] = now + 1
			local velocity = front.LookVector * speed * 0.9 + Vector3.yAxis * (8 + speed * 0.12)
			Crowd.Strike(context, torso, velocity, Body.Blunt, 8 + speed * 0.35, "Vehicle", operator)
			Crowd.Fx(context, Wire.Thud, torso.Position, -front.LookVector, math.min(speed, 100))
			Crowd.Caption(body, "Run over by the crash car!")
			Crowd.Say(context, body, "Thrown")
		end
		for _, player in people do
			if not (rider and rider.Player == player) and (cooldown[player] or 0) <= now then
				cooldown[player] = now + 1
				Crowd.Knock(context, player, front.LookVector * speed * 0.9 + Vector3.yAxis * 10, "Vehicle")
			end
		end
	end

	local function crash(current: number, impact: number)
		phase = "Crashed"
		settle(travel)
		speed = 0
		local frame = (car.PrimaryPart or core).CFrame
		local depth, radius = Crumple.Crash(impact, Vehicles.Rows.Car.CrashSpeed, 1)
		car:SetAttribute(
			Dented.Attribute,
			Crumple.Encode({
				{
					Point = frame:PointToObjectSpace(nose.WorldPosition),
					Push = frame:VectorToObjectSpace(-nose.WorldCFrame.LookVector) * depth,
					Radius = radius,
					Kind = Crumple.Kinds.Crash,
				},
			})
		)
		Sfx.Loop(context, core, "World", "Engine", false)
		local screen = screenMarker.WorldCFrame
		if glass then
			glass.Transparency = 1
		end
		Crowd.Shake(context, face.Position, 0.8)
		Crowd.Fx(context, Wire.Shatter, screen.Position, screen.LookVector, 8)
		Crowd.Fx(context, Wire.Spark, face.Position, -face.LookVector, 8)
		Crowd.Fx(context, Wire.Dust, face.Position, Vector3.yAxis, 10)
		Sfx.Play(context, core, "Hit", "Crash")
		Crowd.Seen(context, face.Position, "Crash", 120)
		local fling = screen.LookVector * impact * 0.85 + Vector3.yAxis * 22
		local occupant = unload()
		if occupant and occupant.Model and occupant.Model.Parent then
			local dummy = occupant.Model
			local torso = Crowd.Torso(dummy)
			if torso then
				dummy:PivotTo(screen * CFrame.new(0, 0, -2) * torso.CFrame:ToObjectSpace(dummy:GetPivot()))
			end
			Crowd.Launch(context, dummy, fling, operator, "CrashCar", true)
			local head = dummy:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				Crowd.Hurt(context, dummy, head, Body.Blunt, 10 + impact * 0.2, Vector3.zero, operator)
			end
			task.delay(0.5, function()
				if dummy.Parent then
					Crowd.Caption(dummy, "Through the windscreen!")
					Crowd.Say(context, dummy, "Crash")
				end
			end)
		elseif occupant and occupant.Player then
			local player = occupant.Player
			local character = player.Character
			if character then
				character:PivotTo(screen * CFrame.new(0, 1, -3))
			end
			Crowd.Knock(context, player, fling, "Vehicle")
		else
			Crowd.Caption(car, `Crashed at {math.round(impact)} studs/s`)
		end
		task.delay(crashHold, function()
			if current == token then
				phase = "Return"
			end
		end)
	end

	local function step(current: number): boolean?
		if current ~= token then
			return false
		end
		local elapsed = workspace:GetServerTimeNow() - startedAt
		local offset = GlideRig.Value(carRig)
		if phase == "Run" then
			speed = GlideRig.Rate(carRig)
			Sfx.Loop(context, core, "World", "Engine", true, 0.6 + speed / top * 0.9)
			ram(GlideRig.Pose(carRig, offset) * noseOffset)
		elseif phase == "Return" then
			if elapsed >= route.Finish then
				finish()
				return false
			end
			settle(offset)
		end
		return true
	end

	local function start(player: Player)
		if phase ~= "Ready" then
			return
		end
		token += 1
		local current = token
		operator = player
		phase = "Windup"
		control.Enable(false)
		prompts(false)
		table.clear(cooldown)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "CrashCar")
		end
		Sfx.Play(context, core, "World", "EngineStart")
		Crowd.Caption(car, "Revving...")
		Crowd.Seen(context, face.Position, "Toy", 120)
		local front = nose.WorldCFrame
		Crowd.Fx(context, Wire.Smoke, front.Position - front.LookVector * carLength, Vector3.yAxis, 6)
		GlideRig.Play(carRig, route.Segments)
		GlideRig.Play(harnessRig, route.Segments)
		startedAt = workspace:GetServerTimeNow()
		task.delay(windup, function()
			if current ~= token then
				return
			end
			phase = "Run"
			speed = 0
			car:SetAttribute("RailRunning", true)
			job = Jobs.Every(context, "CrashCar", 0.1, function()
				return step(current)
			end)
		end)
		task.delay(route.Crash, function()
			if current ~= token or (phase :: string) ~= "Run" then
				return
			end
			local track = carRig.Track
			local impact = if track then Glide.Rate(track, startedAt + route.Crash) else 0
			speed = impact
			ram(GlideRig.Pose(carRig, travel - crashGap) * noseOffset)
			crash(current, impact)
		end)
	end

	local function board(dummy: Model)
		if phase ~= "Ready" or rider then
			return
		end
		local releaseBody = seatedBody(dummy, false)
		local releaseHarness = Crowd.Strap(
			context,
			dummy,
			harness,
			harness.CFrame:ToObjectSpace(core.CFrame * (seat.CFrame + Vector3.yAxis * 1.26)),
			false,
			"Sit"
		)
		local held = dummy:GetAttributeChangedSignal("Mode"):Connect(function()
			if rider and rider.Model == dummy and dummy:GetAttribute("Mode") == "Held" then
				unload()
				prompts(phase == "Ready")
			end
		end)
		rider = {
			Model = dummy,
			Player = nil,
			Release = function()
				held:Disconnect()
				releaseHarness()
				releaseBody()
			end,
		}
		prompts(true)
		Crowd.Caption(dummy, "Strapped into the crash car")
		Crowd.Say(context, dummy, "Scared")
	end

	local function send(player: Player)
		if phase ~= "Ready" or rider then
			return
		end
		operator = player
		local entry = approach.WorldCFrame
		Crowd.Fetch(context, {
			At = entry,
			Walk = (core.CFrame * CFrame.new(0, 0, core.Size.Z / 2 + 3)).Position * Vector3.new(1, 0, 1)
				+ Vector3.yAxis * (entry.Y - guideHeight - 1.35),
			Near = 12,
			Owner = car,
			CanBoard = function(dummy: Model)
				return Crowd.Calm(context, dummy)
			end,
			Board = board,
		})
	end

	local function ride(player: Player)
		local character = player.Character
		local rootPart = Crowd.Root(player)
		if phase ~= "Ready" or not character or not rootPart then
			return
		end
		if rider then
			if rider.Player == player then
				unload()
				character:PivotTo(approach.WorldCFrame + Vector3.yAxis * 1.45)
				prompts(true)
			end
			return
		end
		operator = player
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		local releaseBody = seatedBody(character, true)
		local mount = seat.WorldCFrame + Vector3.yAxis * 0.9
		character:PivotTo(mount * rootPart.CFrame:ToObjectSpace(character:GetPivot()))
		local weld = Instance.new("WeldConstraint")
		weld.Name = "CrashHarness"
		weld.Part0 = harness
		weld.Part1 = rootPart
		weld.Parent = rootPart
		local function leave()
			if rider and rider.Player == player then
				unload()
				prompts(phase == "Ready")
			end
		end
		local died = humanoid.Died:Connect(leave)
		local removed = player.CharacterRemoving:Connect(leave)
		rider = {
			Model = nil,
			Player = player,
			Release = function()
				died:Disconnect()
				removed:Disconnect()
				weld:Destroy()
				releaseBody()
				pcall(rootPart.SetNetworkOwner, rootPart, player)
			end,
		}
		prompts(true)
		Crowd.Caption(car, "Buckle up!")
	end

	control = Controls.Add(
		context,
		"Button",
		place * CFrame.new(10, 0, restZ - carLength / 2 - 0.5),
		"Start",
		"Crash buggy",
		0.3,
		start
	)
	sendPrompt = Shape.Prompt(approach, "Send a dummy", "Crash buggy", 0.3, 12, send)
	ridePrompt = Shape.Prompt(approach, "Ride", "Crash buggy", 0.3, 8, ride)
	ridePrompt.KeyboardKeyCode = Enum.KeyCode.F
	ridePrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	drivePrompt = Shape.Prompt(seat, "Start run", "Crash buggy", 0.3, 3.8, function(player)
		if rider and rider.Player == player then
			start(player)
		end
	end)
	drivePrompt.Enabled = false

	local function reset()
		token += 1
		Jobs.Stop(job)
		job = nil
		unload()
		finish()
	end

	local function kept(by: Player?): { Model }?
		local player = rider and rider.Player
		return if player and player ~= by then {} else nil
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset, Kept = kept }
end

return CrashCar
