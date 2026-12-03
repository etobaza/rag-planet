--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Seesaw = {}

local threshold = 16
local halfLength = 20
local tilt = 14
local settle = 0.7
local slamSpeed = 7
local rebound = 2
local reboundTime = 0.1
local weighTime = 0.6
local tipTime = 1.4
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	Shape.Wedge(model, "Base", Vector3.new(4, 3.5, 3), CFrame.new(0, 1.75, -1.5), colors.Dark, metal)
	Shape.Wedge(
		model,
		"Base",
		Vector3.new(4, 3.5, 3),
		CFrame.new(0, 1.75, 1.5) * CFrame.Angles(0, math.pi, 0),
		colors.Dark,
		metal
	)
	local beam = Shape.Part(
		model,
		"Beam",
		Vector3.new(3, 0.8, 40),
		CFrame.new(0, 3.9, 0),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	local grips = Shape.Part(
		model,
		"Grips",
		Vector3.new(4, 1.6, 0.4),
		CFrame.new(0, 5.1, -15),
		colors.Red,
		metal,
		false
	)
	local otherGrips =
		Shape.Part(model, "Grips", Vector3.new(4, 1.6, 0.4), CFrame.new(0, 5.1, 15), colors.Red, metal, false)
	local pivot = Shape.Root(model).CFrame * CFrame.new(0, 3.9, 0)
	Shape.Moving(beam, "Hinge", Vector3.xAxis, tilt, pivot)
	Shape.Moving(grips, "Hinge", Vector3.xAxis, tilt, pivot)
	Shape.Moving(otherGrips, "Hinge", Vector3.xAxis, tilt, pivot)
	Shape.Marker(model, "Hinge", CFrame.new(0, 3.9, 0))
	Shape.Marker(model, "EndA", CFrame.new(0, 4.3, -halfLength + 2))
	Shape.Marker(model, "EndB", CFrame.new(0, 4.3, halfLength - 2))
end

function Seesaw.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "Seesaw", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local names = {}
	for _, child in model:GetChildren() do
		if
			child:IsA("BasePart")
			and (child.Name == "Beam" or child.Name == "Grips")
			and not table.find(names, child.Name)
		then
			table.insert(names, child.Name)
		end
	end
	local group = Motion.Group(model, names)
	for _, child in model:GetChildren() do
		if child.Name == "Grips" and child:IsA("BasePart") and not table.find(group.Parts, child) then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = group.Primary
			weld.Part1 = child
			weld.Parent = child
			table.insert(group.Parts, child)
			table.insert(group.Rest, child.CFrame)
		end
	end
	local beam = group.Primary
	local root = Shape.Root(model)
	local range = math.abs(beam:GetAttribute("Range") :: number? or tilt)
	local seesaw = GlideRig.Group(group, true)
	local angle = range
	local pivot = group.Pivot.Position
	local ends = { A = Shape.At(model, "EndA"), B = Shape.At(model, "EndB") }
	local down = "A"
	local busy = false
	local token = 0
	local used: { [number]: boolean } = {}

	local onBeam = {
		A = beam.CFrame:PointToObjectSpace(ends.A.Position),
		B = beam.CFrame:PointToObjectSpace(ends.B.Position),
	}

	local function endPoint(side: string): Vector3
		return beam.CFrame:PointToWorldSpace(onBeam[side])
	end

	local function flip(landed: string, impact: number, by: Player?)
		if busy or landed == down then
			return
		end
		busy = true
		token += 1
		local run = token
		local from, target = angle, -angle
		local back = target + math.sign(from - target) * rebound
		local slam = math.rad(math.abs(target - from)) / slamSpeed
		angle = target
		GlideRig.Play(seesaw, {
			Glide.Ease("Linear", slam, from, target),
			Glide.Ease("QuadOut", reboundTime, target, back),
			Glide.Ease("QuadIn", reboundTime, back, target),
		})
		task.delay(slam, function()
			if run == token then
				GlideRig.Apply(seesaw, target)
			end
		end)
		local launched = if landed == "A" then "B" else "A"
		down = landed
		local speed = math.min(impact * 1.05 + 10, 90)
		local launchAt = CFrame.new(endPoint(launched) + Vector3.new(0, 3, 0))
		local models, people = Crowd.Query(context, launchAt, Vector3.new(8, 10, 12), true)
		local away = (endPoint(launched) - pivot) * Vector3.new(1, 0, 1)
		local fling = Vector3.yAxis * speed
			+ (if away.Magnitude > 0 then away.Unit * speed * 0.25 else Vector3.zero)
		for index, body in models do
			if index <= 6 then
				Crowd.Launch(context, body, fling, by, "Seesaw")
				Crowd.Caption(body, "Catapulted!")
				Crowd.Say(context, body, "Flying")
			end
		end
		for _, player in people do
			Crowd.Knock(context, player, fling, "Seesaw")
		end
		Crowd.Shake(context, pivot, math.clamp(impact / 120, 0.1, 0.5))
		Crowd.Fx(context, Wire.Dust, endPoint(landed), Vector3.yAxis, 3)
		Sfx.Play(context, root, "World", "Thump", nil, math.clamp(1.2 - impact / 200, 0.8, 1.2))
		Sfx.Play(context, root, "World", "Creak")
		if by and not used[by.UserId] then
			used[by.UserId] = true
			context.Stunt(by, "Seesaw")
		end
		task.delay(settle, function()
			if run == token then
				busy = false
			end
		end)
	end

	local function weigh(side: string): number
		local models, people = Crowd.Query(
			context,
			CFrame.new(endPoint(side) + Vector3.new(0, 3, 0)),
			Vector3.new(8, 7, 12),
			true
		)
		return #models + #people
	end

	local weighing = false
	local function tip(side: string)
		if busy or weighing or side == down then
			return
		end
		weighing = true
		task.delay(weighTime, function()
			weighing = false
			if busy or side == down or weigh(side) <= weigh(down) then
				return
			end
			busy = true
			token += 1
			local run = token
			local from, target = angle, -angle
			angle = target
			local rising = down
			down = side
			GlideRig.Play(seesaw, {
				Glide.Ease("SineInOut", tipTime, from, target),
				Glide.Ring(0.6, target + math.sign(from - target) * rebound, target, 16, 6),
			})
			Sfx.Play(context, root, "World", "Creak", nil, 0.85)
			task.delay(tipTime * 0.4, function()
				if run ~= token then
					return
				end
				local models = Crowd.Query(
					context,
					CFrame.new(endPoint(rising) + Vector3.new(0, 3, 0)),
					Vector3.new(8, 7, 12)
				)
				for index, body in models do
					if index <= 6 then
						Crowd.Launch(context, body, Vector3.yAxis * 16, nil)
					end
				end
			end)
			task.delay(tipTime, function()
				if run ~= token then
					return
				end
				GlideRig.Apply(seesaw, target)
				Sfx.Play(context, root, "World", "Thump", 0.5, 1.15)
				Crowd.Fx(context, Wire.Dust, endPoint(side), Vector3.yAxis, 2)
			end)
			task.delay(tipTime + settle, function()
				if run == token then
					busy = false
				end
			end)
		end)
	end

	local function touched(part: BasePart, side: string)
		if busy then
			return
		end
		local npc = Crowd.Npc(part)
		local player = if npc then nil else Crowd.Victim(part)
		if not npc and not player then
			return
		end
		local falling = -part.AssemblyLinearVelocity.Y
		if falling >= threshold then
			flip(side, falling, player)
		else
			tip(side)
		end
	end

	for _, side in { "A", "B" } do
		local at = root.CFrame:ToObjectSpace(ends[side])
		local sensor = Shape.Sensor(model, "Pad" .. side, Vector3.new(5.5, 9, 7.4), at * CFrame.new(0, 3, 0))
		sensor.Touched:Connect(function(part: BasePart)
			touched(part, side)
		end)
	end

	local function rest()
		token += 1
		busy = false
		angle = range
		GlideRig.Snap(seesaw, range)
		down = if endPoint("A").Y < endPoint("B").Y then "A" else "B"
	end
	rest()

	return { Name = zone.Name, Model = model, Reset = rest, Stop = rest }
end

return Seesaw
