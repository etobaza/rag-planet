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
local swingSeconds = 28
local parkSpeed = 0.85
local stagingSeconds = 8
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

local function ballCollider(model: Model, ball: BasePart)
	local center = Shape.At(model, "Ball").Position
	local radius = math.max(ball.Size.X, ball.Size.Z) / 2
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Owner") == ball.Name then
			part:Destroy()
		end
	end
	ball.CanCollide, ball.CanTouch, ball.CanQuery = false, false, false
	local offset = Shape.Root(model).CFrame:PointToObjectSpace(center)
	local collider = Shape.Ball(model, "BallCollider", radius * 2, CFrame.new(offset), colors.Dark)
	collider.Transparency, collider.CastShadow = 1, false
	collider:SetAttribute("Owner", ball.Name)
	return collider, radius
end

local function intersects(frame: CFrame, half: Vector3, at: Vector3, radiusSquared: number): boolean
	local point = frame:PointToObjectSpace(at)
	local x = math.max(0, math.abs(point.X) - half.X)
	local y = math.max(0, math.abs(point.Y) - half.Y)
	local z = math.max(0, math.abs(point.Z) - half.Z)
	return x * x + y * y + z * z <= radiusSquared
end

local function touches(part: BasePart, from: Vector3, to: Vector3, radius: number, steps: number): boolean
	for index = 0, steps do
		if intersects(part.CFrame, part.Size * 0.5, from:Lerp(to, index / steps), radius * radius) then
			return true
		end
	end
	return false
end

local function reaches(model: Model, from: Vector3, to: Vector3, radius: number, steps: number): boolean
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and touches(part, from, to, radius, steps) then
			return true
		end
	end
	return false
end

local function nearby(player: Player, position: Vector3): boolean
	local body = Crowd.Root(player)
	return body ~= nil
		and player:GetAttribute("Walking") == true
		and (body.Position - position).Magnitude <= 13
end

function WreckingBall.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "WreckingBall", base, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local ball = Shape.Need(model, "Ball")
	local collider, radius = ballCollider(model, ball)
	local swing = Motion.Group(model, { "Ball", "Chain" })
	local range = swing.Primary:GetAttribute("Range") :: number? or 75
	local yaw = zone.Turn * math.pi / 2
	local aim = Shape.Attachment(model, "Target")
	local forward = if aim then -aim.Position.Z else 13
	local targetZone: Types.Zone = {
		Name = zone.Name .. "Target",
		Kind = "Breakable",
		Model = "BrickWall",
		X = zone.X - math.sin(yaw) * forward,
		Z = zone.Z - math.cos(yaw) * forward,
		W = 16,
		D = 1.6,
		Turn = zone.Turn,
		Options = {},
	}
	local target = Props.Build(context, targetZone)
	local parts = OverlapParams.new()
	parts.FilterType = Enum.RaycastFilterType.Include
	parts.FilterDescendantsInstances = { context.Root }
	parts.RespectCanCollide = true
	parts.MaxParts = 30

	local token = 0
	local busy = false
	local fetching = false
	local staged: Model? = nil
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local hitAt: { [Instance]: number } = {}
	local job: Types.Job? = nil
	local control: Controls.Control
	local sendPrompt: ProximityPrompt
	local stage = Shape.Attachment(model, "Staging")
	local sendMarker = Shape.Attachment(model, "Send")
	local meeting = if stage
		then stage.WorldPosition
		else root.CFrame:PointToWorldSpace(Vector3.new(0, 0, -5))

	local function refresh()
		control.Enable(not busy and not fetching)
		sendPrompt.Enabled = not busy and not fetching and staged == nil
	end

	local function clearStage()
		local dummy = staged
		staged = nil
		if dummy and context.Busy[dummy] == "WreckingBall" then
			Crowd.Free(context, dummy)
		end
	end

	local function settle(run: number)
		if run ~= token then
			return
		end
		Jobs.Stop(job)
		Motion.Swing(swing, 0, parkSpeed)
		Sfx.Play(context, root, "World", "Creak", nil, 0.7)
		local started = os.clock()
		job = Jobs.Every(context, "WreckingBallPark", 0.1, function()
			if run ~= token then
				return false
			end
			if
				os.clock() - started < 4
				and (math.abs(Motion.Angle(swing)) > 0.65 or ball.AssemblyAngularVelocity.Magnitude > 0.12)
			then
				return true
			end
			Motion.Park(swing)
			collider.CanCollide = true
			clearStage()
			job = nil
			busy = false
			operator = nil
			refresh()
			return false
		end)
	end

	local function strikeProps(
		at: CFrame,
		size: Vector3,
		from: Vector3,
		to: Vector3,
		steps: number,
		velocity: Vector3,
		now: number
	)
		local impacted = false
		for _, part in workspace:GetPartBoundsInBox(at, size, parts) do
			if
				part:IsDescendantOf(model)
				or (hitAt[part] or 0) >= now
				or not touches(part, from, to, radius, steps)
			then
				continue
			end
			if Props.Damage(context, part, Body.Blunt, velocity.Magnitude * 3, from, operator) then
				hitAt[part] = now + 0.5
				impacted = true
			end
		end
		if impacted then
			Crowd.Fx(context, Wire.Dust, to, velocity.Unit, 8)
			Crowd.Shake(context, to, math.min(velocity.Magnitude / 120, 0.8))
			Sfx.Play(context, ball, "World", "BreakBrick")
		end
	end

	local function strikeBodies(
		at: CFrame,
		size: Vector3,
		from: Vector3,
		to: Vector3,
		steps: number,
		velocity: Vector3,
		now: number
	)
		local speed = velocity.Magnitude
		local planar = Vector3.new(velocity.X, 0, velocity.Z)
		local out = if planar.Magnitude > 0.5 then planar.Unit else root.CFrame.LookVector
		local fling = out * speed * 1.15 + Vector3.yAxis * speed * 0.35
		local models, people = Crowd.Query(context, at, size, true)
		for index, body in models do
			local torso = Crowd.Torso(body)
			if
				not torso
				or index > 8
				or (hitAt[body] or 0) >= now
				or not reaches(body, from, to, radius, steps)
			then
				continue
			end
			hitAt[body] = now + 1
			if body == staged then
				clearStage()
			end
			Crowd.Strike(context, torso, fling, Body.Blunt, 15 + speed * 0.6, "WreckingBall", operator)
			Crowd.Caption(body, "Wrecked!")
			Crowd.Say(context, body, "Flying")
			Crowd.Shake(context, to, math.min(speed / 120, 0.8))
			Crowd.Fx(context, Wire.Thud, torso.Position, out, math.min(speed, 60))
			Sfx.Play(context, ball, "Hit", "ThudBig")
		end
		for _, person in people do
			local character = person.Character
			if
				character
				and (hitAt[character] or 0) < now
				and reaches(character, from, to, radius, steps)
			then
				hitAt[character] = now + 1
				Crowd.Knock(context, person, fling, "WreckingBall")
			end
		end
	end

	local function sweep(run: number)
		local born, previous = os.clock(), collider.Position
		local armed, calm = true, 0
		job = Jobs.Every(context, "WreckingBall", 0.1, function(dt)
			if run ~= token then
				return false
			end
			local now, current = os.clock(), collider.Position
			local delta = current - previous
			local velocity = delta / dt
			if velocity.Magnitude > 8 then
				local steps = math.clamp(math.ceil(delta.Magnitude), 1, 24)
				local at = CFrame.new((previous + current) / 2)
				local size = Vector3.new(math.abs(delta.X), math.abs(delta.Y), math.abs(delta.Z))
					+ Vector3.one * (2 * radius)
				strikeBodies(at, size, previous, current, steps, velocity, now)
				strikeProps(at, size, previous, current, steps, velocity, now)
			end
			previous = current
			local speed = velocity.Magnitude
			if armed and speed > 30 then
				armed = false
				Sfx.Play(context, ball, "World", "Whoosh", math.clamp(speed / 90, 0.3, 0.9), 0.55)
			elseif speed < 18 then
				armed = true
			end
			calm = if speed < 4 then calm + dt else 0
			if now - born > swingSeconds or calm > 2 then
				settle(run)
				return false
			end
			return true
		end)
	end

	local function swingIt(player: Player)
		if busy or fetching or not nearby(player, Shape.At(control.Model, "Lever").Position) then
			return
		end
		busy = true
		operator = player
		refresh()
		collider.CanCollide = false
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
		Sfx.Play(context, ball, "Gadget", "RopeCreak", nil, 0.7)
		Motion.Swing(swing, -range, pullSpeed)
		local hinge = swing.Hinge
		if hinge then
			hinge.LowerAngle, hinge.UpperAngle = -range - 2, range + 2
			hinge.LimitsEnabled = true
		end
		Crowd.Seen(context, root.Position, "Toy", 80)
		task.delay(math.rad(range) / pullSpeed + 0.5, function()
			if run ~= token then
				return
			end
			Motion.Loose(swing)
			local free = swing.Hinge
			if free then
				local gravity = workspace.Gravity
				local arm = math.max((ball.Position - swing.Pivot.Position).Magnitude, 1)
				local halves = swingSeconds / (math.pi * math.sqrt(arm / gravity))
				free.ActuatorType = Enum.ActuatorType.Motor
				free.AngularVelocity = 0
				free.MotorMaxAcceleration = math.huge
				free.MotorMaxTorque = ball.AssemblyMass * gravity * arm * math.rad(range) / (2 * halves)
			end
			Sfx.Play(context, ball, "Gadget", "RopeSnap", nil, 0.7)
			Sfx.Play(context, ball, "World", "Whoosh", nil, 0.7)
			Crowd.Shake(context, ball.Position, 0.15)
			sweep(run)
		end)
	end

	local function send(player: Player)
		if
			fetching
			or busy
			or staged
			or not nearby(player, if sendMarker then sendMarker.WorldPosition else root.Position)
		then
			return
		end
		fetching = true
		refresh()
		local run = token
		Crowd.Fetch(context, {
			At = CFrame.new(meeting + Vector3.yAxis * 2),
			Near = 3,
			Walk = meeting,
			Owner = model,
			IsCurrent = function()
				return fetching and run == token
			end,
			CanBoard = function(dummy: Model)
				return context.Busy[dummy] == nil and dummy:GetAttribute("Mode") ~= "Held"
			end,
			Board = function(dummy: Model)
				fetching = false
				staged = dummy
				Crowd.Hold(context, dummy, "WreckingBall")
				Crowd.Caption(dummy, "What's this for?")
				Crowd.Say(context, dummy, "Curious")
				refresh()
				task.delay(stagingSeconds, function()
					if staged == dummy and not busy and run == token then
						clearStage()
						refresh()
					end
				end)
			end,
			Fail = function()
				fetching = false
				refresh()
			end,
		})
	end

	control =
		Controls.Add(context, "Lever", Shape.At(model, "Control"), "Swing", "Wrecking ball", 0.4, swingIt)
	sendPrompt = Shape.Prompt(sendMarker or root, "Send a dummy", "Wrecking ball", 0.3, 12, send)

	local function reset()
		token += 1
		busy = false
		fetching = false
		Jobs.Stop(job)
		job = nil
		table.clear(hitAt)
		clearStage()
		operator = nil
		Motion.Park(swing)
		collider.CanCollide = true
		refresh()
		if target and target.Reset then
			target.Reset()
		end
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return WreckingBall
