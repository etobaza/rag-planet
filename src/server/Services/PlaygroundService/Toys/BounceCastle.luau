--!strict

local Players = game:GetService("Players")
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

type Look = { Part: BasePart, Transparency: number, Collide: boolean }

local BounceCastle = {}

local popScale = 1.5
local maxScale = 1.8
local popSpeed = 90
local floatRate = 4
local floatSeconds = 40
local floatSync = 0.25
local respawnSeconds = 20
local capacity = 4
local colors = Shape.Colors
local bouncy = PhysicalProperties.new(0.3, 0.6, 0.95, 1, 100)
local partNames = { "Floor", "Walls", "Towers", "Roofs", "Ramp" }

local function upright(
	model: Model,
	name: string,
	height: number,
	diameter: number,
	at: Vector3,
	color: Color3,
	collide: boolean
): Part
	return Shape.Cylinder(
		model,
		name,
		height,
		diameter,
		CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		Enum.Material.SmoothPlastic,
		collide
	)
end

local function standIn(model: Model)
	Shape.Part(model, "Floor", Vector3.new(22, 2, 22), CFrame.new(0, 1, 0), colors.Blue, Enum.Material.Rubber)
	local walls = {
		{ Size = Vector3.new(22.4, 4.7, 0.8), At = CFrame.new(0, 4.35, 10.8) },
		{ Size = Vector3.new(0.8, 4.7, 22.4), At = CFrame.new(-10.8, 4.35, 0) },
		{ Size = Vector3.new(0.8, 4.7, 22.4), At = CFrame.new(10.8, 4.35, 0) },
		{ Size = Vector3.new(7.2, 4.7, 0.8), At = CFrame.new(-7.6, 4.35, -10.8) },
		{ Size = Vector3.new(7.2, 4.7, 0.8), At = CFrame.new(7.6, 4.35, -10.8) },
	}
	for index, wall in walls do
		local part = Shape.Part(model, "Walls", wall.Size, wall.At, colors.Yellow, Enum.Material.Rubber)
		if index > 1 then
			part:SetAttribute("Owner", "Walls")
		end
	end
	local first = true
	for _, x in { -10.5, 10.5 } do
		for _, z in { -10.5, 10.5 } do
			local tower = upright(model, "Towers", 10.3, 3.6, Vector3.new(x, 7.15, z), colors.Red, true)
			local roof = Shape.Ball(
				model,
				"Roofs",
				4,
				CFrame.new(x, 12.8, z),
				colors.Yellow,
				Enum.Material.SmoothPlastic,
				false
			)
			if not first then
				tower:SetAttribute("Owner", "Towers")
				roof:SetAttribute("Owner", "Roofs")
			end
			first = false
		end
	end
	Shape.Wedge(
		model,
		"Ramp",
		Vector3.new(8, 1.9, 2.6),
		CFrame.new(0, 0.95, -12.3) * CFrame.Angles(0, math.pi, 0),
		colors.Blue,
		Enum.Material.Rubber
	)
	Shape.Marker(model, "Bounce", CFrame.new(0, 2, 0))
	Shape.Marker(model, "Entry", CFrame.new(0, 0, -13))
end

function BounceCastle.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "BounceCastle", place, context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local looks: { Look } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= root then
			table.insert(
				looks,
				{ Part = child, Transparency = child.Transparency, Collide = child.CanCollide }
			)
			local owner = child:GetAttribute("Owner")
			if child.Name == "Floor" or owner == "Floor" then
				child.CustomPhysicalProperties = bouncy
			end
		end
	end
	local bounceAt = Shape.At(model, "Bounce")
	local entry = Shape.At(model, "Entry")
	local sensor = Shape.Sensor(
		model,
		"BounceSensor",
		Vector3.new(16.5, 2.3, 18),
		root.CFrame:ToObjectSpace(CFrame.new(bounceAt.Position + Vector3.yAxis * 0.75))
	)
	local floatParts = table.clone(partNames)
	if Shape.Find(model, "Net") then
		table.insert(floatParts, "Net")
	end
	local npcs = context.Services.NpcService
	local token = 0
	local scale = 1
	local state: string = "Ready"
	local rescues: { [Model]: RBXScriptConnection } = {}
	local life: Types.Job? = nil
	local pumper: Player? = nil
	local pumping = false
	local pumpJob: Types.Job? = nil
	local floatRig: GlideRig.Rig? = nil
	local aboard: { [Model]: () -> () } = {}
	local visitors: { [Model]: number } = {}
	local hopped: { [Instance]: number } = {}

	local function dismiss(dummy: Model)
		visitors[dummy] = nil
		if context.Busy[dummy] == "Bounce" then
			Crowd.Free(context, dummy)
		end
	end
	local connections: { RBXScriptConnection } = {}
	local used: { [string]: boolean } = {}
	local pump: ProximityPrompt

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function show(on: boolean)
		for _, look in looks do
			look.Part.Transparency = if on then look.Transparency else 1
			look.Part.CanCollide = on and look.Collide
		end
		sensor.CanTouch = on
	end

	local function resize(value: number)
		scale = math.clamp(value, 1, maxScale)
		model:ScaleTo(scale)
	end

	local function disembark()
		for dummy, release in aboard do
			release()
			Crowd.Free(context, dummy)
		end
		table.clear(aboard)
		for _, watch in rescues do
			watch:Disconnect()
		end
		table.clear(rescues)
	end

	local function rebuild(current: number)
		task.delay(respawnSeconds, function()
			if current ~= token then
				return
			end
			if floatRig then
				GlideRig.Snap(floatRig, 0)
				GlideRig.Release(floatRig)
				floatRig = nil
			end
			resize(1)
			show(true)
			state = "Ready"
			pump.Enabled = true
			Crowd.Caption(model, "Re-inflated!")
		end)
	end

	local function pop(caption: string)
		for dummy in visitors do
			dismiss(dummy)
		end
		local current = token
		state = "Popped"
		pumping = false
		Jobs.Stop(pumpJob)
		pumpJob = nil
		disembark()
		local center = Shape.Need(model, "Floor").Position + Vector3.new(0, 4 * scale, 0)
		local models, players =
			Crowd.Query(context, CFrame.new(center), Vector3.new(34, 24, 34) * scale, true)
		for index, dummy in models do
			local torso = Crowd.Torso(dummy)
			if index <= 8 and torso then
				local away = (torso.Position - center) * Vector3.new(1, 0, 1)
				local outward = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				Crowd.Launch(
					context,
					dummy,
					outward * popSpeed + Vector3.new(0, 20, 0),
					pumper,
					"BounceCastle",
					true
				)
				Crowd.Say(context, dummy, "Scream")
			end
		end
		for _, player in players do
			local body = Crowd.Root(player)
			if body then
				local away = (body.Position - center) * Vector3.new(1, 0, 1)
				Crowd.Knock(
					context,
					player,
					(if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 40 + Vector3.new(0, 14, 0),
					"Blast"
				)
			end
		end
		show(false)
		Crowd.Fx(context, Wire.Confetti, center, Vector3.yAxis, 20)
		Crowd.Fx(context, Wire.Pop, center, Vector3.yAxis, 4)
		Sfx.Play(context, root, "Gadget", "Pop")
		Sfx.Play(context, root, "Blast", "Small")
		Crowd.Shake(context, center, 0.4)
		Crowd.Caption(model, caption)
		Crowd.Seen(context, center, "Toy", 80)
		stunt(pumper, "CastlePop")
		rebuild(current)
	end

	local function float()
		local current = token
		state = "Floating"
		pumping = false
		Jobs.Stop(pumpJob)
		pumpJob = nil
		local floor = Shape.Need(model, "Floor")
		local inside =
			Crowd.Query(context, root.CFrame * CFrame.new(0, 5 * scale, 0), Vector3.new(22, 8, 22) * scale)
		for index, dummy in inside do
			local torso = Crowd.Torso(dummy)
			if index <= 6 and torso and context.Busy[dummy] == nil then
				aboard[dummy] =
					Crowd.Strap(context, dummy, floor, floor.CFrame:ToObjectSpace(torso.CFrame), false)
				Crowd.Hold(context, dummy, "Castle")
				Crowd.Say(context, dummy, "Scream")
				rescues[dummy] = dummy:GetAttributeChangedSignal("Mode"):Connect(function()
					if dummy:GetAttribute("Mode") == "Held" and aboard[dummy] then
						aboard[dummy] = nil
						Crowd.Caption(dummy, "Rescued!")
						Crowd.Say(context, dummy, "Saved")
					end
				end)
			end
		end
		floor:SetAttribute("Axis", Vector3.yAxis)
		local rig = GlideRig.Group(Motion.Group(model, floatParts), false)
		floatRig = rig
		GlideRig.Play(rig, { Glide.Ease("Linear", floatSeconds, 0, floatRate * floatSeconds) }, floatSync)
		Crowd.Caption(model, "It's floating away!")
		Sfx.Play(context, root, "Gadget", "Balloon")
		Crowd.Seen(context, root.Position, "Toy", 120)
		task.delay(floatSeconds, function()
			if current == token and (state :: string) == "Floating" then
				pop("...snagged a tower. POP.")
			end
		end)
	end

	local function swell(dt: number): boolean
		if state ~= "Ready" then
			return false
		end
		if pumping then
			resize(scale + 0.1 * math.max(dt, 1))
			Sfx.Play(context, root, "Gadget", "Inflate", nil, 0.8 + (scale - 1))
			if scale >= 1.3 then
				local worried = Crowd.Query(
					context,
					root.CFrame * CFrame.new(0, 5 * scale, 0),
					Vector3.new(22, 8, 22) * scale
				)
				for _, dummy in worried do
					Crowd.Say(context, dummy, "Scared")
				end
			end
			if scale > popScale then
				if context.Random:NextNumber() < 0.3 then
					float()
				else
					pop("POP!")
				end
				return false
			end
			return true
		end
		resize(scale - 0.1)
		if scale <= 1 then
			pumpJob = nil
			return false
		end
		return true
	end

	local function bounce(other: BasePart)
		if state ~= "Ready" then
			return
		end
		local now = os.clock()
		local player = Crowd.Victim(other)
		if player then
			if other.AssemblyLinearVelocity.Y < -3 and now - (hopped[player] or 0) > 0.7 then
				hopped[player] = now
				Crowd.Bounce(player, Vector3.new(0, 34, 0), 0.12)
				Sfx.Play(context, root, "World", "Boing", 0.5, 1.1)
			end
			return
		end
		local dummy = Crowd.Npc(other)
		local torso = dummy and Crowd.Torso(dummy)
		if not dummy or not torso or context.Busy[dummy] ~= nil and visitors[dummy] == nil then
			return
		end
		if now - (hopped[dummy] or 0) < 0.45 then
			return
		end
		hopped[dummy] = now
		local mode = dummy:GetAttribute("Mode")
		if mode == "Down" or mode == "Dead" then
			local fall = math.abs(math.min(torso.AssemblyLinearVelocity.Y, 0))
			local up = math.clamp(fall * 0.7 + 28, 30, 60)
			Crowd.Launch(
				context,
				dummy,
				Vector3.new(context.Random:NextNumber(-6, 6), up, context.Random:NextNumber(-6, 6)),
				nil,
				nil,
				true
			)
			Sfx.Play(context, root, "World", "Boing", 0.5, math.clamp(1.4 - up / 100, 0.8, 1.2))
		elseif now - (hopped[torso] or 0) > 3 then
			hopped[torso] = now
			npcs:Emote(dummy, "Hop", 3)
			Crowd.Say(context, dummy, "Laugh")
		end
	end

	local function invite()
		local count = 0
		local now = os.clock()
		for dummy, since in visitors do
			if now - since > 14 or not dummy.Parent then
				dismiss(dummy)
			else
				count += 1
			end
		end
		if count >= capacity or state ~= "Ready" then
			return
		end
		local center = bounceAt.Position
		for _, dummy in npcs:Each() do
			local part = dummy.PrimaryPart
			if part and Crowd.Calm(context, dummy) and (part.Position - center).Magnitude < 60 then
				visitors[dummy] = now
				Crowd.Say(context, dummy, "Wow")
				local current = token
				local function invited(): boolean
					return current == token and visitors[dummy] == now
				end
				Crowd.Summon(context, dummy, {
					Target = entry.Position,
					IsCurrent = invited,
					Arrive = function(ok: boolean)
						if not invited() then
							return
						end
						if not ok then
							visitors[dummy] = nil
							return
						end
						Crowd.Summon(context, dummy, {
							Target = center,
							IsCurrent = invited,
							Arrive = function(arrived: boolean)
								if not invited() then
									return
								end
								if arrived then
									Crowd.Hold(context, dummy, "Bounce")
									npcs:Emote(dummy, "Hop", 3)
								else
									visitors[dummy] = nil
								end
							end,
						})
					end,
				})
				return
			end
		end
	end

	local lastInvite = 0
	life = Jobs.Every(context, "BounceCastleLife", 5, function()
		local now = os.clock()
		if now - lastInvite < 20 then
			return true
		end
		for _, player in Players:GetPlayers() do
			local body = Crowd.Root(player)
			if body and (body.Position - bounceAt.Position).Magnitude < 150 then
				lastInvite = now
				invite()
				break
			end
		end
		return true
	end)

	table.insert(connections, sensor.Touched:Connect(bounce))
	pump = Shape.Prompt(
		Shape.Attachment(model, "Entry") or root,
		"Pump it up (hold)",
		"Bounce castle",
		8,
		14,
		function() end
	)
	table.insert(
		connections,
		pump.PromptButtonHoldBegan:Connect(function(player: Player)
			if state ~= "Ready" then
				return
			end
			pumper = player
			pumping = true
			stunt(player, "BounceCastle")
			Crowd.Caption(model, "Pumping...")
			if not pumpJob then
				pumpJob = Jobs.Every(context, "BounceCastlePump", 1, swell)
			end
		end)
	)
	table.insert(
		connections,
		pump.PromptButtonHoldEnded:Connect(function(player: Player)
			if pumper == player then
				pumping = false
			end
		end)
	)

	local function reset()
		token += 1
		pumping = false
		Jobs.Stop(pumpJob)
		pumpJob = nil
		disembark()
		for dummy in visitors do
			dismiss(dummy)
		end
		table.clear(hopped)
		if floatRig then
			GlideRig.Snap(floatRig, 0)
			GlideRig.Release(floatRig)
			floatRig = nil
		end
		resize(1)
		show(true)
		state = "Ready"
		pump.Enabled = true
	end

	local function stop()
		reset()
		Jobs.Stop(life)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = stop }
end

return BounceCastle
