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

local Catapult = {}

local gravity = 60
local elevation = math.rad(38)
local defaultSpeed = 100
local windUp = 0.8
local swingSpeed = 8
local releaseAfter = 0.2
local colors = Shape.Colors

local function standIn(model: Model)
	local wood = Enum.Material.WoodPlanks
	local metal = Enum.Material.Metal
	local root = Shape.Root(model).CFrame
	for _, x in { -3.6, 3.6 } do
		Shape.Part(model, "Base", Vector3.new(1, 1.2, 22), CFrame.new(x, 1.8, 4), colors.Wood, wood)
		Shape.Part(model, "Base", Vector3.new(1, 9, 1), CFrame.new(x, 4.8, -4.2), colors.Wood, wood)
		Shape.Part(model, "Base", Vector3.new(1, 5.4, 1), CFrame.new(x, 3.9, 0), colors.Wood, wood)
		for _, z in { -5, 13 } do
			Shape.Cylinder(model, "Wheels", 0.8, 3.6, CFrame.new(x * 1.28, 1.8, z), colors.Dark, metal)
		end
	end
	Shape.Part(model, "Base", Vector3.new(8, 1.2, 1.2), CFrame.new(0, 9.6, -4.2), colors.Wood, wood)
	Shape.Cylinder(model, "Iron", 8.7, 1.2, CFrame.new(0, 6.6, 0), colors.Dark, metal)
	local pivot = root * CFrame.new(0, 6.6, 0)
	local bucketAt = Vector3.new(0, 3.6, 13.2)
	local hub = Vector3.new(0, 6.6, 0)
	local length = (bucketAt - hub).Magnitude
	local arm = Shape.Part(
		model,
		"Arm",
		Vector3.new(1.2, 1.2, length),
		CFrame.lookAt((bucketAt + hub) / 2, bucketAt),
		colors.Wood,
		wood
	)
	Shape.Moving(arm, "Hinge", Vector3.new(-1, 0, 0), 110, pivot)
	local bucket =
		Shape.Part(model, "Bucket", Vector3.new(4.4, 0.6, 4.4), CFrame.new(0, 3, 13.2), colors.Dark, metal)
	Shape.Moving(bucket, "Hinge", Vector3.new(-1, 0, 0), 110, pivot)
	for _, side in { { 2.05, 0 }, { -2.05, 0 }, { 0, 2.05 }, { 0, -2.05 } } do
		local wide = side[1] == 0
		local rim = Shape.Part(
			model,
			"BucketRim",
			if wide then Vector3.new(4.4, 1.2, 0.3) else Vector3.new(0.3, 1.2, 4.4),
			CFrame.new(side[1], 3.6, 13.2 + side[2]),
			colors.Dark,
			metal
		)
		rim:SetAttribute("Owner", "Bucket")
	end
	Shape.Marker(model, "Control", CFrame.new(8, 0, 6))
	Shape.Marker(model, "Hinge", CFrame.new(0, 6.6, 0))
	Shape.Marker(model, "Launch", CFrame.lookAlong(Vector3.new(0, 14, -6), Vector3.new(0, 0.616, -0.788)))
	Shape.Marker(model, "Load", CFrame.new(0, 4, 13.2))
end

local function solve(from: Vector3, target: Vector3?, front: Vector3): Vector3
	local flat = Vector3.new(front.X, 0, front.Z).Unit
	if not target then
		return flat * defaultSpeed * math.cos(elevation) + Vector3.yAxis * defaultSpeed * math.sin(elevation)
	end
	local offset = target - from
	local planar = Vector3.new(offset.X, 0, offset.Z)
	local distance = planar.Magnitude
	local direction = if distance > 1 and planar.Unit:Dot(flat) > 0.5 then planar.Unit else flat
	local cos, tan = math.cos(elevation), math.tan(elevation)
	local denominator = 2 * cos * cos * (distance * tan - offset.Y)
	local speed = if denominator > 0
		then math.clamp(math.sqrt(gravity * distance * distance / denominator), 50, 160)
		else defaultSpeed
	return direction * speed * cos + Vector3.yAxis * speed * math.sin(elevation)
end

local function ring(distance: number): (string, number)
	if distance < 3 then
		return "BULLSEYE!", 100
	elseif distance < 7 then
		return "Inner ring!", 50
	elseif distance < 11 then
		return "On target!", 25
	elseif distance < 15 then
		return "Edge of the mat", 10
	end
	return "Missed the mat", 0
end

function Catapult.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(
		context,
		"Catapult",
		Shape.Place(context, zone) * CFrame.new(0, 0, -2),
		context.Root,
		standIn
	)
	model.Name = zone.Name
	local arm = Motion.Group(model, { "Arm", "Bucket" })
	local range = arm.Primary:GetAttribute("Range") :: number? or 110
	local bucket = Shape.Need(model, "Bucket")
	local root = Shape.Root(model)
	local load = Shape.At(model, "Load")
	local launch = Shape.At(model, "Launch")
	local front = root.CFrame.LookVector
	local seat = bucket.CFrame:ToObjectSpace(
		CFrame.new(load.Position + Vector3.yAxis * 1.6)
			* root.CFrame.Rotation
			* CFrame.Angles(-math.pi / 2, 0, 0)
	)
	local token = 0
	local busy = false
	local fetching = false
	local passenger: Model? = nil
	local release: (() -> ())? = nil
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local scoring: Types.Job? = nil
	local control: Controls.Control
	local loadPrompt: ProximityPrompt

	local function unstrap()
		if release then
			release()
			release = nil
		end
		passenger = nil
	end

	local function seatDummy(dummy: Model)
		unstrap()
		passenger = dummy
		release = Crowd.Strap(context, dummy, bucket, seat, true)
		Crowd.Caption(dummy, "Loaded")
		Crowd.Say(context, dummy, "Scared")
		Sfx.Play(context, bucket, "Hit", "Thunk")
	end

	local function score(dummy: Model, target: Vector3, run: number)
		Jobs.Stop(scoring)
		local born = os.clock()
		scoring = Jobs.Every(context, "Catapult", 0.2, function()
			local torso = Crowd.Torso(dummy)
			if run ~= token or not torso or not dummy.Parent or os.clock() - born > 7 then
				return false
			end
			if os.clock() - born < 0.8 or torso.AssemblyLinearVelocity.Magnitude > 6 then
				return true
			end
			local gap = ((torso.Position - target) * Vector3.new(1, 0, 1)).Magnitude
			local text, points = ring(gap)
			Crowd.Caption(dummy, text)
			if points >= 50 then
				Crowd.Fx(context, Wire.Confetti, target, Vector3.yAxis, 12)
			end
			Crowd.Say(context, dummy, if points > 0 then "Dizzy" else "Hurt")
			return false
		end)
	end

	local function swat(run: number)
		if run ~= token then
			return
		end
		local box = root.CFrame * CFrame.new(0, 10, -2)
		local models, people = Crowd.Query(context, box, Vector3.new(10, 12, 16), true)
		local push = front * 40 + Vector3.yAxis * 25
		for index, body in models do
			local torso = Crowd.Torso(body)
			if torso and body ~= passenger and index <= 8 then
				Crowd.Strike(context, torso, push, Body.Blunt, 14, "Catapult", operator)
				Crowd.Caption(body, "Swatted!")
			end
		end
		for _, player in people do
			Crowd.Knock(context, player, push, "Catapult")
		end
	end

	local function fling(run: number)
		if run ~= token then
			return
		end
		local target = context.Spots.Target and context.Spots.Target[1]
		local aim = if target then target.Position else nil
		local velocity = solve(launch.Position, aim, front)
		local dummy = passenger
		unstrap()
		if dummy and dummy.Parent then
			Crowd.Launch(context, dummy, velocity, operator, "Catapult", true)
			Crowd.Caption(dummy, "Catapulted!")
			Crowd.Say(context, dummy, "Flying")
			if aim then
				score(dummy, aim, run)
			end
		end
		local _, people = Crowd.Query(context, load, Vector3.new(7, 8, 7), true)
		for _, player in people do
			Crowd.Knock(context, player, velocity, "Catapult")
		end
		swat(run)
		Crowd.Shake(context, launch.Position, 0.55)
		Crowd.Fx(context, Wire.Dust, root.Position, Vector3.yAxis, 8)
		Sfx.Play(context, root, "Hit", "Thunk", nil, 0.8)
		Sfx.Play(context, bucket, "World", "Whoosh")
		Crowd.Seen(context, launch.Position, "Launch", 90, dummy)
	end

	local function fire(player: Player)
		if busy then
			return
		end
		if not passenger then
			local models = Crowd.Query(context, load, Vector3.new(7, 8, 7))
			for _, body in models do
				if context.Busy[body] == nil then
					seatDummy(body)
					break
				end
			end
		end
		busy = true
		operator = player
		control.Enable(false)
		loadPrompt.Enabled = false
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Catapult")
		end
		token += 1
		local run = token
		Crowd.Caption(model, "Three... two...")
		Sfx.Play(context, root, "World", "Ratchet")
		Sfx.Play(context, root, "World", "Creak")
		Crowd.Seen(context, root.Position, "Toy", 70)
		task.delay(windUp, function()
			if run ~= token then
				return
			end
			Motion.Swing(arm, range, swingSpeed)
			task.delay(releaseAfter, fling, run)
			task.delay(1.2, function()
				if run ~= token then
					return
				end
				Motion.Swing(arm, 0, 1.6)
				Sfx.Play(context, root, "World", "Creak", nil, 0.8)
				task.delay(math.rad(range) / 1.6 + 0.2, function()
					if run ~= token then
						return
					end
					Motion.Park(arm)
					busy = false
					control.Enable(true)
					loadPrompt.Enabled = true
				end)
			end)
		end)
	end

	local function send(player: Player)
		if busy or fetching or passenger then
			return
		end
		operator = player
		fetching = true
		Crowd.Fetch(context, {
			At = load,
			Walk = (root.CFrame * CFrame.new(0, 0, 18)).Position,
			Near = 6,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				if not busy then
					seatDummy(dummy)
				end
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	control = Controls.Add(context, "Lever", Shape.At(model, "Control"), "Fire", "Catapult", 0.3, fire)
	loadPrompt =
		Shape.Prompt(Shape.Attachment(model, "Load") or root, "Load a dummy", "Catapult", 0.3, 14, send)

	local function reset()
		token += 1
		busy = false
		fetching = false
		Jobs.Stop(scoring)
		unstrap()
		Motion.Park(arm)
		control.Enable(true)
		loadPrompt.Enabled = true
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Catapult
