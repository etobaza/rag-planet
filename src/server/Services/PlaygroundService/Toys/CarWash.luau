--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = require(ReplicatedStorage.Assets.Images)
local Body = require(ReplicatedStorage.Sandbox.Body)
local Surfaces = require(ReplicatedStorage.Sandbox.Surfaces)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local SandboxFolders = require(script.Parent.Parent.Parent.Parent.Utils.SandboxFolders)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Sled = { Part: BasePart, Rig: GlideRig.Rig, Foam: { ParticleEmitter }, Taken: boolean }
type Rider = { Dummy: Model, Sled: Sled, Release: () -> (), By: Player? }
type Event = { Time: number, Kind: string }

local CarWash = {}

local beltSpeed = 5
local scrubSeconds = 6 * math.pi / 14
local dryerSeconds = 9 * math.pi / 30
local dryerSpeed = 40
local turboSpeed = 110
local brushSpin = 7
local idleSeconds = 2
local runSeconds = 8
local maxSeconds = 45
local maxRiders = 3
local lieHeight = 0.55
local colors = Shape.Colors
local soapTints = ColorSequence.new(Color3.fromRGB(255, 190, 228), Color3.fromRGB(190, 232, 255))
local waterTint = ColorSequence.new(Color3.fromRGB(214, 238, 255))
local limbs =
	{ "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg" }
local soapLines = { "Bubble bath!", "It tickles!", "Soap in my eyes!", "Do I get the wax too?" }
local cleanLines = { "Squeaky clean!", "Showroom shine.", "I can see my reflection!" }

local function standIn(model: Model)
	Shape.Part(
		model,
		"Foundation",
		Vector3.new(17.6, 0.54, 39.4),
		CFrame.new(0, 0.27, 0),
		colors.Concrete,
		Enum.Material.Concrete
	)
	Shape.Part(
		model,
		"Belt",
		Vector3.new(9.5, 0.24, 38),
		CFrame.new(0, 0.62, 0),
		colors.Rubber,
		Enum.Material.Rubber
	)
	for _, z in { -15.1, -4.9, 6, 16 } do
		for _, x in { -7.8, 7.8 } do
			Shape.Part(
				model,
				"Frame",
				Vector3.new(0.7, 10, 0.7),
				CFrame.new(x, 5.5, z),
				colors.Steel,
				Enum.Material.Metal
			)
		end
	end
	Shape.Part(
		model,
		"Roof",
		Vector3.new(16.3, 0.7, 32),
		CFrame.new(0, 10.85, 0.45),
		colors.Steel,
		Enum.Material.Metal,
		false
	)
	for index, at in
		{ Vector3.new(-5.5, 5.5, -7.5), Vector3.new(5.5, 5.5, -7.5), Vector3.new(-5.5, 5.5, 3.8) }
	do
		local brush = Shape.Cylinder(
			model,
			"Brush" .. index,
			7.8,
			3.7,
			CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
			colors.Blue,
			Enum.Material.Fabric,
			false
		)
		Shape.Moving(brush, "Spin", Vector3.yAxis, 0, brush.CFrame)
	end
	local brush4 = Shape.Cylinder(
		model,
		"Brush4",
		7.8,
		3.7,
		CFrame.new(5.5, 5.5, 3.8) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Blue,
		Enum.Material.Fabric,
		false
	)
	Shape.Moving(brush4, "Spin", Vector3.yAxis, 0, brush4.CFrame)
	local roller = Shape.Cylinder(
		model,
		"Brush5",
		8.4,
		2.9,
		CFrame.new(0, 8.5, -13.6),
		colors.Blue,
		Enum.Material.Fabric,
		false
	)
	Shape.Moving(roller, "Spin", Vector3.xAxis, 0, roller.CFrame)
	Shape.Part(
		model,
		"Dryer",
		Vector3.new(12, 2.6, 2.5),
		CFrame.new(0, 8.6, 15.4),
		colors.Steel,
		Enum.Material.Metal,
		false
	)
	Shape.Part(
		model,
		"SignalStop",
		Vector3.new(0.6, 0.6, 0.2),
		CFrame.new(-7.8, 8.55, -16.1),
		colors.Red,
		nil,
		false
	)
	Shape.Part(
		model,
		"SignalGo",
		Vector3.new(0.6, 0.6, 0.2),
		CFrame.new(-7.8, 7.65, -16.1),
		colors.Green,
		nil,
		false
	)
	local arches: { [string]: number } = { Soap = -10.6, Rinse = 9.8 }
	for key, z in arches do
		Shape.Marker(
			model,
			key .. "1",
			CFrame.lookAlong(Vector3.new(0, 8.6, z), -Vector3.yAxis, Vector3.zAxis)
		)
		Shape.Marker(model, key .. "2", CFrame.lookAlong(Vector3.new(-6.4, 4, z), Vector3.new(1, -0.25, 0)))
		Shape.Marker(model, key .. "3", CFrame.lookAlong(Vector3.new(6.4, 4, z), Vector3.new(-1, -0.25, 0)))
	end
	for index, x in { 0, -3.2, 3.2 } do
		Shape.Marker(
			model,
			"Air" .. index,
			CFrame.lookAlong(Vector3.new(x, 7.55, 15.37), Vector3.new(-x * 0.11, -1, 0), Vector3.zAxis)
		)
	end
	Shape.Marker(model, "In", CFrame.new(0, 0.74, -20.19))
	Shape.Marker(model, "Out", CFrame.new(0, 0.74, 20.09))
	Shape.Marker(model, "Control", CFrame.new(7.97, 0, -18.61))
end

local function emitter(
	parent: Instance,
	texture: string,
	rate: number,
	life: NumberRange,
	speed: NumberRange,
	size: NumberSequence,
	spread: Vector2
): ParticleEmitter
	local particles = Instance.new("ParticleEmitter")
	ParticleTexture.Apply(particles, texture)
	particles.Enabled = false
	particles.EmissionDirection = Enum.NormalId.Front
	particles.Rate = rate
	particles.Lifetime = life
	particles.Speed = speed
	particles.Size = size
	particles.SpreadAngle = spread
	particles.Rotation = NumberRange.new(-180, 180)
	particles.LightInfluence = 0.7
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	particles.Parent = parent
	return particles
end

local function soap(attachment: Attachment, top: boolean): { ParticleEmitter }
	local suds = emitter(
		attachment,
		Images.Effects.SoapSuds,
		if top then 16 else 10,
		NumberRange.new(0.7, 1.1),
		NumberRange.new(8, 13),
		NumberSequence.new(0.9, 2.2),
		if top then Vector2.new(38, 10) else Vector2.new(14, 14)
	)
	suds.Acceleration = Vector3.new(0, -34, 0)
	suds.Drag = 1.5
	suds.Color = soapTints
	suds.RotSpeed = NumberRange.new(-40, 40)
	local bubbles = emitter(
		attachment,
		Images.Effects.SoapBubble,
		8,
		NumberRange.new(1.2, 2),
		NumberRange.new(3, 6),
		NumberSequence.new(0.6, 1.1),
		Vector2.new(50, 50)
	)
	bubbles.Acceleration = Vector3.new(0, -3, 0)
	bubbles.Drag = 2
	bubbles.Color = soapTints
	return { suds, bubbles }
end

local function rinse(attachment: Attachment, top: boolean): { ParticleEmitter }
	local stream = if top
		then emitter(
			attachment,
			Images.Effects.WaterJet,
			14,
			NumberRange.new(0.3, 0.4),
			NumberRange.new(9, 12),
			NumberSequence.new(3.4, 4.4),
			Vector2.new(30, 4)
		)
		else emitter(
			attachment,
			Images.Effects.WaterMist,
			12,
			NumberRange.new(0.4, 0.6),
			NumberRange.new(14, 18),
			NumberSequence.new(1, 3),
			Vector2.new(12, 12)
		)
	stream.Color = waterTint
	stream.Acceleration = Vector3.new(0, -40, 0)
	local drops = emitter(
		attachment,
		Images.Effects.WaterDroplets,
		if top then 18 else 10,
		NumberRange.new(0.35, 0.55),
		NumberRange.new(16, 24),
		NumberSequence.new(0.8, 1.4),
		Vector2.new(24, 24)
	)
	drops.Color = waterTint
	drops.Acceleration = Vector3.new(0, -70, 0)
	return { stream, drops }
end

local function air(attachment: Attachment): { ParticleEmitter }
	local gust = emitter(
		attachment,
		Images.Effects.WaterMist,
		18,
		NumberRange.new(0.3, 0.45),
		NumberRange.new(28, 36),
		NumberSequence.new(1, 3.6),
		Vector2.new(16, 16)
	)
	gust.Drag = 5
	gust.Transparency = NumberSequence.new(0.6, 1)
	return { gust }
end

function CarWash.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "CarWash", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local entry = Shape.At(model, "In")
	local exit = Shape.At(model, "Out")
	local span = (exit.Position - entry.Position) * Vector3.new(1, 0, 1)
	local flow = span.Unit
	local length = span.Magnitude
	local side = Vector3.new(flow.Z, 0, -flow.X)
	local npcs = context.Services.NpcService
	local vehicles = SandboxFolders.Get("Vehicles")

	local function along(position: Vector3): number
		return (position - entry.Position):Dot(flow)
	end

	local belt = Shape.Need(model, "Belt")
	local beltTop = belt.Position.Y + belt.Size.Y / 2
	local beltStart = along(belt.Position) - belt.Size.Z / 2
	local surface = Shape.Part(
		model,
		"BeltSurface",
		Vector3.new(belt.Size.X - 0.4, 0.12, belt.Size.Z - 0.3),
		CFrame.new(root.CFrame:PointToObjectSpace(belt.Position) + Vector3.new(0, belt.Size.Y / 2 - 0.01, 0)),
		colors.Rubber,
		Enum.Material.Rubber
	)
	Surfaces.Apply(surface, "Rubber")
	surface.CustomPhysicalProperties = PhysicalProperties.new(1.3, 1, 0, 20, 1)
	surface.CastShadow = false
	local tread = Instance.new("Texture")
	tread.Name = "Tread"
	tread.Texture = Images.Playground.ConveyorTread
	tread.Face = Enum.NormalId.Top
	tread.StudsPerTileU = surface.Size.X
	tread.StudsPerTileV = 2.15
	tread.Parent = surface
	CollectionService:AddTag(model, "FactoryBelt")

	local brushes: { GlideRig.Rig } = {}
	local stations: { { At: number, Kind: string } } = {}
	local rows: { [number]: boolean } = {}
	for index = 1, 5 do
		local part = Shape.Find(model, "Brush" .. index)
		if part then
			table.insert(brushes, GlideRig.Group(Motion.Group(model, { part.Name }), true))
			local at = math.floor(along(part.Position) * 2 + 0.5) / 2
			if index == 5 then
				table.insert(stations, { At = at, Kind = "Roller" })
			elseif not rows[at] then
				rows[at] = true
				table.insert(stations, { At = at, Kind = "Brush" })
			end
		end
	end
	local dryer = Shape.Need(model, "Dryer")
	table.insert(stations, { At = along(Shape.At(model, "Soap1").Position), Kind = "Soap" })
	table.insert(stations, { At = along(Shape.At(model, "Rinse1").Position), Kind = "Rinse" })
	table.insert(stations, { At = along(dryer.Position), Kind = "Dryer" })
	table.sort(stations, function(a, b)
		return a.At < b.At
	end)

	local first = beltStart + 3.2
	local track: { Glide.Segment } = {}
	local events: { Event } = {}
	do
		local time, at = 0, first
		for _, station in stations do
			local gap = station.At - at
			if gap > 0 then
				table.insert(track, Glide.Ease("Linear", gap / beltSpeed, at - first, station.At - first))
				time += gap / beltSpeed
				at = station.At
			end
			table.insert(events, { Time = time, Kind = station.Kind })
			if station.Kind == "Brush" then
				table.insert(track, Glide.Buzz(scrubSeconds, 0.45, at - first, 14, 1.2))
				time += scrubSeconds
			elseif station.Kind == "Dryer" then
				table.insert(track, Glide.Buzz(dryerSeconds, 0.25, at - first, 30, 0.5))
				time += dryerSeconds
				table.insert(events, { Time = time, Kind = "Launch" })
			end
		end
	end

	local sprays: { ParticleEmitter } = {}
	for _, key in { "Soap", "Rinse", "Air" } do
		for index = 1, 3 do
			local marker = Shape.Attachment(model, key .. index)
			if marker then
				local made: { ParticleEmitter } = if key == "Soap"
					then soap(marker, index == 1)
					elseif key == "Rinse" then rinse(marker, index == 1)
					else air(marker)
				for _, particles in made do
					table.insert(sprays, particles)
				end
			end
		end
	end

	local lamps: { { Part: BasePart, Color: Color3, Material: Enum.Material, Lit: Color3, Busy: boolean } } =
		{}
	local glows: { [string]: Color3 } =
		{ SignalStop = Color3.fromRGB(255, 64, 52), SignalGo = Color3.fromRGB(70, 255, 110) }
	for name, lit in glows do
		local lamp = Shape.Find(model, name)
		if lamp then
			table.insert(lamps, {
				Part = lamp,
				Color = lamp.Color,
				Material = lamp.Material,
				Lit = lit,
				Busy = name == "SignalStop",
			})
		end
	end

	local function signal(busy: boolean)
		for _, lamp in lamps do
			local on = lamp.Busy == busy
			lamp.Part.Material = if on then Enum.Material.Neon else lamp.Material
			lamp.Part.Color = if on then lamp.Lit else lamp.Color
		end
	end
	signal(false)

	local running = false
	local turbo = false
	local serial = 0
	local started = 0
	local emptySince = 0
	local job: Types.Job? = nil
	local sleds: { Sled } = {}
	local riders: { Rider } = {}
	local splashed: { [Player]: number } = {}
	local touched: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
	local used: { [string]: boolean } = {}
	local fetching = false
	local start: () -> ()

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function pick(lines: { string }): string
		return lines[context.Random:NextInteger(1, #lines)]
	end

	local function lying(at: number): CFrame
		local spot = entry.Position + flow * at
		local position = Vector3.new(spot.X, beltTop + lieHeight, spot.Z)
		return CFrame.lookAt(position, position + Vector3.yAxis, -flow)
	end

	local function take(): Sled
		for _, sled in sleds do
			if not sled.Taken then
				sled.Taken = true
				return sled
			end
		end
		local part = Instance.new("Part")
		part.Name = "WashSled"
		part.Size = Vector3.one * 0.2
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = lying(first)
		part.Parent = model
		local pivot = CFrame.lookAlong(part.Position, flow)
		local rig = GlideRig.new(part, pivot, -Vector3.zAxis, false, pivot:ToObjectSpace(part.CFrame))
		local foam = Instance.new("Attachment")
		foam.Name = "Foam"
		foam.Parent = part
		local sled = { Part = part :: BasePart, Rig = rig, Foam = soap(foam, false), Taken = true }
		for _, particles in sled.Foam do
			particles.Speed = NumberRange.new(0.5, 2)
			particles.SpreadAngle = Vector2.new(180, 180)
			particles.Acceleration = Vector3.new(0, 3, 0)
			particles.Rate = 6
		end
		table.insert(sleds, sled)
		return sled
	end

	local function foam(sled: Sled, on: boolean)
		for _, particles in sled.Foam do
			particles.Enabled = on
		end
	end

	local function clean(dummy: Model, by: Player?)
		Crowd.Hurt(context, dummy, nil, Body.Water, 1, Vector3.zero, by)
		local body = npcs:Body(dummy)
		if body then
			body.Frozen = 0
			body.Frost = 0
		end
		for _, part in dummy:GetChildren() do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				context.Services.FxService:Mark(part, Wire.Clean, Vector3.zero)
			end
		end
	end

	local function flail(dummy: Model, by: Player?)
		for _, name in limbs do
			local limb = dummy:FindFirstChild(name)
			if limb and limb:IsA("BasePart") then
				local push = side * context.Random:NextNumber(-18, 18)
					+ Vector3.yAxis * context.Random:NextNumber(4, 12)
				npcs:Push(dummy, limb, push * limb:GetMass(), by)
			end
		end
	end

	local function finish(rider: Rider, launch: boolean)
		local index = table.find(riders, rider)
		if not index then
			return
		end
		table.remove(riders, index)
		local dummy = rider.Dummy
		local sled = rider.Sled
		foam(sled, false)
		if launch then
			npcs:Ragdoll(dummy, 2.5)
		end
		Crowd.Lease(context, dummy, nil)
		rider.Release()
		GlideRig.Snap(sled.Rig, 0)
		sled.Taken = false
		if #riders == 0 then
			emptySince = os.clock()
		end
		local torso = Crowd.Torso(dummy)
		if not launch or not dummy.Parent or not torso then
			return
		end
		Crowd.Launch(
			context,
			dummy,
			flow * (if turbo then turboSpeed else dryerSpeed) + Vector3.new(0, if turbo then 30 else 12, 0),
			rider.By,
			"CarWash",
			true
		)
		Crowd.Fx(context, Wire.Steam, torso.Position, flow, 8)
		Sfx.Play(context, root, "Gadget", "AirBlast")
		Crowd.Shake(context, torso.Position, if turbo then 0.35 else 0.15)
		Crowd.Caption(dummy, if turbo then "TURBO RINSE!" else pick(cleanLines))
		Crowd.Say(context, dummy, if turbo then "Flying" else "Thanks")
		stunt(rider.By, "CarWash")
	end

	local function reach(rider: Rider, kind: string, current: number)
		if current ~= serial or not table.find(riders, rider) then
			return
		end
		local dummy = rider.Dummy
		local torso = Crowd.Torso(dummy)
		if not dummy.Parent or not torso or context.Busy[dummy] ~= "Strapped" then
			finish(rider, false)
			return
		end
		local at = torso.Position
		if kind == "Roller" then
			Crowd.Fx(context, Wire.Splash, at, Vector3.yAxis, 3)
			Sfx.Play(context, torso, "Gadget", "Bubble")
		elseif kind == "Soap" then
			foam(rider.Sled, true)
			Sfx.Play(context, torso, "Gadget", "Bubble")
			Crowd.Caption(dummy, pick(soapLines))
			Crowd.Say(context, dummy, "Laugh")
		elseif kind == "Brush" then
			Sfx.Play(context, torso, "Gadget", "Bubble", nil, 0.8)
			for pulse = 0, 2 do
				task.delay(pulse * scrubSeconds / 3, function()
					if current == serial and table.find(riders, rider) and dummy.Parent then
						flail(dummy, rider.By)
						Crowd.Fx(
							context,
							Wire.Splash,
							at + side * (if pulse % 2 == 0 then 2 else -2),
							side,
							3
						)
					end
				end)
			end
		elseif kind == "Rinse" then
			foam(rider.Sled, false)
			clean(dummy, rider.By)
			Crowd.Fx(context, Wire.Splash, at, Vector3.yAxis, 6)
			Sfx.Play(context, torso, "World", "Splash", 0.6)
		elseif kind == "Dryer" then
			Crowd.Fx(context, Wire.Steam, at, Vector3.yAxis, 5)
			Sfx.Play(context, root, "Gadget", "AirBlast", 0.5, 0.8)
		elseif kind == "Launch" then
			finish(rider, true)
		end
	end

	local function laneClear(): boolean
		for _, rider in riders do
			if GlideRig.Value(rider.Sled.Rig) < 4.5 then
				return false
			end
		end
		return true
	end

	local function board(dummy: Model, by: Player?): boolean
		if
			#riders >= maxRiders
			or context.Busy[dummy] ~= nil
			or dummy:GetAttribute("Mode") == "Held"
			or not laneClear()
		then
			return false
		end
		local sled = take()
		GlideRig.Snap(sled.Rig, 0)
		local rider: Rider = {
			Dummy = dummy,
			Sled = sled,
			Release = Crowd.Strap(context, dummy, sled.Part, CFrame.identity, true),
			By = by,
		}
		Crowd.Lease(context, dummy, by)
		table.insert(riders, rider)
		start()
		GlideRig.Play(sled.Rig, track, 0.15)
		local current = serial
		for _, event in events do
			task.delay(event.Time, reach, rider, event.Kind, current)
		end
		Crowd.Caption(dummy, "Wash me!")
		Crowd.Fx(context, Wire.Splash, sled.Part.Position, Vector3.yAxis, 3)
		return true
	end

	local function halt()
		running = false
		Jobs.Stop(job)
		job = nil
		surface.AssemblyLinearVelocity = Vector3.zero
		model:SetAttribute("BeltSpeed", 0)
		for _, brush in brushes do
			GlideRig.Spin(brush, 0, 6)
		end
		for _, particles in sprays do
			particles.Enabled = false
		end
		Sfx.Loop(context, root, "World", "WaterLoop", false)
		signal(false)
		table.clear(splashed)
	end

	local function step(): boolean
		local now = os.clock()
		local center = CFrame.lookAt(
			(entry.Position + exit.Position) / 2 + Vector3.new(0, 6, 0),
			exit.Position + Vector3.new(0, 6, 0)
		)
		local _, players = Crowd.Query(context, center, Vector3.new(15, 12, length), true)
		local dryerAt = along(dryer.Position)
		for _, player in players do
			local body = Crowd.Root(player)
			if body and now - (splashed[player] or 0) > 1 then
				splashed[player] = now
				local at = along(body.Position)
				if at > dryerAt - 3 then
					Crowd.Knock(context, player, flow * (if turbo then 60 else dryerSpeed), "Fan")
					Sfx.Play(context, root, "Gadget", "AirBlast", 0.5)
				else
					for _, station in stations do
						if station.Kind == "Brush" and math.abs(at - station.At) < 3 then
							Crowd.Knock(context, player, side * 10, "Blade")
						end
					end
					Crowd.Fx(context, Wire.Splash, body.Position + Vector3.yAxis * 2, Vector3.yAxis, 3)
				end
			end
		end
		if #riders > 0 or #players > 0 then
			emptySince = now
		end
		local elapsed = now - started
		if
			#riders == 0
			and ((elapsed > runSeconds and now - emptySince > idleSeconds) or elapsed > maxSeconds)
		then
			halt()
			Crowd.Caption(model, "Wash complete.")
			return false
		end
		return true
	end

	function start()
		started = os.clock()
		emptySince = started
		if running then
			return
		end
		running = true
		surface.AssemblyLinearVelocity = flow * beltSpeed
		model:SetAttribute("BeltSpeed", beltSpeed)
		for _, brush in brushes do
			GlideRig.Spin(brush, brushSpin, 6)
		end
		for _, particles in sprays do
			particles.Enabled = true
		end
		signal(true)
		Sfx.Loop(context, root, "World", "WaterLoop", true)
		Sfx.Play(context, root, "World", "MotorStart")
		Crowd.Caption(model, if turbo then "TURBO WASH" else "Wash started")
		Crowd.Seen(context, entry.Position, "Toy", 50)
		job = Jobs.Every(context, "CarWash", 0.25, step)
	end

	local mouth = Shape.Part(
		model,
		"Mouth",
		Vector3.new(belt.Size.X, 5, 6),
		root.CFrame:ToObjectSpace(CFrame.lookAlong(lying(beltStart + 3).Position + Vector3.yAxis * 2, flow)),
		colors.White,
		nil,
		false
	)
	mouth.Transparency = 1
	mouth.CanTouch = true
	mouth.CastShadow = false
	mouth.Touched:Connect(function(hit: BasePart)
		local now = os.clock()
		local dummy = Crowd.Npc(hit)
		local player = Crowd.Victim(hit)
		local vehicle = if dummy or player then nil else hit:FindFirstAncestorWhichIsA("Model")
		local key: Instance? = dummy or player or vehicle
		if not key or now - (touched[key] or 0) < 1 then
			return
		end
		touched[key] = now
		if dummy then
			board(dummy, nil)
		elseif player or (vehicle and vehicle:IsDescendantOf(vehicles)) then
			start()
		end
	end)

	local inMarker = Shape.Attachment(model, "In") or root
	Shape.Prompt(inMarker, "Send a dummy", "Car wash", 0.3, 14, function(player: Player)
		if fetching then
			return
		end
		if #riders >= maxRiders then
			Crowd.Caption(model, "Line's full!")
			return
		end
		fetching = true
		local current = serial
		Crowd.Fetch(context, {
			At = entry,
			Walk = (entry * CFrame.new(0, 0, 6)).Position,
			Near = 8,
			Owner = model,
			IsCurrent = function()
				return current == serial
			end,
			CanBoard = function(dummy: Model)
				return dummy:GetAttribute("Alive") == true
			end,
			Board = function(dummy: Model)
				fetching = false
				if not board(dummy, player) then
					Crowd.Caption(model, "Wait for the lane to clear!")
				end
			end,
			Fail = function()
				fetching = false
			end,
		})
	end)
	local control = root.CFrame:ToObjectSpace(Shape.At(model, "Control"))
	local button = Controls.Add(
		context,
		"Button",
		root.CFrame * control,
		"Start wash",
		"Car wash",
		0,
		function()
			start()
		end
	)
	local lever = Controls.Add(
		context,
		"Lever",
		root.CFrame * CFrame.new(-control.X, control.Y, control.Z) * control.Rotation,
		"Toggle turbo",
		"Car wash",
		0.3,
		function()
			turbo = not turbo
			Crowd.Caption(model, if turbo then "Turbo: ON (3x pressure)" else "Turbo: off")
		end
	)

	local function reset()
		serial += 1
		fetching = false
		turbo = false
		for index = #riders, 1, -1 do
			finish(riders[index], false)
		end
		halt()
		table.clear(touched)
		button.Enable(true)
		lever.Enable(true)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return CarWash
