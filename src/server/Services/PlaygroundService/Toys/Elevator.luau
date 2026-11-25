--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Rider = {
	Seat: number,
	Model: Model?,
	Player: Player?,
	Release: () -> (),
	Grade: string?,
	By: Player?,
}

local Elevator = {}

local tiles = 3
local tile = 48
local rise = 126
local riseSeconds = 18
local holdSeconds = 45
local perfect, good = 0.12, 0.35
local colors = Shape.Colors
local metal = Enum.Material.Metal
local glass = Enum.Material.Glass

local function baseStandIn(model: Model)
	Shape.Part(
		model,
		"Plinth",
		Vector3.new(18, 1, 26),
		CFrame.new(0, 0.5, -4),
		colors.Concrete,
		Enum.Material.Concrete
	)
	Shape.Part(
		model,
		"Buffers",
		Vector3.new(7.2, 0.9, 7.2),
		CFrame.new(0, 0.75, -10.4),
		colors.Yellow,
		metal,
		false
	)
	Shape.Part(
		model,
		"Stripes",
		Vector3.new(15.85, 0.2, 1.4),
		CFrame.new(0, 1.05, -16.7),
		colors.Yellow,
		nil,
		false
	)
	Shape.Part(model, "Housing", Vector3.new(2.4, 3.2, 1.8), CFrame.new(7.2, 2.6, -17.6), colors.Dark, metal)
	local lever = Shape.Part(
		model,
		"Lever",
		Vector3.new(0.5, 2.1, 0.5),
		CFrame.new(7.2, 5.2, -18),
		colors.Red,
		nil,
		false
	)
	Shape.Moving(lever, "Hinge", Vector3.xAxis, 40, Shape.Root(model).CFrame * CFrame.new(7.2, 4.2, -18))
	Shape.Marker(model, "Car", CFrame.new(0, 0.5, -10.4))
	Shape.Marker(model, "Control", CFrame.new(7.2, 1, -19))
end

local function mastStandIn(model: Model)
	for _, x in { -4.5, 4.5 } do
		for _, z in { -4.5, 4.5 } do
			local post = Shape.Part(
				model,
				"Mast",
				Vector3.new(1, tile, 1),
				CFrame.new(x, tile / 2, z),
				colors.Steel,
				metal
			)
			post:SetAttribute("Owner", "Mast")
		end
	end
	Shape.Part(
		model,
		"Rails",
		Vector3.new(6.6, tile, 0.6),
		CFrame.new(0, tile / 2, -5.05),
		colors.Dark,
		metal
	)
	Shape.Marker(model, "Bottom", CFrame.new())
	Shape.Marker(model, "Top", CFrame.new(0, tile, 0))
end

local function headStandIn(model: Model)
	Shape.Part(model, "Head", Vector3.new(10.6, 3.8, 15.5), CFrame.new(0, 1.9, -2.45), colors.Steel, metal)
	Shape.Part(model, "Machine", Vector3.new(5.9, 4.2, 6), CFrame.new(0.45, 5.1, 0), colors.Dark, metal)
	local sheave = Shape.Cylinder(model, "Sheave", 2, 4.2, CFrame.new(0, 6, -10.4), colors.Red, metal, false)
	Shape.Moving(sheave, "Spin", Vector3.xAxis, 0, sheave.CFrame)
	Shape.Marker(model, "Cable", CFrame.new(0, 4, -10.4))
end

local function carStandIn(model: Model)
	Shape.Part(model, "Floor", Vector3.new(10, 0.6, 10), CFrame.new(0, 0.3, 0), colors.Dark, metal)
	Shape.Part(model, "Frame", Vector3.new(11.1, 0.6, 10.2), CFrame.new(0, 12.2, 0), colors.Yellow, metal)
	for _, x in { -5.25, 5.25 } do
		for _, z in { -4.8, 4.8 } do
			local post = Shape.Part(
				model,
				"Frame",
				Vector3.new(0.6, 11.6, 0.6),
				CFrame.new(x, 6.2, z),
				colors.Yellow,
				metal
			)
			post:SetAttribute("Owner", "Frame")
		end
	end
	Shape.Part(model, "Glass", Vector3.new(9.8, 10, 0.2), CFrame.new(0, 5.6, 4.8), colors.Glass, glass, false).Transparency =
		0.6
	for _, x in { -5, 5 } do
		local pane = Shape.Part(
			model,
			"Glass",
			Vector3.new(0.2, 10, 9.4),
			CFrame.new(x, 5.6, 0),
			colors.Glass,
			glass,
			false
		)
		pane.Transparency = 0.6
		pane:SetAttribute("Owner", "Glass")
	end
	Shape.Part(
		model,
		"Handrail",
		Vector3.new(9.5, 0.24, 0.24),
		CFrame.new(0, 3.6, 4.5),
		colors.Steel,
		metal,
		false
	)
	local door = Shape.Part(
		model,
		"Door",
		Vector3.new(4.4, 10.2, 0.2),
		CFrame.new(2.2, 5.6, -4.45),
		colors.Glass,
		glass,
		false
	)
	door.Transparency = 0.5
	Shape.Moving(door, "Slide", Vector3.new(-1, 0, 0), 4.4, door.CFrame)
	Shape.Marker(model, "Cable", CFrame.new(0, 12.5, 0))
	Shape.Marker(model, "Seat1", CFrame.new(-2.2, 0.6, -2))
	Shape.Marker(model, "Seat2", CFrame.new(2.2, 0.6, -2))
	Shape.Marker(model, "Seat3", CFrame.new(-2.2, 0.6, 2.2))
	Shape.Marker(model, "Seat4", CFrame.new(2.2, 0.6, 2.2))
end

local function attach(parent: BasePart, name: string, world: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.WorldCFrame = world
	attachment.Parent = parent
	return attachment
end

function Elevator.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone) * CFrame.new(0, 0, 4)
	local base = Shape.Spawn(context, "ElevatorBase", place, context.Root, baseStandIn)
	base.Name = zone.Name
	local root = Shape.Root(base)
	for index = 0, tiles - 1 do
		Shape.Spawn(
			context,
			"ElevatorMast",
			place * CFrame.new(0, 1 + index * tile, -0.25),
			base,
			mastStandIn
		)
	end
	local head =
		Shape.Spawn(context, "ElevatorHead", place * CFrame.new(0, 1 + tiles * tile, 0), base, headStandIn)
	local car = Shape.Spawn(context, "ElevatorCar", Shape.At(base, "Car"), base, carStandIn)
	local frame = Shape.Need(car, "Frame")
	frame:SetAttribute("Axis", Vector3.yAxis)
	local group = Motion.Group(car, { "Frame", "Floor", "Glass", "Handrail", "Door" })
	local floor = Shape.Need(car, "Floor")
	local lever = Motion.Group(base, { "Lever" })
	local sheave = Shape.Find(head, "Sheave")
	local wheel = if sheave then Motion.Group(head, { "Sheave" }) else nil
	local collides: { [BasePart]: boolean } = {}
	for _, part in group.Parts do
		collides[part] = part.CanCollide
	end
	local seats = Shape.Numbered(car, "Seat")
	local cableTop = Shape.At(head, "Cable")
	local cableCar = Shape.At(car, "Cable")
	local beam = Instance.new("Beam")
	beam.Name = "Cable"
	beam.Attachment0 = attach(frame, "CableCar", cableCar)
	beam.Attachment1 = attach(Shape.Root(head), "CableHead", cableTop)
	beam.Color = ColorSequence.new(colors.Dark)
	beam.Width0, beam.Width1 = 0.3, 0.3
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Parent = frame
	local snag = Shape.Part(
		base,
		"CableHit",
		Vector3.new(1.4, 10, 1.4),
		root.CFrame:ToObjectSpace(cableTop * CFrame.new(0, -5, 0)),
		colors.Dark,
		nil,
		false
	)
	snag.Transparency = 1
	snag.CanQuery = true

	local npcs = context.Services.NpcService
	local token = 0
	local phase: string = "Idle"
	local riders: { [number]: Rider } = {}
	local operator: Player? = nil
	local impactAt = 0
	local fetching = false
	local used: { [string]: boolean } = {}
	local connections: { RBXScriptConnection } = {}
	local jumps: { ProximityPrompt } = {}
	local control: ProximityPrompt
	local send: ProximityPrompt
	local ride: ProximityPrompt

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function count(): number
		local total = 0
		for _ in riders do
			total += 1
		end
		return total
	end

	local function freeSeat(): number?
		for index = 1, #seats do
			if not riders[index] then
				return index
			end
		end
		return nil
	end

	local function refresh()
		local full = freeSeat() == nil
		send.Enabled = phase == "Idle" and not full and not fetching
		ride.Enabled = phase == "Idle" and not full
		control.Enabled = (phase == "Idle" and count() > 0) or phase == "Rising" or phase == "Top"
		control.ActionText = if phase == "Idle" then "Send it up" else "Cut the cable!"
		for index, prompt in jumps do
			local rider = riders[index]
			prompt.Enabled = phase == "Falling" and rider ~= nil and rider.Grade == nil
		end
	end

	local function setCollide(on: boolean)
		for _, part in group.Parts do
			part.CanCollide = on and collides[part] == true
		end
	end

	local function park()
		Motion.Park(group)
		setCollide(true)
		beam.Enabled = true
		if wheel then
			Motion.Park(wheel)
		end
	end

	local function seatOffset(index: number): CFrame
		return floor.CFrame:ToObjectSpace(seats[index] * CFrame.new(0, 2.6, 0))
	end

	local function board(dummy: Model)
		local index = freeSeat()
		if not index or phase ~= "Idle" or not dummy.Parent then
			return
		end
		local release = Crowd.Strap(context, dummy, floor, seatOffset(index), false)
		riders[index] =
			{ Seat = index, Model = dummy, Player = nil, Release = release, Grade = nil, By = nil }
		Crowd.Hold(context, dummy, "Elevator")
		Crowd.Caption(dummy, "Going up?")
		Crowd.Say(context, dummy, "Queue")
		jumps[index].ObjectText = npcs:DisplayName(dummy) or ("Rider " .. index)
		refresh()
	end

	local function unseat(index: number)
		local rider = riders[index]
		riders[index] = nil
		if rider then
			rider.Release()
			if rider.Model then
				Crowd.Free(context, rider.Model)
			end
		end
	end

	local function lower(current: number)
		if current ~= token or phase ~= "Top" then
			return
		end
		phase = "Lowering"
		refresh()
		Motion.Slide(group, 0, 10)
		Sfx.Play(context, root, "World", "Rise", nil, 0.8)
		task.delay(rise / 10 + 0.5, function()
			if current ~= token then
				return
			end
			park()
			for index in riders do
				unseat(index)
			end
			phase = "Idle"
			Crowd.Caption(car, "Ground floor. Nobody jumped.")
			refresh()
		end)
	end

	local function goUp(player: Player)
		if phase ~= "Idle" or count() == 0 then
			return
		end
		token += 1
		local current = token
		operator = player
		stunt(player, "Elevator")
		phase = "Rising"
		refresh()
		Motion.Turn(lever, 40)
		task.delay(0.6, function()
			Motion.Park(lever)
		end)
		Sfx.Play(context, root, "World", "EngineStart")
		Crowd.Caption(car, "Next stop: the top!")
		Crowd.Seen(context, root.Position, "Toy", 90)
		setCollide(false)
		Motion.Slide(group, rise, rise / riseSeconds)
		local slider = group.Slider
		if slider then
			slider.LimitsEnabled = true
			slider.LowerLimit = 0
			slider.UpperLimit = rise + 1
			slider.Restitution = 0
		end
		if wheel then
			Motion.Spin(wheel, 3, 4)
		end
		Sfx.Play(context, root, "World", "Rise")
		task.delay(riseSeconds + 0.3, function()
			if current ~= token or (phase :: string) ~= "Rising" then
				return
			end
			phase = "Top"
			if wheel then
				Motion.Park(wheel)
			end
			Crowd.Caption(car, "Top floor! Nice view.")
			for _, rider in riders do
				if rider.Model then
					Crowd.Say(context, rider.Model, "View")
				end
			end
			refresh()
			task.delay(holdSeconds, function()
				lower(current)
			end)
		end)
	end

	local function grade(remaining: number): string
		if remaining <= perfect then
			return "Perfect"
		elseif remaining <= good then
			return "Good"
		end
		return "Early"
	end

	local function judge(index: number, at: number, by: Player?)
		local rider = riders[index]
		if phase ~= "Falling" or not rider or rider.Grade then
			return
		end
		local remaining = impactAt - at
		if remaining < 0 then
			return
		end
		local result = grade(remaining)
		rider.Grade = result
		rider.By = by
		refresh()
		local dummy = rider.Model
		if result == "Early" then
			riders[index] = nil
			rider.Release()
			if dummy then
				Crowd.Free(context, dummy)
				Crowd.Launch(context, dummy, Vector3.new(0, 14, 0), by, "Elevator")
				Crowd.Caption(dummy, "Too early...")
				Crowd.Say(context, dummy, "OhNo")
			elseif rider.Player then
				Crowd.Bounce(rider.Player, Vector3.new(0, 14, 0), 0.1)
			end
			return
		end
		if dummy then
			Crowd.Caption(dummy, if result == "Perfect" then "PERFECT?" else "Jump!")
		end
	end

	local function landing(rider: Rider)
		local dummy = rider.Model
		local result = rider.Grade
		rider.Release()
		if dummy and dummy:GetAttribute("Mode") == "Held" then
			Crowd.Free(context, dummy)
			return
		end
		if rider.Player then
			if result == "Perfect" then
				Crowd.Bounce(rider.Player, Vector3.new(0, 6, 0), 0.2)
			else
				Crowd.Knock(
					context,
					rider.Player,
					Vector3.new(
						context.Random:NextNumber(-12, 12),
						if result == "Good" then 10 else 30,
						context.Random:NextNumber(-12, 12)
					),
					if result == "Good" then "Toy" else "Vehicle"
				)
			end
			return
		end
		if not dummy then
			return
		end
		Crowd.Free(context, dummy)
		if result == "Perfect" then
			Crowd.Launch(context, dummy, Vector3.new(0, 4, 0), rider.By, nil, true)
			local foot = dummy:FindFirstChild("RightFoot")
			Crowd.Hurt(
				context,
				dummy,
				if foot and foot:IsA("BasePart") then foot else nil,
				Body.Blunt,
				6,
				Vector3.zero
			)
			Crowd.Caption(dummy, "PERFECT! 👍")
			Crowd.Say(context, dummy, "Landing")
			stunt(rider.By, "ElevatorPerfect")
			task.delay(1.2, function()
				if dummy.Parent then
					npcs:Ragdoll(dummy, 2)
					Crowd.Caption(dummy, "...sprained ankle.")
				end
			end)
		elseif result == "Good" then
			Crowd.Launch(context, dummy, Vector3.new(0, -20, 0), rider.By, nil, true)
			Crowd.Hurt(context, dummy, nil, Body.Fall, 18, Vector3.new(0, 6, 0), rider.By)
			Crowd.Caption(dummy, "Good jump! Mostly.")
			Crowd.Say(context, dummy, "Hurt")
		else
			local fling =
				Vector3.new(context.Random:NextNumber(-14, 14), 22, context.Random:NextNumber(-14, 14))
			Crowd.Hurt(context, dummy, nil, Body.Fall, 48, Vector3.zero, operator)
			Crowd.Launch(context, dummy, fling, operator, "Elevator", true)
			Crowd.Caption(dummy, "SPLAT")
			Crowd.Say(context, dummy, "Hurt")
		end
	end

	local function crash(current: number)
		if current ~= token or phase ~= "Falling" then
			return
		end
		phase = "Crash"
		local at = floor.Position
		park()
		Motion.Pose(group, CFrame.Angles(math.rad(4), 0, math.rad(-3)))
		Crowd.Shake(context, at, 1)
		Crowd.Fx(context, Wire.Dust, at, Vector3.yAxis, 12)
		Crowd.Fx(context, Wire.Break, at + Vector3.new(0, 3, 0), Vector3.yAxis, 6)
		Sfx.Play(context, root, "Hit", "Crash")
		Sfx.Play(context, root, "Blast", "Debris")
		Crowd.Caption(car, "CRASH!")
		Crowd.Seen(context, at, "Crash", 80)
		local list = table.clone(riders)
		table.clear(riders)
		for _, rider in list do
			landing(rider)
		end
		refresh()
		task.delay(4, function()
			if current ~= token then
				return
			end
			park()
			phase = "Idle"
			refresh()
		end)
	end

	local function cut(by: Player?)
		if phase ~= "Rising" and phase ~= "Top" then
			return
		end
		local current = token
		local height = math.max(Motion.Offset(group), 1)
		phase = "Falling"
		operator = by or operator
		Motion.Drift(group)
		beam.Enabled = false
		if wheel then
			Motion.Park(wheel)
		end
		local fall = math.sqrt(2 * height / workspace.Gravity)
		impactAt = os.clock() + fall
		Sfx.Play(context, root, "Gadget", "RopeSnap")
		Crowd.Caption(car, "CABLE SNAPPED!")
		Crowd.Seen(context, root.Position, "Toy", 100)
		for index, rider in riders do
			if rider.Model then
				Crowd.Say(context, rider.Model, "Scream")
				if context.Random:NextNumber() < 0.5 then
					local guess = math.max(0, fall + context.Random:NextNumber(-0.8, 0.25))
					task.delay(guess, function()
						if current == token then
							judge(index, os.clock(), nil)
						end
					end)
				end
			end
		end
		refresh()
		task.delay(fall, function()
			crash(current)
		end)
	end

	local function seatPlayer(player: Player)
		local index = freeSeat()
		local character = player.Character
		local body = Crowd.Root(player)
		if phase ~= "Idle" or not index or not character or not body then
			return
		end
		character:PivotTo(seats[index] * CFrame.new(0, 3, 0))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = floor
		weld.Part1 = body
		weld.Parent = body
		riders[index] = {
			Seat = index,
			Model = nil,
			Player = player,
			Release = function()
				weld:Destroy()
				pcall(body.SetNetworkOwner, body, player)
			end,
			Grade = nil,
			By = player,
		}
		jumps[index].ObjectText = player.DisplayName
		refresh()
	end

	local function fetch(_player: Player)
		if phase ~= "Idle" or fetching or not freeSeat() then
			return
		end
		fetching = true
		refresh()
		local current = token
		local index = freeSeat() :: number
		Crowd.Fetch(context, {
			At = seats[index],
			Walk = (place * CFrame.new(0, 0, -18)).Position,
			Near = 8,
			Owner = car,
			Board = function(dummy: Model)
				fetching = false
				if current == token then
					board(dummy)
				end
				refresh()
			end,
			Fail = function()
				fetching = false
				refresh()
			end,
		})
	end

	local controlMarker = Shape.Attachment(base, "Control") or root
	control = Shape.Prompt(controlMarker, "Send it up", "Express lift", 0.3, 14, function(player: Player)
		if phase == "Idle" then
			goUp(player)
		else
			Motion.Turn(lever, -40)
			task.delay(0.6, function()
				Motion.Park(lever)
			end)
			cut(player)
		end
	end)
	send = Shape.Prompt(
		attach(root, "Send", place * CFrame.new(-4, 3, -17)),
		"Send a rider",
		"Express lift",
		0.3,
		14,
		fetch
	)
	ride = Shape.Prompt(
		attach(root, "Ride", place * CFrame.new(4, 3, -17)),
		"Ride the lift",
		"Express lift",
		0.3,
		14,
		seatPlayer
	)
	for index = 1, #seats do
		local spot = attach(root, "Jump" .. index, place * CFrame.new(-6 + (index - 1) * 4, 3, -15.5))
		local prompt = Shape.Prompt(spot, "Jump!", "Rider " .. index, 0, 26, function(player: Player)
			local ping = math.min(player:GetNetworkPing(), 0.2)
			judge(index, os.clock() - ping, player)
		end)
		prompt.Enabled = false
		jumps[index] = prompt
	end

	local function watch(target: Instance, name: string)
		local last = 1000
		target:SetAttribute(name, last)
		table.insert(
			connections,
			target:GetAttributeChangedSignal(name):Connect(function()
				local value = target:GetAttribute(name)
				if type(value) ~= "number" or value == last then
					return
				end
				target:SetAttribute(name, 1000)
				if last - value >= 8 then
					local by = target:GetAttribute("HitBy")
					cut(if type(by) == "number" then Players:GetPlayerByUserId(by) else nil)
				end
			end)
		)
	end
	watch(snag, "Breakable")
	watch(head, "Health")
	refresh()

	local function reset()
		token += 1
		fetching = false
		for index in table.clone(riders) do
			unseat(index)
		end
		park()
		Motion.Park(lever)
		phase = "Idle"
		refresh()
	end

	local function stop()
		reset()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	return { Name = zone.Name, Model = base, Reset = reset, Stop = stop }
end

return Elevator
