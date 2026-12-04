--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local TowerAccess = require(script.Parent.TowerAccess)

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
local doorTime = 0.62
local carSync = 0.25
local perfect, good = 0.12, 0.35
local colors = Shape.Colors
local metal = Enum.Material.Metal
local glass = Enum.Material.SmoothPlastic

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

local function weldTo(anchor: BasePart, part: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "CabinWeld"
	weld.Part0, weld.Part1 = anchor, part
	weld.Parent = part
	part.Anchored = false
end

local function attach(parent: BasePart, name: string, world: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = parent.CFrame:ToObjectSpace(world)
	attachment.Parent = parent
	return attachment
end

function Elevator.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone) * CFrame.new(0, 0, 4)
	local base = Shape.Spawn(context, "ElevatorBase", place, context.Root, baseStandIn)
	base.Name = zone.Name
	local root = Shape.Root(base)
	for index = 0, tiles - 1 do
		Shape.Spawn(context, "ElevatorMast", place * CFrame.new(0, 1 + index * tile, 0), base, mastStandIn)
	end
	local head =
		Shape.Spawn(context, "ElevatorHead", place * CFrame.new(0, 1 + tiles * tile, 0), base, headStandIn)
	local car = Shape.Spawn(context, "ElevatorCar", Shape.At(base, "Car"), base, carStandIn)
	local frame = Shape.Need(car, "Frame")
	local home = car:GetPivot()
	local floor = Shape.Need(car, "Floor")
	local harnessRest = home:ToObjectSpace(floor.CFrame)
	local harness = Shape.Part(car, "Harness", Vector3.one, harnessRest, colors.Dark, nil, false)
	harness.Transparency = 1
	local lever = Motion.Group(base, { "Lever" })
	local sheave = Shape.Find(head, "Sheave")
	local wheel = if sheave then GlideRig.Group(Motion.Group(head, { "Sheave" }), true) else nil
	local carRoot = Shape.Root(car)
	local lift = home:VectorToObjectSpace(Vector3.yAxis)
	local doors: { GlideRig.Rig } = {}
	local doorParts: { [BasePart]: boolean } = {}
	for _, name in { "Door", "DoorLeft" } do
		local leaf = Shape.Find(car, name)
		if leaf then
			local axis = leaf:GetAttribute("Axis")
			local distance = leaf:GetAttribute("Range")
			local travel = (if typeof(axis) == "Vector3" then axis else -Vector3.xAxis)
				* (if type(distance) == "number" then distance else 4.4)
			for _, part in car:GetChildren() do
				if part:IsA("BasePart") and part ~= leaf and part:GetAttribute("Owner") == name then
					doorParts[part] = true
					if part.Anchored then
						weldTo(leaf, part)
					end
				end
			end
			doorParts[leaf] = true
			local rest = carRoot.CFrame:ToObjectSpace(leaf.CFrame)
			local slide = Instance.new("Weld")
			slide.Name = "DoorSlide"
			slide.C0 = rest
			slide.Part0, slide.Part1 = carRoot, leaf
			slide.Parent = leaf
			leaf.Anchored = false
			local shift = carRoot.CFrame:VectorToObjectSpace(home:VectorToWorldSpace(travel))
			table.insert(doors, GlideRig.new(slide, CFrame.identity, shift, false, rest))
		end
	end
	for _, part in car:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Anchored
			and part ~= carRoot
			and part ~= harness
			and not doorParts[part]
		then
			weldTo(carRoot, part)
		end
	end
	local carRig = GlideRig.new(carRoot, home, lift, false, home:ToObjectSpace(carRoot.CFrame))
	local harnessRig = GlideRig.new(harness, home, lift, false, home:ToObjectSpace(harness.CFrame))
	local seats = Shape.Numbered(car, "Seat")
	local cableTop = Shape.At(head, "Cable")
	local cableCar = Shape.At(car, "Cable")
	local boarding = if Shape.Attachment(base, "Boarding")
		then Shape.At(base, "Boarding")
		else place * CFrame.new(0, 1, -17)
	local beam = Instance.new("Beam")
	beam.Name = "Cable"
	local cableLow = attach(frame, "CableCar", cableCar)
	local cableHigh = attach(Shape.Root(head), "CableHead", cableTop)
	beam.Attachment0 = cableLow
	beam.Attachment1 = cableHigh
	beam.Color = ColorSequence.new(colors.Dark)
	beam.Width0, beam.Width1 = 0.3, 0.3
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Parent = frame
	local snag = Shape.Part(
		base,
		"CableHit",
		Vector3.new(1.4, 10, 1.4),
		root.CFrame:ToObjectSpace(CFrame.new(cableTop.Position - Vector3.yAxis * 5)),
		colors.Dark,
		nil,
		false
	)
	snag.Transparency = 1
	snag.CanQuery = true

	local function fitCable()
		local low, high = cableLow.WorldPosition, cableHigh.WorldPosition
		snag.Size = Vector3.new(1.4, math.max((high - low).Magnitude, 1), 1.4)
		snag.CFrame = CFrame.new((low + high) / 2) * root.CFrame.Rotation
	end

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
	local inside: ProximityPrompt
	local leaveCabin: ProximityPrompt
	local selfJump: ProximityPrompt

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

	local function playerSeat(player: Player): number?
		for index, rider in riders do
			if rider.Player == player then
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
		inside.Enabled = false
		leaveCabin.Enabled = false
		selfJump.Enabled = false
		for _, rider in riders do
			if rider.Player then
				inside.Enabled = control.Enabled
				leaveCabin.Enabled = phase == "Idle"
				selfJump.Enabled = selfJump.Enabled or (phase == "Falling" and rider.Grade == nil)
			end
		end
		inside.ActionText = control.ActionText
		for index, prompt in jumps do
			local rider = riders[index]
			prompt.Enabled = phase == "Falling" and rider ~= nil and rider.Grade == nil
		end
	end

	local function swingDoors(open: number)
		for _, rig in doors do
			GlideRig.Play(rig, { Glide.Ease("SineInOut", doorTime, GlideRig.Value(rig), open) })
		end
	end

	local function settleDoors(open: number)
		for _, rig in doors do
			GlideRig.Apply(rig, open)
		end
	end

	local function moveCar(segment: Glide.Segment)
		GlideRig.Play(carRig, { segment }, carSync)
		GlideRig.Play(harnessRig, { segment }, carSync)
	end

	local function ground()
		GlideRig.Snap(carRig, 0)
		GlideRig.Snap(harnessRig, 0)
		for _, rig in doors do
			GlideRig.Snap(rig, 1)
		end
	end

	local function park()
		ground()
		beam.Enabled = true
		if wheel then
			GlideRig.Snap(wheel, 0)
		end
	end

	local function pause(current: number, mode: string, duration: number): boolean
		task.wait(duration)
		return current == token and phase == mode and car.Parent ~= nil
	end

	local function travel(current: number, mode: string, target: number, duration: number): boolean
		local from = GlideRig.Value(carRig)
		moveCar(Glide.Ease("SineInOut", duration, from, target))
		if wheel then
			local angle = GlideRig.Value(wheel)
			local turn = math.deg((target - from) / 1.79)
			GlideRig.Play(wheel, { Glide.Ease("SineInOut", duration, angle, angle + turn) })
		end
		return pause(current, mode, duration)
	end

	local unseat: (number) -> ()
	local function board(dummy: Model)
		local index = freeSeat()
		local body = dummy:FindFirstChild("HumanoidRootPart")
		local humanoid = dummy:FindFirstChildOfClass("Humanoid")
		local torso = Crowd.Torso(dummy)
		if
			not index
			or phase ~= "Idle"
			or not dummy.Parent
			or not body
			or not body:IsA("BasePart")
			or not humanoid
			or not torso
		then
			return
		end
		local standing = humanoid.HipHeight + body.Size.Y / 2
		local target = seats[index] * CFrame.new(0, standing, 0) * body.CFrame:ToObjectSpace(torso.CFrame)
		local release = Crowd.Strap(context, dummy, harness, harness.CFrame:ToObjectSpace(target), false)
		local function remove()
			local rider = riders[index]
			if rider and rider.Model == dummy then
				unseat(index)
				refresh()
			end
		end
		local mode = dummy:GetAttributeChangedSignal("Mode"):Connect(function()
			local value = dummy:GetAttribute("Mode")
			if value == "Held" or value == "Dead" then
				remove()
			end
		end)
		local deleting = dummy.Destroying:Connect(remove)
		riders[index] = {
			Seat = index,
			Model = dummy,
			Player = nil,
			Release = function()
				mode:Disconnect()
				deleting:Disconnect()
				release()
			end,
			Grade = nil,
			By = nil,
		}
		Crowd.Hold(context, dummy, "Elevator")
		Crowd.Caption(dummy, "Going up?")
		Crowd.Say(context, dummy, "Queue")
		jumps[index].ObjectText = npcs:DisplayName(dummy) or ("Rider " .. index)
		refresh()
	end

	unseat = function(index: number)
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
		Sfx.Play(context, root, "World", "Rise", nil, 0.8)
		if not travel(current, "Lowering", 0, rise / 10) then
			return
		end
		swingDoors(1)
		if not pause(current, "Lowering", doorTime) then
			return
		end
		park()
		for index in riders do
			unseat(index)
		end
		phase = "Idle"
		fitCable()
		Crowd.Caption(car, "Ground floor. Nobody jumped.")
		refresh()
	end

	local function goUp(player: Player)
		if phase ~= "Idle" or count() == 0 then
			return
		end
		token += 1
		local current = token
		operator = player
		fetching = false
		stunt(player, "Elevator")
		phase = "Closing"
		refresh()
		Motion.Turn(lever, 26)
		task.delay(0.6, function()
			if current == token then
				Motion.Park(lever)
			end
		end)
		Sfx.Play(context, root, "World", "EngineStart")
		Crowd.Caption(car, "Next stop: the top!")
		Crowd.Seen(context, root.Position, "Toy", 90)
		swingDoors(0)
		if not pause(current, "Closing", doorTime) then
			return
		end
		settleDoors(0)
		phase = "Rising"
		refresh()
		Sfx.Play(context, root, "World", "Rise")
		if not travel(current, "Rising", rise, riseSeconds) then
			return
		end
		phase = "Top"
		fitCable()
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
	end

	local function pressedAt(player: Player): number
		return os.clock() - math.min(player:GetNetworkPing() / 2, 0.2)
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
			if dummy then
				Crowd.Caption(dummy, "Too early...")
				Crowd.Say(context, dummy, "OhNo")
			else
				Crowd.Caption(car, "Too early...")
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
		ground()
		local at = floor.Position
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
		local from, speed = GlideRig.Value(carRig), GlideRig.Rate(carRig)
		phase = "Falling"
		operator = by or operator
		beam.Enabled = false
		local gravity = workspace.Gravity
		local fall = math.max(0.03, (speed + math.sqrt(speed * speed + 2 * gravity * from)) / gravity)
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
		if wheel then
			GlideRig.Play(wheel, { Glide.Hold(0, GlideRig.Value(wheel)) })
		end
		moveCar(Glide.Fall(fall, from, 0, speed))
		task.delay(fall, function()
			if car.Parent then
				crash(current)
			end
		end)
	end

	local function seatPlayer(player: Player)
		local index = freeSeat()
		local character = player.Character
		local body = Crowd.Root(player)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			phase ~= "Idle"
			or not index
			or not character
			or not body
			or not humanoid
			or playerSeat(player)
			or character:GetAttribute("RocketRiding") == true
			or not TowerAccess.PlayerNear(player, boarding, 17)
		then
			return
		end
		local settings: { [BasePart]: { Collide: boolean, Massless: boolean } } = {}
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") then
				settings[part] = { Collide = part.CanCollide, Massless = part.Massless }
				part.CanCollide, part.Massless = false, true
			end
		end
		character:SetAttribute("ElevatorRiding", true)
		local auto, evaluate = humanoid.AutoRotate, humanoid.EvaluateStateMachine
		humanoid.AutoRotate, humanoid.EvaluateStateMachine = false, false
		local standing = (humanoid.HipHeight + body.Size.Y / 2)
		character:PivotTo(
			seats[index] * CFrame.new(0, standing, 0) * body.CFrame:ToObjectSpace(character:GetPivot())
		)
		local weld = Instance.new("WeldConstraint")
		weld.Name = "ElevatorHarness"
		weld.Part0 = harness
		weld.Part1 = body
		weld.Parent = body
		local function leave()
			local rider = riders[index]
			if rider and rider.Player == player then
				unseat(index)
				refresh()
			end
		end
		local death = humanoid.Died:Connect(leave)
		local removing = player.CharacterRemoving:Connect(function(leaving)
			if leaving == character then
				leave()
			end
		end)
		riders[index] = {
			Seat = index,
			Model = nil,
			Player = player,
			Release = function()
				death:Disconnect()
				removing:Disconnect()
				weld:Destroy()
				for part, saved in settings do
					if part.Parent then
						part.CanCollide, part.Massless = saved.Collide, saved.Massless
					end
				end
				humanoid.AutoRotate, humanoid.EvaluateStateMachine = auto, evaluate
				character:SetAttribute("ElevatorRiding", nil)
				if body.Parent and body:CanSetNetworkOwnership() then
					body:SetNetworkOwnershipAuto()
				end
			end,
			Grade = nil,
			By = player,
		}
		jumps[index].ObjectText = player.DisplayName
		refresh()
	end

	local function fetch(player: Player)
		if
			phase ~= "Idle"
			or fetching
			or not freeSeat()
			or not TowerAccess.PlayerNear(player, boarding, 17)
		then
			return
		end
		fetching = true
		refresh()
		local current = token
		Crowd.Fetch(context, {
			At = boarding,
			Walk = boarding.Position + boarding.LookVector * 5,
			Near = 8,
			Owner = base,
			IsCurrent = function()
				return current == token and phase == "Idle"
			end,
			Board = function(dummy: Model)
				fetching = false
				board(dummy)
				refresh()
			end,
			Fail = function()
				fetching = false
				refresh()
			end,
		})
	end

	local controlMarker = Shape.Attachment(base, "Control") or root
	local controlAt = Shape.At(base, "Control")
	local function operate(player: Player)
		if phase == "Idle" then
			goUp(player)
		elseif phase == "Rising" or phase == "Top" then
			local current = token
			Motion.Turn(lever, -26)
			task.delay(0.6, function()
				if current == token then
					Motion.Park(lever)
				end
			end)
			cut(player)
		end
	end
	control = Shape.Prompt(controlMarker, "Send it up", "Express lift", 0.3, 14, function(player: Player)
		if TowerAccess.PlayerNear(player, controlAt, 16) then
			operate(player)
		end
	end)
	send = Shape.Prompt(
		attach(root, "Send", boarding * CFrame.new(-3, 1.5, -1)),
		"Send a rider",
		"Express lift",
		0.3,
		6,
		fetch
	)
	ride = Shape.Prompt(
		attach(root, "Ride", boarding * CFrame.new(3, 1.5, -1)),
		"Ride the lift",
		"Express lift",
		0.3,
		6,
		seatPlayer
	)
	inside = Shape.Prompt(
		Shape.Marker(car, "CabinControl", CFrame.new(0, 2.5, 1)),
		"Send it up",
		"Lift cabin",
		0.3,
		9,
		function(player)
			if playerSeat(player) then
				operate(player)
			end
		end
	)
	leaveCabin = Shape.Prompt(
		Shape.Marker(car, "CabinExit", CFrame.new(0, 2.5, 1)),
		"Leave lift",
		"Lift cabin",
		0,
		9,
		function(player)
			local index = playerSeat(player)
			if phase == "Idle" and index then
				unseat(index)
				refresh()
			end
		end
	)
	leaveCabin.KeyboardKeyCode = Enum.KeyCode.Q
	leaveCabin.GamepadKeyCode = Enum.KeyCode.DPadUp
	leaveCabin.UIOffset = Vector2.new(0, 72)
	selfJump = Shape.Prompt(
		Shape.Marker(car, "CabinJump", CFrame.new(0, 2.5, 1)),
		"Jump!",
		"Lift cabin",
		0,
		9,
		function(player)
			local index = playerSeat(player)
			if index then
				judge(index, pressedAt(player), player)
			end
		end
	)
	for index = 1, #seats do
		local spot = attach(root, "Jump" .. index, boarding * CFrame.new(-6 + (index - 1) * 4, 1.5, -1))
		local prompt = Shape.Prompt(spot, "Jump!", "Rider " .. index, 0, 26, function(player: Player)
			if TowerAccess.PlayerNear(player, spot.WorldCFrame, 28) then
				judge(index, pressedAt(player), player)
			end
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
	park()
	fitCable()
	refresh()

	local function reset()
		token += 1
		fetching = false
		park()
		for index in table.clone(riders) do
			unseat(index)
		end
		Motion.Park(lever)
		phase = "Idle"
		fitCable()
		refresh()
	end

	local function stop()
		reset()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	local function kept(by: Player?): { Model }?
		local models: { Model } = {}
		local ridden = false
		for _, rider in riders do
			if rider.Model then
				table.insert(models, rider.Model)
			elseif rider.Player ~= by then
				ridden = true
			end
		end
		return if ridden then models else nil
	end

	return { Name = zone.Name, Model = base, Reset = reset, Stop = stop, Kept = kept }
end

return Elevator
