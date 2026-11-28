--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Body = require(ReplicatedStorage.Sandbox.Body)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Wire = require(ReplicatedStorage.Sandbox.Wire)
local Controls = require(script.Parent.Parent.Controls)
local Crowd = require(script.Parent.Parent.Crowd)
local Jobs = require(script.Parent.Parent.Jobs)
local Motion = require(script.Parent.Parent.Motion)
local Sfx = require(script.Parent.Parent.Sfx)
local Shape = require(script.Parent.Parent.Shape)
local Types = require(script.Parent.Parent.Types)

type Phase = "Idle" | "Mixing" | "Coasting"
type Rider = { Model: Model, NextStir: number }

local Mixer = {}

local runSeconds = 30
local spinSpeed = 2.4
local spinTime = 1.5
local capacity = 2
local colors = Shape.Colors
local drumAxis = Vector3.new(0, 0.40673664, 0.91354546)
local drumUp = Vector3.new(0, 0.91354546, -0.40673664)

local function standIn(model: Model)
	local metal = Enum.Material.Metal
	local root = Shape.Root(model).CFrame
	local center = Vector3.new(0, 7.25, -1.95)
	Shape.Part(model, "Frame", Vector3.new(9.8, 1.1, 12), CFrame.new(0, 1.6, -2.2), colors.Dark, metal)
	for _, side in { -1, 1 } do
		Shape.Part(
			model,
			"Yoke",
			Vector3.new(0.7, 4.7, 2.0),
			CFrame.new(side * 4.8, 3.45, -2.2),
			colors.Dark,
			metal
		)
		for _, z in { -4.75, -2.01 } do
			Shape.Cylinder(model, "Wheel", 0.96, 2.44, CFrame.new(side * 5.47, 1.22, z), colors.Rubber, metal)
		end
	end
	local marker = CFrame.lookAlong(center, drumAxis, drumUp)
	local drum = Shape.Part(model, "Drum", Vector3.one, CFrame.new(center), colors.Orange, metal, false)
	drum.Transparency = 1
	Shape.Moving(drum, "Spin", drumAxis, 0, root * CFrame.new(center))
	for index = 0, 11 do
		local angle = index * math.pi / 6
		local radial = marker.RightVector * math.cos(angle) + drumUp * math.sin(angle)
		local tangent = drumAxis:Cross(radial)
		local cframe = CFrame.fromMatrix(center + radial * 3.29, tangent, drumAxis)
		local wall = Shape.Part(model, "Wall", Vector3.new(1.84, 10.56, 0.34), cframe, colors.Orange, metal)
		wall:SetAttribute("Owner", "Drum")
	end
	local back = Shape.Cylinder(
		model,
		"Back",
		0.3,
		6.48,
		CFrame.fromMatrix(center - drumAxis * 5.15, drumAxis, drumUp),
		colors.Dark,
		metal
	)
	back:SetAttribute("Owner", "Drum")
	Shape.Part(
		model,
		"Landing",
		Vector3.new(6.9, 0.35, 2.66),
		CFrame.new(1.19, 6.125, 5.59),
		colors.Steel,
		metal
	)
	for step = 0, 9 do
		Shape.Part(
			model,
			"Tread",
			Vector3.new(4.56, 0.27, 0.485),
			CFrame.new(0, 6.16 - step * 0.60, 6.91 + 0.48 * (step + 0.5)),
			colors.Steel,
			metal
		)
	end
	Shape.Marker(model, "Mouth", CFrame.lookAlong(center + drumAxis * 5.32, drumAxis, drumUp))
	Shape.Marker(model, "Bowl", CFrame.lookAlong(center + drumAxis * 0.91 - drumUp * 0.38, drumAxis, drumUp))
	Shape.Marker(model, "Load", CFrame.new(3.31, 7.18, 5.67))
	Shape.Marker(model, "Approach", CFrame.new(0, 0, 11.85))
	Shape.Marker(model, "Control", CFrame.new(-8.12, 0, -5.17))
end

local function contained(mouth: CFrame, at: Vector3, spill: boolean): boolean
	local localAt = mouth:PointToObjectSpace(at)
	local axial = localAt.Z
	if axial < (if spill then -1.6 else -0.2) or axial > 10.30 then
		return false
	end
	local towardMouth = 2.25 + math.max(axial, 0) * 0.37
	local towardRear = 1.94 + (10.30 - axial) * 0.64
	local radius = math.min(3.66, towardMouth, towardRear) + (if spill then 0.32 else 0)
	return Vector2.new(localAt.X, localAt.Y).Magnitude <= radius
end

local function rigAvailable(context: Types.Context, model: Model): boolean
	local mode = model:GetAttribute("Mode")
	return model.Parent ~= nil
		and mode ~= "Held"
		and mode ~= "Frozen"
		and model:GetAttribute("Gibbed") ~= true
		and context.Busy[model] == nil
end

local function discharge(
	context: Types.Context,
	rider: Rider,
	mouth: CFrame,
	side: number,
	operator: Player?,
	mixed: boolean
)
	local model = rider.Model
	local torso = Crowd.Torso(model)
	local busy = context.Busy[model]
	if busy == "Mixer" then
		Crowd.Free(context, model)
	elseif mixed or busy ~= nil then
		return
	end
	if not torso or not rigAvailable(context, model) or not contained(mouth, torso.Position, true) then
		return
	end
	local exit = mouth * CFrame.new(side * 0.84, 0.40, -2.36)
	model:PivotTo(model:GetPivot() + (exit.Position - torso.Position))
	local out = mouth.LookVector
	local velocity = out * (if mixed then 38 else 20) + Vector3.yAxis * 9 + mouth.RightVector * side * 1.7
	task.spawn(function()
		RunService.Heartbeat:Wait()
		if not torso.Parent or not rigAvailable(context, model) then
			return
		end
		if torso:CanSetNetworkOwnership() then
			torso:SetNetworkOwner(nil)
		end
		Crowd.Launch(
			context,
			model,
			velocity,
			if mixed then operator else nil,
			if mixed then "Mixer" else nil,
			true
		)
		if mixed then
			Crowd.Caption(model, "Thoroughly mixed")
			Crowd.Say(context, model, "Dizzy")
		end
		task.delay(0.45, function()
			if torso.Parent == model and torso:CanSetNetworkOwnership() and rigAvailable(context, model) then
				torso:SetNetworkOwnershipAuto()
			end
		end)
	end)
end

function Mixer.Build(context: Types.Context, zone: Types.Zone): Types.Machine
	local place = Shape.Place(context, zone)
	local model = Shape.Spawn(context, "CementMixer", place, context.Root, standIn)
	if not Shape.Attachment(model, "Bowl") then
		model:Destroy()
		model = Shape.Model("CementMixer", place)
		standIn(model)
		model.Parent = context.Root
	end
	model.Name = zone.Name
	local root = Shape.Root(model)
	local names = if Shape.Find(model, "Vanes") then { "Drum", "Vanes" } else { "Drum" }
	local drum = Motion.Group(model, names)
	local restPose = table.clone(drum.Rest)
	local mouth = Shape.At(model, "Mouth")
	local bowl = Shape.At(model, "Bowl")
	local approach = Shape.At(model, "Approach")
	local loadAt = Shape.At(model, "Load")
	local outlet = mouth.LookVector
	local query = mouth * CFrame.new(0, 0, 4.2)
	local querySize = Vector3.new(9.2, 9.2, 12.4)
	local token = 0
	local phase: Phase = "Idle"
	local fetching = false
	local riders: { Rider } = {}
	local operator: Player? = nil
	local job: Types.Job? = nil
	local control: Controls.Control
	local feedPrompt: ProximityPrompt
	local used: { [number]: boolean } = {}

	local function refresh()
		control.Enable(phase ~= "Coasting")
		control.Prompt.ActionText = if phase == "Mixing" then "Stop mixer" else "Start mixer"
		feedPrompt.Enabled = phase ~= "Coasting" and not fetching and #riders < capacity
		feedPrompt.ActionText = if phase == "Idle" then "Load and start" else "Feed a dummy"
	end

	local function admit(body: Model, placeInside: boolean, now: number): boolean
		local torso = Crowd.Torso(body)
		if #riders >= capacity or not torso or not rigAvailable(context, body) then
			return false
		end
		Crowd.Hold(context, body, "Mixer")
		local npcs = context.Services.NpcService
		npcs:Ragdoll(body, spinTime + 2)
		if placeInside then
			local side = if #riders == 0 then 0.90 else -0.90
			local target = bowl * CFrame.new(side, 0.12, 0)
			body:PivotTo(body:GetPivot() + (target.Position - torso.Position))
			torso.AssemblyLinearVelocity = -outlet * 3
		end
		table.insert(riders, { Model = body, NextStir = now + 0.65 })
		Crowd.Caption(body, "In the mix")
		Crowd.Say(context, body, "Scared")
		refresh()
		return true
	end

	local function stir(now: number)
		for index = #riders, 1, -1 do
			local rider = riders[index]
			local body = rider.Model
			local torso = Crowd.Torso(body)
			local owns = context.Busy[body] == "Mixer"
			if
				not owns
				or not torso
				or body:GetAttribute("Mode") == "Held"
				or not contained(mouth, torso.Position, true)
			then
				if owns then
					Crowd.Free(context, body)
				end
				table.remove(riders, index)
				refresh()
			elseif now >= rider.NextStir then
				rider.NextStir = now + 1.15
				local offset = mouth:PointToObjectSpace(torso.Position)
				local side = if offset.X > 0 then -1 else 1
				local force = (Vector3.yAxis * 10 + mouth.RightVector * side * 3) * Ragdoll.Mass(body)
				local npcs = context.Services.NpcService
				npcs:Ragdoll(body, spinTime + 2)
				npcs:Push(body, torso, force, operator)
				Crowd.Hurt(context, body, torso, Body.Blunt, 3, Vector3.zero, operator)
				Sfx.Play(context, drum.Primary, "Hit", "Thunk", 0.35)
			end
		end
		if #riders < capacity then
			for _, body in Crowd.Query(context, query, querySize) do
				local torso = Crowd.Torso(body)
				if torso and contained(mouth, torso.Position, false) then
					admit(body, false, now)
				elseif torso and rigAvailable(context, body) and body:GetAttribute("Mode") == "Down" then
					local at = mouth:PointToObjectSpace(torso.Position)
					local reach = Vector2.new(at.X, at.Y).Magnitude
					if
						at.Z >= -1.8
						and at.Z < -0.2
						and reach < 1.95
						and torso.AssemblyLinearVelocity.Magnitude < 22
					then
						context.Services.NpcService:Push(
							body,
							torso,
							-outlet * 4 * Ragdoll.Mass(body),
							operator
						)
					end
				end
			end
		end
	end

	local function park(mixed: boolean)
		for index, rider in riders do
			discharge(context, rider, mouth, if index == 1 then 1 else -1, operator, mixed)
		end
		if mixed and #riders > 0 then
			Crowd.Fx(context, Wire.Dust, mouth.Position, outlet, 8)
			Crowd.Shake(context, mouth.Position, 0.25)
		end
		table.clear(riders)
		for index, part in drum.Parts do
			drum.Rest[index] = if mixed then part.CFrame else restPose[index]
		end
		Motion.Park(drum)
		phase = "Idle"
		operator = nil
		refresh()
	end

	local function silence()
		Jobs.Stop(job)
		job = nil
		Sfx.Loop(context, drum.Primary, "World", "GrindLoop", false)
		Sfx.Loop(context, root, "World", "Motor", false)
	end

	local function finish()
		if phase ~= "Mixing" then
			return
		end
		token += 1
		local stopToken = token
		fetching = false
		phase = "Coasting"
		refresh()
		silence()
		Motion.Spin(drum, 0, spinSpeed / spinTime)
		task.delay(spinTime + 0.10, function()
			if stopToken == token then
				park(true)
			end
		end)
	end

	local function start(player: Player)
		if phase ~= "Idle" then
			return
		end
		phase = "Mixing"
		operator = player
		refresh()
		if not used[player.UserId] then
			used[player.UserId] = true
			context.Stunt(player, "Mixer")
		end
		Crowd.Caption(model, "Mixing...")
		Sfx.Play(context, root, "World", "EngineStart")
		Sfx.Loop(context, root, "World", "Motor", true, 0.85)
		Sfx.Loop(context, drum.Primary, "World", "GrindLoop", true, 0.55)
		Crowd.Seen(context, mouth.Position, "Toy", 50)
		Motion.Spin(drum, spinSpeed, spinSpeed / spinTime)
		local stopsAt = os.clock() + runSeconds
		job = Jobs.Every(context, "Mixer", 0.2, function()
			local now = os.clock()
			if now >= stopsAt then
				finish()
				return false
			end
			stir(now)
			return true
		end)
	end

	local function send(player: Player)
		local playerRoot = Crowd.Root(player)
		if phase == "Coasting" or fetching or #riders >= capacity or not playerRoot then
			return
		end
		local delta = playerRoot.Position - loadAt.Position
		if player:GetAttribute("Walking") ~= true or delta.Magnitude > 9 or delta.Y < -2.4 then
			return
		end
		fetching = true
		local request = token
		refresh()
		Crowd.Fetch(context, {
			At = approach + Vector3.yAxis * 3,
			Walk = approach.Position,
			Near = 6,
			Owner = model,
			IsCurrent = function()
				return request == token and fetching
			end,
			CanBoard = function(body)
				return #riders < capacity and rigAvailable(context, body)
			end,
			Board = function(body: Model)
				fetching = false
				if admit(body, true, os.clock()) and phase == "Idle" then
					start(player)
				end
				refresh()
			end,
			Fail = function()
				fetching = false
				refresh()
			end,
		})
	end

	local at = Shape.At(model, "Control")
	control = Controls.Add(context, "Button", at, "Start mixer", "Cement mixer", 0.3, function(player)
		local playerRoot = Crowd.Root(player)
		if
			not playerRoot
			or player:GetAttribute("Walking") ~= true
			or (at.Position - playerRoot.Position).Magnitude > 14
		then
			return
		end
		if phase == "Mixing" then
			finish()
		else
			start(player)
		end
	end)
	feedPrompt =
		Shape.Prompt(Shape.Attachment(model, "Load") or root, "Load and start", "Cement mixer", 0.3, 8, send)
	feedPrompt.RequiresLineOfSight = true
	refresh()

	local function reset()
		token += 1
		fetching = false
		silence()
		park(false)
	end

	return { Name = zone.Name, Model = model, Reset = reset, Stop = reset }
end

return Mixer
