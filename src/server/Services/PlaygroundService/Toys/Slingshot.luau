--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Slingshot = {}

local maxPull = 40
local holdSeconds = 3
local pullRate = maxPull / 2
local visualPull = 16
local minSpeed, maxSpeed = 60, 205
local maxRange = 700
local colors = Shape.Colors
local rubber = Color3.fromRGB(60, 52, 48)

local function standIn(model: Model)
	for index, x in { -13, 13 } do
		local post = Shape.Part(
			model,
			"Posts",
			Vector3.new(1.4, 16.7, 1.4),
			CFrame.new(x, 8.35, 0),
			colors.Wood,
			Enum.Material.WoodPlanks
		)
		if index > 1 then
			post:SetAttribute("Owner", "Posts")
		end
		Shape.Ball(model, "Tips", 1.4, CFrame.new(x, 16.9, 0), colors.Red, Enum.Material.SmoothPlastic, false)
	end
	local pouch = Shape.Part(
		model,
		"Pouch",
		Vector3.new(3.4, 2.2, 1.2),
		CFrame.new(0, 12, 0),
		rubber,
		Enum.Material.Fabric,
		false
	)
	Shape.Moving(pouch, "Slide", Vector3.zAxis, maxPull, pouch.CFrame)
	Shape.Marker(model, "Pouch", CFrame.new(0, 12, 0))
	Shape.Marker(model, "BandL", CFrame.new(-13, 16.8, 0))
	Shape.Marker(model, "BandR", CFrame.new(13, 16.8, 0))
end

local function band(from: Attachment, to: Attachment, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = "Band"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(rubber)
	beam.Width0, beam.Width1 = 0.4, 0.4
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Parent = parent
	return beam
end

function Slingshot.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local model = Shape.Spawn(context, "Slingshot", Shape.Place(context, zone), context.Root, standIn)
	model.Name = zone.Name
	local root = Shape.Root(model)
	local pouch = Shape.Need(model, "Pouch")
	pouch:SetAttribute("Axis", Vector3.zAxis)
	local group = Motion.Group(model, { "Pouch" })
	local seat = Instance.new("Attachment")
	seat.Name = "Seat"
	seat.WorldCFrame = Shape.At(model, "Pouch")
	seat.Parent = pouch
	local left = Shape.Attachment(model, "BandL") :: Attachment
	local right = Shape.Attachment(model, "BandR") :: Attachment
	local bands = { band(left, seat, pouch), band(right, seat, pouch) }
	local sensor = Shape.Sensor(model, "PouchSensor", Vector3.new(6, 5, 5), CFrame.new(0, 12, 0))
	local floorAhead = (root.CFrame * CFrame.new(0, 0, -4)).Position
	local token = 0
	local loaded: Model? = nil
	local release: (() -> ())? = nil
	local pulling: Player? = nil
	local pullStart = 0
	local fetching = false
	local used: { [string]: boolean } = {}
	local connections: { RBXScriptConnection } = {}
	local pull: ProximityPrompt
	local fetch: ProximityPrompt

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function refresh()
		pull.Enabled = loaded ~= nil
		fetch.Enabled = loaded == nil and not fetching
	end

	local function unload(): Model?
		local dummy = loaded
		loaded = nil
		if release then
			release()
			release = nil
		end
		return dummy
	end

	local function load(dummy: Model)
		if loaded or not dummy.Parent or context.Busy[dummy] ~= nil then
			return
		end
		loaded = dummy
		release = Crowd.Strap(context, dummy, pouch, CFrame.new(0, -0.5, 1.6), true)
		Crowd.Hold(context, dummy, "Slingshot")
		Crowd.Caption(dummy, "This is a bad idea.")
		Crowd.Say(context, dummy, "Scared")
		Sfx.Play(context, pouch, "Gadget", "Strap")
		refresh()
	end

	local function twang(current: number)
		Motion.Slide(group, -2, 120)
		task.delay(0.25, function()
			if current == token then
				Motion.Park(group)
			end
		end)
	end

	local function fire(player: Player, studs: number)
		local dummy = unload()
		refresh()
		if not dummy then
			Motion.Park(group)
			return
		end
		local current = token
		local power = math.clamp(studs / maxPull, 0, 1)
		local angle = math.rad(25 + power * 20)
		local speed = minSpeed + power * (maxSpeed - minSpeed)
		speed = math.min(speed, math.sqrt(maxRange * workspace.Gravity / math.sin(2 * angle)))
		local forward = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local velocity = (forward.Unit * math.cos(angle) + Vector3.yAxis * math.sin(angle)) * speed
		Crowd.Free(context, dummy)
		Crowd.Launch(context, dummy, velocity, player, "Slingshot", true)
		twang(current)
		Sfx.Play(context, pouch, "Gun", "Slingshot", nil, 0.8 + power * 0.4)
		Crowd.Shake(context, pouch.Position, 0.15 + power * 0.25)
		Crowd.Fx(context, Wire.Dust, pouch.Position, forward, 3)
		Crowd.Seen(context, pouch.Position, "Toy", 80, dummy)
		stunt(player, "Slingshot")
		task.delay(0.5, function()
			if dummy.Parent then
				Crowd.Caption(dummy, if power > 0.8 then "Wheeeeee!" else "Whee!")
				Crowd.Say(context, dummy, "Flying")
			end
		end)
	end

	local function snap(player: Player)
		local dummy = unload()
		refresh()
		local current = token
		Sfx.Loop(context, root, "Gadget", "RopeCreak", false)
		Sfx.Play(context, pouch, "Gadget", "RopeSnap")
		for _, beam in bands do
			beam.Enabled = false
		end
		twang(current)
		Crowd.Caption(model, "SNAPPED!")
		Crowd.Shake(context, pouch.Position, 0.4)
		local body = Crowd.Root(player)
		if dummy then
			Crowd.Free(context, dummy)
			local toward = if body then (body.Position - pouch.Position) else root.CFrame.LookVector * -1
			Crowd.Launch(context, dummy, toward.Unit * 55 + Vector3.new(0, 12, 0), player, "Slingshot", true)
			Crowd.Say(context, dummy, "Scream")
		end
		if body then
			local back = (body.Position - pouch.Position) * Vector3.new(1, 0, 1)
			task.delay(0.25, function()
				if current == token then
					Crowd.Knock(
						context,
						player,
						(if back.Magnitude > 0.1 then back.Unit else Vector3.xAxis) * 24,
						"Crate"
					)
				end
			end)
		end
		stunt(player, "SnappedBack")
		task.delay(6, function()
			if current == token then
				for _, beam in bands do
					beam.Enabled = true
				end
				Crowd.Caption(model, "Band restrung.")
			end
		end)
	end

	local function letGo(player: Player)
		if pulling ~= player then
			return
		end
		pulling = nil
		Sfx.Loop(context, root, "Gadget", "RopeCreak", false)
		local studs = (os.clock() - pullStart) * pullRate
		if studs > maxPull then
			snap(player)
		else
			fire(player, studs)
		end
	end

	pull = Shape.Prompt(
		Shape.Attachment(model, "Pouch") or root,
		"Pull back (hold)",
		"Slingshot",
		holdSeconds,
		18,
		function(player: Player)
			letGo(player)
		end
	)
	table.insert(
		connections,
		pull.PromptButtonHoldBegan:Connect(function(player: Player)
			if not loaded or pulling then
				return
			end
			pulling = player
			pullStart = os.clock()
			Motion.Slide(group, visualPull, visualPull / (maxPull / pullRate))
			Sfx.Loop(context, root, "Gadget", "RopeCreak", true)
			Crowd.Seen(context, pouch.Position, "Toy", 40)
			if loaded then
				Crowd.Say(context, loaded, "Beg")
			end
		end)
	)
	table.insert(
		connections,
		pull.PromptButtonHoldEnded:Connect(function(player: Player)
			if pulling == player then
				task.defer(letGo, player)
			end
		end)
	)
	fetch = Shape.Prompt(
		Shape.Attachment(model, "Pouch") or root,
		"Load a dummy",
		"Slingshot",
		0.3,
		18,
		function()
			if loaded or fetching then
				return
			end
			fetching = true
			refresh()
			local current = token
			Crowd.Fetch(context, {
				At = Shape.At(model, "Pouch"),
				Walk = floorAhead,
				Near = 9,
				Owner = model,
				Board = function(dummy: Model)
					fetching = false
					if current == token then
						load(dummy)
					end
					refresh()
				end,
				Fail = function()
					fetching = false
					refresh()
				end,
			})
		end
	)
	table.insert(
		connections,
		sensor.Touched:Connect(function(other: BasePart)
			if loaded or pulling then
				return
			end
			local dummy = Crowd.Npc(other)
			if dummy then
				load(dummy)
			end
		end)
	)
	refresh()

	local function reset()
		token += 1
		pulling = nil
		fetching = false
		local dummy = unload()
		if dummy then
			Crowd.Free(context, dummy)
		end
		Sfx.Loop(context, root, "Gadget", "RopeCreak", false)
		Motion.Park(group)
		for _, beam in bands do
			beam.Enabled = true
		end
		refresh()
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

return Slingshot
