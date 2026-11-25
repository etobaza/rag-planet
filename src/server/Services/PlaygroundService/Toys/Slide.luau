--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Slide = {}

local colors = Shape.Colors
local metal = Enum.Material.Metal
local boost = 1.15
local minimumLaunch = 55
local maximumLaunch = 140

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
	Shape.Part(
		model,
		"Rails",
		Vector3.new(18, 3, 0.4),
		CFrame.new(0, deckY + 2.5, 48.8),
		colors.Yellow,
		metal
	)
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
	Shape.Marker(model, "Ladder", CFrame.new(0, 0, 50))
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
	local sensor =
		Shape.Sensor(model, "LaunchSensor", Vector3.new(9, 7, 6), root.CFrame:ToObjectSpace(slideEnd))
	local token = 0
	local operator: Player? = nil
	local launched: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local used: { [number]: boolean } = {}
	local fetching = false
	Shape.Spot(context, "Drop", top)
	Shape.Spot(context, "Climb", ladder)

	local function shoot(part: BasePart)
		local now = os.clock()
		local dummy = Crowd.Npc(part)
		local player = if dummy then nil else Crowd.Victim(part)
		local key: Instance? = dummy or player
		if not key or (launched[key] or 0) > now then
			return
		end
		local speed = part.AssemblyLinearVelocity.Magnitude
		if speed < 6 then
			return
		end
		launched[key] = now + 1.5
		local velocity = slideEnd.LookVector * math.clamp(speed * boost, minimumLaunch, maximumLaunch)
		Sfx.Play(context, sensor, "World", "Whoosh", 0.8, math.clamp(speed / 60, 0.7, 1.6))
		Crowd.Fx(context, Wire.Dust, slideEnd.Position, slideEnd.LookVector, 4)
		if dummy then
			Crowd.Launch(context, dummy, velocity, operator, "Slide", true)
			Crowd.Caption(dummy, "Wheee!")
			Crowd.Say(context, dummy, "Flying")
		elseif player then
			Crowd.Knock(context, player, velocity, "Toy")
			if not used[player.UserId] then
				used[player.UserId] = true
				context.Stunt(player, "Slide")
			end
		end
	end

	sensor.Touched:Connect(shoot)

	local function slideDown(dummy: Model, current: number)
		if current ~= token or not dummy.Parent then
			return
		end
		Crowd.Hold(context, dummy, "Climb")
		local torso = Crowd.Torso(dummy)
		Crowd.Fx(context, Wire.Pop, ladder.Position + Vector3.new(0, 3, 0), Vector3.yAxis, 1)
		dummy:PivotTo(top * CFrame.new(0, 3, 0))
		Crowd.Say(context, dummy, "Wow")
		Crowd.Caption(dummy, "Climbed the slide tower")
		task.delay(1.2, function()
			if current ~= token or not dummy.Parent then
				Crowd.Free(context, dummy)
				return
			end
			if torso then
				dummy:PivotTo(
					start * CFrame.new(0, 1.5, 0) * torso.CFrame:ToObjectSpace(dummy:GetPivot()).Rotation
				)
			end
			Crowd.Free(context, dummy)
			Crowd.Launch(context, dummy, start.LookVector * 28, operator, "Slide", true)
			Crowd.Say(context, dummy, "Scared")
		end)
	end

	local function send(player: Player)
		if fetching then
			return
		end
		operator = player
		fetching = true
		local current = token
		Crowd.Fetch(context, {
			At = top,
			Walk = ladder.Position,
			Near = 10,
			Owner = model,
			Board = function(dummy: Model)
				fetching = false
				slideDown(dummy, current)
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	local function ride(player: Player)
		local character = player.Character
		if not character then
			return
		end
		operator = player
		character:PivotTo(start * CFrame.new(0, 3, 0))
		Crowd.Knock(context, player, start.LookVector * 28, "Toy")
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Slide")
		end
	end

	local ladderMarker = Shape.Attachment(model, "Ladder") or root
	Shape.Prompt(ladderMarker, "Send a dummy", "Tower slide", 0.3, 14, send)
	local topMarker = Shape.Attachment(model, "SlideStart") or Shape.Attachment(model, "Top") or root
	Shape.Prompt(topMarker, "Slide down", "Tower slide", 0.2, 12, ride)

	local function reset()
		token += 1
		fetching = false
		table.clear(launched)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Slide
