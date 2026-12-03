--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Fan = {}

local length = 220
local radius = 20
local cone = 0.3
local peak = 300
local runSeconds = 25
local spinUp = 2.6
local spinDown = 3
local rotorSpeed = 14
local colors = Shape.Colors

local function pressure(mouth: CFrame, position: Vector3, depth: number, expansion: number): number
	local offset = mouth:PointToObjectSpace(position)
	local distance = -offset.Z
	if distance < 0 or distance >= depth then
		return 0
	end
	local progress = distance / depth
	local spread = radius * (1 + expansion * progress)
	local edge = 1 - Vector2.new(offset.X, offset.Y).Magnitude / spread
	return math.clamp(edge * 4, 0, 1) * (1 - progress) ^ 1.5
end

local function inRotor(point: Vector3, frame: CFrame, bladeRadius: number, halfDepth: number): boolean
	local offset = frame:PointToObjectSpace(point)
	return math.abs(offset.Z) <= halfDepth and Vector2.new(offset.X, offset.Y).Magnitude <= bladeRadius
end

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
	local spinner = GlideRig.Group(rotor, true)
	local root = Shape.Root(model)
	local outlet = Shape.At(model, "Wind")
	local axis = outlet.LookVector
	local hub = Shape.At(model, "Hub").Position
	local tunnel = outlet * CFrame.new(0, 0, -length / 2)
	local tunnelSize = Vector3.new(1, 1, 0) * radius * (1 + cone) * 2 + Vector3.new(0, 0, length)
	local bladePlane = Shape.Attachment(model, "BladePlane")
	local bladeLimit = Shape.Attachment(model, "BladeLimit")
	local bladeCenter = if bladePlane then bladePlane.WorldPosition else rotor.Pivot.Position
	local blades = CFrame.lookAlong(bladeCenter, axis, outlet.UpVector)
	local bladeRadius = math.max(rotor.Primary.Size.X, rotor.Primary.Size.Y) * 0.5
	local bladeDepth = rotor.Primary.Size.Z * 0.5
	if bladeLimit then
		local span = blades:PointToObjectSpace(bladeLimit.WorldPosition)
		bladeRadius = Vector2.new(span.X, span.Y).Magnitude
		bladeDepth = math.abs(span.Z)
	end
	local grilleDepth = bladeDepth + 4.6
	local bladeSize = Vector3.new(bladeRadius, bladeRadius, grilleDepth) * 2
	local intake = CFrame.lookAlong(Shape.At(model, "Intake").Position, -axis, outlet.UpVector)
	local intakeLength = 23
	local intakeVolume = intake * CFrame.new(0, 0, -intakeLength / 2)
	local intakeSize = Vector3.new(radius * 2, radius * 2, intakeLength)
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
	local windy: { [Player]: boolean } = {}
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function blowBody(body: Model, torso: BasePart, strength: number, dt: number)
		local flow = pressure(outlet, torso.Position, length, cone) * strength
		if flow <= 0 then
			return
		end
		local accel = peak * flow
		local wind = 170 * flow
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

	local function gust(player: Player, wind: Vector3?)
		local character = player.Character
		if character and character:GetAttribute("Wind") ~= wind then
			character:SetAttribute("Wind", wind)
		end
		if wind then
			windy[player] = true
		else
			windy[player] = nil
		end
	end

	local function blowPlayer(player: Player, strength: number, now: number, felt: { [Player]: boolean })
		local rootPart = Crowd.Root(player)
		if not rootPart then
			return
		end
		local wind = 64 * pressure(outlet, rootPart.Position, length, cone) * strength
		if wind > 6 then
			felt[player] = true
			gust(player, axis * Vector3.new(1, 0, 1) * math.floor(math.min(wind, 42) * 0.6))
		end
		if (rearm[player] or 0) > now then
			return
		end
		if wind > 42 and Crowd.Knock(context, player, push * (wind + 30) + Vector3.yAxis * 14, "Fan") then
			rearm[player] = now + 5
		end
	end

	local function blowProps(strength: number, dt: number)
		local combat = context.Services.CombatService
		local count = 0
		local seen: { [BasePart]: boolean } = {}
		for _, part in workspace:GetPartBoundsInBox(tunnel, tunnelSize, props) do
			local assembly = part.AssemblyRootPart
			if
				assembly
				and not assembly.Anchored
				and not assembly:GetAttribute("Motion")
				and not seen[assembly]
			then
				seen[assembly] = true
				local position = assembly.AssemblyCenterOfMass
				local flow = pressure(outlet, position, length, cone) * strength
				local along = assembly.AssemblyLinearVelocity:Dot(axis)
				local gain = math.min(peak * flow * dt, 170 * flow - along)
				if gain > 0 then
					count += 1
					combat.Hits.Prop(combat:Context(), assembly, position, push * gain * 40, 0, nil)
					if count == 10 then
						break
					end
				end
			end
		end
	end

	local function grille(point: Vector3): boolean
		local depth = blades:PointToObjectSpace(point).Z
		return inRotor(point, blades, bladeRadius, if depth > 0 then grilleDepth else bladeDepth)
	end

	local function slice(strength: number, now: number)
		if strength < 0.3 then
			return
		end
		local models, people = Crowd.Query(context, blades, bladeSize, true)
		for _, body in models do
			local torso = Crowd.Torso(body)
			if torso and (cut[body] or 0) <= now and grille(torso.Position) then
				cut[body] = now + 0.5
				local at = torso.Position
				local behind = blades:PointToObjectSpace(at).Z > 0
				Crowd.Hurt(context, body, nil, Body.Sharp, 22 * strength, Vector3.zero, operator)
				Crowd.Launch(
					context,
					body,
					if behind then (Vector3.yAxis * 34 - axis * 22) * strength else push * 60 * strength,
					operator,
					"Fan"
				)
				Crowd.Fx(context, Wire.Goo, at, axis, 8)
				Crowd.Fx(context, Wire.Gush, at, -axis, 3)
				Crowd.Shake(context, at, 0.3)
				Crowd.Caption(body, "Cut by the blades!")
				Crowd.Say(context, body, "Hurt")
			end
		end
		for _, player in people do
			local rootPart = Crowd.Root(player)
			if
				rootPart
				and (rearm[player] or 0) <= now
				and grille(rootPart.Position)
				and Crowd.Knock(
					context,
					player,
					if blades:PointToObjectSpace(rootPart.Position).Z > 0
						then Vector3.yAxis * 14 - axis * 24
						else push * 40 + Vector3.yAxis * 10,
					"Blade"
				)
			then
				rearm[player] = now + 5
			end
		end
	end

	local function suck(strength: number, dt: number)
		local models = Crowd.Query(context, intakeVolume, intakeSize)
		for index, body in models do
			local torso = Crowd.Torso(body)
			if torso and index <= 6 then
				local flow = pressure(intake, torso.Position, intakeLength, 0) * strength
				local gain = math.min(60 * flow * dt, 40 * flow - torso.AssemblyLinearVelocity:Dot(axis))
				if gain > 0 then
					context.Services.NpcService:Push(body, torso, axis * gain * Ragdoll.Mass(body), operator)
				end
			end
		end
	end

	local function stop()
		token += 1
		Jobs.Stop(job)
		job = nil
		operator = nil
		GlideRig.Snap(spinner, GlideRig.Value(spinner) % 360)
		Sfx.Loop(context, root, "World", "FanLoop", false)
		table.clear(blown)
		table.clear(cut)
		table.clear(rearm)
		for person in windy do
			gust(person, nil)
		end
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
		local coasting = false
		GlideRig.Spin(spinner, rotorSpeed, rotorSpeed / spinUp)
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
			local speed = math.abs(math.rad(GlideRig.Rate(spinner)))
			local strength = math.min(speed / rotorSpeed, 1)
			ticks += 1
			if not coasting and elapsed >= runSeconds then
				coasting = true
				GlideRig.Spin(spinner, 0, rotorSpeed / spinDown)
			end
			if ticks % 5 == 0 then
				Sfx.Loop(context, root, "World", "FanLoop", strength > 0.05, 0.6 + 0.6 * strength)
			end
			local stopped = elapsed >= runSeconds + spinDown
			if stopped and (strength < 0.05 or elapsed >= runSeconds + spinDown + 1) then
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
			local felt: { [Player]: boolean } = {}
			for _, person in people do
				blowPlayer(person, strength, now, felt)
			end
			for person in windy do
				if not felt[person] then
					gust(person, nil)
				end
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
