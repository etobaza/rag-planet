--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local KennelGate = require(script.Parent.KennelGate)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Kennel = {}

local tileLength = 12
local gateWidth = 12
local cooldown = 2
local whistleRange = 16
local colors = Shape.Colors

local function kennelStandIn(model: Model)
	local function panel(size: Vector3, at: Vector3)
		Shape.Part(model, "House", size, CFrame.new(at), colors.Red, Enum.Material.WoodPlanks)
	end
	panel(Vector3.new(8.4, 0.4, 8.4), Vector3.new(0, 0.2, 0))
	panel(Vector3.new(7.3, 5, 0.5), Vector3.new(0, 2.7, 3.75))
	for _, side in { -1, 1 } do
		panel(Vector3.new(0.5, 5, 8), Vector3.new(side * 3.9, 2.7, 0))
		panel(Vector3.new(2.1, 5, 0.5), Vector3.new(side * 2.65, 2.7, -3.75))
	end
	panel(Vector3.new(3.2, 1.2, 0.5), Vector3.new(0, 4.6, -3.75))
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
	Shape.Marker(model, "Nap", CFrame.new(0, 0.4, -1.5))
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
			local segment = length / count
			local tile =
				Shape.Spawn(context, "PenFence", frame * CFrame.new(at) * turn, parent, fenceStandIn(segment))
			if tile:GetAttribute("Kit") then
				local root = Shape.Root(tile)
				local stretch = segment / tileLength
				local parts = tile:GetChildren()
				for _, part in parts do
					if part:IsA("BasePart") then
						part.Anchored = true
					end
				end
				for _, part in parts do
					if part:IsA("BasePart") and part ~= root then
						local offset = root.CFrame:ToObjectSpace(part.CFrame)
						local localX = offset:VectorToObjectSpace(Vector3.xAxis)
						local size = part.Size
						part.Size = size
							+ size
								* Vector3.new(math.abs(localX.X), math.abs(localX.Y), math.abs(localX.Z))
								* (stretch - 1)
						part.CFrame = root.CFrame
							* CFrame.new(offset.X * stretch, offset.Y, offset.Z)
							* offset.Rotation
					end
				end
			end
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
	local gate = gateWidth / 2
	local house = Shape.Spawn(context, "Kennel", place * CFrame.new(0, 0, halfD - 7), model, kennelStandIn)
	if not Shape.Find(house, "Fence") then
		fenceRun(context, model, place, Vector3.new(-halfW, 0, -halfD), Vector3.new(-gate, 0, -halfD))
		fenceRun(context, model, place, Vector3.new(gate, 0, -halfD), Vector3.new(halfW, 0, -halfD))
		fenceRun(context, model, place, Vector3.new(-halfW, 0, halfD), Vector3.new(halfW, 0, halfD))
		fenceRun(context, model, place, Vector3.new(-halfW, 0, -halfD), Vector3.new(-halfW, 0, halfD))
		fenceRun(context, model, place, Vector3.new(halfW, 0, -halfD), Vector3.new(halfW, 0, halfD))
	end
	local door = Shape.At(house, "Door")
	local passage = place * CFrame.new(0, 0, -halfD)
	local movingGate = KennelGate.Build(context, house, passage)
	Shape.Spot(context, "Kennel", door)
	Shape.Spot(context, "KennelGate", passage)
	local nap = Shape.Attachment(house, "Nap")
	if nap then
		Shape.Spot(context, "KennelNap", nap.WorldCFrame)
	end
	Shape.Area(context, "Dog", "Animal", place * CFrame.new(0, 4, 0), Vector3.new(zone.W, 8, zone.D), false)
	local marker = Shape.Attachment(house, "Whistle") or Shape.Root(house)
	local last = -math.huge
	local used: { [number]: boolean } = {}

	local function whistle(player: Player)
		local now = os.clock()
		local root = Crowd.Root(player)
		local at = if marker:IsA("Attachment") then marker.WorldPosition else marker.Position
		if
			now - last < cooldown
			or not root
			or player:GetAttribute("Walking") ~= true
			or (root.Position - at).Magnitude > whistleRange + 1
		then
			return
		end
		last = now
		if movingGate then
			movingGate.Open()
		end
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Kennel")
		end
		Sfx.Play(context, Shape.Root(house), "World", "Whistle")
		Crowd.Fx(context, Wire.Pop, door.Position + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
		Crowd.Caption(house, "*Whistle* Here, boy!")
		Crowd.Seen(context, root.Position, "Whistle", 60)
		context.Emit("Kennel", player, house)
	end

	Shape.Prompt(marker, "Call dog", "Guard dog", 0.15, whistleRange, whistle)

	return {
		Name = zone.Name,
		Model = model,
		Reset = function()
			last = -math.huge
		end,
		Stop = if movingGate then movingGate.Stop else nil,
	}
end

return Kennel
