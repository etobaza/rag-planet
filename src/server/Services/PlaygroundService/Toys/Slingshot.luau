--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Glide = require(ReplicatedStorage.Utils.Glide)
local GlideRig = require(script.Parent.Parent.Parent.Parent.Utils.GlideRig)
local Crowd = require(script.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

local Slingshot = {}

local drawSeconds = 2
local overstretchSeconds = 3
local interactionRange = 18
local defaultPull = 16
local minSpeed, maxSpeed = 60, 205
local maxRange = 700
local colors = Shape.Colors
local rubber = Color3.fromRGB(60, 52, 48)
local bandColor = Color3.fromRGB(195, 149, 75)

type Draw = {
	Player: Player,
	Character: Model,
	Prompt: ProximityPrompt,
	Started: number,
	Overstretch: boolean,
}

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
	Shape.Moving(pouch, "Slide", Vector3.zAxis, defaultPull, pouch.CFrame)
	Shape.Marker(model, "Pouch", CFrame.new(0, 12, 0))
	Shape.Marker(model, "BandL", CFrame.new(-13, 16.8, 0))
	Shape.Marker(model, "BandR", CFrame.new(13, 16.8, 0))
end

local function band(from: Attachment, to: Attachment, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = "Band"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(bandColor)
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
	local group = Motion.Group(model, { "Pouch" })
	local pouchHome = Shape.At(model, "Pouch")
	local board = Shape.Attachment(model, "Board") or Shape.Attachment(model, "Pouch") or root
	local function pouchOffset(name: string, offset: CFrame): CFrame
		local marker = Shape.Attachment(model, name)
		return pouch.CFrame:ToObjectSpace(if marker then marker.WorldCFrame else pouchHome * offset)
	end
	local seat = pouchOffset("Seat", CFrame.new(0, 0, -1.3))
	local halfWidth = pouch.Size.X * 0.38
	local bands: { Beam } = {}
	for _, name in { "L", "R" } do
		local tip = assert(Shape.Attachment(model, "Band" .. name))
		local hook = Instance.new("Attachment")
		hook.Name = "PouchBand" .. name
		hook.CFrame =
			pouchOffset("Pouch" .. name, CFrame.new(if name == "L" then -halfWidth else halfWidth, 0, 0))
		hook.Parent = pouch
		table.insert(bands, band(tip, hook, pouch))
	end
	local sensor =
		Shape.Sensor(model, "PouchSensor", Vector3.new(6, 5, 5), root.CFrame:ToObjectSpace(pouchHome))
	local rest = root.CFrame:ToObjectSpace(pouch.CFrame)
	local axis = root.CFrame:VectorToObjectSpace(group.Axis)
	local maxPull = math.clamp(pouch:GetAttribute("Range") :: number? or defaultPull, 1, defaultPull)
	local joint = Instance.new("Weld")
	joint.Name = "SpringJoint"
	joint.C0 = rest
	joint.Part0, joint.Part1 = root, pouch
	joint.Parent = pouch
	for _, part in group.Parts do
		part.Anchored = false
	end
	local spring = GlideRig.new(joint, CFrame.identity, axis, false, rest)
	local recoilTime, settleTime = 0.15, 0.16
	local rebound = {
		Glide.Ease("QuadOut", 0.065, 0, -1.35),
		Glide.Ease("SineInOut", 0.13, -1.35, 0.3),
		Glide.Ease("SineInOut", settleTime, 0.3, 0),
	}
	local reboundTime = 0.065 + 0.13 + settleTime
	local floorAhead = (root.CFrame * CFrame.new(0, 0, -4)).Position
	local token = 0
	local loaded: Model? = nil
	local release: (() -> ())? = nil
	local riderWatch: RBXScriptConnection? = nil
	local removalWatch: RBXScriptConnection? = nil
	local pulling: Draw? = nil
	local fetching = false
	local recovering = false
	local lastRider: Model? = nil
	local ignoreUntil = 0
	local used: { [string]: boolean } = {}
	local connections: { RBXScriptConnection } = {}
	local pull: ProximityPrompt
	local overstretch: ProximityPrompt
	local fetch: ProximityPrompt
	local reset: () -> ()

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function refresh()
		local canDraw = loaded ~= nil and not recovering
		pull.Enabled = canDraw and (not pulling or pulling.Prompt == pull)
		overstretch.Enabled = canDraw and (not pulling or pulling.Prompt == overstretch)
		fetch.Enabled = loaded == nil and not fetching and not recovering
	end

	local function unload(): Model?
		local dummy = loaded
		loaded = nil
		if dummy then
			lastRider, ignoreUntil = dummy, os.clock() + 1
		end
		if riderWatch then
			riderWatch:Disconnect()
			riderWatch = nil
		end
		if removalWatch then
			removalWatch:Disconnect()
			removalWatch = nil
		end
		Crowd.Lease(context, dummy, nil)
		if release then
			release()
			release = nil
		end
		return dummy
	end

	local function canBoard(dummy: Model): boolean
		return dummy.Parent ~= nil
			and Crowd.Torso(dummy) ~= nil
			and context.Busy[dummy] == nil
			and dummy:GetAttribute("Mode") ~= "Held"
	end

	local function load(dummy: Model)
		if loaded or recovering or not canBoard(dummy) then
			return
		end
		loaded = dummy
		release = Crowd.Strap(context, dummy, pouch, seat, true, "SitGround")
		riderWatch = dummy:GetAttributeChangedSignal("Mode"):Connect(function()
			if loaded == dummy and dummy:GetAttribute("Mode") == "Held" then
				reset()
			end
		end)
		removalWatch = dummy.Destroying:Connect(function()
			if loaded == dummy then
				reset()
			end
		end)
		Crowd.Caption(model, "Dummy loaded")
		Crowd.Caption(dummy, "This is a bad idea.")
		Crowd.Say(context, dummy, "Scared")
		Sfx.Play(context, pouch, "Gadget", "Strap")
		refresh()
	end

	local function launch(dummy: Model, velocity: Vector3, player: Player, run: number): boolean
		RunService.Heartbeat:Wait()
		local torso = Crowd.Torso(dummy)
		if run ~= token or not torso or not canBoard(dummy) then
			return false
		end
		if torso:CanSetNetworkOwnership() then
			torso:SetNetworkOwner(nil)
		end
		Crowd.Launch(context, dummy, velocity, player, "Slingshot", true)
		return true
	end

	local function fire(player: Player, power: number)
		local dummy = unload()
		if not dummy or not dummy.Parent or dummy:GetAttribute("Mode") == "Held" then
			return
		end
		local current = token
		local angle = math.rad(25 + power * 20)
		local speed = minSpeed + power * (maxSpeed - minSpeed)
		speed = math.min(speed, math.sqrt(maxRange * workspace.Gravity / math.sin(2 * angle)))
		local forward = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local velocity = (forward.Unit * math.cos(angle) + Vector3.yAxis * math.sin(angle)) * speed
		if not launch(dummy, velocity, player, current) then
			return
		end
		Sfx.Play(context, pouch, "Gun", "Slingshot", nil, 0.8 + power * 0.4)
		Crowd.Shake(context, pouch.Position, 0.15 + power * 0.25)
		Crowd.Fx(context, Wire.Dust, pouch.Position, forward, 3)
		Crowd.Seen(context, pouch.Position, "Toy", 80, dummy)
		stunt(player, "Slingshot")
		task.delay(0.5, function()
			if current == token and dummy.Parent then
				Crowd.Caption(dummy, if power > 0.8 then "Wheeeeee!" else "Whee!")
				Crowd.Say(context, dummy, "Flying")
			end
		end)
	end

	local function snap(player: Player)
		local dummy = unload()
		local current = token
		Sfx.Play(context, pouch, "Gadget", "RopeSnap")
		for _, beam in bands do
			beam.Enabled = false
		end
		Crowd.Caption(model, "SNAPPED!")
		Crowd.Shake(context, pouch.Position, 0.4)
		local body = Crowd.Root(player)
		if dummy and dummy.Parent and dummy:GetAttribute("Mode") ~= "Held" then
			local toward = if body then body.Position - pouch.Position else Vector3.zero
			local direction = if toward.Magnitude > 0.1 then toward.Unit else -root.CFrame.LookVector
			if launch(dummy, direction * 55 + Vector3.new(0, 12, 0), player, current) then
				Crowd.Say(context, dummy, "Scream")
			end
		end
		if current ~= token then
			return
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
	end

	local function nearby(player: Player): boolean
		local body = Crowd.Root(player)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local at = if board:IsA("Attachment") then board.WorldPosition else board.Position
		return body ~= nil
			and humanoid ~= nil
			and humanoid.Health > 0
			and player:GetAttribute("Walking") == true
			and (body.Position - at).Magnitude <= interactionRange + 1
	end

	local function letGo(active: Draw, completed: boolean)
		if pulling ~= active then
			return
		end
		local player = active.Player
		pulling = nil
		recovering = true
		local drawn = GlideRig.Value(spring)
		GlideRig.Snap(spring, drawn)
		Sfx.Loop(context, root, "Gadget", "RopeCreak", false)
		refresh()
		local current = token
		local power = math.clamp(drawn / maxPull, 0, 1)
		local snapped = active.Overstretch
			and completed
			and os.clock() - active.Started >= overstretchSeconds - 0.15
		local canceled = player.Character ~= active.Character
			or not nearby(player)
			or (active.Overstretch and not snapped)
			or (not completed and power < 0.08)
		if canceled then
			GlideRig.Play(spring, { Glide.Ease("SineInOut", settleTime, drawn, 0) })
			task.wait(settleTime)
			if current == token then
				GlideRig.Apply(spring, 0)
				recovering = false
				refresh()
			end
			return
		end
		if snapped then
			snap(player)
		end
		if current ~= token then
			return
		end
		local swing = table.clone(rebound)
		table.insert(swing, 1, Glide.Ease("CubicIn", recoilTime, drawn, 0))
		GlideRig.Play(spring, swing)
		task.wait(recoilTime)
		if current ~= token then
			return
		end
		GlideRig.Apply(spring, 0)
		if not snapped then
			fire(player, power)
		end
		task.wait(reboundTime)
		if current ~= token then
			return
		end
		if snapped then
			task.wait(5.5)
			if current ~= token then
				return
			end
			for _, beam in bands do
				beam.Enabled = true
			end
			Crowd.Caption(model, "Band restrung.")
		end
		recovering = false
		refresh()
	end

	local function drawPrompt(action: string, hold: number, snaps: boolean): ProximityPrompt
		local prompt: ProximityPrompt
		prompt = Shape.Prompt(board, action, "Slingshot", hold, interactionRange, function(player)
			local active = pulling
			if active and active.Player == player and active.Prompt == prompt then
				letGo(active, true)
			end
		end)
		table.insert(
			connections,
			prompt.PromptButtonHoldBegan:Connect(function(player: Player)
				local dummy, character = loaded, player.Character
				if
					not dummy
					or not character
					or not prompt.Enabled
					or pulling
					or recovering
					or not nearby(player)
				then
					return
				end
				token += 1
				local active: Draw = {
					Player = player,
					Character = character,
					Prompt = prompt,
					Started = os.clock(),
					Overstretch = snaps,
				}
				pulling = active
				refresh()
				GlideRig.Play(spring, {
					Glide.Ease("QuadOut", drawSeconds, GlideRig.Value(spring), maxPull),
				})
				Crowd.Lease(context, dummy, player)
				Sfx.Loop(context, root, "Gadget", "RopeCreak", true)
				Crowd.Seen(context, pouch.Position, "Toy", 40)
				Crowd.Say(context, dummy, "Beg")
				task.delay(hold + 0.25, letGo, active, not snaps)
			end)
		)
		table.insert(
			connections,
			prompt.PromptButtonHoldEnded:Connect(function(player: Player)
				local active = pulling
				if active and active.Player == player and active.Prompt == prompt then
					if snaps and os.clock() - active.Started >= hold - 0.15 then
						task.delay(0.15, letGo, active, false)
					else
						task.defer(letGo, active, false)
					end
				end
			end)
		)
		return prompt
	end

	pull = drawPrompt("Draw and launch", drawSeconds, false)
	overstretch = drawPrompt("Overstretch bands", overstretchSeconds, true)
	overstretch.KeyboardKeyCode = Enum.KeyCode.F
	overstretch.GamepadKeyCode = Enum.KeyCode.ButtonY
	fetch = Shape.Prompt(board, "Load a dummy", "Slingshot", 0.3, interactionRange, function(player)
		if loaded or fetching or recovering or not nearby(player) then
			return
		end
		fetching = true
		refresh()
		token += 1
		local current = token
		Crowd.Fetch(context, {
			At = CFrame.new(floorAhead + Vector3.yAxis * 3),
			Walk = floorAhead,
			Near = 9,
			Owner = model,
			IsCurrent = function()
				return current == token
			end,
			CanBoard = canBoard,
			Board = function(dummy: Model)
				fetching = false
				load(dummy)
				refresh()
			end,
			Fail = function()
				fetching = false
				refresh()
			end,
		})
	end)
	table.insert(
		connections,
		sensor.Touched:Connect(function(other: BasePart)
			if loaded or fetching or recovering then
				return
			end
			local dummy = Crowd.Npc(other)
			if dummy and (dummy ~= lastRider or os.clock() >= ignoreUntil) then
				load(dummy)
			end
		end)
	)
	refresh()

	reset = function()
		token += 1
		pulling = nil
		fetching = false
		recovering = false
		unload()
		GlideRig.Snap(spring, 0)
		Sfx.Loop(context, root, "Gadget", "RopeCreak", false)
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
