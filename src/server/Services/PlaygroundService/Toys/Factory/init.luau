--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
local Drive = require(script.Drive)
local Pieces = require(script.Pieces)

type Station = {
	Name: string,
	Z: number,
	Half: number,
	Active: boolean,
	Model: Model?,
	Lever: Controls.Control?,
}

local Factory = {}

local startZ = Drive.Start
local beltSpeed = 8
local runSeconds = 60
local stampEvery = 1.5
local tipperZ = Drive.Finish - 6.3
local limbs = {
	"LeftHand",
	"RightHand",
	"LeftLowerArm",
	"RightLowerArm",
	"LeftFoot",
	"RightFoot",
	"LeftLowerLeg",
	"RightLowerLeg",
	"LeftUpperArm",
	"RightUpperArm",
	"LeftUpperLeg",
	"RightUpperLeg",
	"Head",
}
local paints = {
	Color3.fromRGB(235, 70, 70),
	Color3.fromRGB(70, 150, 240),
	Color3.fromRGB(250, 200, 50),
	Color3.fromRGB(90, 200, 110),
	Color3.fromRGB(240, 120, 200),
	Color3.fromRGB(250, 140, 40),
}

local function nearestLimb(body: Model, point: Vector3): BasePart?
	local best: BasePart? = nil
	local gap = 7
	for _, name in limbs do
		local part = body:FindFirstChild(name)
		if part and part:IsA("BasePart") and part:GetAttribute("Severed") ~= true then
			local distance = (part.Position - point).Magnitude
			if distance < gap then
				best, gap = part, distance
			end
		end
	end
	return best
end

local function xray(context: Types.Context, body: Model): (string, number)
	local state = context.Services.NpcService:Body(body)
	if not state then
		return "X-RAY: no signal", -1
	end
	local broken, missing, mask = 0, 0, 0
	for index, name in Body.Limbs do
		local limb = state.Limbs[name]
		local severity = 0
		if limb.Severed then
			missing += 1
			severity = 2
		elseif limb.Broken then
			broken += 1
			severity = 1
		end
		mask = bit32.bor(mask, bit32.lshift(severity, (index - 1) * 2))
	end
	if broken == 0 and missing == 0 then
		return "X-RAY: all clear", mask
	end
	return `X-RAY: {broken} broken, {missing} missing`, mask
end

local function linkRam(model: Model, rig: GlideRig.Rig, pivot: Weld, rest: CFrame)
	local ram = Shape.Find(model, "Ram")
	local foot = Shape.Attachment(model, "RamFoot")
	local mount = Shape.Attachment(model, "RamMount")
	if not ram or not foot or not mount then
		return
	end
	local frame = Shape.Root(model).CFrame
	local anchor = foot.WorldPosition
	local stroke = rest:PointToObjectSpace(frame:PointToObjectSpace(mount.WorldPosition))
	local size = ram.Size
	local function align()
		local endPoint = frame * (pivot.C0 * stroke)
		local delta = endPoint - anchor
		ram.Size = Vector3.new(size.X, delta.Magnitude, size.Z)
		ram.CFrame = CFrame.fromMatrix(anchor:Lerp(endPoint, 0.5), frame.RightVector, delta.Unit)
	end
	pivot:GetPropertyChangedSignal("C0"):Connect(align)
	align()
	GlideRig.Ram(rig, ram, anchor, stroke, frame)
end

function Factory.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local flow = base.LookVector
	local line = Shape.Model(zone.Name, base)
	local belt, width = Drive.Build(context, base, line)
	local start = base * CFrame.new(0, Drive.Height, startZ - 2)

	local stations: { Station } = {
		{ Name = "Stamp", Z = 62, Half = 3.5, Active = true, Model = nil, Lever = nil },
		{ Name = "Roller", Z = 44, Half = 2.6, Active = true, Model = nil, Lever = nil },
		{ Name = "Saw", Z = 26, Half = 3, Active = true, Model = nil, Lever = nil },
		{ Name = "Paint", Z = 2, Half = 7, Active = true, Model = nil, Lever = nil },
		{ Name = "Xray", Z = -25.1, Half = 3, Active = true, Model = nil, Lever = nil },
	}
	local kitNames: { [string]: string } = {
		Stamp = "StampStation",
		Roller = "RollerStation",
		Saw = "SawStation",
		Paint = "PaintBooth",
		Xray = "XrayArch",
	}
	local builders: { [string]: (Model) -> () } = {
		Stamp = Pieces.StampStation,
		Roller = Pieces.RollerStation,
		Saw = Pieces.SawStation,
		Paint = Pieces.PaintBooth,
		Xray = Pieces.XrayArch,
	}
	local byName: { [string]: Station } = {}
	for _, station in stations do
		station.Model = Shape.Spawn(
			context,
			kitNames[station.Name],
			base * CFrame.new(0, 0, station.Z),
			line,
			builders[station.Name]
		)
		byName[station.Name] = station
	end
	local stampModel = byName.Stamp.Model :: Model
	local head = Motion.Group(stampModel, { "Head" })
	local stampRoot = Shape.Root(stampModel)
	local bottom = head.Primary.Position.Y - head.Primary.Size.Y * 0.5
	local stampRange = math.clamp(
		bottom - (base.Position.Y + Drive.Height + 0.08),
		0,
		head.Primary:GetAttribute("Range") :: number? or 5.6
	)
	local stampJoint = Instance.new("Weld")
	stampJoint.Name = "StampStroke"
	stampJoint.C0 = stampRoot.CFrame:ToObjectSpace(head.Pivot)
	stampJoint.C1 = head.Primary.CFrame:ToObjectSpace(head.Pivot)
	stampJoint.Part0, stampJoint.Part1 = stampRoot, head.Primary
	stampJoint.Parent = head.Primary
	for _, part in head.Parts do
		part.Anchored = false
	end
	local stampRest = stampJoint.C0
	local stampRig = GlideRig.new(stampJoint, CFrame.identity, -Vector3.yAxis, false, stampRest)
	linkRam(stampModel, stampRig, stampJoint, stampRest)
	local function parkStamp()
		GlideRig.Snap(stampRig, 0)
	end
	local roller = Motion.Group(byName.Roller.Model :: Model, { "Roller" })
	for _, part in roller.Parts do
		part.CanCollide, part.CanQuery = false, false
	end
	local sawModel = byName.Saw.Model :: Model
	local bladeMesh = Shape.Need(sawModel, "Blade")
	local bladeBottom = bladeMesh.Position.Y - bladeMesh.Size.Y * 0.5
	local raisedBlade = math.max(0, base.Position.Y + Drive.Height + 0.17 - bladeBottom)
	bladeMesh.CFrame += Vector3.yAxis * raisedBlade
	local blade = Motion.Group(sawModel, { "Blade" })
	local rollerLocal = base:PointToObjectSpace(roller.Pivot.Position)
	local bladeLocal = base:PointToObjectSpace(blade.Pivot.Position)
	local rollerRadius = math.min(roller.Primary.Size.Y, roller.Primary.Size.Z) * 0.5
	local bladeRadius = math.max(blade.Primary.Size.Y, blade.Primary.Size.Z) * 0.5
	local rollerRig = GlideRig.Group(roller, true)
	local bladeRig = GlideRig.Group(blade, true)
	local xrayModel = byName.Xray.Model :: Model
	xrayModel:SetAttribute("ScanEnabled", true)
	CollectionService:AddTag(xrayModel, "FactoryXray")
	local tipperModel = Shape.Spawn(context, "Tipper", base * CFrame.new(0, 0, tipperZ), line, Pieces.Tipper)
	local plate = Motion.Group(tipperModel, { "Plate" })
	local tipRange = plate.Primary:GetAttribute("Range") :: number? or 50
	local plateRoot = Shape.Root(tipperModel)
	local joint = Instance.new("Weld")
	joint.Name = "TipperPivot"
	joint.Part0, joint.Part1 = plateRoot, plate.Primary
	joint.C0 = plateRoot.CFrame:ToObjectSpace(plate.Pivot)
	joint.C1 = plate.Primary.CFrame:ToObjectSpace(plate.Pivot)
	joint.Parent = plate.Primary
	for _, part in plate.Parts do
		part.Anchored = false
	end
	local plateRest = joint.C0
	local plateRig = GlideRig.Joint(joint, Vector3.xAxis, true)
	linkRam(tipperModel, plateRig, joint, plateRest)
	local bin = base * CFrame.new(0, 0, tipperZ - 11.5)
	Shape.Spawn(context, "Skip", bin, line, Pieces.Skip)
	local sound = belt
	local propQuery = OverlapParams.new()
	propQuery.FilterType = Enum.RaycastFilterType.Include
	propQuery.FilterDescendantsInstances = { context.Root }
	propQuery.MaxParts = 32

	local token = 0
	local loadToken = 0
	local running = false
	local fetching = false
	local launchMode = false
	local operator: Player? = nil
	local used: { [number]: boolean } = {}
	local cooldown: { [Instance]: number } = {}
	local painted: { [Model]: boolean } = {}
	local scanned: { [Model]: boolean } = {}
	local riders: { [Model]: boolean } = {}
	local job: Types.Job? = nil
	local tipAt = -math.huge
	local control: Controls.Control

	local function ready(key: Instance, seconds: number): boolean
		local now = os.clock()
		if (cooldown[key] or 0) > now then
			return false
		end
		cooldown[key] = now + seconds
		return true
	end

	local function knock(player: Player, source: string)
		local side = base.RightVector * (if context.Random:NextNumber() > 0.5 then 1 else -1)
		Crowd.Knock(context, player, side * 22 + Vector3.yAxis * 12, source)
	end

	local function setBelts(on: boolean)
		local speed = if on then beltSpeed else 0
		belt.AssemblyLinearVelocity = flow * speed
		line:SetAttribute("BeltSpeed", speed)
		Sfx.Loop(context, sound, "World", "Motor", on, 0.8)
	end

	local function onLine(position: Vector3): Vector3?
		local at = base:PointToObjectSpace(position)
		if
			math.abs(at.X) <= width / 2 + 0.25
			and at.Y >= Drive.Height - 0.15
			and at.Y < Drive.Height + 5.2
		then
			return at
		end
		return nil
	end

	local function accessible(body: Model): boolean
		local owner = context.Busy[body]
		return body.Parent ~= nil
			and (owner == nil or owner == "Factory")
			and body:GetAttribute("Mode") ~= "Held"
	end

	local function release(body: Model)
		riders[body] = nil
		if context.Busy[body] == "Factory" then
			Crowd.Free(context, body)
		end
	end

	local function stamp(run: number)
		if run ~= token or not byName.Stamp.Active then
			return
		end
		GlideRig.Play(stampRig, {
			Glide.Ease("QuadIn", 0.20, GlideRig.Value(stampRig), stampRange),
			Glide.Hold(0.11, stampRange),
			Glide.Ease("SineOut", 0.32, stampRange, 0),
		})
		task.delay(0.20, function()
			if run ~= token or not byName.Stamp.Active then
				return
			end
			local bed = base * CFrame.new(0, 5.52, byName.Stamp.Z)
			local models, people = Crowd.Query(context, bed, Vector3.new(5.4, 3.8, 5.6), true)
			for index, body in models do
				local torso = Crowd.Torso(body)
				if torso and index <= 4 and accessible(body) and onLine(torso.Position) then
					Crowd.Hurt(context, body, torso, Body.Crush, 22, Vector3.zero, operator)
					Crowd.Caption(body, "Stamped!")
					Crowd.Say(context, body, "Hurt")
				end
			end
			for _, player in people do
				local root = Crowd.Root(player)
				if root and onLine(root.Position) then
					knock(player, "Factory")
				end
			end
			Crowd.Shake(context, bed.Position, 0.3)
			Crowd.Fx(context, Wire.Dust, bed.Position - Vector3.yAxis, Vector3.yAxis, 5)
			Sfx.Play(context, head.Primary, "World", "Press")
		end)
	end

	local dump = base * CFrame.new(0, Drive.Height + 2.4, tipperZ - 0.55)
	local dumpSize = Vector3.new(width, 4.9, 9.1)
	local function isOnPlate(position: Vector3): boolean
		local at = onLine(position)
		return at ~= nil and math.abs(at.Z - tipperZ + 0.55) < 4.9
	end

	local function discharge(position: Vector3): Vector3
		if launchMode then
			return flow * 45 + Vector3.yAxis * 35
		end
		local target = bin.Position + Vector3.yAxis * 2.9
		local flightTime = 0.50
		return (target - position) / flightTime + Vector3.yAxis * (workspace.Gravity * flightTime / 2)
	end

	local function tip()
		if os.clock() - tipAt < 1.9 then
			return
		end
		local models, people = Crowd.Query(context, dump, dumpSize, true)
		local loose: { [BasePart]: boolean } = {}
		for _, part in workspace:GetPartBoundsInBox(dump, dumpSize, propQuery) do
			local root = part.AssemblyRootPart
			if root and not root.Anchored and not root:IsDescendantOf(line) and isOnPlate(root.Position) then
				loose[root] = true
			end
		end
		local usedPlate = next(loose) ~= nil
		for index, body in models do
			local torso = Crowd.Torso(body)
			if torso and index <= 6 and accessible(body) and isOnPlate(torso.Position) then
				usedPlate = true
				release(body)
				Crowd.Launch(
					context,
					body,
					discharge(torso.Position),
					operator,
					if launchMode then "Factory" else nil,
					true
				)
				if launchMode then
					Crowd.Caption(body, "Shipped express!")
					Crowd.Say(context, body, "Flying")
				else
					Crowd.Caption(body, "Binned")
					Crowd.Say(context, body, "Dizzy")
				end
			end
		end
		for _, player in people do
			local root = Crowd.Root(player)
			if root and isOnPlate(root.Position) then
				usedPlate = Crowd.Knock(context, player, discharge(root.Position), "Tipper") or usedPlate
			end
		end
		if not usedPlate then
			return
		end
		for root in loose do
			local combat = context.Services.CombatService
			local delta = discharge(root.Position) - root.AssemblyLinearVelocity
			combat.Hits.Prop(combat:Context(), root, root.Position, delta * 40, 0, nil)
		end
		tipAt = os.clock()
		GlideRig.Play(plateRig, {
			Glide.Ease("QuadOut", 0.46, GlideRig.Value(plateRig), -tipRange),
			Glide.Hold(0.36, -tipRange),
			Glide.Ease("SineInOut", 0.58, -tipRange, 0),
		})
		Sfx.Play(context, plate.Primary, "World", "Hydraulic")
	end

	local function rollerContact(at: Vector3): boolean
		return Vector2.new(at.Y - rollerLocal.Y, at.Z - rollerLocal.Z).Magnitude <= rollerRadius + 0.8
	end

	local function bladeContact(at: Vector3, allowance: number): boolean
		return math.abs(at.X - bladeLocal.X) <= allowance
			and Vector2.new(at.Y - bladeLocal.Y, at.Z - bladeLocal.Z).Magnitude <= bladeRadius + allowance
	end

	local function process(body: Model, at: Vector3)
		local torso = Crowd.Torso(body)
		if not torso then
			return
		end
		local press = byName.Roller
		local saw = byName.Saw
		local paint = byName.Paint
		local scan = byName.Xray
		if press.Active and rollerContact(at) and ready(body, 0.8) then
			Crowd.Hurt(context, body, torso, Body.Crush, 10, Vector3.zero, operator)
			Crowd.Caption(body, "Rolled flat!")
			Crowd.Fx(context, Wire.Thud, torso.Position, Vector3.yAxis, 20)
			Sfx.Play(context, torso, "Hit", "Squish1")
		elseif saw.Active and math.abs(at.Z - saw.Z) < saw.Half then
			local point = base:PointToWorldSpace(Vector3.new(bladeLocal.X, Drive.Height + 0.22, bladeLocal.Z))
			local limb = nearestLimb(body, point)
			if limb and bladeContact(base:PointToObjectSpace(limb.Position), 0.38) and ready(body, 1.2) then
				Crowd.Hurt(context, body, limb, Body.Tear, 40, Vector3.zero, operator)
				Crowd.Caption(body, "Sawn!")
				Crowd.Say(context, body, "Hurt")
				Crowd.Fx(context, Wire.Gush, limb.Position, Vector3.yAxis, 4)
				Sfx.Play(context, limb, "Goo", "Sever")
			end
		elseif paint.Active and math.abs(at.Z - paint.Z) < paint.Half and not painted[body] then
			painted[body] = true
			local color = paints[context.Random:NextInteger(1, #paints)]
			for _, part in body:GetChildren() do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					part.Color = color
				end
			end
			body:SetAttribute("Paint", color)
			Crowd.Caption(body, "Fresh coat!")
			Crowd.Fx(context, Wire.Confetti, torso.Position, Vector3.yAxis, 6)
			Sfx.Play(context, torso, "World", "Hiss")
		elseif scan.Active and math.abs(at.Z - scan.Z) < scan.Half and not scanned[body] then
			scanned[body] = true
			body:SetAttribute("Xray", workspace:GetServerTimeNow())
			local result, injuries = xray(context, body)
			xrayModel:SetAttribute("ScanMask", injuries)
			xrayModel:SetAttribute("ScanSummary", result)
			Crowd.Caption(xrayModel, result)
			Sfx.Play(context, Shape.Root(xrayModel), "UI", "Scan")
		end
	end

	local function stop()
		token += 1
		loadToken += 1
		running = false
		fetching = false
		tipAt = -math.huge
		Jobs.Stop(job)
		job = nil
		setBelts(false)
		parkStamp()
		GlideRig.Snap(rollerRig, 0)
		GlideRig.Snap(bladeRig, 0)
		GlideRig.Snap(plateRig, 0)
		Sfx.Loop(context, blade.Primary, "World", "Saw", false)
		for body in riders do
			release(body)
		end
		table.clear(riders)
		table.clear(cooldown)
		table.clear(painted)
		table.clear(scanned)
		control.Enable(true)
	end

	local function run(player: Player?)
		if running then
			return
		end
		running = true
		operator = player
		control.Enable(false)
		if player and not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Factory")
		end
		token += 1
		local current = token
		Crowd.Caption(line, "Line starting")
		Sfx.Play(context, sound, "World", "Alarm")
		for beep = 0, 2 do
			task.delay(beep * 0.35, function()
				if current == token then
					Sfx.Play(context, sound, "Blast", "Beep")
				end
			end)
		end
		Crowd.Seen(context, start.Position, "Toy", 80)
		task.delay(1.1, function()
			if current ~= token then
				return
			end
			setBelts(true)
			if byName.Roller.Active then
				GlideRig.Spin(rollerRig, 5)
			end
			if byName.Saw.Active then
				GlideRig.Spin(bladeRig, 30)
				Sfx.Loop(context, blade.Primary, "World", "Saw", true)
			end
			local elapsed, clock = 0, 0
			local whole = base * CFrame.new(0, 6, startZ - 88)
			job = Jobs.Every(context, "Factory", 0.2, function(dt: number)
				if current ~= token then
					return false
				end
				elapsed += dt
				clock += dt
				if clock >= stampEvery then
					clock = 0
					stamp(current)
				end
				local models, people = Crowd.Query(context, whole, Vector3.new(width + 1, 6, 176), true)
				for index, body in models do
					local torso = Crowd.Torso(body)
					local at = if torso then onLine(torso.Position) else nil
					if at and index <= 12 and accessible(body) then
						process(body, at)
					end
				end
				for body in riders do
					local torso = Crowd.Torso(body)
					if not torso or not accessible(body) or not onLine(torso.Position) then
						release(body)
					end
				end
				for _, person in people do
					local rootPart = Crowd.Root(person)
					local at = if rootPart then onLine(rootPart.Position) else nil
					if at then
						local saw, roll = byName.Saw, byName.Roller
						if (saw.Active and bladeContact(at, 0.9)) or (roll.Active and rollerContact(at)) then
							local character = person.Character
							if character and ready(character, 1.5) then
								knock(person, "Factory")
							end
						end
					end
				end
				tip()
				if elapsed >= runSeconds then
					Crowd.Caption(line, "Shift over")
					stop()
					return false
				end
				return true
			end)
		end)
	end

	local function load(player: Player)
		if fetching then
			return
		end
		fetching = true
		loadToken += 1
		local request = loadToken
		operator = player
		Crowd.Fetch(context, {
			At = start,
			Walk = (base * CFrame.new(-9, 0, startZ - 4)).Position,
			Near = 6,
			Owner = line,
			IsCurrent = function()
				return fetching and loadToken == request
			end,
			CanBoard = accessible,
			Board = function(dummy: Model)
				fetching = false
				dummy:PivotTo(
					CFrame.new(start.Position + Vector3.yAxis * 1.5)
						* base.Rotation
						* CFrame.Angles(-math.pi / 2, 0, 0)
				)
				context.Services.NpcService:Ragdoll(dummy, 70)
				Crowd.Hold(context, dummy, "Factory")
				riders[dummy] = true
				Crowd.Caption(dummy, "Clocking in")
				Crowd.Say(context, dummy, "Scared")
				if not running then
					run(player)
				end
			end,
			Fail = function()
				fetching = false
			end,
		})
	end

	control = Controls.Add(
		context,
		"Button",
		base * CFrame.new(9, 0, startZ - 2),
		"Start line",
		"Factory",
		0.3,
		run
	)
	local loadMarker = Shape.Marker(line, "Load", base:ToObjectSpace(start))
	Shape.Prompt(loadMarker, "Load a dummy", "Factory", 0.3, 16, load)

	for _, station in stations do
		local lever: Controls.Control
		lever = Controls.Add(
			context,
			"Lever",
			base * CFrame.new(-10.5, 0, station.Z) * CFrame.Angles(0, math.pi / 2, 0),
			`Bypass {station.Name}`,
			"Factory",
			0.2,
			function()
				station.Active = not station.Active
				lever.Prompt.ActionText = if station.Active
					then `Bypass {station.Name}`
					else `Enable {station.Name}`
				Crowd.Caption(lever.Model, `{station.Name}: {if station.Active then "ON" else "BYPASSED"}`)
				if station.Name == "Xray" then
					xrayModel:SetAttribute("ScanEnabled", station.Active)
				end
				if not station.Active then
					if station.Name == "Stamp" then
						parkStamp()
					elseif station.Name == "Saw" then
						GlideRig.Snap(bladeRig, 0)
						Sfx.Loop(context, blade.Primary, "World", "Saw", false)
					elseif station.Name == "Roller" then
						GlideRig.Snap(rollerRig, 0)
					end
				elseif running then
					if station.Name == "Saw" then
						GlideRig.Spin(bladeRig, 30)
						Sfx.Loop(context, blade.Primary, "World", "Saw", true)
					elseif station.Name == "Roller" then
						GlideRig.Spin(rollerRig, 5)
					end
				end
			end
		)
		station.Lever = lever
	end
	local mode: Controls.Control
	mode = Controls.Add(
		context,
		"Lever",
		base * CFrame.new(-8, 0, tipperZ) * CFrame.Angles(0, math.pi / 2, 0),
		"Tipper: launch",
		"Factory",
		0.2,
		function()
			launchMode = not launchMode
			mode.Prompt.ActionText = if launchMode then "Tipper: bin" else "Tipper: launch"
			Crowd.Caption(mode.Model, if launchMode then "Tipper: LAUNCH" else "Tipper: BIN")
		end
	)

	local function reset()
		stop()
		fetching = false
		launchMode = false
		xrayModel:SetAttribute("ScanEnabled", true)
		xrayModel:SetAttribute("ScanMask", nil)
		xrayModel:SetAttribute("ScanSummary", nil)
		mode.Prompt.ActionText = "Tipper: launch"
		for _, station in stations do
			station.Active = true
			local lever = station.Lever
			if lever then
				lever.Prompt.ActionText = `Bypass {station.Name}`
			end
		end
	end

	line.Parent = context.Root
	return { Name = zone.Name, Model = line, Reset = reset, Stop = stop }
end

return Factory
