--!strict

local Players = game:GetService("Players")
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

local SpinArm = {}

local reach = 38
local cruise = 1.2
local boost = 2.4
local boostSeconds = 20
local wake = 120
local idleSeconds = 10
local colors = Shape.Colors

local function arenaStandIn(model: Model)
	local side = 2 * 45 * math.tan(math.pi / 8) + 1
	for index = 0, 7 do
		local angle = index * math.pi / 4
		if index ~= 0 then
			local spot = CFrame.Angles(0, angle, 0) * CFrame.new(0, 2, -45)
			Shape.Part(
				model,
				"Wall",
				Vector3.new(side, 4, 1.6),
				spot,
				colors.Concrete,
				Enum.Material.Concrete
			)
		end
	end
	Shape.Marker(model, "Gate", CFrame.new(0, 0, -45))
	for index, angle in { 1, 3, 5, 7 } do
		Shape.Marker(
			model,
			"Climb" .. index,
			CFrame.Angles(0, angle * math.pi / 4, 0) * CFrame.new(0, 0, -42)
		)
	end
end

local function armStandIn(model: Model)
	local metal = Enum.Material.Metal
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	Shape.Cylinder(model, "Hub", 7, 6, CFrame.new(0, 3.5, 0) * upright, colors.Dark, metal)
	local rotor =
		Shape.Part(model, "Rotor", Vector3.new(76, 2.4, 3), CFrame.new(0, 4.6, 0), colors.Yellow, metal)
	Shape.Moving(rotor, "Spin", Vector3.yAxis, 0, rotor.CFrame)
	for _, x in { -36.5, 36.5 } do
		local pad = Shape.Part(
			model,
			"Pads",
			Vector3.new(3, 3.6, 3.8),
			CFrame.new(x, 4.6, 0),
			colors.Red,
			Enum.Material.Fabric
		)
		Shape.Moving(pad, "Spin", Vector3.yAxis, 0, rotor.CFrame)
	end
	Shape.Marker(model, "Center", CFrame.new(0, 0, 0))
	Shape.Marker(model, "Control", CFrame.new(12, 0, -50))
end

function SpinArm.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local arena = Shape.Spawn(context, "ArmArena", place, context.Root, arenaStandIn)
	arena.Name = zone.Name .. "Arena"
	for _, at in Shape.Numbered(arena, "Climb") do
		Shape.Spot(context, "Climb", at)
	end
	local model = Shape.Spawn(context, "SpinArm", place, context.Root, armStandIn)
	model.Name = zone.Name
	local rotor = Motion.Group(model, { "Rotor" })
	for _, child in model:GetChildren() do
		if child.Name == "Pads" and child:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = rotor.Primary
			weld.Part1 = child
			weld.Parent = child
			table.insert(rotor.Parts, child)
			table.insert(rotor.Rest, child.CFrame)
		end
	end
	local bar = rotor.Primary
	local barAxis = if bar.Size.X >= bar.Size.Z then Vector3.xAxis else Vector3.zAxis
	local center = Shape.At(model, "Center").Position
	local hub = Shape.Find(model, "Hub") or Shape.Root(model)
	local sweep = CFrame.new(center + Vector3.new(0, 4, 0))
	local token = 0
	local spinning = false
	local hitJob: Types.Job? = nil
	local presence: Types.Job? = nil
	local boostUntil = 0
	local lonely = 0
	local operator: Player? = nil
	local cooldown: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function bat(spin: Vector3, now: number)
		local direction = bar.CFrame:VectorToWorldSpace(barAxis) * Vector3.new(1, 0, 1)
		if direction.Magnitude < 0.1 then
			return
		end
		direction = direction.Unit
		local models, people = Crowd.Query(context, sweep, Vector3.new(84, 8, 84), true)
		local function check(position: Vector3): Vector3?
			local offset = (position - center) * Vector3.new(1, 0, 1)
			local distance = offset.Magnitude
			if distance > reach + 1.5 or distance < 3 or position.Y - center.Y > 8 then
				return nil
			end
			local across = math.abs(offset.X * direction.Z - offset.Z * direction.X)
			if across > 2.5 + spin.Magnitude * distance * 0.1 then
				return nil
			end
			local tangent = spin:Cross(offset)
			local speed = tangent.Magnitude
			if speed < 4 then
				return nil
			end
			return tangent.Unit * (speed * 1.5 + 10) + offset.Unit * 12 + Vector3.yAxis * 14
		end
		local hits = 0
		for _, body in models do
			local torso = Crowd.Torso(body)
			if torso and hits < 8 and (cooldown[body] or 0) <= now then
				local fling = check(torso.Position)
				if fling then
					hits += 1
					cooldown[body] = now + 0.8
					local speed = fling.Magnitude
					Crowd.Hurt(context, body, torso, Body.Blunt, 6 + speed / 8, Vector3.zero, operator)
					Crowd.Launch(context, body, fling, operator, "SpinArm")
					Crowd.Shake(context, torso.Position, speed / 300)
					Crowd.Fx(context, Wire.Thud, torso.Position, fling.Unit, math.min(speed, 60))
					Crowd.Caption(body, "Swatted!")
					Crowd.Say(context, body, "Flying")
				end
			end
		end
		for _, player in people do
			local rootPart = Crowd.Root(player)
			if rootPart and (cooldown[player] or 0) <= now then
				local fling = check(rootPart.Position)
				if fling then
					cooldown[player] = now + 0.8
					Crowd.Knock(context, player, fling, "SpinArm")
				end
			end
		end
	end

	local function setSpeed(now: number)
		local speed = if boostUntil > now then boost else cruise
		Motion.Spin(rotor, speed, 0.8)
		Sfx.Loop(context, hub, "World", "Whoosh", true, speed / cruise)
	end

	local function wakeUp()
		if spinning then
			return
		end
		spinning = true
		token += 1
		local run = token
		setSpeed(os.clock())
		hitJob = Jobs.Every(context, "SpinArm", 0.1, function()
			if run ~= token then
				return false
			end
			bat(bar.AssemblyAngularVelocity, os.clock())
			return true
		end)
	end

	local function sleep()
		spinning = false
		token += 1
		Jobs.Stop(hitJob)
		hitJob = nil
		Motion.Park(rotor)
		Sfx.Loop(context, hub, "World", "Whoosh", false)
	end

	local function watch()
		Jobs.Stop(presence)
		presence = Jobs.Every(context, "SpinArmWatch", 1, function(dt: number)
			local now = os.clock()
			local near = false
			for _, player in Players:GetPlayers() do
				local rootPart = Crowd.Root(player)
				if rootPart and (rootPart.Position - center).Magnitude < wake then
					near = true
					break
				end
			end
			lonely = if near then 0 else lonely + dt
			if near and not spinning then
				wakeUp()
			elseif spinning and lonely > idleSeconds then
				sleep()
			elseif spinning and boostUntil > 0 and now >= boostUntil then
				boostUntil = 0
				setSpeed(now)
				control.Enable(true)
			end
			return true
		end)
	end

	local function speedUp(player: Player)
		operator = player
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "SpinArm")
		end
		local now = os.clock()
		boostUntil = now + boostSeconds
		control.Enable(false)
		Crowd.Caption(model, "Overdrive!")
		Crowd.Seen(context, center, "Toy", 80)
		Sfx.Play(context, hub, "World", "MotorStart")
		lonely = 0
		if spinning then
			setSpeed(now)
		else
			wakeUp()
		end
	end

	control =
		Controls.Add(context, "Button", Shape.At(model, "Control"), "Overdrive", "Spinning arm", 0, speedUp)
	watch()

	local function reset()
		boostUntil = 0
		control.Enable(true)
		sleep()
	end

	return {
		Name = zone.Name,
		Model = model,
		Reset = reset,
		Stop = function()
			Jobs.Stop(presence)
			sleep()
		end,
	}
end

return SpinArm
