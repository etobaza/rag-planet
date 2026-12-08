--!strict

local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local StairTower = {}

local push = 13.5
local lift = 6
local colors = Shape.Colors
local metal = Enum.Material.Metal

local function standIn(model: Model)
	local lane, width, half = 5.35, 8.05, 10.25
	for _, x in { -12.61, 12.61 } do
		for _, z in { -14.29, 14.29 } do
			Shape.Part(model, "Frame", Vector3.new(1.10, 48, 1.28), CFrame.new(x, 24, z), colors.Dark, metal)
		end
	end
	local function deck(height: number, z: number)
		Shape.Part(
			model,
			"Decks",
			Vector3.new(24.72, 0.44, 5.66),
			CFrame.new(0, height - 0.22, z),
			colors.Steel,
			metal
		)
	end
	Shape.Marker(model, "Base", CFrame.new(-lane, 0, -13.85))
	for index = 1, 6 do
		local sign = if index % 2 == 1 then 1 else -1
		local x = -sign * lane
		local low = Vector3.new(x, (index - 1) * 8, -sign * half)
		local high = Vector3.new(x, index * 8, sign * half)
		local slope = CFrame.lookAt((low + high) / 2, high)
		local span = (high - low).Magnitude
		Shape.Part(
			model,
			"Stairs",
			Vector3.new(width, 0.42, span),
			slope * CFrame.new(0, -0.21, 0),
			colors.Steel,
			metal
		)
		for _, side in { -1, 1 } do
			local rail = slope * CFrame.new(side * (width / 2 + 0.12), 1.5, 0)
			Shape.Part(model, "Rail", Vector3.new(0.15, 0.3, span), rail, colors.Dark, metal)
		end
		deck(high.Y, sign * 13.08)
	end
	Shape.Marker(model, "Top", CFrame.new(0, 48, -13.64))
	Shape.Marker(model, "Edge1", CFrame.new(0, 48, -15.73))
end

function StairTower.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "StairTower", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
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
	local climbing: Model? = nil
	local used: { [number]: boolean } = {}

	local function shove(dummy: Model, edge: CFrame, player: Player)
		local outward = (edge.LookVector * Vector3.new(1, 0, 1)).Unit
		Crowd.Launch(context, dummy, outward * push + Vector3.yAxis * lift, player, "Tower", true)
		Sfx.Play(context, root, "World", "Whoosh", 0.6)
		Crowd.Seen(context, edge.Position, "Toy", 80)
		task.delay(0.4, function()
			if dummy.Parent then
				Crowd.Caption(dummy, "Pushed off the tower!")
				Crowd.Say(context, dummy, "Flying")
			end
		end)
	end

	local function release()
		local dummy = climbing
		climbing = nil
		if dummy and context.Busy[dummy] == "Tower" then
			Crowd.Free(context, dummy)
		end
	end

	local function stage(dummy: Model, edge: CFrame, player: Player)
		local current = token
		climbing = dummy
		Crowd.Hold(context, dummy, "Tower")
		Crowd.Caption(dummy, "Long way down...")
		Crowd.Say(context, dummy, "Scared")
		task.delay(0.8, function()
			if current ~= token or climbing ~= dummy then
				return
			end
			local ready = dummy.Parent ~= nil
				and context.Busy[dummy] == "Tower"
				and dummy:GetAttribute("Mode") ~= "Held"
				and Crowd.Alive(context, dummy)
			release()
			if ready then
				shove(dummy, edge, player)
			end
		end)
	end

	local function stunt(player: Player)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "StairTower")
		end
	end

	local function fetch(edge: CFrame, player: Player)
		if fetching or climbing then
			return
		end
		fetching = true
		local current = token
		Crowd.Fetch(context, {
			At = base,
			Walk = base.Position,
			Spot = edge * CFrame.new(0, 0, 1.12),
			Near = 6,
			Owner = model,
			IsCurrent = function()
				return current == token
			end,
			CanBoard = function(dummy: Model)
				return Crowd.Calm(context, dummy)
			end,
			Board = function(dummy: Model)
				fetching = false
				stage(dummy, edge, player)
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	local function pushOff(player: Player, edge: CFrame)
		stunt(player)
		local models = Crowd.Query(context, edge * CFrame.new(0, 2, 4), Vector3.new(12, 8, 10))
		for _, dummy in models do
			if context.Busy[dummy] == nil and Crowd.Alive(context, dummy) then
				shove(dummy, edge, player)
				return
			end
		end
		fetch(edge, player)
	end

	for _, edge in edges do
		local marker = Instance.new("Attachment")
		marker.Name = "PushPrompt"
		marker.Parent = root
		marker.WorldCFrame = edge * CFrame.new(0, 3, 2)
		Shape.Prompt(marker, "Push off", "Stair tumble", 0.3, 10, function(player: Player)
			pushOff(player, edge)
		end)
	end
	local baseMarker = Shape.Attachment(model, "Base") or root
	Shape.Prompt(baseMarker, "Send a dummy up", "Stair tumble", 0.3, 14, function(player: Player)
		stunt(player)
		if edges[south] then
			fetch(edges[south], player)
		end
	end)

	local function reset()
		token += 1
		fetching = false
		release()
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return StairTower
