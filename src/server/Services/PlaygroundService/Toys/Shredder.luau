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

local Shredder = {}

local runSeconds = 30
local drag = 26
local chew = 0.35
local rollerSpeed = 10
local intakeAbove = 2.7
local intakeBelow = 3
local maxTargets = 4
local order = { "LeftFoot", "RightFoot", "LeftHand", "RightHand" }
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	Shape.Part(model, "Housing", Vector3.new(18, 6, 12), CFrame.new(0, 3, 0), colors.Dark, metal)
	Shape.Part(model, "Hopper", Vector3.new(18, 4, 1), CFrame.new(0, 8, -6.5), colors.Yellow, metal)
	Shape.Part(model, "Hopper", Vector3.new(18, 4, 1), CFrame.new(0, 8, 6.5), colors.Yellow, metal)
	Shape.Part(model, "Hopper", Vector3.new(1, 4, 14), CFrame.new(-9.5, 8, 0), colors.Yellow, metal)
	Shape.Part(model, "Hopper", Vector3.new(1, 4, 14), CFrame.new(9.5, 8, 0), colors.Yellow, metal)
	Shape.Part(model, "Motor", Vector3.new(3, 4, 5), CFrame.new(10.5, 2, 0), colors.Steel, metal)
	for index, z in { -1.7, 1.7 } do
		local roller = Shape.Cylinder(
			model,
			if index == 1 then "RollerA" else "RollerB",
			16,
			3.2,
			CFrame.new(0, 6.2, z),
			colors.Steel,
			Enum.Material.DiamondPlate
		)
		Shape.Moving(roller, "Spin", Vector3.xAxis, 0, roller.CFrame)
	end
	Shape.Wedge(
		model,
		"Housing",
		Vector3.new(8, 2, 3),
		CFrame.new(0, 1, -7.5) * CFrame.Angles(0, math.pi, 0),
		colors.Dark,
		metal
	)
	Shape.Marker(model, "Mouth", CFrame.new(0, 10, 0))
	Shape.Marker(model, "Out", CFrame.new(0, 1, -9))
	Shape.Marker(model, "Control", CFrame.new(13, 0, -6))
end

function Shredder.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "Shredder", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local groupA = Motion.Group(model, { "RollerA" })
	local groupB = Motion.Group(model, { "RollerB" })
	local rollerA = GlideRig.Group(groupA, true)
	local rollerB = GlideRig.Group(groupB, true)
	local root = Shape.Root(model)
	local mouth = root.CFrame.Rotation + Shape.At(model, "Mouth").Position
	local throatMarker = Shape.Attachment(model, "Throat")
	local throat = if throatMarker
		then throatMarker.WorldPosition
		else (groupA.Pivot.Position + groupB.Pivot.Position) / 2 + Vector3.yAxis * 1.35
	local depth = math.max(1, mouth.Position.Y - throat.Y)
	local hopper = mouth * CFrame.new(0, (intakeAbove - depth - intakeBelow) / 2, 0)
	local hopperSize = Vector3.new(16, intakeAbove + depth + intakeBelow, 12)
	local directionA = if groupA.Axis:Dot(root.CFrame.RightVector) >= 0 then 1 else -1
	local directionB = if groupB.Axis:Dot(root.CFrame.RightVector) >= 0 then -1 else 1
	local token = 0
	local job: Types.Job? = nil
	local operator: Player? = nil
	local chewing: { [Model]: number } = {}
	local knocked: { [Player]: number } = {}
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function intake(at: Vector3): Vector3?
		local localAt = mouth:PointToObjectSpace(at)
		if localAt.Y < -depth - intakeBelow or localAt.Y > intakeAbove then
			return nil
		end
		local fraction = math.clamp(-localAt.Y / depth, 0, 1)
		if math.abs(localAt.X) > 7.65 - fraction * 2.0 or math.abs(localAt.Z) > 5.75 - fraction * 2.55 then
			return nil
		end
		return localAt
	end

	local function nextLimb(body: Model): BasePart?
		local state = context.Services.NpcService:Body(body)
		if not state then
			return nil
		end
		for _, name in order do
			local limb = Body.Parts[name]
			local part = body:FindFirstChild(name)
			if limb and part and part:IsA("BasePart") and not state.Limbs[limb].Severed then
				return part
			end
		end
		return nil
	end

	local function grind(body: Model, torso: BasePart, now: number)
		local due = chewing[body]
		if due and due > now then
			return
		end
		local first = due == nil
		chewing[body] = now + chew
		local part = nextLimb(body)
		local at = throat
		if part then
			Crowd.Hurt(context, body, part, Body.Shred, 150, Vector3.zero, operator)
			Crowd.Fx(context, Wire.Gush, at, Vector3.yAxis, 4)
			Crowd.Fx(context, Wire.Goo, at, Vector3.yAxis, 10)
			Crowd.Fx(context, Wire.Gibs, at, Vector3.yAxis, 3)
			Crowd.Shake(context, at, 0.15)
			Sfx.Play(context, root, "Goo", "Grind")
			if first then
				Crowd.Caption(body, "Into the shredder!")
				Crowd.Say(context, body, "Hurt")
			end
		elseif body:GetAttribute("Gibbed") ~= true then
			Crowd.Hurt(context, body, torso, Body.Crush, 200, Vector3.zero, operator)
			Crowd.Fx(context, Wire.Gibs, at, Vector3.yAxis, 14)
			Crowd.Fx(context, Wire.Goo, at, Vector3.yAxis, 14)
			Crowd.Shake(context, at, 0.3)
			Crowd.Caption(body, "Shredded.")
			Crowd.Seen(context, at, "Gore", 60)
			local outlet = Shape.At(model, "Out")
			Crowd.Fx(context, Wire.Dust, outlet.Position, root.CFrame.LookVector, 4)
		end
	end

	local function feed(body: Model, now: number): boolean
		local torso = Crowd.Torso(body)
		if
			not torso
			or context.Busy[body]
			or body:GetAttribute("Mode") == "Held"
			or body:GetAttribute("Gibbed") == true
		then
			return false
		end
		local localAt = intake(torso.Position)
		if not localAt then
			return false
		end
		if localAt.Y <= -depth + 0.9 and math.abs(localAt.Z) <= 2.25 then
			grind(body, torso, now)
		end
		if body:GetAttribute("Gibbed") ~= true then
			local offset = throat - torso.Position
			if offset.Magnitude > 0.3 then
				Crowd.Launch(
					context,
					body,
					offset.Unit * math.min(drag, offset.Magnitude * 5),
					operator,
					nil,
					true
				)
			end
		end
		return true
	end

	local function eject(person: Player, now: number)
		local walker = Crowd.Root(person)
		if not walker or (knocked[person] or 0) > now then
			return
		end
		local localAt = intake(walker.Position)
		if localAt and localAt.Y <= -depth + 1.6 then
			local speed = math.sqrt(2 * workspace.Gravity * (depth + 5))
			if Crowd.Knock(context, person, root.CFrame.LookVector * 21 + Vector3.yAxis * speed, "Blade") then
				knocked[person] = now + 1.5
			end
		end
	end

	local function stop()
		token += 1
		Jobs.Stop(job)
		job = nil
		GlideRig.Spin(rollerA, 0, 14)
		GlideRig.Spin(rollerB, 0, 14)
		Sfx.Loop(context, root, "World", "GrindLoop", false)
		table.clear(chewing)
		table.clear(knocked)
		operator = nil
		control.Enable(true)
	end

	local function start(player: Player)
		if job then
			return
		end
		operator = player
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Shredder")
		end
		control.Enable(false)
		token += 1
		local run = token
		local started = os.clock()
		local ticks = 0
		GlideRig.Spin(rollerA, directionA * rollerSpeed, 8)
		GlideRig.Spin(rollerB, directionB * rollerSpeed, 8)
		Sfx.Play(context, root, "World", "MotorStart")
		Sfx.Loop(context, root, "World", "GrindLoop", true)
		Crowd.Caption(model, "Shredder on!")
		Crowd.Seen(context, mouth.Position, "Toy", 70)
		job = Jobs.Every(context, "Shredder", 0.1, function()
			if run ~= token then
				return false
			end
			local now = os.clock()
			if now - started >= runSeconds then
				job = nil
				GlideRig.Spin(rollerA, 0, 12)
				GlideRig.Spin(rollerB, 0, 12)
				task.delay(0.9, function()
					if run == token then
						stop()
					end
				end)
				return false
			end
			ticks += 1
			if ticks % 10 == 0 then
				Crowd.Shake(context, mouth.Position, 0.08)
			end
			local models, people = Crowd.Query(context, hopper, hopperSize, true)
			local fed = 0
			for _, body in models do
				if feed(body, now) then
					fed += 1
					if fed >= maxTargets then
						break
					end
				end
			end
			for _, person in people do
				eject(person, now)
			end
			return true
		end)
	end

	control = Controls.Add(context, "Button", Shape.At(model, "Control"), "Turn on", "Shredder", 0, start)

	return { Name = zone.Name, Model = model, Reset = stop, Stop = stop }
end

return Shredder
