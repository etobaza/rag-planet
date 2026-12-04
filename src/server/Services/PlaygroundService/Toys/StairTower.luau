--!strict

local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local StairTower = {}

local push = 13.5
local lift = 6
local flat = Vector3.new(1, 0, 1)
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
	local point = 0
	local function waypoint(x: number, height: number, z: number)
		point += 1
		Shape.Marker(model, "Path" .. point, CFrame.new(x, height, z))
	end
	Shape.Marker(model, "Base", CFrame.new(-lane, 0, -13.85))
	waypoint(-lane, 0, -11.38)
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
		waypoint(x, high.Y, sign * 12.6)
		if index < 6 then
			waypoint(-x, high.Y, sign * 12.6)
		end
	end
	waypoint(0, 48, -13.64)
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
	local route = Shape.Numbered(model, "Path")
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
	local walking: Types.Job? = nil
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
		Jobs.Stop(walking)
		walking = nil
		local dummy = climbing
		climbing = nil
		if dummy and context.Busy[dummy] == "Tower" then
			local humanoid = dummy:FindFirstChildOfClass("Humanoid")
			if humanoid and dummy.PrimaryPart then
				humanoid:MoveTo(dummy.PrimaryPart.Position)
			end
			Crowd.Free(context, dummy)
		end
	end

	local function climb(dummy: Model, edge: CFrame, player: Player)
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		local body = dummy.PrimaryPart
		if not humanoid or not body or not Crowd.Calm(context, dummy) then
			return
		end
		climbing = dummy
		Crowd.Hold(context, dummy, "Tower")
		local waypoints = table.clone(route)
		table.insert(waypoints, edge * CFrame.new(0, 0, 1.12))
		local index = 1
		local untilAt = os.clock() + 6
		local waitAt: number? = nil
		humanoid.WalkSpeed = 12
		walking = Jobs.Every(context, "TowerClimb", 0.16, function()
			if
				not dummy.Parent
				or not Crowd.Alive(context, dummy)
				or context.Busy[dummy] ~= "Tower"
				or dummy:GetAttribute("Mode") ~= "Idle" and dummy:GetAttribute("Mode") ~= "Wander"
				or os.clock() > untilAt
			then
				release()
				return false
			end
			if waitAt then
				if os.clock() >= waitAt then
					release()
					shove(dummy, edge, player)
					return false
				end
				return true
			end
			local point = waypoints[index].Position
			local offset = body.Position - point
			local feet = offset.Y - humanoid.HipHeight - body.Size.Y / 2
			if (offset * flat).Magnitude <= 1.35 and math.abs(feet) < 1.30 then
				index += 1
				untilAt = os.clock() + 6
				if index > #waypoints then
					humanoid:MoveTo(body.Position)
					Crowd.Caption(dummy, "Long way down...")
					Crowd.Say(context, dummy, "Scared")
					waitAt = os.clock() + 0.8
					return true
				end
				point = waypoints[index].Position
			end
			humanoid:MoveTo(point)
			return true
		end)
	end

	local function stunt(player: Player)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "StairTower")
		end
	end

	local function fetch(edge: CFrame, player: Player)
		if fetching or climbing or #route == 0 then
			return
		end
		fetching = true
		local current = token
		Crowd.Fetch(context, {
			At = base,
			Walk = base.Position,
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
				climb(dummy, edge, player)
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
