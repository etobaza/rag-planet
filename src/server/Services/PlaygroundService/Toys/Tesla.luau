--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Tesla = {}

local runSeconds = 30
local reach = 30
local height = 50
local arcEvery = 0.65
local pulseEvery = 0.5
local power = 11
local secondary = 6.6
local chainReach = 12
local primaries = 3
local limbs = { "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "Head" }
local poolFalloff = 60
local poolFloor = 0.35
local colors = Shape.Colors
local glowOn = Color3.fromRGB(150, 210, 255)

type Pool = { Area: Types.Area, Entry: Vector3 }

local function standIn(model: Model)
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	Shape.Part(model, "Base", Vector3.new(10, 3, 10), CFrame.new(0, 1.5, 0), colors.Dark, Enum.Material.Metal)
	Shape.Cylinder(model, "Coil", 22, 4, CFrame.new(0, 14, 0) * upright, colors.Orange, Enum.Material.Metal)
	Shape.Cylinder(
		model,
		"Torus",
		2.4,
		9,
		CFrame.new(0, 26.2, 0) * upright,
		colors.Steel,
		Enum.Material.Metal
	)
	for _, y in { 8, 14, 20 } do
		Shape.Cylinder(model, "Glow", 0.4, 5.4, CFrame.new(0, y, 0) * upright, colors.Dark, nil, false)
	end
	Shape.Marker(model, "Top", CFrame.new(0, 28, 0))
	Shape.Marker(model, "Control", CFrame.new(9, 0, -9))
end

local function entryPoint(area: Types.Area, from: Vector3): Vector3
	local offset = area.CFrame:PointToObjectSpace(from)
	local half = area.Size / 2
	local clamped =
		Vector3.new(math.clamp(offset.X, -half.X, half.X), half.Y, math.clamp(offset.Z, -half.Z, half.Z))
	return area.CFrame:PointToWorldSpace(clamped)
end

function Tesla.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "TeslaCoil", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local top = Shape.At(model, "Top").Position
	local base = Vector3.new(top.X, context.Floor, top.Z)
	local field = CFrame.new(base + Vector3.new(0, height / 2, 0))
	local glows: { BasePart } = {}
	local rest: { [BasePart]: { Color: Color3, Material: Enum.Material } } = {}
	for _, child in model:GetChildren() do
		if child.Name == "Glow" and child:IsA("BasePart") then
			table.insert(glows, child)
			rest[child] = { Color = child.Color, Material = child.Material }
		end
	end
	local token = 0
	local arcJob: Types.Job? = nil
	local pulseJob: Types.Job? = nil
	local operator: Player? = nil
	local zapped: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function glow(on: boolean)
		for _, part in glows do
			part.Material = if on then Enum.Material.Neon else rest[part].Material
			part.Color = if on then glowOn else rest[part].Color
		end
	end

	local function bolt(to: Vector3, from: Vector3, size: number?)
		local offset = from - to
		local distance = offset.Magnitude
		local direction = if distance > 0.01 then offset / distance else Vector3.yAxis
		Crowd.Fx(context, Wire.Zap, to, direction, size or math.min(distance, 255))
	end

	local function twitch(body: Model)
		local npcs = context.Services.NpcService
		for _, name in limbs do
			local limb = body:FindFirstChild(name)
			if limb and limb:IsA("BasePart") then
				npcs:Push(body, limb, context.Random:NextUnitVector() * 9 * limb:GetMass(), operator)
			end
		end
	end

	local function shock(body: Model, torso: BasePart, amount: number, from: Vector3, now: number)
		local jolt = Vector3.new(context.Random:NextNumber(-4, 4), 6, context.Random:NextNumber(-4, 4))
		Crowd.Hurt(context, body, torso, Body.Shock, amount, jolt, operator)
		bolt(torso.Position, from)
		twitch(body)
		if (zapped[body] or 0) <= now then
			zapped[body] = now + 3
			Crowd.Caption(body, "Zapped!")
			Crowd.Say(context, body, "Hurt")
		end
	end

	local function arc()
		local now = os.clock()
		local models, people = Crowd.Query(context, field, Vector3.new(reach * 2, height, reach * 2), true)
		local targets: { { Body: Model, Torso: BasePart, Distance: number } } = {}
		for _, body in models do
			local torso = Crowd.Torso(body)
			if torso and body:GetAttribute("Hazard") ~= "Water" then
				local distance = ((torso.Position - base) * Vector3.new(1, 0, 1)).Magnitude
				if distance < reach then
					table.insert(targets, { Body = body, Torso = torso, Distance = distance })
				end
			end
		end
		table.sort(targets, function(a, b)
			return a.Distance < b.Distance
		end)
		Sfx.Play(context, root, "Element", "Zap", nil, context.Random:NextNumber(0.9, 1.15))
		if #targets > 0 then
			local struck: { [Model]: boolean } = {}
			for index = 1, math.min(#targets, primaries) do
				local target = targets[index]
				struck[target.Body] = true
				shock(target.Body, target.Torso, power, top, now)
				local current = token
				task.delay(0.23, function()
					if current == token and target.Body.Parent then
						shock(target.Body, target.Torso, power * 0.4, top, os.clock())
					end
				end)
			end
			for index = 1, math.min(#targets, primaries) do
				local from = targets[index].Torso.Position
				for _, other in targets do
					if not struck[other.Body] and (other.Torso.Position - from).Magnitude < chainReach then
						struck[other.Body] = true
						shock(other.Body, other.Torso, secondary, from, now)
						break
					end
				end
			end
			return
		end
		for _, player in people do
			local rootPart = Crowd.Root(player)
			if
				rootPart
				and player.Character
				and player.Character:GetAttribute("PlaygroundWaterSurface") == nil
				and ((rootPart.Position - base) * Vector3.new(1, 0, 1)).Magnitude < reach
			then
				if (zapped[player] or 0) <= now then
					zapped[player] = now + 1
					bolt(rootPart.Position, top)
					Crowd.Knock(
						context,
						player,
						Vector3.new(context.Random:NextNumber(-8, 8), 6, context.Random:NextNumber(-8, 8)),
						"Blast"
					)
					return
				end
			end
		end
		local angle = context.Random:NextNumber(0, math.pi * 2)
		local ground = base
			+ Vector3.new(math.cos(angle), 0.2, math.sin(angle)) * context.Random:NextNumber(6, 15)
		bolt(ground, top)
	end

	local function pools(): { Pool }
		local list: { Pool } = {}
		for _, area in context.Areas do
			if area.Kind == "Water" then
				local entry = entryPoint(area, top)
				if ((entry - base) * Vector3.new(1, 0, 1)).Magnitude <= reach then
					table.insert(list, { Area = area, Entry = entry })
				end
			end
		end
		return list
	end

	local function pulse(list: { Pool }, awarded: { boolean })
		local now = os.clock()
		for _, pool in list do
			local area = pool.Area
			local models, people = Crowd.Query(context, area.CFrame, area.Size + Vector3.new(0, 6, 0), true)
			bolt(pool.Entry, top)
			local touched = 0
			for _, body in models do
				local torso = Crowd.Torso(body)
				if torso and body:GetAttribute("Hazard") == "Water" and touched < 8 then
					touched += 1
					local falloff =
						math.max(poolFloor, 1 - (torso.Position - pool.Entry).Magnitude / poolFalloff)
					local jolt = Vector3.new(0, 4, 0)
					Crowd.Hurt(context, body, torso, Body.Shock, power * falloff, jolt, operator)
					if touched <= 4 then
						Crowd.Fx(context, Wire.Zap, torso.Position, Vector3.yAxis, 6)
					end
					if (zapped[body] or 0) <= now then
						zapped[body] = now + 3
						Crowd.Caption(body, "Electrified!")
					end
				end
			end
			for _, player in people do
				if
					player.Character
					and player.Character:GetAttribute("PlaygroundWaterSurface") ~= nil
					and (zapped[player] or 0) <= now
				then
					zapped[player] = now + 1
					Crowd.Knock(context, player, Vector3.new(0, 7, 0), "Blast")
				end
			end
			if touched > 0 and not awarded[1] and operator then
				awarded[1] = true
				context.Stunt(operator, "ElectricPool")
			end
		end
	end

	local function stop()
		token += 1
		Jobs.Stop(arcJob)
		Jobs.Stop(pulseJob)
		arcJob, pulseJob = nil, nil
		glow(false)
		Sfx.Loop(context, root, "Element", "ShockLoop", false)
		control.Enable(true)
	end

	local function start(player: Player)
		if arcJob then
			return
		end
		operator = player
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Tesla")
		end
		control.Enable(false)
		token += 1
		local run = token
		local started = os.clock()
		glow(true)
		Sfx.Loop(context, root, "Element", "ShockLoop", true)
		Crowd.Caption(model, "Power on!")
		Crowd.Seen(context, top, "Toy", 70)
		Crowd.Fx(context, Wire.Spark, top, Vector3.yAxis, 6)
		arcJob = Jobs.Every(context, "Tesla", arcEvery, function()
			if run ~= token then
				return false
			end
			if os.clock() - started >= runSeconds then
				arcJob = nil
				stop()
				return false
			end
			arc()
			return true
		end)
		local reachable = pools()
		if #reachable > 0 then
			local awarded = { false }
			pulseJob = Jobs.Every(context, "TeslaPool", pulseEvery, function()
				if run ~= token then
					return false
				end
				pulse(reachable, awarded)
				return true
			end)
		end
	end

	control = Controls.Add(context, "Lever", Shape.At(model, "Control"), "Power on", "Tesla coil", 0.3, start)

	return { Name = zone.Name, Model = model, Reset = stop, Stop = stop }
end

return Tesla
