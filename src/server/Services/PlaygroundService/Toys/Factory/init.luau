--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)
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

local tile = 16.3
local tiles = 9
local startZ = 84
local beltSpeed = 8
local runSeconds = 60
local stampEvery = 1.5
local tipperZ = startZ - tile * tiles - 6.3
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

local function xray(context: Types.Context, body: Model): string
	local state = context.Services.NpcService:Body(body)
	if not state then
		return "X-RAY: no signal"
	end
	local broken, missing = 0, 0
	for _, limb in state.Limbs do
		if limb.Severed then
			missing += 1
		elseif limb.Broken then
			broken += 1
		end
	end
	if broken == 0 and missing == 0 then
		return "X-RAY: all clear"
	end
	return `X-RAY: {broken} broken, {missing} missing`
end

function Factory.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local base = Shape.Place(context, zone)
	local flow = base.LookVector
	local line = Instance.new("Model")
	line.Name = zone.Name
	line.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	line.Parent = context.Root
	local belts: { BasePart } = {}
	local kit = context.Kit
	if kit and kit.Has("Conveyor") then
		for index = 0, tiles - 1 do
			local at = base * CFrame.new(0, 0, startZ - tile / 2 - tile * index)
			local piece = Shape.Spawn(context, "Conveyor", at, line, Pieces.Conveyor(tile))
			table.insert(belts, Shape.Need(piece, "Belt"))
		end
	else
		local length = tile * tiles
		local at = base * CFrame.new(0, 0, startZ - length / 2)
		local piece = Shape.Spawn(context, "Conveyor", at, line, Pieces.Conveyor(length))
		table.insert(belts, Shape.Need(piece, "Belt"))
	end
	local start = base * CFrame.new(0, 3.6, startZ - 2)

	local stations: { Station } = {
		{ Name = "Stamp", Z = 62, Half = 3.5, Active = true, Model = nil, Lever = nil },
		{ Name = "Roller", Z = 44, Half = 2.6, Active = true, Model = nil, Lever = nil },
		{ Name = "Saw", Z = 26, Half = 3, Active = true, Model = nil, Lever = nil },
		{ Name = "Paint", Z = 2, Half = 7, Active = true, Model = nil, Lever = nil },
		{ Name = "Xray", Z = -24, Half = 3, Active = true, Model = nil, Lever = nil },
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
	local stampRange = head.Primary:GetAttribute("Range") :: number? or 5.6
	local roller = Motion.Group(byName.Roller.Model :: Model, { "Roller" })
	local blade = Motion.Group(byName.Saw.Model :: Model, { "Blade" })
	local xrayModel = byName.Xray.Model :: Model
	local tipperModel = Shape.Spawn(context, "Tipper", base * CFrame.new(0, 0, tipperZ), line, Pieces.Tipper)
	local plate = Motion.Group(tipperModel, { "Plate" })
	local tipRange = plate.Primary:GetAttribute("Range") :: number? or 50
	Shape.Spawn(context, "Skip", base * CFrame.new(0, 0, tipperZ - 11.5), line, Pieces.Skip)
	local sound = belts[1]

	local token = 0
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
	local tipAt = 0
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
		for _, belt in belts do
			belt.AssemblyLinearVelocity = if on then flow * beltSpeed else Vector3.zero
		end
		Sfx.Loop(context, sound, "World", "Motor", on, 0.8)
	end

	local function stamp(run: number)
		if run ~= token or not byName.Stamp.Active then
			return
		end
		Motion.Slide(head, stampRange, 40)
		task.delay(0.16, function()
			if run ~= token then
				return
			end
			local bed = base * CFrame.new(0, 5, byName.Stamp.Z)
			local models, people = Crowd.Query(context, bed, Vector3.new(7, 6, 7), true)
			for index, body in models do
				local torso = Crowd.Torso(body)
				if torso and index <= 4 then
					Crowd.Hurt(context, body, torso, Body.Crush, 22, Vector3.zero, operator)
					Crowd.Caption(body, "Stamped!")
					Crowd.Say(context, body, "Hurt")
				end
			end
			for _, player in people do
				knock(player, "Factory")
			end
			Crowd.Shake(context, bed.Position, 0.3)
			Crowd.Fx(context, Wire.Dust, bed.Position - Vector3.yAxis, Vector3.yAxis, 5)
			Sfx.Play(context, head.Primary, "World", "Press")
			Motion.Slide(head, 0, 14)
		end)
	end

	local function tip(run: number)
		if os.clock() - tipAt < 2.2 then
			return
		end
		tipAt = os.clock()
		Motion.Swing(plate, -tipRange, 6)
		Sfx.Play(context, plate.Primary, "World", "Hydraulic")
		local dump = base * CFrame.new(0, 5, tipperZ)
		local models, people = Crowd.Query(context, dump, Vector3.new(8, 8, 13), true)
		for index, body in models do
			if index <= 6 then
				riders[body] = nil
				Crowd.Free(context, body)
				if launchMode then
					Crowd.Launch(context, body, flow * 45 + Vector3.yAxis * 35, operator, "Factory")
					Crowd.Caption(body, "Shipped express!")
					Crowd.Say(context, body, "Flying")
				else
					Crowd.Launch(context, body, flow * 8 + Vector3.yAxis * 10, operator)
					Crowd.Caption(body, "Binned")
					Crowd.Say(context, body, "Dizzy")
				end
			end
		end
		for _, player in people do
			Crowd.Knock(context, player, flow * 20 + Vector3.yAxis * 18, "Tipper")
		end
		task.delay(1, function()
			if run == token then
				Motion.Swing(plate, 0, 3)
				task.delay(0.9, function()
					if run == token then
						Motion.Park(plate)
					end
				end)
			end
		end)
	end

	local function process(body: Model, z: number, run: number)
		local torso = Crowd.Torso(body)
		if not torso then
			return
		end
		local press = byName.Roller
		local saw = byName.Saw
		local paint = byName.Paint
		local scan = byName.Xray
		if press.Active and math.abs(z - press.Z) < press.Half and ready(body, 0.8) then
			Crowd.Hurt(context, body, torso, Body.Crush, 10, Vector3.zero, operator)
			Crowd.Caption(body, "Rolled flat!")
			Crowd.Fx(context, Wire.Thud, torso.Position, Vector3.yAxis, 20)
			Sfx.Play(context, torso, "Hit", "Squish1")
		elseif saw.Active and math.abs(z - saw.Z) < saw.Half and ready(body, 1.2) then
			local point = (base * CFrame.new(0, 7.2, saw.Z)).Position
			local limb = nearestLimb(body, point)
			if limb then
				Crowd.Hurt(context, body, limb, Body.Tear, 40, Vector3.zero, operator)
				Crowd.Caption(body, "Sawn!")
				Crowd.Say(context, body, "Hurt")
				Crowd.Fx(context, Wire.Gush, limb.Position, Vector3.yAxis, 4)
				Sfx.Play(context, limb, "Goo", "Sever")
			end
		elseif paint.Active and math.abs(z - paint.Z) < paint.Half and not painted[body] then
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
		elseif scan.Active and math.abs(z - scan.Z) < scan.Half and not scanned[body] then
			scanned[body] = true
			body:SetAttribute("Xray", workspace:GetServerTimeNow())
			Crowd.Caption(xrayModel, xray(context, body))
			Sfx.Play(context, Shape.Root(xrayModel), "UI", "Scan")
		elseif z < tipperZ + 6 and z > tipperZ - 6 then
			tip(run)
		end
	end

	local function stop()
		token += 1
		running = false
		Jobs.Stop(job)
		job = nil
		setBelts(false)
		Motion.Park(head)
		Motion.Park(roller)
		Motion.Park(blade)
		Motion.Park(plate)
		Sfx.Loop(context, blade.Primary, "World", "Saw", false)
		for body in riders do
			Crowd.Free(context, body)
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
				Motion.Spin(roller, 5)
			end
			if byName.Saw.Active then
				Motion.Spin(blade, 30)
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
				local models, people = Crowd.Query(context, whole, Vector3.new(10, 12, 176), true)
				for index, body in models do
					local torso = Crowd.Torso(body)
					if torso and index <= 12 then
						process(body, base:PointToObjectSpace(torso.Position).Z, current)
					end
				end
				for _, person in people do
					local rootPart = Crowd.Root(person)
					if rootPart then
						local z = base:PointToObjectSpace(rootPart.Position).Z
						local saw, roll = byName.Saw, byName.Roller
						if
							(saw.Active and math.abs(z - saw.Z) < saw.Half)
							or (roll.Active and math.abs(z - roll.Z) < roll.Half)
						then
							local character = person.Character
							if character and ready(character, 1.5) then
								knock(person, "Factory")
							end
						elseif z < tipperZ + 6 and z > tipperZ - 6 then
							tip(current)
						end
					end
				end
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
		operator = player
		Crowd.Fetch(context, {
			At = start,
			Walk = (base * CFrame.new(-9, 0, startZ - 4)).Position,
			Near = 6,
			Owner = line,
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
	local loadMarker = Instance.new("Attachment")
	loadMarker.Name = "Load"
	loadMarker.WorldCFrame = start
	loadMarker.Parent = belts[1]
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
				if not station.Active then
					if station.Name == "Saw" then
						Motion.Park(blade)
						Sfx.Loop(context, blade.Primary, "World", "Saw", false)
					elseif station.Name == "Roller" then
						Motion.Park(roller)
					end
				elseif running then
					if station.Name == "Saw" then
						Motion.Spin(blade, 30)
						Sfx.Loop(context, blade.Primary, "World", "Saw", true)
					elseif station.Name == "Roller" then
						Motion.Spin(roller, 5)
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
		mode.Prompt.ActionText = "Tipper: launch"
		for _, station in stations do
			station.Active = true
			local lever = station.Lever
			if lever then
				lever.Prompt.ActionText = `Bypass {station.Name}`
			end
		end
	end

	return { Name = zone.Name, Model = line, Reset = reset, Stop = stop }
end

return Factory
