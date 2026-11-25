--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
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
local carLength = 15
local wallDepth = 7
local tileLength = 32
local colors = Shape.Colors
local metal = Enum.Material.Metal
local parts = { "Body", "Trim", "Glass", "Seats", "WheelFL", "WheelFR", "WheelRL", "WheelRR" }

type Rider = { Model: Model?, Player: Player?, Release: () -> () }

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
	Shape.Part(model, "Body", Vector3.new(7.6, 3, 15), CFrame.new(0, 2.9, 0), colors.Blue, metal)
	Shape.Part(model, "Trim", Vector3.new(7.8, 0.6, 15.2), CFrame.new(0, 1.6, 0), colors.White, nil, false)
	Shape.Part(
		model,
		"Seats",
		Vector3.new(6, 1.6, 5),
		CFrame.new(0, 5, 2),
		colors.Dark,
		Enum.Material.Fabric,
		false
	)
	local glass = Shape.Part(
		model,
		"Glass",
		Vector3.new(6.8, 2.4, 0.3),
		CFrame.new(0, 5.4, -2.2) * CFrame.Angles(math.rad(-30), 0, 0),
		colors.Glass,
		Enum.Material.Glass,
		false
	)
	glass.Transparency = 0.4
	local wheels: { [string]: Vector3 } = {
		WheelFL = Vector3.new(-3.9, 1.3, -5),
		WheelFR = Vector3.new(3.9, 1.3, -5),
		WheelRL = Vector3.new(-3.9, 1.3, 5),
		WheelRR = Vector3.new(3.9, 1.3, 5),
	}
	for name, at in wheels do
		local wheel =
			Shape.Cylinder(model, name, 1, 2.6, CFrame.new(at), colors.Rubber, Enum.Material.Rubber, false)
		Shape.Moving(wheel, "Spin", Vector3.xAxis, 0, wheel.CFrame)
	end
	Shape.Marker(model, "Seat", CFrame.new(0, 5, 1.5))
	Shape.Marker(model, "Windscreen", CFrame.new(0, 5.6, -3.5))
	Shape.Marker(model, "Front", CFrame.new(0, 2.8, -7.6))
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
		for index = 0, count - 1 do
			local z = from - tileLength / 2 - index * tileLength
			Shape.Spawn(context, "CrashRail", place * CFrame.new(0, 0, z), parent, railStandIn(tileLength))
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
	local car = Shape.Spawn(context, "CrashCar", place * CFrame.new(0, 0.4, restZ), model, carStandIn)
	local core = Shape.Need(car, "Body")
	core:SetAttribute("Axis", Vector3.new(0, 0, -1))
	local group = Motion.Group(car, present(car, parts))
	local frontStart = Shape.At(car, "Front")
	local travel = math.max(20, (frontStart.Position - face.Position):Dot(frontStart.LookVector) - 0.4)
	local token = 0
	local phase: string = "Ready"
	local speed = 0
	local rider: Rider? = nil
	local operator: Player? = nil
	local job: Types.Job? = nil
	local cooldown: { [Model]: number } = {}
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local sendPrompt: ProximityPrompt
	local ridePrompt: ProximityPrompt

	local function prompts(on: boolean)
		sendPrompt.Enabled = on and rider == nil
		ridePrompt.Enabled = on and rider == nil
	end

	local function unload(): Rider?
		local current = rider
		rider = nil
		if current then
			current.Release()
		end
		return current
	end

	local function finish()
		Motion.Park(group)
		phase = "Ready"
		speed = 0
		Sfx.Loop(context, core, "World", "Engine", false)
		control.Enable(true)
		prompts(true)
	end

	local function ram(front: CFrame)
		local now = os.clock()
		local reach = speed * 0.12 + 4
		local box = front * CFrame.new(0, 0, -reach / 2)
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
			if not (rider and rider.Player == player) then
				Crowd.Knock(context, player, front.LookVector * speed * 0.9 + Vector3.yAxis * 10, "Vehicle")
			end
		end
	end

	local function crash(current: number)
		phase = "Crashed"
		local impact = speed
		speed = 0
		Sfx.Loop(context, core, "World", "Engine", false)
		local screen = Shape.At(car, "Windscreen")
		Crowd.Shake(context, face.Position, 0.8)
		Crowd.Fx(context, Wire.Shatter, screen.Position, screen.LookVector, 8)
		Crowd.Fx(context, Wire.Spark, face.Position, -face.LookVector, 8)
		Crowd.Fx(context, Wire.Dust, face.Position, Vector3.yAxis, 10)
		Sfx.Play(context, core, "Hit", "Crash")
		Crowd.Seen(context, face.Position, "Crash", 120)
		local fling = screen.LookVector * impact * 0.85 + Vector3.yAxis * 22
		local previous = unload()
		if previous and previous.Model and previous.Model.Parent then
			local dummy = previous.Model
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
		elseif previous and previous.Player then
			local player = previous.Player
			local character = player.Character
			if character then
				character:PivotTo(screen * CFrame.new(0, 1, -3))
			end
			Crowd.Knock(context, player, fling, "Vehicle")
		else
			Crowd.Caption(car, `Crashed at {math.round(impact)} studs/s`)
		end
		task.delay(2.5, function()
			if current == token then
				phase = "Return"
				Motion.Slide(group, 0, 30)
			end
		end)
	end

	local function step(current: number, dt: number): boolean?
		if current ~= token then
			return false
		end
		local offset = Motion.Offset(group)
		if phase == "Run" then
			speed = math.min(top, speed + accel * dt)
			Motion.Slide(group, travel, speed)
			Sfx.Loop(context, core, "World", "Engine", true, 0.6 + speed / top * 0.9)
			ram(Shape.At(car, "Front"))
			if travel - offset <= 0.8 + speed * 0.02 then
				crash(current)
			end
		elseif phase == "Return" and offset < 0.6 then
			finish()
			return false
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
		local nose = Shape.At(car, "Front")
		Crowd.Fx(context, Wire.Smoke, nose.Position - nose.LookVector * carLength, Vector3.yAxis, 6)
		task.delay(1.1, function()
			if current ~= token then
				return
			end
			phase = "Run"
			speed = 0
			job = Jobs.Every(context, "CrashCar", 0.1, function(dt: number)
				return step(current, dt)
			end)
		end)
	end

	local function seatOffset(): CFrame
		return core.CFrame:ToObjectSpace(Shape.At(car, "Seat"))
	end

	local function board(dummy: Model)
		if phase ~= "Ready" or rider then
			return
		end
		local release = Crowd.Strap(context, dummy, core, seatOffset(), true)
		rider = { Model = dummy, Player = nil, Release = release }
		prompts(true)
		Crowd.Caption(dummy, "Strapped into the crash car")
		Crowd.Say(context, dummy, "Scared")
	end

	local function send(player: Player)
		if phase ~= "Ready" or rider then
			return
		end
		operator = player
		local seat = Shape.At(car, "Seat")
		Crowd.Fetch(context, {
			At = seat,
			Walk = (seat * CFrame.new(-7, -4, 0)).Position,
			Near = 6,
			Owner = car,
			Board = board,
		})
	end

	local function ride(player: Player)
		local character = player.Character
		local rootPart = Crowd.Root(player)
		if phase ~= "Ready" or rider or not character or not rootPart then
			return
		end
		operator = player
		character:PivotTo(Shape.At(car, "Seat") * CFrame.new(0, 0.5, 0))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = rootPart
		weld.Parent = rootPart
		rider = {
			Model = nil,
			Player = player,
			Release = function()
				weld:Destroy()
				pcall(rootPart.SetNetworkOwner, rootPart, player)
			end,
		}
		prompts(true)
		Crowd.Caption(car, "Buckle up!")
	end

	control = Controls.Add(
		context,
		"Button",
		place * CFrame.new(10, 0, restZ - 8),
		"Start",
		"Crash test car",
		0.3,
		start
	)
	local seatMarker = Shape.Attachment(car, "Seat") or core
	sendPrompt = Shape.Prompt(seatMarker, "Send a dummy", "Crash test car", 0.3, 12, send)
	ridePrompt = Shape.Prompt(seatMarker, "Ride", "Crash test car", 0.3, 8, ride)
	ridePrompt.KeyboardKeyCode = Enum.KeyCode.F
	ridePrompt.GamepadKeyCode = Enum.KeyCode.ButtonY

	local function reset()
		token += 1
		Jobs.Stop(job)
		job = nil
		unload()
		finish()
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return CrashCar
