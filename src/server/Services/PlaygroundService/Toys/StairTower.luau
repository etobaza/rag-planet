--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local StairTower = {}

local push = 10
local lift = 6
local colors = Shape.Colors
local metal = Enum.Material.Metal
local concrete = Enum.Material.Concrete

local function standIn(model: Model)
	for _, x in { -10.4, 10.4 } do
		for _, z in { -10.4, 10.4 } do
			Shape.Part(model, "Frame", Vector3.new(1.2, 48, 1.2), CFrame.new(x, 24, z), colors.Steel, metal)
		end
	end
	Shape.Wedge(model, "Stairs", Vector3.new(5, 16, 12), CFrame.new(-8.5, 8, 0), colors.Concrete, concrete)
	Shape.Wedge(
		model,
		"Stairs",
		Vector3.new(5, 16, 12),
		CFrame.new(0, 24, 8.5) * CFrame.Angles(0, math.pi / 2, 0),
		colors.Concrete,
		concrete
	)
	Shape.Wedge(
		model,
		"Stairs",
		Vector3.new(5, 16, 12),
		CFrame.new(8.5, 40, 0) * CFrame.Angles(0, math.pi, 0),
		colors.Concrete,
		concrete
	)
	Shape.Part(model, "Decks", Vector3.new(5, 1, 5), CFrame.new(-8.5, 15.5, 8.5), colors.Dark, metal)
	Shape.Part(model, "Decks", Vector3.new(5, 1, 5), CFrame.new(8.5, 31.5, 8.5), colors.Dark, metal)
	Shape.Part(model, "Decks", Vector3.new(17, 1, 22), CFrame.new(-2.5, 47.5, 0), colors.Dark, metal)
	Shape.Part(model, "Decks", Vector3.new(5, 1, 5), CFrame.new(8.5, 47.5, -8.5), colors.Dark, metal)
	Shape.Part(model, "Rails", Vector3.new(22, 1.2, 0.3), CFrame.new(0, 48.6, -10.9), colors.Yellow, metal)
	Shape.Part(model, "Rails", Vector3.new(17, 1.2, 0.3), CFrame.new(-2.5, 48.6, 10.9), colors.Yellow, metal)
	Shape.Part(model, "Rails", Vector3.new(0.3, 1.2, 22), CFrame.new(-10.9, 48.6, 0), colors.Yellow, metal)
	Shape.Part(model, "Rails", Vector3.new(0.3, 1.2, 5), CFrame.new(10.9, 48.6, -8.5), colors.Yellow, metal)
	Shape.Marker(model, "Base", CFrame.new(-8.5, 0, -9.5))
	Shape.Marker(model, "Top", CFrame.new(-2.5, 48, 0))
	Shape.Marker(model, "Edge1", CFrame.new(-2.5, 48, -10) * CFrame.Angles(0, 0, 0))
	Shape.Marker(model, "Edge2", CFrame.new(10, 48, -8.5) * CFrame.Angles(0, -math.pi / 2, 0))
	Shape.Marker(model, "Edge3", CFrame.new(-2.5, 48, 10) * CFrame.Angles(0, math.pi, 0))
	Shape.Marker(model, "Edge4", CFrame.new(-10, 48, 0) * CFrame.Angles(0, math.pi / 2, 0))
end

function StairTower.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "StairTower", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local top = Shape.At(model, "Top")
	local base = Shape.At(model, "Base")
	local edges = Shape.Numbered(model, "Edge")
	local south = 1
	for index, edge in edges do
		Shape.Spot(context, "Drop", edge)
		if edge.LookVector:Dot(place.LookVector) < edges[south].LookVector:Dot(place.LookVector) then
			south = index
		end
	end
	Shape.Spot(context, "Climb", base)
	local token = 0
	local fetching = false
	local operator: Player? = nil
	local used: { [number]: boolean } = {}

	local function shove(dummy: Model, edge: CFrame, current: number)
		if current ~= token or not dummy.Parent then
			Crowd.Free(context, dummy)
			return
		end
		Crowd.Free(context, dummy)
		local outward = (edge.LookVector * Vector3.new(1, 0, 1)).Unit
		Crowd.Launch(context, dummy, outward * push + Vector3.yAxis * lift, operator, "Tower", true)
		Sfx.Play(context, root, "World", "Whoosh", 0.6)
		Crowd.Seen(context, edge.Position, "Toy", 80)
		task.delay(0.4, function()
			if dummy.Parent then
				Crowd.Caption(dummy, "Pushed off the tower!")
				Crowd.Say(context, dummy, "Flying")
			end
		end)
	end

	local function walkOut(dummy: Model, edge: CFrame, current: number)
		if current ~= token or not dummy.Parent then
			return
		end
		Crowd.Hold(context, dummy, "Tower")
		local torso = Crowd.Torso(dummy)
		local stand = edge * CFrame.new(0, 3, 1.5)
		if torso then
			dummy:PivotTo(stand * torso.CFrame:ToObjectSpace(dummy:GetPivot()).Rotation)
		end
		Crowd.Caption(dummy, "Long way down...")
		Crowd.Say(context, dummy, "Scared")
		task.delay(1, function()
			shove(dummy, edge, current)
		end)
	end

	local function climb(dummy: Model, edge: CFrame, current: number)
		if current ~= token or not dummy.Parent then
			return
		end
		Crowd.Hold(context, dummy, "Climb")
		Crowd.Fx(context, Wire.Pop, top.Position + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
		dummy:PivotTo(top * CFrame.new(0, 3, 0))
		Crowd.Say(context, dummy, "Wow")
		task.delay(0.8, function()
			walkOut(dummy, edge, current)
		end)
	end

	local function stunt(player: Player)
		operator = player
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "StairTower")
		end
	end

	local function fetch(edge: CFrame)
		if fetching then
			return
		end
		fetching = true
		local current = token
		Crowd.Fetch(context, {
			At = top,
			Walk = base.Position,
			Near = 6,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				climb(dummy, edge, current)
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	local function pushOff(player: Player, edge: CFrame)
		stunt(player)
		local current = token
		local models = Crowd.Query(context, edge * CFrame.new(0, 2, 4), Vector3.new(12, 8, 10))
		for _, dummy in models do
			if context.Busy[dummy] == nil then
				shove(dummy, edge, current)
				return
			end
		end
		local made = context.Services.NpcService:Spawn(top.Position, nil)
		if made then
			Crowd.Caption(made, "Volunteer on deck!")
			task.delay(0.4, function()
				walkOut(made, edge, current)
			end)
		else
			fetch(edge)
		end
	end

	for _, edge in edges do
		local marker = Instance.new("Attachment")
		marker.Name = "PushPrompt"
		marker.Parent = root
		marker.WorldCFrame = edge * CFrame.new(0, 3, 2)
		Shape.Prompt(marker, "Push off", "Stair tower", 0.3, 10, function(player: Player)
			pushOff(player, edge)
		end)
	end
	local baseMarker = Shape.Attachment(model, "Base") or root
	Shape.Prompt(baseMarker, "Send a dummy up", "Stair tower", 0.3, 14, function(player: Player)
		stunt(player)
		if edges[south] then
			fetch(edges[south])
		end
	end)

	local function reset()
		token += 1
		fetching = false
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return StairTower
