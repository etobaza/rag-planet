--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Images = require(ReplicatedStorage.Assets.Images)
local ParticleTexture = require(ReplicatedStorage.Utils.ParticleTexture)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Rider = { Mass: number, Since: number, Phase: number, Doused: number }

local Hydrant = {}

local openSeconds = 25
local crackDamage = 30
local radius = 3
local low, high = 18, 28
local capacity = 3
local columnHeight = 32
local colors = Shape.Colors
local spray = Color3.fromRGB(150, 205, 235)

local function standIn(model: Model)
	Shape.Cylinder(
		model,
		"Body",
		3.25,
		1.8,
		CFrame.new(0, 1.625, 0) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Red,
		Enum.Material.Metal
	)
	Shape.Cylinder(model, "Caps", 2.35, 0.8, CFrame.new(0, 2.2, 0), colors.Yellow, Enum.Material.Metal, false)
	Shape.Cylinder(
		model,
		"Caps",
		0.4,
		1.4,
		CFrame.new(0, 3.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
		colors.Yellow,
		Enum.Material.Metal,
		false
	)
	Shape.Marker(model, "Nozzle", CFrame.new(0, 3.4, 0))
end

local function column(model: Model, nozzle: CFrame): Part
	local part = Shape.Cylinder(
		model,
		"Column",
		columnHeight,
		radius * 1.4,
		CFrame.new(0, 0, 0),
		spray,
		Enum.Material.ForceField,
		false
	)
	part.CFrame = CFrame.new(nozzle.Position + Vector3.yAxis * columnHeight / 2)
		* CFrame.Angles(0, 0, math.pi / 2)
	part.Transparency = 1
	part.CastShadow = false
	return part
end

local function splash(
	parent: Attachment,
	texture: string,
	rate: number,
	speed: NumberRange,
	size: NumberSequence
)
	local particles = Instance.new("ParticleEmitter")
	ParticleTexture.Apply(particles, texture)
	particles.Enabled = false
	particles.Rate = rate
	particles.Lifetime = NumberRange.new(0.6, 1.1)
	particles.Speed = speed
	particles.SpreadAngle = Vector2.new(70, 70)
	particles.Acceleration = Vector3.new(0, -60, 0)
	particles.Size = size
	particles.Rotation = NumberRange.new(-180, 180)
	particles.LightInfluence = 0.7
	particles.Color = ColorSequence.new(Color3.fromRGB(214, 238, 255))
	particles.Transparency = NumberSequence.new(0.2, 1)
	particles.Parent = parent
	return particles
end

function Hydrant.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "Hydrant", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local nozzle = Shape.At(model, "Nozzle")
	local axis = nozzle.Position
	local water = column(model, nozzle)
	local crown = Instance.new("Attachment")
	crown.Name = "Crown"
	crown.CFrame = CFrame.new(columnHeight / 2, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2)
	crown.Parent = water
	local sprays = {
		splash(crown, Images.Effects.WaterDroplets, 40, NumberRange.new(10, 18), NumberSequence.new(1, 1.6)),
		splash(crown, Images.Effects.WaterMist, 14, NumberRange.new(4, 8), NumberSequence.new(2.5, 6)),
	}
	local function gush(on: boolean)
		water.Transparency = if on then 0.15 else 1
		for _, particles in sprays do
			particles.Enabled = on
		end
	end
	local npcs = context.Services.NpcService
	local token = 0
	local open = false
	local cooling = false
	local opener: Player? = nil
	local job: Types.Job? = nil
	local riders: { [Model]: Rider } = {}
	local dropped: { [Model]: number } = {}
	local bounced: { [Player]: number } = {}
	local used: { [string]: boolean } = {}
	local ticks = 0
	local connections: { RBXScriptConnection } = {}
	local prompt: ProximityPrompt

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function release(dummy: Model, bob: number)
		riders[dummy] = nil
		dropped[dummy] = os.clock()
		Crowd.Free(context, dummy)
		if dummy.Parent then
			Crowd.Say(context, dummy, "Dizzy")
			if bob >= 5 then
				Crowd.Caption(dummy, `Bobbed {math.floor(bob)} s`)
				context.Best(opener, "Geyser", math.floor(bob), dummy)
			end
		end
	end

	local function close(current: number)
		if current ~= token or not open then
			return
		end
		open = false
		Jobs.Stop(job)
		job = nil
		gush(false)
		Sfx.Loop(context, root, "Element", "Water", false)
		Sfx.Play(context, root, "Element", "Extinguish")
		Crowd.Caption(model, "Water's off!")
		for dummy, rider in riders do
			release(dummy, os.clock() - rider.Since)
		end
		table.clear(bounced)
		cooling = true
		task.delay(5, function()
			if current == token then
				cooling = false
				prompt.Enabled = true
			end
		end)
	end

	local function attract()
		local sent = 0
		for _, dummy in npcs:Each() do
			if sent >= 2 then
				return
			end
			local part = dummy.PrimaryPart
			if part and dummy:GetAttribute("Burning") == true and context.Busy[dummy] == nil then
				local distance = (part.Position - axis).Magnitude
				if distance < 120 and distance > radius + 2 then
					sent += 1
					Crowd.Send(context, dummy, axis + Vector3.new(0, 0, radius + 1), function() end)
				end
			end
		end
	end

	local function douse(dummy: Model, rider: Rider, now: number)
		if now - rider.Doused < 1 then
			return
		end
		rider.Doused = now
		local body = npcs:Body(dummy)
		if not body then
			return
		end
		local wasBurning = body.Burning > 0
		if wasBurning or body.Frozen > 0 or body.Frost > 0 then
			Crowd.Hurt(context, dummy, nil, Body.Water, 1, Vector3.zero, opener)
			body.Frozen = math.max(0, body.Frozen - 1)
			body.Frost = math.max(0, body.Frost - 8)
			Crowd.Fx(context, Wire.Steam, (Crowd.Torso(dummy) :: BasePart).Position, Vector3.yAxis, 3)
		end
		if wasBurning then
			Crowd.Caption(dummy, "Fire's out!")
			Crowd.Say(context, dummy, "Relief")
			stunt(opener, "Firefighter")
		end
	end

	local function juggle(dummy: Model, now: number)
		local torso = Crowd.Torso(dummy)
		if not torso then
			return
		end
		local rider = riders[dummy]
		if not rider then
			local count = 0
			for _ in riders do
				count += 1
			end
			if count >= capacity or now - (dropped[dummy] or 0) < 2 or context.Busy[dummy] ~= nil then
				return
			end
			rider = {
				Mass = Ragdoll.Mass(dummy),
				Since = now,
				Phase = context.Random:NextNumber(0, 6),
				Doused = 0,
			}
			riders[dummy] = rider
			Crowd.Hold(context, dummy, "Geyser")
			npcs:Ragdoll(dummy, 4)
			Crowd.Caption(dummy, "Make it stop!")
			Crowd.Say(context, dummy, "Flying")
			Crowd.Seen(context, axis, "Toy", 70, dummy)
		end
		local current = rider :: Rider
		local at = torso.Position
		local velocity = torso.AssemblyLinearVelocity
		local planar = (at - axis) * Vector3.new(1, 0, 1)
		if planar.Magnitude > radius * 2.5 or (velocity * Vector3.new(1, 0, 1)).Magnitude > 30 then
			release(dummy, now - current.Since)
			return
		end
		local target = axis.Y + (low + high) / 2 + math.sin(now * 2.2 + current.Phase) * (high - low) / 2
		local rise = math.clamp((target - at.Y) * 3, -18, 34)
		local desired = Vector3.new(-planar.X * 2, rise, -planar.Z * 2)
		npcs:Push(dummy, torso, (desired - velocity) * current.Mass * 0.8, opener)
		douse(dummy, current, now)
	end

	local function lift(player: Player, now: number)
		if now - (bounced[player] or 0) < 0.7 then
			return
		end
		bounced[player] = now
		Crowd.Bounce(player, Vector3.new(0, 34, 0), 0.1)
	end

	local function step(): boolean
		if not open then
			return false
		end
		local now = os.clock()
		local center = CFrame.new(axis + Vector3.new(0, columnHeight / 2, 0))
		local models, players =
			Crowd.Query(context, center, Vector3.new(radius * 2, columnHeight, radius * 2), true)
		local inside: { [Model]: boolean } = {}
		for index, dummy in models do
			if index > 8 then
				break
			end
			inside[dummy] = true
			juggle(dummy, now)
		end
		for dummy, rider in riders do
			if not inside[dummy] or not dummy.Parent then
				release(dummy, now - rider.Since)
			end
		end
		for _, player in players do
			lift(player, now)
		end
		ticks += 1
		if ticks % 30 == 0 then
			attract()
			Crowd.Fx(context, Wire.Splash, axis + Vector3.new(0, high, 0), Vector3.yAxis, 4)
		end
		return true
	end

	local function burst(player: Player?)
		if open or cooling then
			return
		end
		open = true
		token += 1
		local current = token
		opener = player
		prompt.Enabled = false
		stunt(player, "Geyser")
		Sfx.Play(context, root, "Element", "Hiss")
		Crowd.Fx(context, Wire.Splash, axis, Vector3.yAxis, 3)
		Crowd.Caption(model, "Pressure building...")
		Crowd.Seen(context, axis, "Toy", 60)
		task.delay(0.7, function()
			if current ~= token or not open then
				return
			end
			gush(true)
			Sfx.Loop(context, root, "Element", "Water", true)
			Crowd.Shake(context, axis, 0.15)
			Crowd.Fx(context, Wire.Splash, axis + Vector3.new(0, 6, 0), Vector3.yAxis, 8)
			Crowd.Caption(model, "GEYSER!")
			attract()
			job = Jobs.Every(context, "Hydrant", 0.1, step)
			task.delay(openSeconds, function()
				close(current)
			end)
		end)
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
				local drop = last - value
				last = 1000
				target:SetAttribute(name, 1000)
				if drop >= crackDamage then
					local by = model:GetAttribute("HitBy")
					burst(if type(by) == "number" then Players:GetPlayerByUserId(by) else nil)
				end
			end)
		)
	end

	watch(model, "Health")
	for _, child in model:GetChildren() do
		if
			child:IsA("BasePart")
			and child ~= root
			and (child:GetAttribute("Owner") ~= nil or child.Anchored and child.CanQuery)
		then
			watch(child, "Breakable")
		end
	end
	local marker = Shape.Attachment(model, "Nozzle") or root
	prompt = Shape.Prompt(marker, "Crack open", "Hydrant", 0.4, 10, burst)

	local function reset()
		token += 1
		open = false
		cooling = false
		Jobs.Stop(job)
		job = nil
		gush(false)
		Sfx.Loop(context, root, "Element", "Water", false)
		for dummy in riders do
			Crowd.Free(context, dummy)
		end
		table.clear(riders)
		table.clear(dropped)
		table.clear(bounced)
		prompt.Enabled = true
	end

	local function stop()
		reset()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = stop }
end

return Hydrant
