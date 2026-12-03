--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Graveyard = {}

local yardOffset = -(NpcConfig.GraveRows - 1) * NpcConfig.GraveSpacing / 2
local tileLength = 12
local sink = 5
local restSeconds = 300
local leverText = "Raise the dead"
local colors = Shape.Colors

type Grave = { Name: string, Headless: boolean, Stone: Model?, Mound: Model?, Plot: CFrame, Shared: Model? }
type Rising = { Final: CFrame, Root: BasePart?, Rig: GlideRig.Rig?, Watch: RBXScriptConnection? }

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
		local cellWidth = length / count
		for index = 0, count - 1 do
			local at = from + direction * (index + 0.5) * cellWidth
			local panel = Shape.Spawn(
				context,
				"GraveFence",
				frame * CFrame.new(at) * turn,
				parent,
				fenceStandIn(cellWidth)
			)
			if panel:GetAttribute("Kit") then
				local anchor = Shape.Root(panel)
				local left, right = Shape.At(panel, "Start"), Shape.At(panel, "End")
				local width = math.max((right.Position - left.Position).Magnitude, 0.1)
				local ratio = cellWidth / width
				local parts = panel:GetChildren()
				for _, part in parts do
					if part:IsA("BasePart") then
						part.Anchored = true
					end
				end
				for _, part in parts do
					if part:IsA("BasePart") and part ~= anchor then
						local localFrame = anchor.CFrame:ToObjectSpace(part.CFrame)
						local x = 1 + (ratio - 1) * math.abs(localFrame.RightVector.X)
						local y = 1 + (ratio - 1) * math.abs(localFrame.UpVector.X)
						local z = 1 + (ratio - 1) * math.abs(localFrame.LookVector.X)
						part.Size *= Vector3.new(x, y, z)
						part.CFrame = anchor.CFrame
							* CFrame.new(localFrame.Position * Vector3.new(ratio, 1, 1))
							* localFrame.Rotation
					end
				end
			end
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
	local rising: { [Model]: Rising } = {}
	local digging: { [number]: Model } = {}
	local token = 0
	local raising = false
	local restUntil = 0
	local restJob: Types.Job? = nil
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
		local current = token
		local others = shared()
		for _, pending in digging do
			if pending == dummy then
				return false
			end
		end
		local index: number? = nil
		for slot = 1, #plots do
			if not graves[slot] and not digging[slot] and not taken(plots[slot], others) then
				index = slot
				break
			end
		end
		if not index then
			return false
		end
		digging[index] = dummy
		local plot = plots[index]
		local name = nameOf(dummy)
		local stone = Shape.Spawn(
			context,
			"Headstone" .. context.Random:NextInteger(1, 3),
			plot * CFrame.new(0, 0, -4.6) * CFrame.Angles(0, math.pi, 0),
			model,
			stoneStandIn
		)
		local mound = Shape.Spawn(context, "GraveMound", plot, model, moundStandIn)
		if current == token then
			digging[index] = nil
		end
		if current ~= token or not dummy.Parent then
			stone:Destroy()
			mound:Destroy()
			return false
		end
		stone:SetAttribute("Name", name)
		stone:SetAttribute("Epitaph", name)
		CollectionService:AddTag(stone, "SandboxHeadstone")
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
		context.Services.NpcService:Remove(dummy)
		return true
	end
	context.Bury = bury

	local function finishRise(dummy: Model, pose: Rising)
		rising[dummy] = nil
		if pose.Watch then
			pose.Watch:Disconnect()
		end
		local rig = pose.Rig
		if rig then
			if dummy.Parent and rig.Target.Parent then
				GlideRig.Apply(rig, GlideRig.Value(rig))
			end
			GlideRig.Release(rig)
		end
		if not dummy.Parent then
			return
		end
		local owner = context.Busy[dummy]
		if owner == nil or owner == "Rise" then
			dummy:PivotTo(pose.Final)
		end
		if pose.Root and pose.Root.Parent then
			pose.Root.Anchored = false
		end
		if owner == "Rise" then
			Crowd.Free(context, dummy)
		end
	end

	local function rise(index: number, player: Player, current: number)
		local grave = graves[index]
		if current ~= token or not grave then
			return
		end
		local plot = grave.Plot
		local mound = grave.Mound or grave.Shared
		local floorParts: { [BasePart]: boolean } = {}
		if mound then
			for _, part in mound:GetChildren() do
				if part:IsA("BasePart") and part.CanCollide then
					floorParts[part] = part.CanQuery
					part.CanCollide, part.CanQuery = false, false
				end
			end
		end
		local made: Model? = context.Services.NpcService:Spawn(plot.Position, nil)
		if not made then
			for part, query in floorParts do
				if part.Parent then
					part.CanQuery, part.CanCollide = query, true
				end
			end
			Crowd.Caption(grave.Stone or model, "Too crowded to rise!")
			return
		end
		if current ~= token then
			context.Services.NpcService:Remove(made)
			return
		end
		local name = grave.Name
		clear(index)
		local dummy = made
		local rootPart = dummy.PrimaryPart
		local final = dummy:GetPivot()
		local span = context.Random:NextNumber(0.9, 1.3)
		local pose: Rising = { Final = final, Root = rootPart, Rig = nil, Watch = nil }
		rising[dummy] = pose
		Crowd.Hold(context, dummy, "Rise")
		dummy:PivotTo(final - Vector3.new(0, sink, 0))
		if rootPart then
			rootPart.Anchored = true
			local rig = GlideRig.new(
				rootPart,
				final,
				final:VectorToObjectSpace(Vector3.yAxis),
				false,
				final:ToObjectSpace(rootPart.CFrame) + final:VectorToObjectSpace(Vector3.yAxis) * sink
			)
			pose.Rig = rig
			GlideRig.Play(rig, { Glide.Ease("Smooth", span, -sink, 0) })
		end
		pose.Watch = dummy:GetAttributeChangedSignal("Busy"):Connect(function()
			if rising[dummy] == pose and context.Busy[dummy] ~= "Rise" then
				finishRise(dummy, pose)
			end
		end)
		Crowd.Fx(context, Wire.Dig, plot.Position, Vector3.yAxis, 10)
		Crowd.Fx(context, Wire.Dust, plot.Position, Vector3.yAxis, 6)
		Sfx.Play(context, Shape.Root(model), "World", "Rise")
		task.wait(span)
		if current == token and dummy.Parent and context.Busy[dummy] == "Rise" and rising[dummy] == pose then
			finishRise(dummy, pose)
			context.Services.NpcService:Treat(dummy, "Zombie", nil, player)
			Crowd.Caption(dummy, `{name} has risen!`)
			Crowd.Say(context, dummy, "Rise")
			return
		end
		if rising[dummy] == pose then
			finishRise(dummy, pose)
		end
	end

	local function adopt()
		for index, grave in graves do
			if grave.Shared then
				graves[index] = nil
			end
		end
		local next = #plots
		for _, other in shared() do
			local epitaph = other:GetAttribute("Epitaph")
			next += 1
			graves[next] = {
				Name = if type(epitaph) == "string" then epitaph else "Someone",
				Headless = other:GetAttribute("Headless") == true,
				Stone = nil,
				Mound = nil,
				Plot = other:GetPivot(),
				Shared = other,
			}
		end
	end

	local function clock(seconds: number): string
		local whole = math.ceil(seconds)
		return string.format("%d:%02d", whole // 60, whole % 60)
	end

	local function rest()
		restUntil = os.clock() + restSeconds
		Jobs.Stop(restJob)
		restJob = Jobs.Every(context, "GraveyardRest", 1, function()
			local left = restUntil - os.clock()
			if left <= 0 then
				control.Prompt.ActionText = leverText
				Crowd.Caption(model, "The graves stir again...")
				restJob = nil
				return false
			end
			control.Prompt.ActionText = "Ready in " .. clock(left)
			return true
		end)
	end

	local function raise(player: Player)
		if raising then
			return
		end
		local left = restUntil - os.clock()
		if left > 0 then
			Crowd.Caption(model, "The dead are resting. Ready in " .. clock(left))
			return
		end
		raising = true
		local current = token
		local function ready()
			raising = false
			control.Enable(true)
		end
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Graveyard")
		end
		local models = Crowd.Query(context, place * CFrame.new(0, 4, 0), Vector3.new(zone.W, 10, zone.D))
		for _, dummy in models do
			if current ~= token then
				return
			end
			if dummy:GetAttribute("Alive") == false and context.Busy[dummy] == nil then
				bury(dummy)
			end
		end
		if current ~= token then
			return
		end
		adopt()
		local waiting: { number } = {}
		for index in graves do
			table.insert(waiting, index)
		end
		table.sort(waiting)
		if #waiting == 0 then
			Crowd.Caption(model, "The graves are quiet. Bury someone first.")
			ready()
			return
		end
		local room = Sandbox.NpcLimit - context.Services.NpcService:Count()
		if room <= 0 then
			Crowd.Caption(model, "Too crowded to rise!")
			ready()
			return
		end
		control.Enable(false)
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
		rest()
		task.delay(offset + 1.4, function()
			if current == token then
				ready()
			end
		end)
	end

	control = Controls.Add(
		context,
		"Lever",
		place * CFrame.new(gap + 4, 0, -halfD - 3) * CFrame.Angles(0, math.pi, 0),
		leverText,
		"Graveyard",
		0.6,
		raise
	)

	local function reset()
		token += 1
		raising = false
		restUntil = 0
		Jobs.Stop(restJob)
		restJob = nil
		control.Prompt.ActionText = leverText
		table.clear(digging)
		for dummy, pose in table.clone(rising) do
			finishRise(dummy, pose)
		end
		for index in table.clone(graves) do
			clear(index)
		end
		for _, other in shared() do
			other:Destroy()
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
