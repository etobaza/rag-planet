--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Trampoline = {}

local dip = -1.5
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
	local mat = Motion.Group(model, { "Mat" })
	local matPart = mat.Primary
	local range = matPart:GetAttribute("Range") :: number? or dip
	local bed = Shape.At(model, "Bed")
	local root = Shape.Root(model)
	local recent: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local used: { [number]: boolean } = {}
	local token = 0

	local function squash(fall: number)
		token += 1
		local run = token
		Motion.Shift(mat, range * math.clamp(fall / 60, 0.3, 1))
		Sfx.Play(
			context,
			matPart,
			"World",
			"Boing",
			math.clamp(0.5 + fall / 200, 0.5, 1),
			math.clamp(1.3 - fall / 250, 0.6, 1.3)
		)
		task.delay(0.15, function()
			if run == token then
				Motion.Park(mat)
			end
		end)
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
		local serverOwned = torso:GetNetworkOwner() == nil
		local velocity = planar + Vector3.yAxis * bounce
		Crowd.Launch(
			context,
			body,
			if serverOwned then velocity else Vector3.yAxis * bounce,
			nil,
			if bounce > 50 then "Trampoline" else nil,
			serverOwned
		)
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
		Vector3.new(15, 6, 15),
		root.CFrame:ToObjectSpace(bed) * CFrame.new(0, 3, 0)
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
		token += 1
		Motion.Park(mat)
		table.clear(recent)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Trampoline
