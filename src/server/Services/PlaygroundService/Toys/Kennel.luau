--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Kennel = {}

local tileLength = 12
local gate = 6
local cooldown = 2
local colors = Shape.Colors

local function kennelStandIn(model: Model)
	Shape.Part(
		model,
		"House",
		Vector3.new(8, 5, 8),
		CFrame.new(0, 2.5, 0),
		colors.Red,
		Enum.Material.WoodPlanks
	)
	Shape.Part(model, "House", Vector3.new(3, 3.4, 0.2), CFrame.new(0, 1.7, -4.05), colors.Rubber, nil, false)
	Shape.Wedge(
		model,
		"Roof",
		Vector3.new(9, 3, 4.6),
		CFrame.new(0, 6.5, -2.2),
		colors.Dark,
		Enum.Material.Slate
	)
	Shape.Wedge(
		model,
		"Roof",
		Vector3.new(9, 3, 4.6),
		CFrame.new(0, 6.5, 2.2) * CFrame.Angles(0, math.pi, 0),
		colors.Dark,
		Enum.Material.Slate
	)
	Shape.Cylinder(
		model,
		"Bowl",
		0.5,
		1.6,
		CFrame.new(2.5, 0.25, -5.5) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Steel,
		Enum.Material.Metal,
		false
	)
	Shape.Marker(model, "Door", CFrame.new(0, 0, -5))
	Shape.Marker(model, "Whistle", CFrame.new(-3, 3, -5.5))
end

local function fenceStandIn(length: number): (model: Model) -> ()
	return function(model: Model)
		for _, y in { 2, 4.6 } do
			Shape.Part(
				model,
				"Rails",
				Vector3.new(length, 0.4, 0.4),
				CFrame.new(0, y, 0),
				colors.Wood,
				Enum.Material.WoodPlanks
			)
		end
		for _, x in { -length / 2, length / 2 } do
			Shape.Part(
				model,
				"Posts",
				Vector3.new(0.6, 6, 0.6),
				CFrame.new(x, 3, 0),
				colors.Wood,
				Enum.Material.WoodPlanks
			)
		end
	end
end

local function fenceRun(context: Types.Context, parent: Model, frame: CFrame, from: Vector3, to: Vector3)
	local span = to - from
	local length = span.Magnitude
	local direction = span.Unit
	local turn = CFrame.lookAlong(Vector3.zero, direction:Cross(Vector3.yAxis))
	local kit = context.Kit
	if kit and kit.Has("PenFence") then
		local count = math.max(1, math.ceil(length / tileLength))
		for index = 0, count - 1 do
			local at = from + direction * (index + 0.5) * (length / count)
			Shape.Spawn(context, "PenFence", frame * CFrame.new(at) * turn, parent, fenceStandIn(tileLength))
		end
	else
		Shape.Spawn(
			context,
			"PenFence",
			frame * CFrame.new((from + to) / 2) * turn,
			parent,
			fenceStandIn(length)
		)
	end
end

function Kennel.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Model(zone.Name, place)
	model.Parent = context.Root
	local halfW, halfD = zone.W / 2, zone.D / 2
	fenceRun(context, model, place, Vector3.new(-halfW, 0, -halfD), Vector3.new(-gate, 0, -halfD))
	fenceRun(context, model, place, Vector3.new(gate, 0, -halfD), Vector3.new(halfW, 0, -halfD))
	fenceRun(context, model, place, Vector3.new(-halfW, 0, halfD), Vector3.new(halfW, 0, halfD))
	fenceRun(context, model, place, Vector3.new(-halfW, 0, -halfD), Vector3.new(-halfW, 0, halfD))
	fenceRun(context, model, place, Vector3.new(halfW, 0, -halfD), Vector3.new(halfW, 0, halfD))
	local house = Shape.Spawn(context, "Kennel", place * CFrame.new(0, 0, halfD - 7), model, kennelStandIn)
	local door = Shape.At(house, "Door")
	Shape.Spot(context, "Kennel", door)
	Shape.Area(context, "Dog", "Animal", place * CFrame.new(0, 4, 0), Vector3.new(zone.W, 8, zone.D), false)
	local last = 0
	local used: { [number]: boolean } = {}

	local function whistle(player: Player)
		local now = os.clock()
		if now - last < cooldown then
			return
		end
		last = now
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Kennel")
		end
		local root = Crowd.Root(player)
		local at = if root then root.Position else door.Position
		Sfx.Play(context, Shape.Root(house), "World", "Whistle")
		Crowd.Fx(context, Wire.Pop, door.Position + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
		Crowd.Caption(house, "*Whistle* Here, boy!")
		Crowd.Seen(context, at, "Whistle", 60)
		context.Emit("Kennel", player, house)
	end

	local marker = Shape.Attachment(house, "Whistle") or Shape.Root(house)
	Shape.Prompt(marker, "Whistle", "Guard dog", 0, 16, whistle)

	return {
		Name = zone.Name,
		Model = model,
		Reset = function()
			last = 0
		end,
	}
end

return Kennel
