--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Props = require(script.Parent.Parent.Props)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Pipe = {
	Model: Model,
	Part: BasePart,
	Home: CFrame,
	Offset: CFrame,
	Landed: boolean,
}

local PipeRack = {}

local returnAfter = 20
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	for _, x in { -11, 11 } do
		Shape.Part(model, "Rack", Vector3.new(1, 9, 1), CFrame.new(x, 4.5, 3.4), colors.Orange, metal)
		Shape.Part(model, "Rack", Vector3.new(1, 6, 1), CFrame.new(x, 3, -3.9), colors.Orange, metal)
	end
	local slope = math.atan(0.3)
	local bed = Shape.Part(
		model,
		"Rack",
		Vector3.new(23.6, 0.5, 8.6),
		CFrame.new(0, 7.9, 0.2) * CFrame.Angles(slope, 0, 0),
		colors.Orange,
		metal
	)
	Surfaces.Apply(bed, "Metal")
	local stops = Shape.Part(
		model,
		"Stops",
		Vector3.new(23.2, 2.6, 0.76),
		CFrame.new(0, 6.5, -3.9),
		colors.Yellow,
		metal
	)
	Shape.Moving(stops, "Hinge", Vector3.xAxis, 80, Shape.Root(model).CFrame * CFrame.new(0, 5.6, -3.9))
	local pipeTurn = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)
	Shape.Marker(model, "Pipe1", CFrame.new(0, 7.52, -2.6) * pipeTurn)
	Shape.Marker(model, "Pipe2", CFrame.new(0, 8.12, -0.6) * pipeTurn)
	Shape.Marker(model, "Pipe3", CFrame.new(0, 8.72, 1.4) * pipeTurn)
	Shape.Marker(model, "Pipe4", CFrame.new(0, 9.32, 3.4) * pipeTurn)
end

local function pipeStandIn(model: Model)
	local pipe = Shape.Cylinder(
		model,
		"Pipe",
		22,
		2.9,
		CFrame.new(0, 1.3, 0) * CFrame.Angles(0, math.pi / 2, 0),
		colors.Steel,
		Enum.Material.Metal
	)
	pipe.CastShadow = true
	Shape.Marker(model, "Center", CFrame.new(0, 1.3, 0))
end

function PipeRack.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "PipeRack", base * CFrame.new(0, 0, 9), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local front = root.CFrame.LookVector
	local stops = Motion.Group(model, { "Stops" })
	local stopRange = stops.Primary:GetAttribute("Range") :: number? or 80
	local pipes: { Pipe } = {}
	for index = 1, 4 do
		local home = Shape.At(model, "Pipe" .. index)
		local pipeModel = Shape.Spawn(context, "Pipe", home, model, pipeStandIn)
		pipeModel.Name = "Pipe" .. index
		local part = Shape.Need(pipeModel, "Pipe")
		part.CustomPhysicalProperties = PhysicalProperties.new(4, 0.3, 0.2, 1, 1)
		table.insert(pipes, {
			Model = pipeModel,
			Part = part,
			Home = home,
			Offset = home:ToObjectSpace(part.CFrame),
			Landed = false,
		})
	end

	local token = 0
	local loose = false
	local fetching = false
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local hitAt: { [Instance]: number } = {}
	local control: Controls.Control

	local stopCollide: { [BasePart]: boolean } = {}
	for _, part in stops.Parts do
		stopCollide[part] = part.CanCollide
	end

	local function collideStops(on: boolean)
		for part, original in stopCollide do
			part.CanCollide = on and original
		end
	end

	local function home()
		for _, pipe in pipes do
			pipe.Part.Anchored = true
			pipe.Part.CanTouch = false
			pipe.Part.AssemblyLinearVelocity = Vector3.zero
			pipe.Part.AssemblyAngularVelocity = Vector3.zero
			pipe.Model:PivotTo(pipe.Home)
			pipe.Part.CFrame = pipe.Home * pipe.Offset
			pipe.Landed = false
		end
		Motion.Park(stops)
		collideStops(true)
		loose = false
		table.clear(hitAt)
		control.Enable(true)
	end

	local function hit(pipe: Pipe, part: BasePart)
		if not loose then
			return
		end
		local velocity = pipe.Part.AssemblyLinearVelocity
		local speed = velocity.Magnitude
		if part.Anchored then
			if not pipe.Landed and velocity.Y < -8 then
				pipe.Landed = true
				Sfx.Play(context, pipe.Part, "Hit", "Clang")
				Crowd.Fx(context, Wire.Dust, pipe.Part.Position, Vector3.yAxis, 5)
				Crowd.Shake(context, pipe.Part.Position, math.min(speed / 150, 0.3))
			end
			if speed > 10 then
				Props.Damage(context, part, Body.Blunt, speed, pipe.Part.Position, operator)
			end
			return
		end
		if speed < 6 then
			return
		end
		local body = Crowd.Npc(part)
		local victim = if body then nil else Crowd.Victim(part)
		local key: Instance = body or (victim and victim.Character) or part
		local now = os.clock()
		if (hitAt[key] or 0) > now or not (body or victim) then
			return
		end
		hitAt[key] = now + 0.8
		local planar = Vector3.new(velocity.X, 0, velocity.Z)
		local out = if planar.Magnitude > 0.5 then planar.Unit else front
		local struck = Crowd.Strike(
			context,
			part,
			out * speed * 0.8 + Vector3.yAxis * 6,
			Body.Blunt,
			8 + speed * 0.8,
			"Crate",
			operator
		)
		if struck then
			Crowd.Caption(struck, "Bowled over by a pipe")
			Crowd.Say(context, struck, "Hurt")
		end
		Sfx.Play(context, pipe.Part, "Hit", "Metal")
	end

	for _, pipe in pipes do
		pipe.Part.Touched:Connect(function(part: BasePart)
			hit(pipe, part)
		end)
	end

	local function release(player: Player)
		if loose then
			return
		end
		loose = true
		operator = player
		control.Enable(false)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "PipeRack")
		end
		token += 1
		local run = token
		Crowd.Caption(model, "Pipes loose!")
		Sfx.Play(context, root, "World", "Ratchet")
		Crowd.Seen(context, root.Position, "Toy", 60)
		task.delay(0.6, function()
			if run ~= token then
				return
			end
			Sfx.Play(context, stops.Primary, "World", "Creak")
			collideStops(false)
			Motion.Swing(stops, -stopRange, 4)
			for index, pipe in pipes do
				task.delay((index - 1) * 0.15, function()
					if run ~= token then
						return
					end
					local part = pipe.Part
					part.CanTouch = true
					part.Anchored = false
					pcall(part.SetNetworkOwner, part, nil)
					local push = front * 6
					part.AssemblyLinearVelocity = push
					part.AssemblyAngularVelocity = Vector3.new(push.Z, 0, -push.X) / 1.45
				end)
			end
			Sfx.Play(context, root, "Hit", "Clang")
			task.delay(returnAfter, function()
				if run == token then
					Crowd.Fx(context, Wire.Dust, root.Position, Vector3.yAxis, 6)
					home()
				end
			end)
		end)
	end

	local function send(player: Player)
		if fetching or loose then
			return
		end
		fetching = true
		operator = player
		local spot = root.CFrame * CFrame.new(0, 0, -10)
		Crowd.Fetch(context, {
			At = spot,
			Near = 5,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				Crowd.Caption(dummy, "Just standing here")
				Crowd.Say(context, dummy, "Calm")
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	control = Controls.Add(
		context,
		"Lever",
		root.CFrame * CFrame.new(8, 0, 5.5) * CFrame.Angles(0, math.pi, 0),
		"Release pipes",
		"Pipe rack",
		0.5,
		release
	)
	Shape.Prompt(root, "Send a dummy", "Pipe rack", 0.3, 16, send)

	local function reset()
		token += 1
		fetching = false
		home()
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return PipeRack
