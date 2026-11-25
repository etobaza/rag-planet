--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Graveyard = {}

local yardOffset = -18
local tileLength = 12
local sink = 5
local colors = Shape.Colors

type Grave = { Name: string, Headless: boolean, Stone: Model?, Mound: Model?, Plot: CFrame, Shared: Model? }

local function fenceStandIn(length: number): (model: Model) -> ()
	return function(model: Model)
		Shape.Part(
			model,
			"Fence",
			Vector3.new(length, 0.4, 0.4),
			CFrame.new(0, 4.4, 0),
			colors.Dark,
			Enum.Material.Metal
		)
		Shape.Part(
			model,
			"Fence",
			Vector3.new(length, 0.4, 0.4),
			CFrame.new(0, 1.2, 0),
			colors.Dark,
			Enum.Material.Metal
		)
		local bars = math.max(2, math.floor(length / 6))
		for index = 0, bars do
			local x = -length / 2 + index * length / bars
			Shape.Part(
				model,
				"Fence",
				Vector3.new(0.3, 5, 0.3),
				CFrame.new(x, 2.5, 0),
				colors.Dark,
				Enum.Material.Metal
			)
		end
	end
end

local function stoneStandIn(model: Model)
	Shape.Part(
		model,
		"Stone",
		Vector3.new(3.2, 4, 0.9),
		CFrame.new(0, 2, 0),
		colors.Stone,
		Enum.Material.Slate
	)
	Shape.Cylinder(
		model,
		"Stone",
		0.9,
		3.2,
		CFrame.new(0, 4, 0) * CFrame.Angles(0, math.pi / 2, 0),
		colors.Stone,
		Enum.Material.Slate
	)
	Shape.Marker(model, "Name", CFrame.new(0, 2.6, -0.5))
end

local function moundStandIn(model: Model)
	Shape.Part(
		model,
		"Dirt",
		Vector3.new(4, 1.2, 8),
		CFrame.new(0, 0.6, 0),
		colors.Dirt,
		Enum.Material.Ground
	)
	Shape.Marker(model, "Rise", CFrame.new(0, 1.2, 0))
end

local function nameOf(model: Model): string
	local name = model:GetAttribute("Name")
	if type(name) == "string" and name ~= "" then
		return name
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.DisplayName ~= "" and humanoid.DisplayName ~= model.Name then
		return humanoid.DisplayName
	end
	local id = model:GetAttribute("Npc")
	return if type(id) == "number" then `Dummy {id}` else "Dummy"
end

local function headless(model: Model): boolean
	local limbs = model:GetAttribute("Limbs")
	return model:FindFirstChild("Head") == nil or (type(limbs) == "string" and string.sub(limbs, 1, 1) == "x")
end

local function fenceRun(context: Types.Context, parent: Model, from: Vector3, to: Vector3, frame: CFrame)
	local span = to - from
	local length = span.Magnitude
	local count = math.max(1, math.ceil(length / tileLength))
	local direction = span.Unit
	local turn = CFrame.lookAlong(Vector3.zero, direction:Cross(Vector3.yAxis))
	local kit = context.Kit
	if kit and kit.Has("GraveFence") then
		for index = 0, count - 1 do
			local at = from + direction * (index + 0.5) * (length / count)
			Shape.Spawn(
				context,
				"GraveFence",
				frame * CFrame.new(at) * turn,
				parent,
				fenceStandIn(tileLength)
			)
		end
	else
		Shape.Spawn(
			context,
			"GraveFence",
			frame * CFrame.new((from + to) / 2) * turn,
			parent,
			fenceStandIn(length)
		)
	end
end

function Graveyard.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Model(zone.Name, place)
	model.Parent = context.Root
	local halfW, halfD = zone.W / 2, zone.D / 2
	local gap = 5
	fenceRun(context, model, Vector3.new(-halfW, 0, -halfD), Vector3.new(-gap, 0, -halfD), place)
	fenceRun(context, model, Vector3.new(gap, 0, -halfD), Vector3.new(halfW, 0, -halfD), place)
	fenceRun(context, model, Vector3.new(-halfW, 0, halfD), Vector3.new(halfW, 0, halfD), place)
	fenceRun(context, model, Vector3.new(-halfW, 0, -halfD), Vector3.new(-halfW, 0, halfD), place)
	fenceRun(context, model, Vector3.new(halfW, 0, -halfD), Vector3.new(halfW, 0, halfD), place)
	local yard = place * CFrame.new(0, 0, yardOffset)
	local npcs = context.Services.NpcService
	if npcs.SetGraveyard then
		npcs:SetGraveyard(yard)
	end
	local plots: { CFrame } = {}
	local perRow = math.ceil(NpcConfig.GraveMax / NpcConfig.GraveRows)
	for index = 0, NpcConfig.GraveMax - 1 do
		local row, column = index // perRow, index % perRow
		local plot = yard
			* CFrame.new(
				(column - (perRow - 1) / 2) * NpcConfig.GraveSpacing * 0.75,
				0,
				row * NpcConfig.GraveSpacing
			)
		table.insert(plots, plot)
		Shape.Spot(context, "Grave", plot)
	end
	Shape.Area(
		context,
		zone.Name,
		"Graveyard",
		place * CFrame.new(0, 5, 0),
		Vector3.new(zone.W, 10, zone.D),
		false
	)
	local graves: { [number]: Grave } = {}
	local token = 0
	local used: { [number]: boolean } = {}
	local control: Controls.Control

	local function clear(index: number)
		local grave = graves[index]
		graves[index] = nil
		if grave then
			if grave.Stone then
				grave.Stone:Destroy()
			end
			if grave.Mound then
				grave.Mound:Destroy()
			end
			if grave.Shared then
				grave.Shared:Destroy()
			end
		end
	end

	local function shared(): { Model }
		local list: { Model } = {}
		local folder = workspace:FindFirstChild("Sandbox")
		local holder = folder and folder:FindFirstChild("Graves")
		if not holder then
			return list
		end
		local half = Vector3.new(zone.W, 20, zone.D) / 2
		for _, child in holder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("Epitaph") ~= nil then
				local offset = place:PointToObjectSpace(child:GetPivot().Position)
				if math.abs(offset.X) <= half.X and math.abs(offset.Z) <= half.Z then
					table.insert(list, child)
				end
			end
		end
		return list
	end

	local function taken(plot: CFrame, others: { Model }): boolean
		for _, other in others do
			if ((other:GetPivot().Position - plot.Position) * Vector3.new(1, 0, 1)).Magnitude < 3 then
				return true
			end
		end
		return false
	end

	local function bury(dummy: Model): boolean
		if not dummy.Parent then
			return false
		end
		local others = shared()
		local index: number? = nil
		for slot = 1, #plots do
			if not graves[slot] and not taken(plots[slot], others) then
				index = slot
				break
			end
		end
		if not index then
			return false
		end
		local plot = plots[index]
		local name = nameOf(dummy)
		local stone = Shape.Spawn(
			context,
			"Headstone" .. context.Random:NextInteger(1, 3),
			plot * CFrame.new(0, 0, -4.6) * CFrame.Angles(0, math.pi, 0),
			model,
			stoneStandIn
		)
		stone:SetAttribute("Name", name)
		stone:SetAttribute("Epitaph", name)
		CollectionService:AddTag(stone, "SandboxHeadstone")
		local mound = Shape.Spawn(context, "GraveMound", plot, model, moundStandIn)
		graves[index] = {
			Name = name,
			Headless = headless(dummy),
			Stone = stone,
			Mound = mound,
			Plot = plot,
			Shared = nil,
		}
		Crowd.Fx(context, Wire.Dig, plot.Position, Vector3.yAxis, 6)
		Sfx.Play(context, Shape.Root(mound), "World", "Dig")
		Crowd.Caption(stone, `Here lies {name}`)
		Crowd.Seen(context, plot.Position, "Bury", 40)
		context.Services.NpcService:Despawn(dummy, nil, false)
		return true
	end
	context.Bury = bury

	local function rise(index: number, player: Player, current: number)
		local grave = graves[index]
		if current ~= token or not grave then
			return
		end
		local plot = grave.Plot
		local made: Model? = context.Services.NpcService:Spawn(plot.Position, nil)
		if not made then
			Crowd.Caption(grave.Stone or model, "Too crowded to rise!")
			return
		end
		local name = grave.Name
		clear(index)
		local dummy = made :: Model
		local rootPart = dummy.PrimaryPart
		local final = dummy:GetPivot()
		local span = context.Random:NextNumber(0.9, 1.3)
		Crowd.Hold(context, dummy, "Rise")
		if rootPart then
			rootPart.Anchored = true
		end
		dummy:PivotTo(final - Vector3.new(0, sink, 0))
		Crowd.Fx(context, Wire.Dig, plot.Position, Vector3.yAxis, 10)
		Crowd.Fx(context, Wire.Dust, plot.Position, Vector3.yAxis, 6)
		Sfx.Play(context, Shape.Root(model), "World", "Rise")
		for step = 1, 4 do
			task.delay(span * step / 4, function()
				if not dummy.Parent then
					return
				end
				dummy:PivotTo(final - Vector3.new(0, sink * (1 - step / 4), 0))
				if step == 4 then
					if rootPart then
						rootPart.Anchored = false
					end
					Crowd.Free(context, dummy)
					context.Services.NpcService:Treat(dummy, "Zombie", nil, player)
					Crowd.Caption(dummy, `{name} has risen!`)
					Crowd.Say(context, dummy, "Rise")
				end
			end)
		end
	end

	local function adopt()
		local next = #plots
		for _, other in shared() do
			local epitaph = other:GetAttribute("Epitaph")
			next += 1
			graves[next] = {
				Name = if type(epitaph) == "string" then epitaph else "Someone",
				Headless = false,
				Stone = nil,
				Mound = nil,
				Plot = other:GetPivot(),
				Shared = other,
			}
		end
	end

	local function raise(player: Player)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Graveyard")
		end
		local models = Crowd.Query(context, place * CFrame.new(0, 4, 0), Vector3.new(zone.W, 10, zone.D))
		for _, dummy in models do
			if dummy:GetAttribute("Alive") == false and context.Busy[dummy] == nil then
				bury(dummy)
			end
		end
		adopt()
		local waiting: { number } = {}
		for index in graves do
			table.insert(waiting, index)
		end
		table.sort(waiting)
		if #waiting == 0 then
			Crowd.Caption(model, "The graves are quiet. Bury someone first.")
			return
		end
		local room = Sandbox.NpcLimit - context.Services.NpcService:Count()
		if room <= 0 then
			Crowd.Caption(model, "Too crowded to rise!")
			return
		end
		token += 1
		local current = token
		Crowd.Caption(model, "The ground rumbles...")
		Crowd.Shake(context, place.Position, 0.2)
		Crowd.Seen(context, place.Position, "Zombie", 120)
		local offset = 0.4
		for _, index in waiting do
			local grave = graves[index]
			if grave.Headless then
				Crowd.Caption(grave.Stone or model, "Can't rise without a head")
			elseif room > 0 then
				room -= 1
				task.delay(offset, function()
					rise(index, player, current)
				end)
				offset += 0.25
			end
		end
	end

	control = Controls.Add(
		context,
		"Lever",
		place * CFrame.new(gap + 4, 0, -halfD - 3) * CFrame.Angles(0, math.pi, 0),
		"Raise the dead",
		"Graveyard",
		0.6,
		raise
	)

	local function reset()
		token += 1
		for index in table.clone(graves) do
			clear(index)
		end
		control.Enable(true)
	end

	return {
		Name = zone.Name,
		Model = model,
		Reset = reset,
		Stop = function()
			reset()
			if context.Bury == bury then
				context.Bury = nil
			end
		end,
	}
end

return Graveyard
