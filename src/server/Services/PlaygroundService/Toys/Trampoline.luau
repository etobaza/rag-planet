--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Trampoline = {}

local dip = -0.76
local colors = Shape.Colors

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	for _, spec in { { 0, 8.3, 18, 1.4 }, { 0, -8.3, 18, 1.4 }, { 8.3, 0, 1.4, 18 }, { -8.3, 0, 1.4, 18 } } do
		Shape.Part(
			model,
			"Frame",
			Vector3.new(spec[3], 0.8, spec[4]),
			CFrame.new(spec[1], 2.8, spec[2]),
			colors.Steel,
			metal
		)
		Shape.Part(
			model,
			"Pad",
			Vector3.new(spec[3], 0.5, spec[4]),
			CFrame.new(spec[1], 3.45, spec[2]),
			colors.Blue,
			nil,
			false
		)
	end
	for _, corner in
		{ Vector3.new(8, 1.2, 8), Vector3.new(-8, 1.2, 8), Vector3.new(8, 1.2, -8), Vector3.new(-8, 1.2, -8) }
	do
		Shape.Part(model, "Frame", Vector3.new(0.6, 2.4, 0.6), CFrame.new(corner), colors.Steel, metal, false)
	end
	local mat = Shape.Part(
		model,
		"Mat",
		Vector3.new(15.6, 0.3, 15.6),
		CFrame.new(0, 3, 0),
		colors.Rubber,
		Enum.Material.Rubber
	)
	Surfaces.Apply(mat, "Rubber")
	Shape.Moving(mat, "Slide", Vector3.yAxis, dip, mat.CFrame)
	Shape.Marker(model, "Bed", CFrame.new(0, 3.2, 0))
end

function Trampoline.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "Trampoline", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local matGroup = Motion.Group(model, { "Mat" })
	local matPart = matGroup.Primary
	local range = matPart:GetAttribute("Range") :: number? or dip
	local mat = GlideRig.Group(matGroup, false)
	local bed = Shape.At(model, "Bed")
	local root = Shape.Root(model)
	local recent: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local used: { [number]: boolean } = {}

	local function squash(fall: number)
		local depth = range * math.clamp(fall / 60, 0.3, 1)
		GlideRig.Play(mat, {
			Glide.Ease("QuadOut", 0.07, GlideRig.Value(mat), depth),
			Glide.Ring(0.5, depth, 0, 18, 7),
		})
		Sfx.Play(
			context,
			matPart,
			"World",
			"Boing",
			math.clamp(0.5 + fall / 200, 0.5, 1),
			math.clamp(1.3 - fall / 250, 0.6, 1.3)
		)
	end

	local function bounceNpc(body: Model, part: BasePart, fall: number)
		local torso = Crowd.Torso(body)
		if not torso then
			return
		end
		local bounce = math.min(0.7 * fall, 210)
		if bounce < 10 then
			return
		end
		local planar = part.AssemblyLinearVelocity * Vector3.new(0.8, 0, 0.8)
		local heading = context.Random:NextNumber(0, math.pi * 2)
		local scatter = Vector3.new(math.cos(heading), 0, math.sin(heading)) * 7 * bounce / 60
		local source = if bounce > 50 then "Trampoline" else nil
		if torso:GetNetworkOwner() == nil then
			Crowd.Launch(context, body, planar + scatter + Vector3.yAxis * bounce, nil, source, true)
		else
			task.spawn(function()
				local deadline = os.clock() + 0.35
				while os.clock() < deadline and torso.AssemblyLinearVelocity.Y < -6 and body.Parent do
					RunService.Heartbeat:Wait()
				end
				local sinking = math.min(torso.AssemblyLinearVelocity.Y, 0)
				Crowd.Launch(context, body, scatter + Vector3.yAxis * (bounce - sinking), nil, source)
			end)
		end
		if bounce > 80 then
			Crowd.Shake(context, torso.Position, math.clamp(fall / 200, 0.25, 0.7))
			Crowd.Caption(body, "Boing!")
			Crowd.Say(context, body, "Flying")
		end
	end

	local function bouncePlayer(player: Player, fall: number)
		local rootPart = Crowd.Root(player)
		if not rootPart or player:GetAttribute("Walking") ~= true then
			return
		end
		local bounce = math.min(0.9 * fall + 18, 55)
		Crowd.Bounce(player, Vector3.yAxis * bounce, math.clamp(fall / 200, 0.25, 0.7))
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Trampoline")
		end
	end

	local sensor = Shape.Sensor(
		model,
		"Bounce",
		Vector3.new(15.8, 2.4, 15.8),
		root.CFrame:ToObjectSpace(CFrame.new(bed.Position + Vector3.yAxis * 0.9))
	)
	sensor.Touched:Connect(function(part: BasePart)
		local fall = -part.AssemblyLinearVelocity.Y
		if fall < 8 then
			return
		end
		local npc = Crowd.Npc(part)
		local player = if npc then nil else Crowd.Victim(part)
		local key: Instance? = npc or player
		if not key then
			return
		end
		local offset = part.Position - bed.Position
		if offset.X * offset.X + offset.Z * offset.Z > 7.85 ^ 2 then
			return
		end
		local now = os.clock()
		if (recent[key] or 0) > now then
			return
		end
		recent[key] = now + 0.3
		squash(fall)
		if npc then
			bounceNpc(npc, part, fall)
		elseif player then
			bouncePlayer(player, fall)
		end
	end)

	local function reset()
		GlideRig.Snap(mat, 0)
		table.clear(recent)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Trampoline
