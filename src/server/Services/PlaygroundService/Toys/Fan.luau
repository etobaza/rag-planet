--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Fan = {}

local length = 220
local radius = 26
local cone = 0.3
local peak = 300
local runSeconds = 25
local spinUp = 2.6
local spinDown = 3
local rotorSpeed = 14
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	Shape.Part(model, "Base", Vector3.new(32, 3, 14), CFrame.new(0, 1.5, 0), colors.Dark, metal)
	Shape.Part(model, "Housing", Vector3.new(32, 2, 12), CFrame.new(0, 33, 0), colors.Steel, metal)
	Shape.Part(model, "Housing", Vector3.new(2, 30, 12), CFrame.new(-15, 18, 0), colors.Steel, metal)
	Shape.Part(model, "Housing", Vector3.new(2, 30, 12), CFrame.new(15, 18, 0), colors.Steel, metal)
	Shape.Part(model, "Guard", Vector3.new(28, 0.6, 0.6), CFrame.new(0, 18, -6.6), colors.Dark, metal)
	Shape.Part(model, "Guard", Vector3.new(0.6, 28, 0.6), CFrame.new(0, 18, -6.6), colors.Dark, metal)
	Shape.Cylinder(
		model,
		"Motor",
		6,
		7,
		CFrame.new(0, 18, 4) * CFrame.Angles(0, math.pi / 2, 0),
		colors.Dark,
		metal
	)
	local rotor = Shape.Part(
		model,
		"Rotor",
		Vector3.new(26, 3, 0.6),
		CFrame.new(0, 18, -2),
		colors.Yellow,
		metal,
		false
	)
	Shape.Part(
		model,
		"RotorBlade",
		Vector3.new(3, 26, 0.6),
		CFrame.new(0, 18, -2),
		colors.Yellow,
		metal,
		false
	)
	Shape.Moving(rotor, "Spin", Vector3.zAxis, 0, rotor.CFrame)
	Shape.Marker(model, "Hub", CFrame.new(0, 18, 0))
	Shape.Marker(model, "Wind", CFrame.new(0, 18, -7))
	Shape.Marker(model, "Intake", CFrame.new(0, 18, 7) * CFrame.Angles(0, math.pi, 0))
	Shape.Marker(model, "Control", CFrame.new(22, 0, -3))
end

function Fan.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "Fan", place * CFrame.new(0, 0, zone.D / 2 - 7), context.Root, standIn)
	model.Name = zone.Name
	local names = { "Rotor" }
	if Shape.Find(model, "RotorBlade") then
		table.insert(names, "RotorBlade")
	end
	local rotor = Motion.Group(model, names)
	local root = Shape.Root(model)
	local outlet = Shape.At(model, "Wind")
	local axis = outlet.LookVector
	local hub = Shape.At(model, "Hub").Position
	local tunnel = outlet * CFrame.new(0, 0, -length / 2)
	local tunnelSize = Vector3.new(1, 1, 0) * radius * (1 + cone) * 2 + Vector3.new(0, 0, length)
	local blades = outlet * CFrame.new(0, 0, 3)
	local intake = Shape.At(model, "Intake") * CFrame.new(0, 0, -10)
	local push = (axis + Vector3.yAxis * 0.22).Unit
	local props = OverlapParams.new()
	props.FilterType = Enum.RaycastFilterType.Include
	props.FilterDescendantsInstances = { context.Root }
	props.MaxParts = 60
	local token = 0
	local job: Types.Job? = nil
	local operator: Player? = nil
	local blown: { [Model]: boolean } = {}
	local cut: { [Model]: number } = {}
	local rearm: { [Player]: number } = {}
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function power(elapsed: number): number
		if elapsed < runSeconds then
			return math.clamp(elapsed / spinUp, 0, 1)
		end
		return math.clamp(1 - (elapsed - runSeconds) / spinDown, 0, 1)
	end

	local function blowBody(body: Model, torso: BasePart, strength: number, dt: number)
		local offset = outlet:PointToObjectSpace(torso.Position)
		local distance = -offset.Z
		local spread = radius * (1 + cone * math.max(distance, 0) / length)
		if distance < -2 or distance > length or Vector2.new(offset.X, offset.Y).Magnitude > spread then
			return
		end
		local falloff = (1 - math.clamp(distance, 0, length) / length) ^ 1.5
		local accel = peak * falloff * strength
		local wind = 170 * falloff * strength
		local along = torso.AssemblyLinearVelocity:Dot(axis)
		local gain = math.min(accel * dt, math.max(0, wind - along))
		if gain <= 0 then
			return
		end
		if accel > 60 then
			local first = not blown[body]
			blown[body] = true
			Crowd.Launch(context, body, push * gain, operator, if first then "Fan" else nil)
			if first then
				Crowd.Caption(body, "Gone with the wind!")
				Crowd.Say(context, body, "Flying")
			end
		else
			context.Services.NpcService:Push(body, torso, push * gain * Ragdoll.Mass(body), operator)
		end
	end

	local function blowPlayer(player: Player, strength: number, now: number)
		local rootPart = Crowd.Root(player)
		if not rootPart or (rearm[player] or 0) > now then
			return
		end
		local offset = outlet:PointToObjectSpace(rootPart.Position)
		local distance = -offset.Z
		if distance < -2 or distance > length or Vector2.new(offset.X, offset.Y).Magnitude > radius * 1.3 then
			return
		end
		local wind = 64 * (1 - math.clamp(distance, 0, length) / length) ^ 1.5 * strength
		if wind > 42 and Crowd.Knock(context, player, push * (wind + 30) + Vector3.yAxis * 14, "Fan") then
			rearm[player] = now + 5
		end
	end

	local function blowProps(strength: number, dt: number)
		local combat = context.Services.CombatService
		local count = 0
		for _, part in workspace:GetPartBoundsInBox(tunnel, tunnelSize, props) do
			if not part.Anchored and count < 10 then
				local distance = -outlet:PointToObjectSpace(part.Position).Z
				if distance > 0 and distance < length then
					count += 1
					local accel = peak * (1 - distance / length) ^ 1.5 * strength
					combat.Hits.Prop(combat:Context(), part, part.Position, push * accel * dt * 40, 0, nil)
				end
			end
		end
	end

	local function slice(strength: number, now: number)
		if strength < 0.3 then
			return
		end
		local models, people = Crowd.Query(context, blades, Vector3.new(28, 28, 8), true)
		for _, body in models do
			if (cut[body] or 0) <= now then
				cut[body] = now + 0.5
				local torso = Crowd.Torso(body)
				local at = if torso then torso.Position else outlet.Position
				Crowd.Hurt(context, body, nil, Body.Sharp, 22 * strength, Vector3.zero, operator)
				Crowd.Launch(context, body, push * 60 * strength, operator, "Fan")
				Crowd.Fx(context, Wire.Goo, at, axis, 8)
				Crowd.Fx(context, Wire.Gush, at, -axis, 3)
				Crowd.Shake(context, at, 0.3)
				Crowd.Caption(body, "Cut by the blades!")
				Crowd.Say(context, body, "Hurt")
			end
		end
		for _, player in people do
			Crowd.Knock(context, player, push * 40 + Vector3.yAxis * 10, "Blade")
		end
	end

	local function suck(strength: number, dt: number)
		local models = Crowd.Query(context, intake, Vector3.new(40, 40, 20))
		for index, body in models do
			local torso = Crowd.Torso(body)
			if torso and index <= 6 then
				local pull = (hub - torso.Position).Unit * 60 * strength * dt
				context.Services.NpcService:Push(body, torso, pull * Ragdoll.Mass(body), operator)
			end
		end
	end

	local function stop()
		token += 1
		Jobs.Stop(job)
		job = nil
		Motion.Park(rotor)
		Sfx.Loop(context, root, "World", "FanLoop", false)
		table.clear(blown)
		table.clear(cut)
		table.clear(rearm)
		control.Enable(true)
	end

	local function start(player: Player)
		if job then
			return
		end
		operator = player
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Fan")
		end
		control.Enable(false)
		token += 1
		local run = token
		local started = os.clock()
		local ticks = 0
		Motion.Spin(rotor, rotorSpeed, rotorSpeed / spinUp)
		Sfx.Play(context, root, "World", "MotorStart")
		Sfx.Loop(context, root, "World", "FanLoop", true, 0.6)
		Crowd.Seen(context, hub, "Toy", 90)
		Crowd.Caption(model, "Fan spinning up!")
		job = Jobs.Every(context, "Fan", 0.1, function(dt: number)
			if run ~= token then
				return false
			end
			local now = os.clock()
			local elapsed = now - started
			local strength = power(elapsed)
			ticks += 1
			if elapsed >= runSeconds and elapsed - dt < runSeconds then
				Motion.Spin(rotor, 0, rotorSpeed / spinDown)
			end
			if ticks % 5 == 0 then
				Sfx.Loop(context, root, "World", "FanLoop", strength > 0.05, 0.6 + 0.6 * strength)
			end
			if elapsed >= runSeconds + spinDown then
				job = nil
				stop()
				return false
			end
			local models, people = Crowd.Query(context, tunnel, tunnelSize, true)
			for index, body in models do
				local torso = Crowd.Torso(body)
				if torso and index <= 8 then
					blowBody(body, torso, strength, dt)
				end
			end
			for _, person in people do
				blowPlayer(person, strength, now)
			end
			if ticks % 2 == 0 then
				blowProps(strength, dt * 2)
				suck(strength, dt * 2)
			end
			slice(strength, now)
			return true
		end)
	end

	control = Controls.Add(context, "Button", Shape.At(model, "Control"), "Start fan", "Giant fan", 0, start)

	return {
		Name = zone.Name,
		Model = model,
		Reset = stop,
		Stop = stop,
	}
end

return Fan
