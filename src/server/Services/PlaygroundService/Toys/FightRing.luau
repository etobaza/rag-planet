--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NpcConfig = require(ReplicatedStorage.Config.Npc)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local FightRing = {}

local firstRound = { 20, 40 }
local half = 14
local colors = Shape.Colors
local metal = Enum.Material.Metal

local function standIn(model: Model)
	Shape.Part(
		model,
		"Apron",
		Vector3.new(30, 4, 30),
		CFrame.new(0, 2, 0),
		colors.Dark,
		Enum.Material.Concrete
	)
	local canvas = Shape.Part(
		model,
		"Canvas",
		Vector3.new(28, 0.2, 28),
		CFrame.new(0, 4.1, 0),
		colors.Blue,
		Enum.Material.Fabric
	)
	Surfaces.Apply(canvas, "Rubber")
	for _, x in { -14, 14 } do
		for _, z in { -14, 14 } do
			Shape.Part(model, "Posts", Vector3.new(1, 4.4, 1), CFrame.new(x, 6.2, z), colors.Steel, metal)
			Shape.Part(
				model,
				"Pads",
				Vector3.new(1.4, 2.4, 1.4),
				CFrame.new(x, 6.6, z),
				colors.Red,
				Enum.Material.Fabric,
				false
			)
		end
	end
	for _, y in { 5.6, 7.4 } do
		for _, z in { -14, 14 } do
			Shape.Part(
				model,
				"Ropes",
				Vector3.new(28, 0.25, 0.25),
				CFrame.new(0, y, z),
				colors.White,
				Enum.Material.Fabric
			)
		end
		for _, x in { -14, 14 } do
			for _, side in { -1, 1 } do
				Shape.Part(
					model,
					"Ropes",
					Vector3.new(0.25, 0.25, 10.8),
					CFrame.new(x, y, 8.6 * side),
					colors.White,
					Enum.Material.Fabric
				)
			end
		end
	end
	for index, side in { -1, 1 } do
		for step = 1, 7 do
			local height = 4.2 * step / 7
			Shape.Part(
				model,
				"Steps",
				Vector3.new(1.04, height, 5.7),
				CFrame.new(side * (22.26 - (step - 0.5) * 1.04), height / 2, 0),
				colors.Steel,
				metal
			)
		end
		Shape.Marker(model, "Approach" .. index, CFrame.new(side * 23.7, 0, 0))
		Shape.Marker(model, "Landing" .. index, CFrame.new(side * 15.2, 4.2, 0))
		Shape.Marker(model, "Gate" .. index, CFrame.new(side * 11.3, 4.2, 0))
	end
	Shape.Part(model, "BellPost", Vector3.new(0.6, 8, 0.6), CFrame.new(16.5, 4, -16.5), colors.Dark, metal)
	local bell = Shape.Cylinder(
		model,
		"Bell",
		1.2,
		1.8,
		CFrame.new(16.5, 7.2, -16.5) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Yellow,
		metal,
		false
	)
	Shape.Moving(bell, "Hinge", Vector3.xAxis, 25, Shape.Root(model).CFrame * CFrame.new(16.5, 8, -16.5))
	Shape.Marker(model, "Center", CFrame.new(0, 4.2, 0))
	for index, corner in
		{
			Vector3.new(-11, 4.2, -11),
			Vector3.new(11, 4.2, 11),
			Vector3.new(11, 4.2, -11),
			Vector3.new(-11, 4.2, 11),
		}
	do
		Shape.Marker(model, "Corner" .. index, CFrame.lookAt(corner, Vector3.new(0, 4.2, 0)))
	end
	Shape.Marker(model, "Bell", CFrame.new(16.5, 2.8, -16.5))
	for index, spot in { Vector3.new(-23.2, 0, -7), Vector3.new(23.2, 0, 7) } do
		Shape.Marker(model, "Spawn" .. index, CFrame.lookAt(spot, Vector3.zero))
	end
end

local function nameOf(model: Model): string
	local name = model:GetAttribute("Name")
	if type(name) == "string" and name ~= "" then
		return name
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.DisplayName ~= "" then
		return humanoid.DisplayName
	end
	return model.Name
end

function FightRing.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "FightRing", place, context.Root, standIn)
	if
		model:GetAttribute("Kit")
		and (
			not Shape.Find(model, "Steps")
			or not Shape.Find(model, "StepRails")
			or not Shape.Attachment(model, "Gate1")
			or not Shape.Attachment(model, "Gate2")
		)
	then
		model:Destroy()
		model = Shape.Model("FightRing", place)
		standIn(model)
		model.Parent = context.Root
	end
	model.Name = zone.Name
	local root = Shape.Root(model)
	local bell = Motion.Group(model, { "Bell" })
	local center = Shape.At(model, "Center")
	local corners = Shape.Numbered(model, "Corner")
	local spawns = Shape.Numbered(model, "Spawn")
	local routes: { { Vector3 } } = {}
	for index = 1, 2 do
		local approach = Shape.Attachment(model, "Approach" .. index)
		local landing = Shape.Attachment(model, "Landing" .. index)
		local gate = Shape.Attachment(model, "Gate" .. index)
		if approach and landing and gate and corners[index] then
			table.insert(
				routes,
				{ approach.WorldPosition, landing.WorldPosition, gate.WorldPosition, corners[index].Position }
			)
		end
	end
	local npcs = context.Services.NpcService
	local tune = NpcConfig.Ring
	local token = 0
	local bout: any = nil
	local used: { [number]: boolean } = {}
	local prompt: ProximityPrompt
	local nextRound = os.clock() + context.Random:NextNumber(firstRound[1], firstRound[2])
	Shape.Area(context, zone.Name, "Ring", center, Vector3.new(half * 2, 12, half * 2), false)

	local function ring()
		Sfx.Play(context, root, "World", "Bell")
		Motion.Swing(bell, 25, 10)
		local current = token
		task.delay(0.2, function()
			if current == token then
				Motion.Swing(bell, -20, 10)
			end
		end)
		task.delay(0.45, function()
			if current == token then
				Motion.Park(bell)
			end
		end)
	end

	local function release()
		bout = nil
		prompt.Enabled = true
	end

	local function finish(winner: Model?, loser: Model?)
		token += 1
		ring()
		nextRound = os.clock() + tune.RoundGap
		if winner and winner.Parent then
			Crowd.Caption(model, `{nameOf(winner)} wins!`)
			Crowd.Caption(winner, "Champion!")
			local torso = Crowd.Torso(winner)
			if torso then
				Crowd.Fx(context, Wire.Confetti, torso.Position + Vector3.new(0, 4, 0), Vector3.yAxis, 12)
			end
		else
			Crowd.Caption(model, "It's a draw!")
		end
		if loser and loser.Parent then
			Crowd.Caption(loser, "Down for the count!")
		end
		Crowd.Seen(context, center.Position, "Cheer", tune.CallRadius)
		release()
	end

	local arena = {
		Center = center.Position,
		Half = half,
		Routes = routes,
		WatchSeats = {} :: { CFrame },
		Bell = function()
			ring()
			Crowd.Caption(model, "FIGHT!")
			Crowd.Seen(context, center.Position, "Fight", tune.CallRadius)
		end,
		Finish = finish,
		Cancel = function()
			nextRound = os.clock() + tune.RoundGap
			Crowd.Caption(model, "The fighters couldn't reach their corners.")
			release()
		end,
	}

	local function recruit(): (Model?, Model?)
		local first, second = npcs:RingPair(center.Position)
		local index = 1
		while not (first and second) and index <= math.min(2, #spawns) do
			local made = npcs:Spawn(spawns[index].Position, nil)
			if made and not first then
				first = made
			elseif made then
				second = made
			end
			index += 1
		end
		return first, second
	end

	local function start(player: Player?)
		if bout then
			if player then
				Crowd.Caption(model, "Round in progress!")
			end
			return
		end
		if #routes < 2 then
			return
		end
		if player then
			local body = Crowd.Root(player)
			if
				not body
				or player:GetAttribute("Walking") ~= true
				or (body.Position - Shape.At(model, "Bell").Position).Magnitude > 15
			then
				return
			end
		end
		arena.WatchSeats = context.Spots.RingWatch or {}
		local first, second = recruit()
		local made = if first and second then npcs:RingBout(first, second, arena) else nil
		if not (made and first and second) then
			if player then
				Crowd.Caption(model, "Need two fighters!")
			end
			return
		end
		token += 1
		bout = made
		if player and not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "FightRing")
		end
		prompt.Enabled = false
		ring()
		Crowd.Caption(model, "Fighters, to your corners!")
		Crowd.Say(context, first, "Fight")
		Crowd.Say(context, second, "Fight")
	end

	prompt =
		Shape.Prompt(Shape.Attachment(model, "Bell") or root, "Ring the bell", "Boxing ring", 0.3, 14, start)

	local function audience(): boolean
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local body = character and character.PrimaryPart
			if body and (body.Position - center.Position).Magnitude < tune.Audience then
				return true
			end
		end
		return false
	end

	Jobs.Every(context, "RingBout", 1, function()
		if tune.Auto and not bout and os.clock() >= nextRound and audience() then
			nextRound = os.clock() + tune.RoundGap
			start(nil)
		end
		return true
	end)

	local function reset()
		token += 1
		if bout then
			npcs:RingStop(bout)
		end
		release()
		Motion.Park(bell)
		nextRound = os.clock() + tune.RoundGap
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return FightRing
