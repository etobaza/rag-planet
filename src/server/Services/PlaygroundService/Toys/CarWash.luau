--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Wash = { Scrub: number, Clean: boolean, Dried: boolean }

local CarWash = {}

local beltSpeed = 6
local dryerSpeed = 40
local turboSpeed = 120
local brushSpin = 6
local minSeconds = 9
local maxSeconds = 25
local colors = Shape.Colors

local function standIn(model: Model)
	Shape.Part(
		model,
		"Belt",
		Vector3.new(5, 0.6, 40),
		CFrame.new(0, 0.3, 0),
		colors.Rubber,
		Enum.Material.Rubber
	)
	for index, x in { -8.2, 8.2 } do
		local wall = Shape.Part(
			model,
			"Walls",
			Vector3.new(0.6, 12, 40),
			CFrame.new(x, 6, 0),
			colors.White,
			Enum.Material.SmoothPlastic
		)
		if index > 1 then
			wall:SetAttribute("Owner", "Walls")
		end
	end
	Shape.Part(
		model,
		"Roof",
		Vector3.new(17.6, 2.5, 41),
		CFrame.new(0, 11.95, 0),
		colors.Blue,
		Enum.Material.SmoothPlastic
	)
	for index, at in { Vector3.new(-4.2, 5.6, -10), Vector3.new(4.2, 5.6, 0), Vector3.new(-4.2, 5.6, 10) } do
		local brush = Shape.Cylinder(
			model,
			"Brush" .. index,
			10.6,
			3.7,
			CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
			colors.Blue,
			Enum.Material.Fabric
		)
		Shape.Moving(brush, "Spin", Vector3.yAxis, 0, brush.CFrame)
	end
	Shape.Part(
		model,
		"Dryer",
		Vector3.new(12, 2.6, 3),
		CFrame.new(0, 10.1, -15),
		colors.Steel,
		Enum.Material.Metal,
		false
	)
	Shape.Neon(
		Shape.Part(
			model,
			"Lights",
			Vector3.new(14, 0.4, 36),
			CFrame.new(0, 10.6, 0),
			colors.White,
			nil,
			false
		),
		colors.Yellow
	)
	Shape.Marker(model, "In", CFrame.new(0, 0.6, 20))
	Shape.Marker(model, "Out", CFrame.new(0, 0.6, -20))
end

function CarWash.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "CarWash", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local entry = Shape.At(model, "In")
	local exit = Shape.At(model, "Out")
	local flow = (exit.Position - entry.Position) * Vector3.new(1, 0, 1)
	local length = flow.Magnitude
	flow = flow.Unit
	local belts: { BasePart } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and (child.Name == "Belt" or child:GetAttribute("Owner") == "Belt") then
			table.insert(belts, child)
		end
	end
	local brushes: { GlideRig.Rig } = {}
	local brushAt: { number } = {}
	for index = 1, 5 do
		local part = Shape.Find(model, "Brush" .. index)
		if part then
			table.insert(brushes, GlideRig.Group(Motion.Group(model, { part.Name }), true))
			table.insert(brushAt, (part.Position - entry.Position):Dot(flow))
		end
	end
	local npcs = context.Services.NpcService
	local fx = context.Services.FxService
	local token = 0
	local running = false
	local turbo = false
	local started = 0
	local emptySince = 0
	local operator: Player? = nil
	local job: Types.Job? = nil
	local washing: { [Model]: Wash } = {}
	local scrubbed: { [Player]: number } = {}
	local used: { [string]: boolean } = {}
	local fetching = false

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function belt(speed: number)
		for _, part in belts do
			part.AssemblyLinearVelocity = flow * speed
		end
	end

	local function halt()
		running = false
		Jobs.Stop(job)
		job = nil
		belt(0)
		for _, brush in brushes do
			GlideRig.Snap(brush, 0)
		end
		Sfx.Loop(context, root, "World", "WaterLoop", false)
		for dummy in washing do
			if context.Busy[dummy] == "CarWash" then
				Crowd.Free(context, dummy)
			end
		end
		table.clear(washing)
		table.clear(scrubbed)
	end

	local function clean(dummy: Model)
		local torso = Crowd.Torso(dummy)
		Crowd.Hurt(context, dummy, nil, Body.Water, 1, Vector3.zero, operator)
		local body = npcs:Body(dummy)
		if body then
			body.Frozen = 0
			body.Frost = 0
		end
		if torso then
			fx:Mark(torso, Wire.Clean, Vector3.zero)
		end
		local head = dummy:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			fx:Mark(head, Wire.Clean, Vector3.zero)
		end
		Crowd.Caption(dummy, "Scrub scrub...")
		Crowd.Say(context, dummy, "Laugh")
	end

	local function wash(dummy: Model, now: number)
		local torso = Crowd.Torso(dummy)
		if not torso then
			return
		end
		local state = washing[dummy]
		if not state then
			if context.Busy[dummy] ~= nil then
				return
			end
			state = { Scrub = 0, Clean = false, Dried = false }
			washing[dummy] = state
			Crowd.Hold(context, dummy, "CarWash")
		end
		local current = state :: Wash
		local along = (torso.Position - entry.Position):Dot(flow)
		if along > length - 8 then
			if not current.Dried then
				current.Dried = true
				local speed = if turbo then turboSpeed else dryerSpeed
				Crowd.Free(context, dummy)
				Crowd.Launch(
					context,
					dummy,
					flow * speed + Vector3.new(0, if turbo then 30 else 10, 0),
					operator,
					"CarWash",
					true
				)
				Crowd.Fx(context, Wire.Steam, torso.Position, flow, 6)
				Sfx.Play(context, root, "Gadget", "AirBlast")
				Crowd.Caption(dummy, if turbo then "TURBO RINSE!" else "Lemon fresh.")
				Crowd.Say(context, dummy, if turbo then "Flying" else "Thanks")
				stunt(operator, "CarWash")
			end
			return
		end
		for _, at in brushAt do
			if math.abs(along - at) < 3.5 and now - current.Scrub > 0.6 then
				current.Scrub = now
				local side = Vector3.new(flow.Z, 0, -flow.X)
				Crowd.Launch(
					context,
					dummy,
					side * 14 * (if context.Random:NextNumber() < 0.5 then -1 else 1) + Vector3.new(0, 5, 0),
					operator
				)
				Crowd.Fx(context, Wire.Splash, torso.Position, Vector3.yAxis, 4)
				Sfx.Play(context, torso, "Gadget", "Bubble")
				if not current.Clean then
					current.Clean = true
					clean(dummy)
				end
			end
		end
	end

	local function step(): boolean
		local now = os.clock()
		local center = CFrame.lookAt(
			(entry.Position + exit.Position) / 2 + Vector3.new(0, 6, 0),
			exit.Position + Vector3.new(0, 6, 0)
		)
		local models, players = Crowd.Query(context, center, Vector3.new(15, 12, length), true)
		local present: { [Model]: boolean } = {}
		for index, dummy in models do
			if index > 8 then
				break
			end
			present[dummy] = true
			wash(dummy, now)
		end
		for dummy in washing do
			if not present[dummy] then
				washing[dummy] = nil
				if context.Busy[dummy] == "CarWash" then
					Crowd.Free(context, dummy)
				end
			end
		end
		for _, player in players do
			local body = Crowd.Root(player)
			if body and now - (scrubbed[player] or 0) > 1 then
				scrubbed[player] = now
				local along = (body.Position - entry.Position):Dot(flow)
				if along > length - 8 then
					Crowd.Knock(context, player, flow * (if turbo then 60 else dryerSpeed), "Fan")
				else
					Crowd.Knock(context, player, Vector3.new(flow.Z, 0, -flow.X) * 10, "Blade")
				end
			end
		end
		if #models > 0 or #players > 0 then
			emptySince = now
		end
		local elapsed = now - started
		if (elapsed > minSeconds and now - emptySince > 1.5) or elapsed > maxSeconds then
			halt()
			Crowd.Caption(model, "Wash complete.")
			return false
		end
		return true
	end

	local function start(player: Player?)
		if player then
			operator = player
		end
		started = os.clock()
		emptySince = started
		if running then
			return
		end
		running = true
		token += 1
		belt(beltSpeed)
		for _, brush in brushes do
			GlideRig.Spin(brush, brushSpin, 6)
		end
		Sfx.Loop(context, root, "World", "WaterLoop", true)
		Sfx.Play(context, root, "World", "MotorStart")
		Crowd.Caption(model, if turbo then "TURBO WASH" else "Wash started")
		Crowd.Seen(context, entry.Position, "Toy", 50)
		job = Jobs.Every(context, "CarWash", 0.2, step)
	end

	local function board(dummy: Model)
		npcs:Ragdoll(dummy, 6)
		dummy:PivotTo(entry * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0, math.pi / 2))
		Crowd.Caption(dummy, "Do I get a free air freshener?")
		start(nil)
	end

	local inMarker = Shape.Attachment(model, "In") or root
	Shape.Prompt(inMarker, "Send a dummy", "Car wash", 0.3, 14, function(player: Player)
		if fetching then
			return
		end
		operator = player
		fetching = true
		local current = token
		Crowd.Fetch(context, {
			At = entry,
			Walk = (entry * CFrame.new(0, 0, 6)).Position,
			Near = 8,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				if current == token or running then
					board(dummy)
				end
			end,
			Fail = function()
				fetching = false
			end,
		})
	end)
	local button =
		Controls.Add(context, "Button", place * CFrame.new(7.5, 0, 23), "Start wash", "Car wash", 0, start)
	local lever = Controls.Add(
		context,
		"Lever",
		place * CFrame.new(-7.5, 0, 23),
		"Toggle turbo",
		"Car wash",
		0.3,
		function()
			turbo = not turbo
			Crowd.Caption(model, if turbo then "Turbo: ON (3x pressure)" else "Turbo: off")
		end
	)

	local function reset()
		token += 1
		fetching = false
		turbo = false
		halt()
		button.Enable(true)
		lever.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return CarWash
