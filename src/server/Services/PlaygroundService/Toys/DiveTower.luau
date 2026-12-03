--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local TowerAccess = require(script.Parent.TowerAccess)

local DiveTower = {}

local lift = 18
local out = 12
local flat = Vector3.new(1, 0, 1)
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
	Shape.Marker(model, "Ladder", CFrame.new(0, 0.3, 16.5))
	Shape.Marker(model, "ClimbBase", CFrame.new(0, 0, 15))
	Shape.Marker(model, "ClimbTop", CFrame.new(0, deckY + 1, 15))
	Shape.Marker(model, "Top", CFrame.new(0, deckY + 1, 8))
	Shape.Marker(model, "Launch", CFrame.new(0, deckY + 1.5, -13.5))
end

local function lane(from: number, step: number, half: number): (number, number)
	if math.abs(step) < 1e-4 then
		if math.abs(from) <= half then
			return -math.huge, math.huge
		end
		return math.huge, -math.huge
	end
	local first, last = (-half - from) / step, (half - from) / step
	return math.min(first, last), math.max(first, last)
end

local function speedOut(context: Types.Context, origin: Vector3, aim: Vector3): number
	local best, nearest = out, math.huge
	local gravity = workspace.Gravity
	for _, area in context.Areas do
		if area.Kind ~= "Water" or string.sub(area.Name, 1, 8) ~= "DeepPool" then
			continue
		end
		local half = area.Size / 2
		if half.X <= 3 or half.Z <= 3 then
			continue
		end
		local surface = area.CFrame.Position.Y + half.Y
		local height = math.max(origin.Y - surface, 1)
		local airtime = (lift + math.sqrt(lift * lift + 2 * gravity * height)) / gravity
		local localAt = area.CFrame:PointToObjectSpace(origin)
		local localAim = area.CFrame:VectorToObjectSpace(aim)
		local xmin, xmax = lane(localAt.X, localAim.X, half.X - 3)
		local zmin, zmax = lane(localAt.Z, localAim.Z, half.Z - 3)
		local entry = math.max(xmin, zmin, out * airtime)
		local exit = math.min(xmax, zmax, 44 * airtime)
		if entry <= exit and entry < nearest then
			nearest = entry
			best = (entry + math.min((exit - entry) * 0.5, 7)) / airtime
		end
	end
	return best
end

function DiveTower.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "DiveTower", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local boardGroup = Motion.Group(model, { "Board" })
	local wobble = boardGroup.Primary:GetAttribute("Range") :: number? or 6
	local board = GlideRig.Group(boardGroup, true)
	local top = Shape.At(model, "Top")
	local tip = Shape.At(model, "Launch")
	local ladder = Shape.At(model, "Ladder")
	local bottom = Shape.Attachment(model, "ClimbBase")
	local upper = Shape.Attachment(model, "ClimbTop")
	local climbBase = if bottom then bottom.WorldCFrame else ladder * CFrame.new(0, 0, -0.4)
	local climbTop = if upper then upper.WorldCFrame else climbBase + Vector3.yAxis * (top.Y - climbBase.Y)
	TowerAccess.Install(model, climbBase, climbTop)
	local aim = (tip.LookVector * flat).Unit
	local stand = tip * CFrame.new(0, 0, 1.08)
	local token = 0
	local busy = false
	local walking: Model? = nil
	local stopWalk: (() -> ())? = nil
	local reason = model.Name .. "Board"
	local used: { [number]: boolean } = {}
	Shape.Spot(context, "Drop", tip)
	Shape.Spot(context, "Climb", ladder)

	local function release(dummy: Model)
		if walking == dummy then
			walking = nil
		end
		if context.Busy[dummy] == reason then
			Crowd.Free(context, dummy)
		end
	end

	local function active(current: number): boolean
		return current == token and model.Parent ~= nil
	end

	local function spring(dummy: Model, current: number, by: Player)
		Sfx.Play(context, root, "World", "Creak")
		GlideRig.Play(board, {
			Glide.Ease("SineOut", 0.26, 0, -wobble),
			Glide.Ring(0.79, -wobble, 0, 18, 4.7),
		})
		task.wait(0.26)
		if not active(current) then
			return
		end
		local torso = Crowd.Torso(dummy)
		if torso and dummy.Parent and context.Busy[dummy] == reason then
			release(dummy)
			local velocity = aim * speedOut(context, torso.Position, aim) + Vector3.yAxis * lift
			Crowd.Launch(context, dummy, velocity, by, "Dive", true)
			Sfx.Play(context, root, "World", "Boing")
			Crowd.Fx(context, Wire.Dust, tip.Position, Vector3.yAxis, 2)
			Crowd.Caption(dummy, "High dive!")
			Crowd.Say(context, dummy, "Flying")
		end
		task.wait(0.79)
		if active(current) then
			release(dummy)
			busy = false
		end
	end

	local function dive(dummy: Model, current: number, by: Player)
		local body = dummy:FindFirstChild("HumanoidRootPart")
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		if not active(current) then
			return
		end
		if not body or not body:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			busy = false
			return
		end
		walking = dummy
		Crowd.Hold(context, dummy, reason)
		Crowd.Caption(dummy, "Walking the board...")
		Crowd.Say(context, dummy, "Scared")
		Crowd.Seen(context, tip.Position, "Toy", 80)
		local speed, started = humanoid.WalkSpeed, os.clock()
		humanoid.WalkSpeed = 8
		local function finishWalk()
			stopWalk = nil
			humanoid:Move(Vector3.zero)
			humanoid.WalkSpeed = speed
		end
		stopWalk = finishWalk
		Jobs.Every(context, "Walk dive board", 0.1, function()
			if not active(current) then
				return false
			end
			local outside = not dummy.Parent or context.Busy[dummy] ~= reason or humanoid.Health <= 0
			local fallen = body.Position.Y < top.Y - 0.5 or humanoid.PlatformStand
			if outside or fallen or os.clock() - started > 5.5 then
				finishWalk()
				release(dummy)
				busy = false
				return false
			end
			local offset = (stand.Position - body.Position) * flat
			if offset.Magnitude < 1.1 then
				finishWalk()
				task.spawn(spring, dummy, current, by)
				return false
			end
			humanoid:Move(offset.Unit)
			return true
		end)
	end

	local function stunt(player: Player)
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "DiveTower")
		end
	end

	local function volunteer(player: Player)
		busy = true
		stunt(player)
		local current = token
		local function valid(): boolean
			return active(current)
		end
		local function fail()
			busy = false
		end
		Crowd.Fetch(context, {
			At = ladder,
			Walk = ladder.Position,
			Near = 9,
			Owner = model,
			IsCurrent = valid,
			Board = function(dummy: Model)
				if
					not TowerAccess.Climb(context, model, dummy, climbBase, top, valid, function(ok)
						if ok then
							dive(dummy, current, player)
						else
							fail()
						end
					end)
				then
					fail()
				end
			end,
			Fail = fail,
		})
	end

	local function send(player: Player)
		if not busy and TowerAccess.PlayerNear(player, ladder, 16) then
			volunteer(player)
		end
	end

	local function push(player: Player)
		if busy or not TowerAccess.PlayerNear(player, tip, 13) then
			return
		end
		busy = true
		stunt(player)
		local current = token
		local models = Crowd.Query(context, tip * CFrame.new(0, 2, 5), Vector3.new(5.4, 5, 14))
		for _, dummy in models do
			if Crowd.Calm(context, dummy) then
				dive(dummy, current, player)
				return
			end
		end
		local made = context.Services.NpcService:Spawn(top.Position, nil)
		if made then
			Crowd.Caption(made, "A diver appears!")
			dive(made, current, player)
		else
			volunteer(player)
		end
	end

	local ladderMarker = Shape.Attachment(model, "Ladder") or root
	Shape.Prompt(ladderMarker, "Send a diver", "Dive tower", 0.3, 14, send)
	local tipMarker = Shape.Attachment(model, "Launch") or root
	Shape.Prompt(tipMarker, "Push off", "Dive board", 0.3, 12, push)

	local function reset()
		token += 1
		busy = false
		GlideRig.Snap(board, 0)
		if walking then
			if stopWalk then
				stopWalk()
			end
			release(walking)
		end
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return DiveTower
