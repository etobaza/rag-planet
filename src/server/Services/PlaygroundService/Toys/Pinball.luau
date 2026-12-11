--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Pinball = {}

local tilt = math.rad(-8)
local raise = 7
local balls = 3
local bumperKick = 90
local slingKick = 60
local flipKick = 100
local plunger = 95
local flipAngle = -35
local colors = Shape.Colors
local field = PhysicalProperties.new(0.7, 0.1, 0.3, 100, 1)
local bumpers = {
	Vector3.new(-10, 7.66, 29.5),
	Vector3.new(10, 7.66, 29.5),
	Vector3.new(0, 9.33, 41.4),
	Vector3.new(-14, 4.88, 9.7),
	Vector3.new(14, 4.88, 9.7),
}

local function onField(at: Vector3): CFrame
	return CFrame.new(at) * CFrame.Angles(tilt, 0, 0)
end

local function standIn(model: Model)
	local slab = Shape.Part(
		model,
		"Field",
		Vector3.new(60, 1, 120),
		onField(Vector3.new(0, 1.5, 0)),
		colors.Blue,
		Enum.Material.SmoothPlastic
	)
	slab.CustomPhysicalProperties = field
	for index, x in { -30.6, 30.6 } do
		local rail = Shape.Part(
			model,
			"Rails",
			Vector3.new(1.6, 4, 121.6),
			onField(Vector3.new(x, 3, 0)),
			colors.Steel,
			Enum.Material.Metal
		)
		if index > 1 then
			rail:SetAttribute("Owner", "Rails")
		end
	end
	local top = Shape.Part(
		model,
		"Rails",
		Vector3.new(59.6, 4, 1.6),
		onField(Vector3.new(0, 11.4, 59.9)),
		colors.Steel,
		Enum.Material.Metal
	)
	top:SetAttribute("Owner", "Rails")
	for index, x in { -27, 27 } do
		local leg = Shape.Part(
			model,
			"Legs",
			Vector3.new(2, 16, 2),
			CFrame.new(x, 1.5, 55),
			colors.Dark,
			Enum.Material.Metal,
			false
		)
		if index > 1 then
			leg:SetAttribute("Owner", "Legs")
		end
	end
	for index, at in bumpers do
		local bumper = Shape.Cylinder(
			model,
			"Bumpers",
			3,
			5.2,
			onField(at) * CFrame.Angles(0, 0, math.pi / 2),
			colors.Red,
			Enum.Material.SmoothPlastic
		)
		local cap = Shape.Cylinder(
			model,
			"BumperCaps",
			0.6,
			4.4,
			onField(at + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			colors.Yellow,
			nil,
			false
		)
		Shape.Neon(cap, colors.Yellow)
		if index > 1 then
			bumper:SetAttribute("Owner", "Bumpers")
			cap:SetAttribute("Owner", "BumperCaps")
		end
		Shape.Marker(model, "Bumper" .. index, onField(at + Vector3.new(0, 1.9, 0)))
	end
	for index, x in { -18, 18 } do
		local sling = Shape.Part(
			model,
			"Slings",
			Vector3.new(6, 2.6, 10),
			onField(Vector3.new(x, -1.58, -34.84)),
			colors.White,
			Enum.Material.SmoothPlastic
		)
		if index > 1 then
			sling:SetAttribute("Owner", "Slings")
		end
	end
	local function flipper(name: string, side: number, axis: Vector3)
		local pivot = Vector3.new(11 * side, -3.49, -47.7)
		local part = Shape.Part(
			model,
			name,
			Vector3.new(8, 2.2, 2),
			onField(pivot + Vector3.new(-4 * side, 0, -0.4)),
			colors.White,
			Enum.Material.SmoothPlastic
		)
		Shape.Moving(part, "Hinge", axis, 35, Shape.Root(model).CFrame * CFrame.new(pivot))
		Shape.Marker(model, name, onField(pivot))
	end
	flipper("FlipperL", -1, Vector3.new(0, 0.99, -0.139))
	flipper("FlipperR", 1, Vector3.new(0, -0.99, 0.139))
	Shape.Marker(model, "Drain", CFrame.new(0, -6.49, -60.4))
	Shape.Marker(model, "Launch", CFrame.new(27, -4.8, -55.6) * CFrame.Angles(tilt, 0, 0))
end

function Pinball.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "PinballTable", place * CFrame.new(0, raise, 0), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local frame = root.CFrame * CFrame.Angles(tilt, 0, 0)
	local upSlope = frame.LookVector * -1
	local normal = frame.UpVector
	local launch = Shape.At(model, "Launch")
	local drain = Shape.At(model, "Drain")
	local npcs = context.Services.NpcService
	local token = 0
	local left = balls
	local score = 0
	local operator: Player? = nil
	local fetching = false
	local inPlay: { [Model]: boolean } = {}
	local kicked: { [Instance]: number } = {}
	local connections: { RBXScriptConnection } = {}
	local used: { [string]: boolean } = {}
	local flippers: { [string]: Motion.Group } = {}
	local flipping: { [string]: boolean } = {}

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function award(points: number)
		score += points
		model:SetAttribute("Score", score)
		Crowd.Caption(model, `+{points}   {score}`)
	end

	local function count(): number
		local total = 0
		for _ in inPlay do
			total += 1
		end
		return total
	end

	local function planar(vector: Vector3): Vector3
		local flat = vector - normal * vector:Dot(normal)
		return if flat.Magnitude > 0.1 then flat.Unit else upSlope
	end

	local function kick(other: BasePart, from: Vector3, speed: number, points: number, sound: string)
		local now = os.clock()
		local dummy = Crowd.Npc(other)
		local player = if dummy then nil else Crowd.Victim(other)
		local source: Instance? = dummy or player
		if not source or now - (kicked[source] or 0) < 0.2 then
			return
		end
		kicked[source] = now
		if dummy then
			local torso = Crowd.Torso(dummy)
			if not torso then
				return
			end
			local direction = planar(torso.Position - from)
			Crowd.Launch(context, dummy, direction * speed + normal * 8, operator, "Pinball", true)
			Sfx.Play(context, other, "Gadget", "Boing", 0.7, 1.2 + context.Random:NextNumber(0, 0.3))
			Crowd.Fx(context, Wire.Spark, other.Position, direction, 3)
			if inPlay[dummy] then
				award(points)
				if context.Random:NextNumber() < 0.3 then
					Crowd.Say(context, dummy, "Dizzy")
				end
			end
		elseif player then
			local body = Crowd.Root(player)
			if body then
				Crowd.Bounce(player, planar(body.Position - from) * 40 + Vector3.new(0, 12, 0), 0.15)
			end
		end
		if sound ~= "" then
			Sfx.Play(context, root, "UI", sound)
		end
	end

	local function arm(part: BasePart, speed: number, points: number, sound: string)
		part.CanTouch = true
		table.insert(
			connections,
			part.Touched:Connect(function(other: BasePart)
				kick(other, part.Position, speed, points, sound)
			end)
		)
	end

	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			local owner = child:GetAttribute("Owner")
			if (child.Name == "Bumpers" or owner == "Bumpers") and child.CanCollide then
				arm(child, bumperKick, 100, "Tick")
			elseif (child.Name == "Slings" or owner == "Slings") and child.CanCollide then
				arm(child, slingKick, 25, "")
			end
		end
	end
	for _, name in { "FlipperL", "FlipperR" } do
		if Shape.Find(model, name) then
			flippers[name] = Motion.Group(model, { name })
		end
	end

	local function flip(name: string, player: Player)
		local group = flippers[name]
		if not group or flipping[name] then
			return
		end
		flipping[name] = true
		operator = operator or player
		local range = group.Primary:GetAttribute("Range")
		local angle = if type(range) == "number" and range ~= 0 then -math.abs(range) else flipAngle
		Motion.Swing(group, angle, 25)
		Sfx.Play(context, group.Primary, "Hit", "Smack1")
		local at = Shape.At(model, name).Position
		local hits =
			Crowd.Query(context, CFrame.new(at) * frame.Rotation * CFrame.new(0, 2, 2), Vector3.new(14, 6, 9))
		local side = if name == "FlipperL" then 1 else -1
		for index, dummy in hits do
			if index > 3 then
				break
			end
			if inPlay[dummy] then
				award(10)
			end
			local across = frame.RightVector * side * 15
			Crowd.Launch(context, dummy, upSlope * flipKick + across + normal * 10, player, "Pinball", true)
		end
		task.delay(0.15, function()
			Motion.Swing(group, 0, 10)
		end)
		task.delay(0.45, function()
			Motion.Park(group)
			flipping[name] = false
		end)
	end

	local function shoot(dummy: Model, player: Player?)
		if count() >= 3 then
			return
		end
		inPlay[dummy] = true
		Crowd.Hold(context, dummy, "Pinball")
		npcs:Ragdoll(dummy, 8)
		dummy:PivotTo(launch * CFrame.new(0, 3, 0))
		Crowd.Caption(dummy, "Wait, I'm the BALL?")
		Crowd.Say(context, dummy, "Scared")
		task.delay(0.6, function()
			if not inPlay[dummy] or not dummy.Parent then
				return
			end
			Sfx.Play(context, root, "World", "Thump")
			Crowd.Launch(
				context,
				dummy,
				launch.LookVector * plunger - frame.RightVector * 18,
				player,
				"Pinball",
				true
			)
			Crowd.Seen(context, launch.Position, "Toy", 60, dummy)
		end)
	end

	local function plunge(player: Player)
		operator = player
		stunt(player, "Pinball")
		if fetching or count() >= 3 then
			return
		end
		local lane = Crowd.Query(context, launch * CFrame.new(0, 3, 0), Vector3.new(8, 8, 12))
		for _, dummy in lane do
			if not inPlay[dummy] and context.Busy[dummy] == nil then
				shoot(dummy, player)
				return
			end
		end
		fetching = true
		local current = token
		Crowd.Fetch(context, {
			At = launch,
			Walk = (place * CFrame.new(34, 0, -60)).Position,
			Near = 10,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				if current == token then
					shoot(dummy, operator)
				end
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	local function drained(dummy: Model)
		if not inPlay[dummy] then
			return
		end
		inPlay[dummy] = nil
		left -= 1
		Crowd.Free(context, dummy)
		dummy:PivotTo(place * CFrame.new(-36, 3, -58))
		Crowd.Say(context, dummy, "Dizzy")
		Sfx.Play(context, root, "UI", "Toast")
		if left > 0 then
			Crowd.Caption(model, `DRAINED! {left} balls left`)
			return
		end
		Crowd.Caption(model, `GAME OVER  {score}`)
		context.Best(operator, "Pinball", score, dummy)
		left, score = balls, 0
		model:SetAttribute("Score", 0)
	end

	local drainSensor = Shape.Sensor(
		model,
		"DrainSensor",
		Vector3.new(24, 6, 6),
		root.CFrame:ToObjectSpace(drain * CFrame.new(0, 2, 0))
	)
	table.insert(
		connections,
		drainSensor.Touched:Connect(function(other: BasePart)
			local dummy = Crowd.Npc(other)
			if dummy then
				drained(dummy)
			end
		end)
	)
	local function spot(name: string, at: CFrame): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = name
		attachment.WorldCFrame = at
		attachment.Parent = root
		return attachment
	end
	Shape.Prompt(
		spot("LeftBooth", place * CFrame.new(-14, 3, -64)),
		"Left flipper",
		"Pinball",
		0,
		12,
		function(player: Player)
			flip("FlipperL", player)
		end
	)
	Shape.Prompt(
		spot("RightBooth", place * CFrame.new(14, 3, -64)),
		"Right flipper",
		"Pinball",
		0,
		12,
		function(player: Player)
			flip("FlipperR", player)
		end
	)
	Shape.Prompt(spot("Plunger", place * CFrame.new(29, 3, -64)), "Launch a ball", "Pinball", 0.3, 12, plunge)
	model:SetAttribute("Score", 0)

	local function reset()
		token += 1
		fetching = false
		for dummy in inPlay do
			Crowd.Free(context, dummy)
		end
		table.clear(inPlay)
		table.clear(kicked)
		for name, group in flippers do
			Motion.Park(group)
			flipping[name] = false
		end
		left, score = balls, 0
		model:SetAttribute("Score", 0)
	end

	local function stop()
		reset()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = stop }
end

return Pinball
