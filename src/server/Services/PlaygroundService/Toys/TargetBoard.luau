--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local TargetBoard = {}

local radii = { 1.5, 3, 4.5, 6, 7.5 }
local scores = { 100, 50, 25, 10, 5 }
local minimumSpeed = 12
local wobble = 8
local colors = Shape.Colors

local function standIn(model: Model)
	local root = Shape.Root(model).CFrame
	local pivot = root * CFrame.new(0, 4, 0)
	for _, x in { -6, 6 } do
		Shape.Part(
			model,
			"Stand",
			Vector3.new(1, 4, 1),
			CFrame.new(x, 2, 0.6),
			colors.Dark,
			Enum.Material.Metal
		)
		Shape.Part(
			model,
			"Stand",
			Vector3.new(1.2, 0.6, 4),
			CFrame.new(x, 0.3, 0.6),
			colors.Dark,
			Enum.Material.Metal
		)
	end
	local back = Shape.Part(
		model,
		"Back",
		Vector3.new(16, 16, 1),
		CFrame.new(0, 12, 0.6),
		colors.Wood,
		Enum.Material.WoodPlanks
	)
	Shape.Moving(back, "Hinge", Vector3.xAxis, wobble, pivot)
	for index = 5, 1, -1 do
		local diameter = radii[index] * 2
		local ring = Shape.Cylinder(
			model,
			"Ring" .. index,
			0.1,
			diameter,
			CFrame.new(0, 12, -0.05 * (6 - index)) * CFrame.Angles(0, math.pi / 2, 0),
			if index % 2 == 1 then colors.Red else colors.White,
			Enum.Material.SmoothPlastic,
			false
		)
		Shape.Moving(ring, "Hinge", Vector3.xAxis, wobble, pivot)
	end
	Shape.Marker(model, "Center", CFrame.new(0, 12, -0.4))
	Shape.Marker(model, "Hinge", CFrame.new(0, 4, 0))
end

function TargetBoard.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "TargetBoard", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local names: { string } = {}
	local back = Shape.Find(model, "Back")
	if back and back:GetAttribute("Motion") then
		table.insert(names, "Back")
	end
	if Shape.Find(model, "Ribbing") then
		table.insert(names, "Ribbing")
	end
	for index = 1, 5 do
		local ring = Shape.Find(model, "Ring" .. index)
		if ring and ring:GetAttribute("Motion") then
			table.insert(names, ring.Name)
		end
	end
	local center = Shape.At(model, "Center")
	local onBoard = if back then back.CFrame:ToObjectSpace(center) else CFrame.identity
	local scale = if back then back.Size.X / 16 else 1
	local sensor = Shape.Sensor(
		model,
		"HitSensor",
		Vector3.new(16 * scale, 16 * scale, 2.4),
		root.CFrame:ToObjectSpace(center)
	)
	local group: Motion.Group? = nil
	if #names > 0 then
		table.insert(names, sensor.Name)
		group = Motion.Group(model, names)
	end
	local token = 0
	local total = 0
	local last = 0
	local recent: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local used: { [number]: boolean } = {}

	local function sway(power: number)
		if not group then
			return
		end
		token += 1
		local current = token
		local swing = group :: Motion.Group
		local steps = { wobble * power, -wobble * 0.7 * power, wobble * 0.35 * power, 0 }
		for index, angle in steps do
			task.delay((index - 1) * 0.18, function()
				if current == token then
					Motion.Swing(swing, angle, 6)
				end
			end)
		end
		task.delay(#steps * 0.18 + 0.2, function()
			if current == token then
				Motion.Park(swing)
			end
		end)
	end

	local function nearest(at: Vector3): Player?
		local best, gap = nil, 90
		for _, player in Players:GetPlayers() do
			local rootPart = Crowd.Root(player)
			if rootPart then
				local distance = (rootPart.Position - at).Magnitude
				if distance < gap then
					best, gap = player, distance
				end
			end
		end
		return best
	end

	local function hit(part: BasePart)
		local now = os.clock()
		local assembly = part.AssemblyRootPart or part
		if part:IsDescendantOf(model) then
			return
		end
		local face = if back then back.CFrame * onBoard else center
		local relative = part.AssemblyLinearVelocity
			- (if back then back.AssemblyLinearVelocity else Vector3.zero)
		local speed = -relative:Dot(face.LookVector)
		if speed < minimumSpeed or now - last < 0.12 or (recent[assembly] or 0) > now then
			return
		end
		last = now
		recent[assembly] = now + 0.6
		local offset = face:PointToObjectSpace(part.Position)
		local radius = math.sqrt(offset.X * offset.X + offset.Y * offset.Y) / scale
		local score = 0
		for index, limit in radii do
			if radius <= limit then
				score = scores[index]
				break
			end
		end
		sway(math.clamp(speed / 40, 0.4, 1))
		Crowd.Shake(context, face.Position, 0.15)
		Crowd.Fx(context, Wire.Dust, part.Position, face.LookVector, 3)
		Sfx.Play(context, root, "Hit", "Thunk", nil, math.clamp(1.2 - speed / 200, 0.7, 1.2))
		if score == 0 then
			Crowd.Caption(model, "Missed the rings!")
			return
		end
		total += score
		model:SetAttribute("Score", total)
		Crowd.Caption(model, if score == 100 then "BULLSEYE! +100" else `+{score}`)
		local dummy = Crowd.Npc(part)
		if dummy then
			Crowd.Caption(dummy, if score == 100 then "Bullseye!" else `Scored {score}`)
			Crowd.Say(context, dummy, "Hurt")
		end
		if score == 100 then
			Crowd.Fx(context, Wire.Confetti, face.Position, face.LookVector, 10)
			Crowd.Seen(context, face.Position, "Cheer", 60)
			local player = nearest(face.Position)
			if player and not used[player.UserId] then
				used[player.UserId] = true
				context.Stunt(player, "Bullseye")
			end
		end
	end

	sensor.Touched:Connect(hit)

	local function reset()
		token += 1
		last = 0
		table.clear(recent)
		total = 0
		model:SetAttribute("Score", nil)
		if group then
			Motion.Park(group)
		end
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return TargetBoard
