--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local SpikeWall = {}

local reach = 5
local thrustSpeed = 70
local holdSeconds = 1.6
local maxPins = 4
local colors = Shape.Colors
local metal = Enum.Material.Metal

type Pin = { Model: Model, Release: () -> () }

local function standIn(model: Model)
	Shape.Part(model, "Frame", Vector3.new(24, 14, 2), CFrame.new(0, 7, 3), colors.Dark, metal)
	for _, x in { -11.25, 11.25 } do
		Shape.Part(model, "Frame", Vector3.new(1.5, 14, 8), CFrame.new(x, 7, 0), colors.Yellow, metal)
	end
	local plate =
		Shape.Part(model, "Plate", Vector3.new(20, 12, 1), CFrame.new(0, 7.5, 1.5), colors.Steel, metal)
	Shape.Moving(plate, "Slide", Vector3.new(0, 0, -1), reach, plate.CFrame)
	local spikes = Shape.Part(
		model,
		"Spikes",
		Vector3.new(19, 11, 0.4),
		CFrame.new(0, 7.5, 0.8),
		colors.Dark,
		metal,
		false
	)
	Shape.Moving(spikes, "Slide", Vector3.new(0, 0, -1), reach, plate.CFrame)
	for row = 0, 2 do
		for column = 0, 4 do
			local tip = Shape.Cylinder(
				model,
				"SpikeTip",
				2.6,
				0.5,
				CFrame.new(-8 + column * 4, 3.5 + row * 4, -0.7) * CFrame.Angles(0, math.pi / 2, 0),
				colors.Steel,
				metal,
				false
			)
			tip:SetAttribute("Owner", "Spikes")
		end
	end
	Shape.Marker(model, "Front", CFrame.new(0, 7, -2))
	Shape.Marker(model, "Control", CFrame.new(14, 0, 2))
end

function SpikeWall.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model =
		Shape.Spawn(context, "SpikeWall", place * CFrame.new(0, 0, zone.D / 2 - 9.5), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local names = { "Plate" }
	if Shape.Find(model, "Spikes") then
		table.insert(names, "Spikes")
	end
	local group = Motion.Group(model, names)
	local spikes = Shape.Find(model, "Spikes") or group.Primary
	local range = group.Primary:GetAttribute("Range") :: number? or reach
	local front = Shape.At(model, "Front")
	local joint = Instance.new("Weld")
	joint.Name = "StrokeJoint"
	local rest = root.CFrame:ToObjectSpace(group.Primary.CFrame)
	joint.C0 = rest
	joint.Part0, joint.Part1 = root, group.Primary
	joint.Parent = group.Primary
	for _, part in group.Parts do
		part.Anchored = false
	end
	local strokeTime, returnTime = range / thrustSpeed, range / 8
	local wall =
		GlideRig.new(joint, CFrame.identity, root.CFrame:VectorToObjectSpace(group.Axis), false, rest)
	local stroke = {
		Glide.Ease("QuadOut", strokeTime, 0, range),
		Glide.Hold(holdSeconds - strokeTime, range),
		Glide.Ease("SineInOut", returnTime, range, 0),
	}
	local token = 0
	local busy = false
	local operator: Player? = nil
	local pins: { Pin } = {}
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function unpin(pin: Pin)
		local index = table.find(pins, pin)
		if index then
			table.remove(pins, index)
			pin.Release()
		end
	end

	local function impale(current: number)
		if current ~= token then
			return
		end
		local box = front * CFrame.new(0, 0, -range / 2)
		local models, people = Crowd.Query(context, box, Vector3.new(22, 13, range), true)
		local struck = 0
		for _, dummy in models do
			local torso = Crowd.Torso(dummy)
			if not torso or struck >= 6 or context.Busy[dummy] then
				continue
			end
			struck += 1
			Crowd.Hurt(context, dummy, torso, Body.Sharp, 34, Vector3.zero, operator)
			Crowd.Launch(context, dummy, front.LookVector * 6, operator)
			Crowd.Fx(context, Wire.Gush, torso.Position, -front.LookVector, 4)
			if #pins < maxPins and dummy.Parent then
				local across = front:PointToObjectSpace(torso.Position)
				local tilt = CFrame.Angles(0, 0, math.rad(context.Random:NextNumber(-25, 25)))
				local pinned = front
					* CFrame.new(math.clamp(across.X, -9, 9), math.clamp(across.Y, -4, 4), -range - 0.7)
					* tilt
				local unpinTorso =
					Crowd.Strap(context, dummy, spikes, spikes.CFrame:ToObjectSpace(pinned), true)
				local caught: { [string]: Vector3 } = {}
				for _, name in { "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do
					local limb = dummy:FindFirstChild(name)
					if limb and limb:IsA("BasePart") and context.Random:NextNumber() < 0.45 then
						local at = front:PointToObjectSpace(limb.Position)
						local tip =
							Vector3.new(math.clamp(at.X, -10, 10), math.clamp(at.Y, -5, 5), -range - 0.35)
						caught[name] = spikes.CFrame:PointToObjectSpace(front:PointToWorldSpace(tip))
					end
				end
				local unpinLimbs = Crowd.Cuff(dummy, spikes, caught, 0.08)
				local pin = {
					Model = dummy,
					Release = function()
						unpinLimbs()
						unpinTorso()
					end,
				}
				table.insert(pins, pin)
			end
			task.delay(0.5, function()
				if current == token and dummy.Parent then
					Crowd.Caption(dummy, "Pinned to the spike wall!")
					Crowd.Say(context, dummy, "Stuck")
				end
			end)
		end
		for _, player in people do
			Crowd.Knock(context, player, front.LookVector * 22 + Vector3.yAxis * 8, "SpikeWall")
		end
		Crowd.Shake(context, front.Position, math.min(0.5 + thrustSpeed / 200, 0.85))
		Crowd.Fx(context, Wire.Dust, front.Position, front.LookVector, 6)
		Sfx.Play(context, root, "Hit", "Stab")
		Crowd.Seen(context, front.Position, "Toy", 70)
	end

	local function extend(player: Player)
		if busy then
			return
		end
		busy = true
		operator = player
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "SpikeWall")
		end
		token += 1
		local current = token
		Crowd.Caption(model, "Clunk... clunk...")
		Sfx.Play(context, root, "World", "Ratchet")
		Crowd.Seen(context, front.Position, "Toy", 50)
		task.delay(0.6, function()
			if current ~= token then
				return
			end
			GlideRig.Play(wall, stroke)
			task.delay(strokeTime, function()
				if current ~= token then
					return
				end
				GlideRig.Apply(wall, range)
				impale(current)
			end)
			task.delay(holdSeconds, function()
				if current ~= token then
					return
				end
				for _, pin in table.clone(pins) do
					unpin(pin)
				end
				Sfx.Play(context, root, "World", "Hydraulic")
				task.delay(returnTime, function()
					if current == token then
						GlideRig.Apply(wall, 0)
						busy = false
						control.Enable(true)
					end
				end)
			end)
		end)
	end

	local function send(player: Player)
		if busy then
			return
		end
		operator = player
		local spot = front * CFrame.new(0, 0, -4)
		local ground = CFrame.lookAt(
			Vector3.new(spot.X, context.Floor + 3, spot.Z),
			Vector3.new(front.X, context.Floor + 3, front.Z)
		)
		Crowd.Fetch(context, {
			At = ground,
			Walk = ground.Position,
			Near = 6,
			Owner = model,
			Board = function(dummy: Model)
				Crowd.Caption(dummy, "Admiring the spikes")
				Crowd.Say(context, dummy, "Curious")
			end,
		})
	end

	control = Controls.Add(context, "Button", Shape.At(model, "Control"), "Extend", "Spike wall", 0.3, extend)
	local sendPrompt = Shape.Prompt(Shape.Root(control.Model), "Send a dummy", "Spike wall", 0.3, 12, send)
	sendPrompt.KeyboardKeyCode = Enum.KeyCode.F
	sendPrompt.GamepadKeyCode = Enum.KeyCode.ButtonY

	local function reset()
		token += 1
		for _, pin in table.clone(pins) do
			unpin(pin)
		end
		GlideRig.Snap(wall, 0)
		busy = false
		control.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return SpikeWall
