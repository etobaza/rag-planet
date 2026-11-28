--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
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
local pipeRadius = 1.405
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	for _, x in { -9.75, 9.75 } do
		Shape.Part(model, "Rack", Vector3.new(1, 8.4, 1), CFrame.new(x, 4.2, 5.63), colors.Blue, metal)
		Shape.Part(model, "Rack", Vector3.new(1, 4.9, 1), CFrame.new(x, 2.45, -5.54), colors.Blue, metal)
	end
	local slope = math.atan(3.41 / 12.13)
	local bed = Shape.Part(
		model,
		"Rack",
		Vector3.new(20.4, 0.44, 12.6),
		CFrame.new(0, 6.575, 0.035) * CFrame.Angles(-slope, 0, 0),
		colors.Steel,
		metal
	)
	Surfaces.Apply(bed, "Metal")
	local stops = Shape.Part(
		model,
		"Stops",
		Vector3.new(20.4, 2.12, 0.42),
		CFrame.new(0, 5.86, -6),
		colors.Yellow,
		metal
	)
	Shape.Moving(stops, "Hinge", Vector3.xAxis, 110, Shape.Root(model).CFrame * CFrame.new(0, 4.833, -6))
	local pipeTurn = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis, -Vector3.xAxis)
	for index = 1, 4 do
		local z = -4.17 + (index - 1) * 3.10
		local y = 4.87 + (z + 6.03) * math.tan(slope) + (pipeRadius + 0.244) / math.cos(slope)
		Shape.Marker(model, "Pipe" .. index, CFrame.new(0, y, z) * pipeTurn)
	end
	Shape.Marker(model, "Release", CFrame.new(12.2, 0, 3.4))
	Shape.Marker(model, "TestLane", CFrame.new(0, 0, -11.8))
end

local function pipeStandIn(model: Model)
	local pipe = Shape.Cylinder(
		model,
		"Pipe",
		22,
		pipeRadius * 2,
		CFrame.new(0, pipeRadius, 0) * CFrame.Angles(0, math.pi / 2, 0),
		colors.Steel,
		Enum.Material.Metal,
		false
	)
	pipe.CastShadow = true
	Shape.Marker(model, "Center", CFrame.new(0, pipeRadius, 0))
end

local function rollingCollider(model: Model): BasePart
	local visual = Shape.Need(model, "Pipe")
	local part = Shape.Cylinder(
		model,
		"RollCollider",
		22,
		pipeRadius * 2,
		CFrame.new(0, pipeRadius, 0) * CFrame.Angles(0, math.pi / 2, 0),
		colors.Steel,
		Enum.Material.Concrete
	)
	part.Transparency, part.CastShadow, part.CanTouch = 1, false, true
	part.CustomPhysicalProperties = PhysicalProperties.new(3.0, 0.72, 0.12, 3, 1)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and (child == visual or child:GetAttribute("Owner") == "Pipe") then
			child.CanCollide, child.CanQuery, child.CanTouch = false, false, false
			child.Massless, child.Anchored = true, false
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = part, visual
	weld.Parent = part
	return part
end

function PipeRack.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "PipeRack", base * CFrame.new(0, 0, 8), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local front = root.CFrame.LookVector
	local stops = Motion.Group(model, { "Stops" })
	local stopRange = stops.Primary:GetAttribute("Range") :: number? or 110
	local stopWeld = Instance.new("Weld")
	stopWeld.Name = "ReleasePivot"
	stopWeld.C0 = root.CFrame:ToObjectSpace(stops.Pivot)
	stopWeld.C1 = stops.Primary.CFrame:ToObjectSpace(stops.Pivot)
	stopWeld.Part0, stopWeld.Part1 = root, stops.Primary
	stopWeld.Parent = stops.Primary
	for _, part in stops.Parts do
		part.Anchored = false
	end
	local stopRig = GlideRig.Joint(stopWeld, Vector3.xAxis, true)
	local openTime = 0.46
	local pipes: { Pipe } = {}
	for index = 1, 4 do
		local home = Shape.At(model, "Pipe" .. index) - Vector3.yAxis * pipeRadius
		local pipeModel = Shape.Spawn(context, "Pipe", home, model, pipeStandIn)
		pipeModel.Name = "Pipe" .. index
		local part = rollingCollider(pipeModel)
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

	local function home()
		for _, pipe in pipes do
			pipe.Part.Anchored = true
			pipe.Part.AssemblyLinearVelocity = Vector3.zero
			pipe.Part.AssemblyAngularVelocity = Vector3.zero
			pipe.Model:PivotTo(pipe.Home)
			pipe.Part.CFrame = pipe.Home * pipe.Offset
			pipe.Landed = false
		end
		GlideRig.Snap(stopRig, 0)
		loose = false
		table.clear(hitAt)
		control.Enable(true)
	end

	local function hit(pipe: Pipe, part: BasePart)
		if not loose or part:IsDescendantOf(model) then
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
		fetching = false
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
			GlideRig.Play(stopRig, { Glide.Ease("QuadOut", openTime, 0, -stopRange) })
			task.delay(openTime, function()
				if run == token then
					GlideRig.Apply(stopRig, -stopRange)
				end
			end)
			for index, pipe in pipes do
				task.delay(openTime + (index - 1) * 0.22 + 1 / 120, function()
					if run ~= token then
						return
					end
					local part = pipe.Part
					part.Anchored = false
					pcall(part.SetNetworkOwner, part, nil)
					local push = front * 3.4
					part.AssemblyLinearVelocity = push
					part.AssemblyAngularVelocity = Vector3.new(0, 1, 0):Cross(push) / pipeRadius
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
		local run = token
		local spot = if Shape.Attachment(model, "TestLane")
			then Shape.At(model, "TestLane")
			else root.CFrame * CFrame.new(0, 0, -10)
		Crowd.Fetch(context, {
			At = spot,
			Near = 5,
			Owner = model,
			Walk = spot.Position,
			IsCurrent = function()
				return fetching and token == run and not loose
			end,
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
		if Shape.Attachment(model, "Release")
			then Shape.At(model, "Release")
			else root.CFrame * CFrame.new(8, 0, 5.5) * CFrame.Angles(0, math.pi, 0),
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
