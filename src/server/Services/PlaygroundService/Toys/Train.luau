--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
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

local Train = {}

local top = 170
local accel = 120
local brake = 150
local homeSpeed = 22
local creep = 6
local holdSeconds = 2
local trainLength = 34
local tileLength = 32
local colors = Shape.Colors
local metal = Enum.Material.Metal
local parts = {
	"Body",
	"Bumpers",
	"Cab",
	"CabControl",
	"Glass",
	"Chassis",
	"Steps",
	"Wheels",
	"Wheel1",
	"Wheel2",
	"Wheel3",
	"Wheel4",
	"Plow",
	"Lamps",
	"Roof",
	"PlowStripes",
	"Fittings",
}

local function shedStandIn(model: Model)
	for _, x in { -11.25, 11.25 } do
		Shape.Part(
			model,
			"Walls",
			Vector3.new(1.5, 18, 44),
			CFrame.new(x, 9, 0),
			colors.Concrete,
			Enum.Material.Concrete
		)
	end
	Shape.Part(model, "Roof", Vector3.new(26, 2, 46), CFrame.new(0, 19, 0), colors.Dark, metal)
	Shape.Part(model, "Portal", Vector3.new(24, 4, 2), CFrame.new(0, 16, -22), colors.Yellow, metal)
	Shape.Marker(model, "Entry", CFrame.new(0, 0, 22) * CFrame.Angles(0, math.pi, 0))
	Shape.Marker(model, "Exit", CFrame.new(0, 0, -22))
end

local function trackStandIn(length: number): (model: Model) -> ()
	return function(model: Model)
		Shape.Part(
			model,
			"Ballast",
			Vector3.new(12, 0.6, length),
			CFrame.new(0, 0.3, 0),
			colors.Stone,
			Enum.Material.Slate
		)
		Shape.Part(
			model,
			"Sleepers",
			Vector3.new(8, 0.3, length),
			CFrame.new(0, 0.75, 0),
			colors.Wood,
			Enum.Material.WoodPlanks
		)
		for _, x in { -2.5, 2.5 } do
			Shape.Part(
				model,
				"Rails",
				Vector3.new(0.4, 0.5, length),
				CFrame.new(x, 1.15, 0),
				colors.Steel,
				metal
			)
		end
		Shape.Marker(model, "Start", CFrame.new(0, 1.2, length / 2))
		Shape.Marker(model, "End", CFrame.new(0, 1.2, -length / 2))
	end
end

local function trainStandIn(model: Model)
	Shape.Part(model, "Chassis", Vector3.new(9, 2, 34), CFrame.new(0, 2.4, 0), colors.Dark, metal)
	Shape.Part(model, "Wheels", Vector3.new(9.6, 1.6, 30), CFrame.new(0, 1.2, 0), colors.Rubber, metal)
	Shape.Part(model, "Body", Vector3.new(10, 7, 24), CFrame.new(0, 7, 4.5), colors.Red, metal)
	Shape.Part(model, "Cab", Vector3.new(10, 9, 8), CFrame.new(0, 8, -11.5), colors.Yellow, metal)
	Shape.Part(
		model,
		"Glass",
		Vector3.new(8, 2.4, 0.3),
		CFrame.new(0, 10.4, -15.6),
		colors.Glass,
		Enum.Material.SmoothPlastic,
		false
	).Transparency =
		0.4
	Shape.Wedge(model, "Plow", Vector3.new(10, 3, 2.5), CFrame.new(0, 1.9, -16.4), colors.Dark, metal)
	Shape.Neon(
		Shape.Part(
			model,
			"Lamps",
			Vector3.new(6, 0.8, 0.3),
			CFrame.new(0, 6, -15.7),
			colors.White,
			nil,
			false
		),
		Color3.fromRGB(255, 236, 180)
	)
	Shape.Marker(model, "Front", CFrame.new(0, 5, -17))
	Shape.Marker(model, "Horn", CFrame.new(0, 12.5, -11))
	Shape.Marker(model, "Seat", CFrame.new(0, 5, -11))
end

type Plan = { Segments: { Glide.Segment }, Brake: number, Hold: number, Return: number, Finish: number }

local function plan(run: number): Plan
	local both = 1 + accel / brake
	local meet = math.sqrt(2 * math.max(run - 1, 0) / (accel * both))
	local peak = math.min(accel * meet, top)
	local rise = peak / accel
	local risen = peak * rise / 2
	local braking = math.max(peak - creep, 0) / brake
	local braked = (peak * peak - creep * creep) / (2 * brake)
	local cruiseTo = math.max(run - 1 - peak * peak / (2 * brake), risen)
	local cruise = (cruiseTo - risen) / peak
	local brakeTo = cruiseTo + braked
	local crawl = math.max(run - brakeTo, 0) / creep
	local brakeAt = rise + cruise
	local hold = brakeAt + braking + math.max(run - 1 - brakeTo, 0) / creep
	local creepEnds = brakeAt + braking + crawl
	local back = hold + holdSeconds
	return {
		Segments = {
			Glide.Fall(rise, 0, risen, 0),
			Glide.Ease("Linear", cruise, risen, cruiseTo),
			Glide.Fall(braking, cruiseTo, brakeTo, peak),
			Glide.Ease("Linear", crawl, brakeTo, run),
			Glide.Hold(back - creepEnds, run),
			Glide.Ease("Linear", run / homeSpeed, run, 0),
		},
		Brake = brakeAt,
		Hold = hold,
		Return = back,
		Finish = back + run / homeSpeed,
	}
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

local function lay(context: Types.Context, place: CFrame, zone: Types.Zone, parent: Model)
	local kit = context.Kit
	local from, to = zone.D / 2, -zone.D / 2
	if kit and kit.Has("TrainTrack") then
		local count = math.ceil((from - to) / tileLength)
		for index = 0, count - 1 do
			local z = from - tileLength / 2 - index * tileLength
			Shape.Spawn(context, "TrainTrack", place * CFrame.new(0, 0, z), parent, trackStandIn(tileLength))
		end
	else
		local length = from - to
		Shape.Spawn(
			context,
			"TrainTrack",
			place * CFrame.new(0, 0, (from + to) / 2),
			parent,
			trackStandIn(length)
		)
	end
end

function Train.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Model(zone.Name, place)
	model.Parent = context.Root
	lay(context, place, zone, model)
	local shedZ = zone.D / 2 - 22
	Shape.Spawn(context, "TunnelShed", place * CFrame.new(0, 0, shedZ), model, shedStandIn)
	local restZ = zone.D / 2 - trainLength / 2
	local railHeight = if context.Kit and context.Kit.Has("TrainTrack") then 1.85 else 1.4
	local train = Shape.Spawn(context, "Train", place * CFrame.new(0, railHeight, restZ), model, trainStandIn)
	local core = Shape.Need(train, "Body")
	local nose = Shape.Follow(train, "Front", core)
	local horn = Shape.Follow(train, "Horn", core)
	core:SetAttribute("Axis", Vector3.new(0, 0, -1))
	local group = Motion.Group(train, present(train, parts))
	Motion.RollWheels(group)
	local rig = GlideRig.Group(group, false)
	local noseOffset = nose.CFrame
	local run = restZ - (-zone.D / 2 + trainLength / 2 + 2)
	local route = plan(run)
	local startedAt = 0
	local token = 0
	local phase: string = "Ready"
	local speed = 0
	local braking = false
	local operator: Player? = nil
	local job: Types.Job? = nil
	local cooldown: { [Model]: number } = {}
	local knocked: { [Player]: number } = {}
	local smashed: { [Instance]: boolean } = {}
	local used: { [number]: boolean } = {}
	local control: Controls.Control
	local previous = nose.WorldCFrame
	local function noseAt(offset: number): CFrame
		return GlideRig.Pose(rig, offset) * noseOffset
	end
	local props = OverlapParams.new()
	props.FilterType = Enum.RaycastFilterType.Include
	props.FilterDescendantsInstances = { context.Root }
	props.MaxParts = 30

	local function smash(front: CFrame, box: CFrame, size: Vector3)
		local now = os.clock()
		local factor = math.clamp(speed / top, 0.25, 1)
		local models, people = Crowd.Query(context, box, size, true)
		for index, body in models do
			local torso = Crowd.Torso(body)
			if index > 8 or not torso or (cooldown[body] or 0) > now then
				continue
			end
			cooldown[body] = now + 1.2
			local side = if (torso.Position - front.Position):Dot(front.RightVector) >= 0 then 1 else -1
			local velocity = front.RightVector * side * 60 * factor
				+ Vector3.yAxis * 24 * factor
				+ front.LookVector * speed * 0.3
			Crowd.Strike(context, torso, velocity, Body.Blunt, 12 + speed * 0.3, "Train", operator)
			Crowd.Fx(context, Wire.Thud, torso.Position, -front.LookVector, math.min(speed, 120))
			Crowd.Fx(context, Wire.Dust, torso.Position, Vector3.yAxis, 6)
			Crowd.Shake(context, torso.Position, speed / 240)
			Crowd.Caption(body, "Hit by the test train!")
			Crowd.Say(context, body, "Thrown")
		end
		for _, player in people do
			local rootPart = Crowd.Root(player)
			if rootPart and (knocked[player] or 0) <= now then
				knocked[player] = now + 1.2
				local side = if (rootPart.Position - front.Position):Dot(front.RightVector) >= 0
					then 1
					else -1
				Crowd.Knock(
					context,
					player,
					front.RightVector * side * 60 * factor + Vector3.yAxis * 24 * factor,
					"Train"
				)
			end
		end
		local hits = 0
		for _, part in workspace:GetPartBoundsInBox(box, size, props) do
			local owner = part:FindFirstAncestorOfClass("Model")
			local health = owner and owner:GetAttribute("Health")
			if owner and type(health) == "number" and not smashed[owner] and hits < 6 then
				smashed[owner] = true
				hits += 1
				owner:SetAttribute("Health", health - (60 + speed * 1.5))
			end
		end
	end

	local function finish()
		GlideRig.Snap(rig, 0)
		train:SetAttribute("RailRunning", false)
		previous = nose.WorldCFrame
		phase = "Ready"
		speed = 0
		Sfx.Loop(context, core, "World", "TrainLoop", false)
		control.Enable(true)
	end

	local function step(current: number): boolean?
		if current ~= token then
			return false
		end
		local elapsed = workspace:GetServerTimeNow() - startedAt
		local offset = GlideRig.Value(rig)
		local front = noseAt(offset)
		if phase == "Run" then
			speed = math.abs(GlideRig.Rate(rig))
			if not braking and elapsed >= route.Brake then
				braking = true
				Sfx.Play(context, core, "World", "Brakes")
			end
			Sfx.Loop(context, core, "World", "TrainLoop", true, 0.6 + speed / top * 0.7)
			local length = (front.Position - previous.Position).Magnitude
			smash(front, previous:Lerp(front, 0.5), Vector3.new(10.3, 10, length + 4))
			previous = front
			if elapsed >= route.Hold then
				phase = "Hold"
				speed = 0
				GlideRig.Apply(rig, run)
				Sfx.Play(context, core, "World", "Hiss")
				Crowd.Shake(context, front.Position, 0.2)
			end
		elseif phase == "Hold" then
			if elapsed >= route.Return then
				phase = "Return"
			end
		elseif phase == "Return" then
			Sfx.Loop(context, core, "World", "TrainLoop", true, 0.55)
			if elapsed >= route.Finish then
				finish()
				return false
			end
			GlideRig.Apply(rig, offset)
		end
		return true
	end

	local function depart(player: Player)
		if phase ~= "Ready" then
			return
		end
		token += 1
		local current = token
		operator = player
		phase = "Windup"
		braking = false
		control.Enable(false)
		table.clear(cooldown)
		table.clear(knocked)
		table.clear(smashed)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Train")
		end
		Sfx.Play(context, horn, "World", "Horn")
		task.delay(0.6, function()
			if current == token then
				Sfx.Play(context, horn, "World", "Horn")
			end
		end)
		local front = nose.WorldCFrame
		Crowd.Caption(model, "Train departing!")
		Crowd.Seen(context, front.Position + front.LookVector * 60, "Train", 140)
		Crowd.Fx(context, Wire.Smoke, front.Position + Vector3.new(0, 8, 0), Vector3.yAxis, 10)
		task.delay(1.2, function()
			if current ~= token then
				return
			end
			phase = "Run"
			speed = 0
			train:SetAttribute("RailRunning", true)
			GlideRig.Play(rig, route.Segments)
			startedAt = workspace:GetServerTimeNow()
			job = Jobs.Every(context, "Train", 0.1, function()
				return step(current)
			end)
		end)
	end

	local function send(player: Player)
		if phase ~= "Ready" then
			return
		end
		operator = player
		local spot = place * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, math.pi, 0)
		Crowd.Fetch(context, {
			At = spot,
			Walk = spot.Position,
			Near = 10,
			Owner = model,
			Board = function(dummy: Model)
				Crowd.Caption(dummy, "Waiting on the tracks...")
				Crowd.Say(context, dummy, "Curious")
			end,
		})
	end

	control = Controls.Add(
		context,
		"Button",
		place * CFrame.new(9.5, 0, shedZ - 26),
		"Start train",
		"Runaway train",
		0.3,
		depart
	)
	local sendPrompt = Shape.Prompt(Shape.Root(control.Model), "Send a dummy", "Runaway train", 0.3, 12, send)
	sendPrompt.KeyboardKeyCode = Enum.KeyCode.F
	sendPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY

	local function reset()
		token += 1
		Jobs.Stop(job)
		job = nil
		finish()
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Train
