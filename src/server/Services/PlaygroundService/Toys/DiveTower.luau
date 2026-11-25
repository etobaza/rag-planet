--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local DiveTower = {}

local lift = 18
local out = 12
local colors = Shape.Colors
local metal = Enum.Material.Metal

local function standIn(model: Model)
	local deckY = 52
	Shape.Part(
		model,
		"Frame",
		Vector3.new(10, deckY, 10),
		CFrame.new(0, deckY / 2, 9),
		colors.White,
		Enum.Material.Concrete
	)
	Shape.Part(model, "Deck", Vector3.new(14, 1, 14), CFrame.new(0, deckY + 0.5, 8), colors.Blue, metal)
	for _, x in { -6.8, 6.8 } do
		Shape.Part(
			model,
			"Rails",
			Vector3.new(0.4, 3, 14),
			CFrame.new(x, deckY + 2.5, 8),
			colors.Steel,
			metal
		)
	end
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Size = Vector3.new(2, deckY, 2)
	ladder.CFrame = Shape.Root(model).CFrame * CFrame.new(0, deckY / 2, 15)
	ladder.Anchored = true
	ladder.CanTouch = false
	ladder.CastShadow = false
	ladder.Color = colors.Steel
	ladder.Parent = model
	local board = Shape.Part(
		model,
		"Board",
		Vector3.new(3, 0.5, 16),
		CFrame.new(0, deckY + 1.25, -6),
		colors.Yellow,
		Enum.Material.SmoothPlastic
	)
	Shape.Moving(board, "Hinge", Vector3.xAxis, 6, Shape.Root(model).CFrame * CFrame.new(0, deckY + 1.25, 2))
	Shape.Marker(model, "Ladder", CFrame.new(0, 0, 16.5) * CFrame.Angles(0, math.pi, 0))
	Shape.Marker(model, "Top", CFrame.new(0, deckY + 1, 8))
	Shape.Marker(model, "Launch", CFrame.new(0, deckY + 1.5, -13.5))
end

local function pool(context: Types.Context): Types.Area?
	for _, area in context.Areas do
		if area.Kind == "Water" and string.sub(area.Name, 1, 8) == "DeepPool" then
			return area
		end
	end
	return nil
end

local function along(from: number, step: number, limit: number): number
	if math.abs(from) > limit and math.abs(step) > 1e-3 then
		local edge = if from > 0 then limit else -limit
		return math.max(0, (edge - from) / step)
	end
	return 0
end

local function speedOut(context: Types.Context, tip: CFrame): number
	local area = pool(context)
	if not area then
		return out
	end
	local surface = area.CFrame.Position.Y + area.Size.Y / 2
	local height = math.max(tip.Position.Y - surface, 1)
	local gravity = workspace.Gravity
	local airtime = (lift + math.sqrt(lift * lift + 2 * gravity * height)) / gravity
	local origin = area.CFrame:PointToObjectSpace(tip.Position)
	local direction = area.CFrame:VectorToObjectSpace(tip.LookVector * Vector3.new(1, 0, 1)).Unit
	local half = area.Size / 2
	local entry = math.max(along(origin.X, direction.X, half.X), along(origin.Z, direction.Z, half.Z))
	return math.clamp((entry + 10) / airtime, out, 40)
end

function DiveTower.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "DiveTower", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local board = Motion.Group(model, { "Board" })
	local wobble = board.Primary:GetAttribute("Range") :: number? or 6
	local top = Shape.At(model, "Top")
	local tip = Shape.At(model, "Launch")
	local ladder = Shape.At(model, "Ladder")
	local token = 0
	local busy = false
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	Shape.Spot(context, "Drop", tip)
	Shape.Spot(context, "Climb", ladder)

	local function settle(current: number)
		Motion.Swing(board, wobble, 4)
		task.delay(0.25, function()
			if current == token then
				Motion.Swing(board, -wobble * 0.5, 3)
			end
		end)
		task.delay(0.6, function()
			if current == token then
				Motion.Swing(board, 0, 2)
			end
		end)
		task.delay(1.1, function()
			if current == token then
				Motion.Park(board)
				busy = false
			end
		end)
	end

	local function dive(dummy: Model, current: number)
		if current ~= token or not dummy.Parent then
			busy = false
			return
		end
		Crowd.Hold(context, dummy, "Dive")
		local torso = Crowd.Torso(dummy)
		local stand = tip * CFrame.new(0, 3, 1.5)
		if torso then
			dummy:PivotTo(stand * torso.CFrame:ToObjectSpace(dummy:GetPivot()).Rotation)
		end
		Crowd.Caption(dummy, "Walking the board...")
		Crowd.Say(context, dummy, "Scared")
		Motion.Swing(board, -wobble, 3)
		Sfx.Play(context, root, "World", "Creak")
		Crowd.Seen(context, tip.Position, "Toy", 80)
		task.delay(1.1, function()
			if current ~= token or not dummy.Parent then
				Crowd.Free(context, dummy)
				busy = false
				return
			end
			Crowd.Free(context, dummy)
			local velocity = tip.LookVector * Vector3.new(1, 0, 1) * speedOut(context, tip)
				+ Vector3.yAxis * lift
			Crowd.Launch(context, dummy, velocity, operator, "Dive", true)
			Sfx.Play(context, root, "World", "Boing")
			Crowd.Fx(context, Wire.Dust, tip.Position, Vector3.yAxis, 2)
			settle(current)
			task.delay(0.5, function()
				if dummy.Parent then
					Crowd.Caption(dummy, "High dive!")
					Crowd.Say(context, dummy, "Flying")
				end
			end)
		end)
	end

	local function climb(dummy: Model, current: number)
		if current ~= token or not dummy.Parent then
			busy = false
			return
		end
		Crowd.Hold(context, dummy, "Climb")
		Crowd.Fx(context, Wire.Pop, ladder.Position + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
		dummy:PivotTo(top * CFrame.new(0, 3, 0))
		Crowd.Say(context, dummy, "Wow")
		task.delay(0.9, function()
			dive(dummy, current)
		end)
	end

	local function stunt(player: Player)
		operator = player
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "DiveTower")
		end
	end

	local function send(player: Player)
		if busy then
			return
		end
		busy = true
		stunt(player)
		local current = token
		Crowd.Fetch(context, {
			At = top,
			Walk = ladder.Position,
			Near = 9,
			Owner = model,
			Board = function(dummy: Model)
				climb(dummy, current)
			end,
			Fail = function()
				if current == token then
					busy = false
				end
			end,
		})
	end

	local function push(player: Player)
		if busy then
			return
		end
		busy = true
		stunt(player)
		local current = token
		local models = Crowd.Query(context, tip * CFrame.new(0, 2, 4), Vector3.new(8, 8, 14))
		for _, dummy in models do
			if context.Busy[dummy] == nil then
				dive(dummy, current)
				return
			end
		end
		local made = context.Services.NpcService:Spawn(top.Position, nil)
		if made then
			Crowd.Caption(made, "A diver appears!")
			task.delay(0.4, function()
				dive(made, current)
			end)
		else
			busy = false
			Crowd.Caption(model, "Bring a dummy!")
		end
	end

	local ladderMarker = Shape.Attachment(model, "Ladder") or root
	Shape.Prompt(ladderMarker, "Send a diver", "Dive tower", 0.3, 14, send)
	local tipMarker = Shape.Attachment(model, "Launch") or root
	Shape.Prompt(tipMarker, "Push off", "Dive board", 0.3, 12, push)

	local function reset()
		token += 1
		busy = false
		Motion.Park(board)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return DiveTower
