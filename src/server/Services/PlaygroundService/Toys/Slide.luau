--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local TowerAccess = require(script.Parent.TowerAccess)

local Slide = {}

local colors = Shape.Colors
local metal = Enum.Material.Metal
local boost = 1.15
local minimumLaunch = 70
local maximumLaunch = 140
local flat = Vector3.new(1, 0, 1)

local function standIn(model: Model)
	local deckY = 60
	Shape.Part(model, "Tower", Vector3.new(14, deckY, 14), CFrame.new(0, deckY / 2, 40), colors.Steel, metal)
	Shape.Part(model, "Deck", Vector3.new(18, 1, 18), CFrame.new(0, deckY + 0.5, 40), colors.Dark, metal)
	for _, x in { -8.8, 8.8 } do
		Shape.Part(
			model,
			"Rails",
			Vector3.new(0.4, 3, 18),
			CFrame.new(x, deckY + 2.5, 40),
			colors.Yellow,
			metal
		)
	end
	for _, x in { -5.5, 5.5 } do
		Shape.Part(
			model,
			"Rails",
			Vector3.new(7, 3, 0.4),
			CFrame.new(x, deckY + 2.5, 48.8),
			colors.Yellow,
			metal
		)
	end
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Size = Vector3.new(2, deckY, 2)
	ladder.CFrame = Shape.Root(model).CFrame * CFrame.new(0, deckY / 2, 48)
	ladder.Anchored = true
	ladder.CanTouch = false
	ladder.CastShadow = false
	ladder.Color = colors.Steel
	ladder.Parent = model
	local top = Vector3.new(0, deckY + 1, 31)
	local bottom = Vector3.new(0, 5, -42)
	local run = top - bottom
	local length = run.Magnitude
	local chute = CFrame.lookAt((top + bottom) / 2, bottom)
	local bed = Shape.Part(
		model,
		"Chute",
		Vector3.new(7, 0.8, length),
		chute,
		colors.Blue,
		Enum.Material.SmoothPlastic
	)
	Surfaces.Apply(bed, "Slide")
	for _, x in { -3.7, 3.7 } do
		local rail = Shape.Part(
			model,
			"Rails",
			Vector3.new(0.6, 2.4, length),
			chute * CFrame.new(x, 1.4, 0),
			colors.White,
			Enum.Material.SmoothPlastic
		)
		Surfaces.Apply(rail, "Slide")
	end
	local lip = CFrame.new(0, 5.5, -46) * CFrame.Angles(math.rad(18), 0, 0)
	local kicker =
		Shape.Part(model, "Chute", Vector3.new(7, 0.8, 9), lip, colors.Blue, Enum.Material.SmoothPlastic)
	Surfaces.Apply(kicker, "Slide")
	Shape.Part(model, "Tower", Vector3.new(7, 5, 2), CFrame.new(0, 2.5, -42), colors.Steel, metal)
	Shape.Marker(model, "Base", CFrame.new(0, 0, 52))
	Shape.Marker(model, "Ladder", CFrame.new(0, 0.3, 50))
	Shape.Marker(model, "ClimbBase", CFrame.new(0, 0, 48.4))
	Shape.Marker(model, "ClimbTop", CFrame.new(0, deckY + 1, 48.4))
	Shape.Marker(model, "Top", CFrame.new(0, deckY + 1, 40))
	Shape.Marker(
		model,
		"SlideStart",
		CFrame.lookAt(top + Vector3.new(0, 2, 0), bottom + Vector3.new(0, 2, 0))
	)
	Shape.Marker(model, "SlideEnd", CFrame.new(0, 7.5, -50) * CFrame.Angles(math.rad(20), 0, 0))
end

function Slide.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "SlideTower", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local slideEnd = Shape.At(model, "SlideEnd")
	local start = Shape.At(model, "SlideStart")
	local top = Shape.At(model, "Top")
	local ladder = Shape.At(model, "Ladder")
	local bottom = Shape.Attachment(model, "ClimbBase")
	local upper = Shape.Attachment(model, "ClimbTop")
	local climbBase = if bottom then bottom.WorldCFrame else ladder * CFrame.new(0, 0, -0.35)
	local climbTop = if upper then upper.WorldCFrame else climbBase + Vector3.yAxis * (top.Y - climbBase.Y)
	TowerAccess.Install(model, climbBase, climbTop)
	local launchDirection = (slideEnd.LookVector * flat).Unit
	local lip = CFrame.lookAlong(slideEnd.Position, launchDirection)
	local sensor = Shape.Sensor(
		model,
		"LaunchSensor",
		Vector3.new(7.6, 6.2, 4.5),
		root.CFrame:ToObjectSpace(slideEnd * CFrame.new(0, 1.65, -0.3))
	)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Owner") == "Chute" then
			Surfaces.Apply(part, "Slide")
		end
	end
	local token = 0
	local riderOwner: { [Model]: Player } = setmetatable({}, { __mode = "k" }) :: any
	local launched: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local watching: { [Instance]: Types.Job } = {}
	local used: { [number]: boolean } = {}
	local fetching = false
	Shape.Spot(context, "Drop", top)
	Shape.Spot(context, "Climb", ladder)

	local function shoot(key: Instance, dummy: Model?, player: Player?): boolean
		local now = os.clock()
		if (launched[key] or 0) > now then
			return true
		end
		local rig = dummy or (player and player.Character)
		local torso = if rig then Crowd.Torso(rig) else nil
		if not torso then
			return false
		end
		local relative = lip:PointToObjectSpace(torso.Position)
		local incoming = torso.AssemblyLinearVelocity
		local speed = incoming:Dot(launchDirection)
		if
			speed < 16
			or math.abs(relative.X) > 3.45
			or relative.Y < -1.85
			or relative.Y > 5
			or relative.Z > -0.65
			or relative.Z < -5.7
		then
			return false
		end
		launched[key] = now + 1.5
		local velocity = slideEnd.LookVector * math.clamp(speed * boost, minimumLaunch, maximumLaunch)
		Sfx.Play(context, sensor, "World", "Whoosh", 0.8, math.clamp(speed / 60, 0.7, 1.6))
		Crowd.Fx(context, Wire.Dust, slideEnd.Position, slideEnd.LookVector, 4)
		if dummy then
			Crowd.Launch(context, dummy, velocity, riderOwner[dummy], "Slide", true)
			riderOwner[dummy] = nil
			Crowd.Caption(dummy, "Wheee!")
			Crowd.Say(context, dummy, "Flying")
		elseif player then
			local bodyMass = if rig then Ragdoll.Mass(rig) else torso.AssemblyMass
			local weightShare = math.clamp(bodyMass / math.max(torso.AssemblyMass, 0.05), 1, 5)
			Crowd.Bounce(player, (velocity - incoming) * weightShare, 0.3)
			if not used[player.UserId] then
				used[player.UserId] = true
				context.Stunt(player, "Slide")
			end
		end
		return true
	end

	local function watch(dummy: Model?, player: Player?, seconds: number)
		local key: Instance? = dummy or player
		if not key or watching[key] or shoot(key, dummy, player) then
			return
		end
		local untilAt = os.clock() + seconds
		local rig = dummy or (player and player.Character)
		local torso = if rig then Crowd.Torso(rig) else nil
		local drag = if torso then Sfx.Loop(context, torso, "World", "Gravel", true, 1.15) else nil
		local loud = if drag then drag.Volume else 0
		watching[key] = Jobs.Every(context, "Slide lip", 0.05, function()
			if not key.Parent or os.clock() >= untilAt or shoot(key, dummy, player) then
				watching[key] = nil
				if drag and torso then
					Sfx.Loop(context, torso, "World", "Gravel", false)
					drag.Volume = loud
				end
				return false
			end
			if drag and torso then
				drag.Volume = loud * math.clamp(torso.AssemblyLinearVelocity.Magnitude / 60, 0.35, 1)
			end
			return true
		end)
	end

	sensor.Touched:Connect(function(part)
		local dummy = Crowd.Npc(part)
		local player = if dummy then nil else Crowd.Victim(part)
		watch(dummy, player, 0.45)
	end)

	local function send(player: Player)
		if fetching or not TowerAccess.PlayerNear(player, ladder, 16) then
			return
		end
		fetching = true
		local current = token
		local function active(): boolean
			return current == token and model.Parent ~= nil
		end
		local function fail()
			fetching = false
			Crowd.Caption(model, "The ladder is clear for another try.")
		end
		Crowd.Fetch(context, {
			At = ladder,
			Walk = ladder.Position,
			Near = 8,
			Owner = model,
			IsCurrent = active,
			Board = function(dummy: Model)
				if
					not TowerAccess.Climb(context, model, dummy, climbBase, top, active, function(ok)
						if not ok then
							fail()
							return
						end
						fetching = false
						riderOwner[dummy] = player
						Crowd.Caption(dummy, "Down we go!")
						Crowd.Launch(context, dummy, start.LookVector * 34, player, "Slide", true)
						watch(dummy, nil, 8)
						Crowd.Say(context, dummy, "Scared")
					end)
				then
					fail()
				end
			end,
			Fail = fail,
		})
	end

	local function ride(player: Player)
		local body = Crowd.Root(player)
		if not body or not TowerAccess.PlayerNear(player, start, 7) then
			return
		end
		local relative = start:PointToObjectSpace(body.Position)
		if math.abs(relative.X) <= 2.5 and relative.Y > 0 and relative.Y < 5.5 then
			local velocity = start.LookVector * 30 - start.RightVector * (relative.X * 2.4)
			Crowd.Knock(context, player, velocity, "Toy")
			watch(nil, player, 8)
		end
	end

	local ladderMarker = Shape.Attachment(model, "Ladder") or root
	Shape.Prompt(ladderMarker, "Send a dummy", "Tower slide", 0.3, 14, send)
	local topMarker = Shape.Attachment(model, "SlideStart") or Shape.Attachment(model, "Top") or root
	Shape.Prompt(topMarker, "Slide down", "Tower slide", 0.2, 7, ride)

	local function reset()
		token += 1
		fetching = false
		for _, job in watching do
			Jobs.Stop(job)
		end
		table.clear(watching)
		table.clear(launched)
		table.clear(riderOwner)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Slide
