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

type StrikeBox = { Frame: CFrame, HalfSize: Vector3 }

local function strikeBoxes(rotor: Motion.Group): { StrikeBox }
	local boxes: { StrikeBox } = {}
	for _, part in rotor.Parts do
		if part.CanCollide then
			table.insert(boxes, { Frame = rotor.Pivot:ToObjectSpace(part.CFrame), HalfSize = part.Size / 2 })
		end
	end
	return boxes
end

local function intersects(position: Vector3, boxes: { StrikeBox }): boolean
	for _, box in boxes do
		local at = box.Frame:PointToObjectSpace(position)
		local half = box.HalfSize
		local dx, dy, dz =
			math.max(0, math.abs(at.X) - half.X),
			math.max(0, math.abs(at.Y) - half.Y),
			math.max(0, math.abs(at.Z) - half.Z)
		if dx * dx + dy * dy + dz * dz <= 1.44 then
			return true
		end
	end
	return false
end

local function clearBearing(model: Model, rotor: Motion.Group)
	for _, bearing in model:GetChildren() do
		local owner = bearing:GetAttribute("Owner") or bearing.Name
		if bearing:IsA("BasePart") and bearing.CanCollide and (owner == "Hub" or owner == "Column") then
			for _, part in rotor.Parts do
				if part.CanCollide then
					local clearance = Instance.new("NoCollisionConstraint")
					clearance.Part0, clearance.Part1 = bearing, part
					clearance.Parent = part
				end
			end
		end
	end
end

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
	for index, x in { -36.5, 36.5 } do
		local pad = Shape.Part(
			model,
			if index == 1 then "PadLeft" else "PadRight",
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
	local names = if Shape.Find(model, "Pads")
		then { "Rotor", "Pads" }
		else { "Rotor", "PadLeft", "PadRight" }
	local rotor = Motion.Group(model, names)
	clearBearing(model, rotor)
	local boxes = strikeBoxes(rotor)
	local previous = rotor.Pivot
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
		local current = rotor.Primary:GetPivot()
		local before = previous
		previous = current
		if spin.Magnitude < 0.1 then
			return
		end
		local _, angle = before.Rotation:ToObjectSpace(current.Rotation):ToAxisAngle()
		local steps = math.max(1, math.ceil(math.abs(angle) * reach / 2))
		local path: { StrikeBox } = table.create(steps * #boxes)
		for step = 1, steps do
			local pose = before:Lerp(current, step / steps)
			for _, box in boxes do
				table.insert(path, { Frame = pose * box.Frame, HalfSize = box.HalfSize })
			end
		end
		local models, people = Crowd.Query(context, sweep, Vector3.new(84, 11, 84), true)
		local function check(position: Vector3): Vector3?
			local offset = (position - center) * Vector3.new(1, 0, 1)
			local distance = offset.Magnitude
			if distance < 3 or not intersects(position, path) then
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
		previous = rotor.Primary:GetPivot()
		setSpeed(os.clock())
		hitJob = Jobs.Every(context, "SpinArm", 0.1, function()
			if run ~= token then
				return false
			end
			bat(rotor.Primary.AssemblyAngularVelocity, os.clock())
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
			if boostUntil > 0 and now >= boostUntil then
				boostUntil = 0
				if spinning then
					setSpeed(now)
				end
				control.Enable(true)
			end
			if near and not spinning then
				wakeUp()
			elseif spinning and lonely > idleSeconds then
				sleep()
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
		lonely = 0
		operator = nil
		table.clear(cooldown)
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
