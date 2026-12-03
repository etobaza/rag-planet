--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Parent.Crowd)
local Motion = require(script.Parent.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Parent.Types)

export type Handle = { Reset: () -> (), Stop: () -> () }

local Piano = {}

local riseSeconds = 10
local rehoistSeconds = 40
local telegraph = 1.2
local crushDamage = 28
local colors = Shape.Colors

local function hoistStandIn(model: Model)
	Shape.Part(
		model,
		"Davit",
		Vector3.new(1, 6.7, 1),
		CFrame.new(0, 3.35, 4),
		colors.Yellow,
		Enum.Material.Metal
	)
	local arm = Shape.Part(
		model,
		"Davit",
		Vector3.new(1, 1, 14.5),
		CFrame.new(0, 6.2, -2.5),
		colors.Yellow,
		Enum.Material.Metal
	)
	arm:SetAttribute("Owner", "Davit")
	Shape.Part(
		model,
		"Brace",
		Vector3.new(0.5, 4.7, 0.5),
		CFrame.new(0, 4, 2.3) * CFrame.Angles(math.rad(40), 0, 0),
		colors.Dark,
		Enum.Material.Metal,
		false
	)
	Shape.Part(
		model,
		"Pulley",
		Vector3.new(1, 1.4, 1),
		CFrame.new(0, 5.4, -9.2),
		colors.Dark,
		Enum.Material.Metal,
		false
	)
	local block = Shape.Part(
		model,
		"Block",
		Vector3.new(1.2, 2.3, 0.7),
		CFrame.new(0, 3.1, -9.2),
		colors.Red,
		Enum.Material.Metal
	)
	Shape.Moving(block, "Slide", Vector3.new(0, -1, 0), 0, block.CFrame)
	local rope = Shape.Part(
		model,
		"Rope",
		Vector3.new(0.15, 0.8, 0.15),
		CFrame.new(0, 4.6, -9.2),
		colors.Wood,
		Enum.Material.Fabric,
		false
	)
	Shape.Moving(rope, "Slide", Vector3.new(0, -1, 0), 0, rope.CFrame)
	Shape.Marker(model, "Hook", CFrame.new(0, 2.3, -9.2))
end

local function pianoStandIn(model: Model)
	Shape.Part(
		model,
		"Body",
		Vector3.new(5.6, 1.4, 9.4),
		CFrame.new(0, 3.1, 0),
		colors.Rubber,
		Enum.Material.SmoothPlastic
	)
	local legs = Shape.Part(
		model,
		"Legs",
		Vector3.new(0.6, 2.5, 0.6),
		CFrame.new(-2.2, 1.25, -3.6),
		colors.Rubber,
		Enum.Material.SmoothPlastic
	)
	for _, at in { Vector3.new(2.2, 1.25, -3.6), Vector3.new(0, 1.25, 4) } do
		local leg = Shape.Part(
			model,
			"Legs",
			Vector3.new(0.6, 2.5, 0.6),
			CFrame.new(at),
			colors.Rubber,
			Enum.Material.SmoothPlastic
		)
		leg:SetAttribute("Owner", "Legs")
	end
	legs.CastShadow = false
	local lid = Shape.Part(
		model,
		"Lid",
		Vector3.new(5.2, 0.2, 8.1),
		CFrame.new(0, 3.85, 0.65),
		colors.Rubber,
		Enum.Material.SmoothPlastic
	)
	Shape.Moving(lid, "Hinge", Vector3.new(0, 0, -1), 30, lid.CFrame * CFrame.new(-2.6, 0, 0))
	Shape.Part(model, "Keys", Vector3.new(5, 0.15, 0.9), CFrame.new(0, 3.55, -4.3), colors.White, nil, false)
	Shape.Part(
		model,
		"BlackKeys",
		Vector3.new(4.36, 0.2, 0.5),
		CFrame.new(-0.2, 3.71, -4.15),
		colors.Dark,
		nil,
		false
	)
	Shape.Marker(model, "Hook", CFrame.new(0, 5.2, 0.6))
end

local function attach(parent: BasePart, name: string, world: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = parent.CFrame:ToObjectSpace(world)
	attachment.Parent = parent
	return attachment
end

function Piano.Build(context: Types.Context, parent: Model, roof: CFrame, place: CFrame): Handle
	local hoist = Shape.Spawn(context, "PianoHoist", roof, parent, hoistStandIn)
	hoist.Name = "PianoHoist"
	local hook = Shape.At(hoist, "Hook")
	local ground = CFrame.new(hook.X, place.Y, hook.Z) * place.Rotation
	local piano = Shape.Spawn(context, "GrandPiano", ground * CFrame.new(0, 0, -0.6), parent, pianoStandIn)
	piano.Name = "GrandPiano"
	local body = Shape.Need(piano, "Body")
	local lid = Shape.Need(piano, "Lid")
	local settledY = body.Position.Y
	body:SetAttribute("Axis", Vector3.yAxis)
	local group = Motion.Group(piano, { "Body", "Legs", "Lid", "Keys", "BlackKeys" })
	local liftPoint = Shape.At(piano, "Hook")
	local height = hook.Y - liftPoint.Y
	local halfHeight = (
		math.abs(lid.CFrame.RightVector.Y) * lid.Size.X
		+ math.abs(lid.CFrame.UpVector.Y) * lid.Size.Y
		+ math.abs(lid.CFrame.LookVector.Y) * lid.Size.Z
	) / 2
	local tie = CFrame.new(liftPoint.X, lid.Position.Y + halfHeight - 0.015, liftPoint.Z)
	local beam = Instance.new("Beam")
	beam.Name = "Rope"
	beam.Attachment0 = attach(Shape.Root(hoist), "RopeTop", hook)
	beam.Attachment1 = attach(body, "RopeEnd", tie)
	beam.Color = ColorSequence.new(colors.Wood)
	beam.Width0, beam.Width1 = 0.2, 0.2
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Parent = body
	local shadow = Shape.Cylinder(
		parent,
		"PianoShadow",
		0.12,
		2,
		CFrame.identity,
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		false
	)
	shadow.CFrame = ground * CFrame.new(0, 0.08, -0.6) * CFrame.Angles(0, 0, math.pi / 2)
	shadow.Transparency = 1
	shadow.CastShadow = false

	local npcs = context.Services.NpcService
	local token = 0
	local state: string = "Up"
	local connections: { RBXScriptConnection } = {}
	local used: { [string]: boolean } = {}
	local lever: Controls.Control

	local function stunt(player: Player?, key: string)
		if player and not used[player.UserId .. key] then
			used[player.UserId .. key] = true
			context.Stunt(player, key)
		end
	end

	local function hoisted()
		Motion.Park(group)
		Motion.Shift(group, height)
		beam.Enabled = true
		state = "Up"
		lever.Enable(true)
	end

	local function rehoist(current: number)
		if current ~= token then
			return
		end
		state = "Rising"
		Motion.Park(group)
		beam.Enabled = true
		Crowd.Caption(parent, "Movers: 'Again? Fine.'")
		Sfx.Play(context, Shape.Root(hoist), "Gadget", "Rope")
		Motion.Slide(group, height, height / riseSeconds)
		task.delay(riseSeconds + 0.3, function()
			if current == token then
				hoisted()
			end
		end)
	end

	local function grow(size: number)
		shadow.Size = Vector3.new(0.12, size, size)
		shadow.Transparency = 0.45
	end

	local function crush(current: number, by: Player?)
		if current ~= token then
			return
		end
		shadow.Transparency = 1
		local at = body.Position
		local speed = math.sqrt(2 * workspace.Gravity * height)
		Crowd.Shake(context, at, 0.5)
		Crowd.Fx(context, Wire.Dust, at - Vector3.new(0, 2, 0), Vector3.yAxis, 8)
		Sfx.Play(context, body, "Hit", "Crash", nil, math.clamp(speed / 45, 0.7, 1.2))
		Sfx.Play(context, body, "Hit", "Wood")
		Crowd.Seen(context, at, "Crash", 60)
		local hitbox = CFrame.new(at) * ground.Rotation
		local footprint = Vector3.new(body.Size.X + 0.35, 6, body.Size.Z + 0.35)
		local models, players = Crowd.Query(context, hitbox, footprint, true)
		local crushed = 0
		for index, dummy in models do
			if index > 8 then
				break
			end
			local torso = Crowd.Torso(dummy)
			if not torso then
				continue
			end
			local nearby = hitbox:PointToObjectSpace(torso.Position)
			if math.abs(nearby.X) > footprint.X * 0.5 or math.abs(nearby.Z) > footprint.Z * 0.5 then
				continue
			end
			crushed += 1
			Crowd.Hurt(context, dummy, nil, Body.Blunt, crushDamage, Vector3.zero, by)
			npcs:Ragdoll(dummy, 4)
			Crowd.Say(context, dummy, "Hurt")
			task.delay(1.5, function()
				if dummy.Parent then
					Crowd.Caption(dummy, "...in C minor?")
				end
			end)
		end
		for _, player in players do
			local root = Crowd.Root(player)
			if root then
				local nearby = hitbox:PointToObjectSpace(root.Position)
				if math.abs(nearby.X) > footprint.X * 0.5 or math.abs(nearby.Z) > footprint.Z * 0.5 then
					continue
				end
				local away = (root.Position - at) * Vector3.new(1, 0, 1)
				Crowd.Knock(
					context,
					player,
					(if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 14,
					"Crate"
				)
			end
		end
		if crushed >= 1 then
			stunt(by, "Piano")
		end
		if crushed >= 3 then
			stunt(by, "PianoTriple")
		end
		Crowd.Caption(piano, if crushed > 0 then "PIANO KO" else "*crash chord*")
		state = "Down"
		task.delay(rehoistSeconds, function()
			rehoist(current)
		end)
	end

	local function release(by: Player?)
		if state ~= "Up" then
			return
		end
		state = "Telegraph"
		token += 1
		local current = token
		lever.Enable(false)
		Sfx.Play(context, Shape.Root(hoist), "Gadget", "RopeCreak")
		Crowd.Seen(context, ground.Position, "Toy", 50)
		local below = Crowd.Query(context, ground * CFrame.new(0, 3, 0), Vector3.new(20, 6, 20))
		for _, dummy in below do
			Crowd.Say(context, dummy, "Curious")
		end
		grow(2)
		task.delay(telegraph / 3, function()
			if current == token then
				grow(5)
			end
		end)
		task.delay(telegraph * 2 / 3, function()
			if current == token then
				grow(8)
			end
		end)
		task.delay(telegraph, function()
			if current ~= token then
				return
			end
			state = "Falling"
			beam.Enabled = false
			Sfx.Play(context, Shape.Root(hoist), "Gadget", "RopeSnap")
			for _, part in group.Parts do
				part.Anchored = false
			end
			pcall(body.SetNetworkOwner, body, nil)
			local falling, began = false, os.clock()
			while current == token and body.Parent do
				local vy = body.AssemblyLinearVelocity.Y
				falling = falling or vy < -9
				if body.Position.Y <= settledY + 0.14 or (falling and vy > -2) then
					crush(current, by)
					break
				end
				if os.clock() - began > 1.8 then
					crush(current, by)
					break
				end
				RunService.Heartbeat:Wait()
			end
		end)
	end

	lever = Controls.Add(
		context,
		"Lever",
		place * CFrame.new(20, 0, -18),
		"Let go of the rope",
		"Piano hoist",
		0.3,
		release
	)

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
				if last - value >= 5 then
					local by = target:GetAttribute("HitBy")
					release(if type(by) == "number" then Players:GetPlayerByUserId(by) else nil)
				end
			end)
		)
	end
	watch(hoist, "Health")
	for _, child in hoist:GetChildren() do
		if
			child:IsA("BasePart")
			and child.Name ~= "Root"
			and (child:GetAttribute("Owner") ~= nil or child.Anchored and child.CanQuery)
		then
			watch(child, "Breakable")
		end
	end
	hoisted()

	local function reset()
		token += 1
		shadow.Transparency = 1
		hoisted()
	end

	return {
		Reset = reset,
		Stop = function()
			reset()
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
		end,
	}
end

return Piano
