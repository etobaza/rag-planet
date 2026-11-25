--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Props = require(script.Parent.Parent.Props)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local WreckingBall = {}

local pullSpeed = 0.8
local swingSeconds = 9
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	local pivot = Shape.Root(model).CFrame * CFrame.new(0, 41, 0)
	Shape.Part(
		model,
		"Footing",
		Vector3.new(22.8, 1, 14.6),
		CFrame.new(0, 0.5, 0),
		colors.Concrete,
		Enum.Material.Concrete
	)
	for _, x in { -10, 10 } do
		for _, z in { -5.5, 5.5 } do
			Shape.Part(
				model,
				"Frame",
				Vector3.new(1.4, 43, 1.4),
				CFrame.new(x, 21.5, z * 0.4) * CFrame.Angles(math.rad(if z > 0 then -7 else 7), 0, 0),
				colors.Yellow,
				metal
			)
		end
	end
	Shape.Part(model, "Frame", Vector3.new(21.6, 2, 2), CFrame.new(0, 42.2, 0), colors.Yellow, metal)
	local chain = Shape.Part(
		model,
		"Chain",
		Vector3.new(0.8, 29.6, 0.8),
		CFrame.new(0, 26.9, 0),
		colors.Dark,
		metal,
		false
	)
	Shape.Moving(chain, "Hinge", Vector3.xAxis, 75, pivot)
	local ball = Shape.Ball(model, "Ball", 8.5, CFrame.new(0, 8.5, 0), colors.Dark, metal)
	ball.CastShadow = true
	Shape.Moving(ball, "Hinge", Vector3.xAxis, 75, pivot)
	Shape.Marker(model, "Ball", CFrame.new(0, 8, 0))
	Shape.Marker(model, "Control", CFrame.new(13, 0, -8))
	Shape.Marker(model, "Hinge", CFrame.new(0, 41, 0))
end

function WreckingBall.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "WreckingBall", base, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local swing = Motion.Group(model, { "Ball", "Chain" })
	local ball = Shape.Need(model, "Ball")
	local range = swing.Primary:GetAttribute("Range") :: number? or 75
	local yaw = zone.Turn * math.pi / 2
	local targetZone: Types.Zone = {
		Name = zone.Name .. "Target",
		Kind = "Breakable",
		Model = "BrickWall",
		X = zone.X - math.sin(yaw) * 13,
		Z = zone.Z - math.cos(yaw) * 13,
		W = 16,
		D = 1.6,
		Turn = zone.Turn,
		Options = {},
	}
	local target = Props.Build(context, targetZone)
	local parts = OverlapParams.new()
	parts.FilterType = Enum.RaycastFilterType.Include
	parts.FilterDescendantsInstances = { context.Root }
	parts.MaxParts = 30

	local token = 0
	local busy = false
	local fetching = false
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local hitAt: { [Instance]: number } = {}
	local job: Types.Job? = nil
	local control: Controls.Control

	local function settle(run: number)
		if run ~= token then
			return
		end
		Jobs.Stop(job)
		job = nil
		Motion.Swing(swing, 0, 0.45)
		Sfx.Play(context, root, "World", "Creak", nil, 0.7)
		task.delay(3.4, function()
			if run ~= token then
				return
			end
			Motion.Park(swing)
			busy = false
			control.Enable(true)
		end)
	end

	local function smash(velocity: Vector3, speed: number)
		local now = os.clock()
		for _, part in workspace:GetPartBoundsInBox(ball.CFrame, Vector3.new(11, 11, 11), parts) do
			if part.Anchored and not part:IsDescendantOf(model) and (hitAt[part] or 0) < now then
				hitAt[part] = now + 0.5
				if Props.Damage(context, part, Body.Blunt, speed * 3, ball.Position, operator) then
					Crowd.Fx(context, Wire.Dust, part.Position, velocity.Unit, 8)
					Crowd.Shake(context, ball.Position, math.min(speed / 120, 0.8))
					Sfx.Play(context, ball, "World", "BreakBrick")
				end
			end
		end
	end

	local function sweep(run: number)
		local born = os.clock()
		job = Jobs.Every(context, "WreckingBall", 0.1, function()
			if run ~= token then
				return false
			end
			local velocity = ball.AssemblyLinearVelocity
			local speed = velocity.Magnitude
			if speed > 8 then
				local now = os.clock()
				local planar = Vector3.new(velocity.X, 0, velocity.Z)
				local out = if planar.Magnitude > 0.5 then planar.Unit else root.CFrame.LookVector
				local fling = out * speed * 1.15 + Vector3.yAxis * speed * 0.35
				local models, people = Crowd.Query(context, ball.CFrame, Vector3.new(10, 10, 10), true)
				for index, body in models do
					local torso = Crowd.Torso(body)
					if torso and index <= 8 and (hitAt[body] or 0) < now then
						hitAt[body] = now + 1
						Crowd.Strike(
							context,
							torso,
							fling,
							Body.Blunt,
							15 + speed * 0.6,
							"WreckingBall",
							operator
						)
						Crowd.Caption(body, "Wrecked!")
						Crowd.Say(context, body, "Flying")
						Crowd.Shake(context, ball.Position, math.min(speed / 120, 0.8))
						Crowd.Fx(context, Wire.Thud, torso.Position, out, math.min(speed, 60))
						Sfx.Play(context, ball, "Hit", "ThudBig")
					end
				end
				for _, person in people do
					local character = person.Character
					if character and (hitAt[character] or 0) < now then
						hitAt[character] = now + 1
						Crowd.Knock(context, person, fling, "WreckingBall")
					end
				end
				smash(velocity, speed)
			end
			if os.clock() - born > swingSeconds then
				settle(run)
				return false
			end
			return true
		end)
	end

	local function swingIt(player: Player)
		if busy then
			return
		end
		busy = true
		operator = player
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "WreckingBall")
		end
		token += 1
		local run = token
		table.clear(hitAt)
		Crowd.Caption(model, "Stand clear!")
		Sfx.Play(context, root, "World", "Ratchet")
		Sfx.Play(context, root, "World", "Alarm")
		Motion.Swing(swing, -range, pullSpeed)
		Crowd.Seen(context, root.Position, "Toy", 80)
		task.delay(math.rad(range) / pullSpeed + 0.5, function()
			if run ~= token then
				return
			end
			Motion.Loose(swing)
			Sfx.Play(context, ball, "World", "Whoosh", nil, 0.7)
			sweep(run)
		end)
	end

	local function send(player: Player)
		if fetching or busy then
			return
		end
		fetching = true
		operator = player
		local spot = root.CFrame * CFrame.new(0, 0, -6)
		Crowd.Fetch(context, {
			At = spot,
			Near = 5,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				Crowd.Caption(dummy, "What's this for?")
				Crowd.Say(context, dummy, "Curious")
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	control =
		Controls.Add(context, "Lever", Shape.At(model, "Control"), "Swing", "Wrecking ball", 0.4, swingIt)
	Shape.Prompt(root, "Send a dummy", "Wrecking ball", 0.3, 18, send)

	local function reset()
		token += 1
		busy = false
		fetching = false
		Jobs.Stop(job)
		job = nil
		table.clear(hitAt)
		Motion.Park(swing)
		control.Enable(true)
		if target and target.Reset then
			target.Reset()
		end
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return WreckingBall
