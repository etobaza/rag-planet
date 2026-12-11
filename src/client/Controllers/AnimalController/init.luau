--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Animals = require(ReplicatedStorage.Config.Animals)
local Packets = require(ReplicatedStorage.Packets)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Cues = require(script.Cues)
local Expression = require(script.Expression)
local Gaze = require(script.Gaze)
local Petting = require(script.Petting)
local Quad = require(script.Poses.Quad)
local RexPose = require(script.Poses.Rex)
local Rigs = require(script.Rigs)
local Silk = require(script.Silk)
local SnakePose = require(script.Poses.Snake)
local Solve = require(script.Solve)
local SpiderPose = require(script.Poses.Spider)
local Startle = require(script.Startle)
local Types = require(script.Types)
local Views = require(script.Views)
local Water = require(script.Poses.Water)

type View = Types.View

local AnimalController = { Name = "AnimalController" }
local controllers: { [string]: any } = {}
local library: Rigs.Library = {}
local folder: Folder? = nil
local views: { [Instance]: View } = {}
local list: { View } = {}
local connections: { RBXScriptConnection } = {}
local data: any = nil
local parts: { BasePart } = {}
local frames: { CFrame } = {}
local npcs: { [number]: Model } = {}
local npcScanAt = 0
local frameCount = 0
local lowMode = false
local session: Petting.Session? = nil
local petView = Vide.source(nil :: View?)
local alive = false
local me: BasePart? = nil
local teleport = 25
local glide = 1.15
local stiffness = 12

local poses: { [string]: Types.Pose } = {
	Shark = Water.Shark,
	Croc = Water.Croc,
	Bear = Quad.Pose,
	Bull = Quad.Pose,
	Gorilla = Quad.Pose,
	Dog = Quad.Pose,
	Cat = Quad.Pose,
	Rex = RexPose.Pose,
	Spider = SpiderPose.Pose,
	Snake = SnakePose.Pose,
}
local culls: { [string]: number } = {
	Rex = 700,
	Shark = 450,
	Bull = 380,
	Bear = 380,
	Gorilla = 360,
	Croc = 380,
	Spider = 360,
	Snake = 320,
	Dog = 260,
	Cat = 200,
	Bee = 200,
}
local everyFrame: { [string]: boolean } = { Spider = true, Snake = true, Bee = true }
local holding: { [string]: boolean } = {
	Bite = true,
	Tug = true,
	PullDown = true,
	Roll = true,
	Drag = true,
	Meal = true,
	DragDown = true,
	Shake = true,
	Carry = true,
	Worry = true,
	Gnaw = true,
	Grab = true,
	Slam = true,
}

local function findNpc(id: number): Model?
	if id <= 0 then
		return nil
	end
	local found = npcs[id]
	if found and found.Parent then
		return found
	end
	local now = os.clock()
	if now < npcScanAt then
		return nil
	end
	npcScanAt = now + 0.5
	table.clear(npcs)
	local sandbox = workspace:FindFirstChild("Sandbox")
	local holder = sandbox and sandbox:FindFirstChild("Npcs")
	if holder then
		for _, model in holder:GetChildren() do
			local npcId = model:GetAttribute("Npc")
			if model:IsA("Model") and type(npcId) == "number" then
				npcs[npcId] = model
			end
		end
	end
	return npcs[id]
end

local function sync(view: View, field: string?)
	local anchor = view.Anchor
	if not anchor then
		return
	end
	if field == nil or field == "State" or field == "At" or field == "Act" then
		local state = anchor:GetAttribute("State")
		local at = anchor:GetAttribute("At")
		view.State = if type(state) == "string" then state else view.State
		view.Act = (anchor:GetAttribute("Act") :: string?) or ""
		view.At = if type(at) == "number" then at else view.At
	end
	if field == nil or field == "Victim" then
		view.Victim = findNpc((anchor:GetAttribute("Victim") :: number?) or 0)
	end
	if field == nil or field == "Look" then
		local look = anchor:GetAttribute("Look")
		view.Look = if typeof(look) == "Vector3" then look else nil
	end
	if field == nil or field == "Mood" then
		local mood = anchor:GetAttribute("Mood")
		view.Extra.Mood = if type(mood) == "string" then mood else nil
	end
	if field == nil or field == "Focus" then
		local focus = anchor:GetAttribute("Focus")
		Gaze.Focus(view, if typeof(focus) == "Vector3" then focus else nil)
	end
end

local function distanceTo(view: View): number
	local camera = workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - view.Root.Position).Magnitude else 0
end

local function openPet(view: View)
	petView(view)
	local ui = controllers.UIController
	if ui then
		ui:Open("Pet")
	end
end

local function startPetting(view: View)
	if session then
		Petting.Stop(session)
	end
	local sandbox = controllers.SandboxController
	session = Petting.Start(view, sandbox ~= nil and sandbox:IsFirstPerson())
end

local function petNow(view: View)
	local anchor = view.Anchor
	if anchor then
		Packets.AnimalCommand:Fire(anchor, Animals.Commands.Pet, anchor)
		startPetting(view)
	end
end

local function build(view: View)
	Views.Build(view, library, folder)
	local anchor = view.Anchor
	if anchor then
		view.Extra.Floor = anchor:GetAttribute("Floor")
	end
	if view.Rig.Kind == "Spider" then
		Silk.Setup(view, library)
	end
	if view.Spec.Pet and view.Anchor then
		Petting.Prompts(view, openPet, petNow)
	end
end

local function add(anchor: Instance)
	if not anchor:IsA("BasePart") or views[anchor] then
		return
	end
	local kind = anchor:GetAttribute("Kind")
	if type(kind) ~= "string" then
		return
	end
	local view = Views.New(kind, anchor, false)
	if not view then
		return
	end
	build(view)
	sync(view, nil)
	table.insert(
		view.Connections,
		anchor:GetAttributeChangedSignal("ReactAt"):Connect(function()
			local name = anchor:GetAttribute("React")
			if type(name) == "string" and view.Shown then
				Expression.Overlay(view, name, os.clock())
				Cues.Overlay(controllers, view, name, distanceTo(view))
			end
		end)
	)
	for _, field in { "State", "At", "Victim", "Look", "Mood", "Focus" } do
		table.insert(
			view.Connections,
			anchor:GetAttributeChangedSignal(field):Connect(function()
				local before = view.State
				local at = view.At
				sync(view, field)
				if (view.State ~= before or view.At ~= at) and view.Shown then
					Cues.Changed(controllers, view, distanceTo(view))
				end
			end)
		)
	end
	table.insert(
		view.Connections,
		anchor:GetAttributeChangedSignal("Leaving"):Connect(function()
			view.Leaving = anchor:GetAttribute("Leaving") == true
		end)
	)
	table.insert(
		view.Connections,
		anchor:GetAttributeChangedSignal("Grunt"):Connect(function()
			if view.Shown then
				Cues.Sound(
					controllers,
					{ "Animal/GorillaGrunt", "Animal/GorillaBeat" },
					view.Rig.Parts[1],
					0.6,
					distanceTo(view)
				)
			end
		end)
	)
	if view.Rig.Kind == "Bee" then
		local audio = controllers.AudioController
		if audio then
			view.Extra.Cleanup = audio:Loop("Event/BeesLoop", anchor, 0.7)
		end
	end
	views[anchor] = view
	table.insert(list, view)
end

local function free(view: View)
	Views.Free(view)
	local index = table.find(list, view)
	if index then
		table.remove(list, index)
	end
	if view.Anchor then
		views[view.Anchor] = nil
	end
	if session and session.View == view then
		Petting.Stop(session)
		session = nil
	end
end

local function remove(anchor: Instance)
	local view = views[anchor]
	if view then
		free(view)
	end
end

local function follow(view: View, dt: number, now: number)
	local anchor = view.Anchor
	if not anchor then
		return
	end
	local spec = view.Spec
	local target = anchor.CFrame * CFrame.new(-spec.ColliderAt * spec.Scale)
	local goal = view.Goal
	local base: CFrame = view.Extra.Base or goal
	local span: number = view.Extra.Span or Animals.Tick
	if
		(target.Position - goal.Position).Magnitude > 1e-3
		or target.LookVector:Dot(goal.LookVector) < 0.99999
	then
		local gap = now - view.GoalAt
		if gap < 0.4 then
			span += (math.clamp(gap, 0.04, 0.3) - span) * 0.25
			view.Extra.Span = span
		end
		local moved = (target.Position - goal.Position) / span
		view.Velocity = if moved.Magnitude < 90 and gap < 0.4
			then view.Velocity:Lerp(moved, 0.6)
			else Vector3.zero
		view.Extra.From = if (target.Position - base.Position).Magnitude > teleport then target else base
		view.Goal, view.GoalAt = target, now
	elseif now - view.GoalAt > span * 2 then
		view.Velocity = Vector3.zero
	end
	local from: CFrame = view.Extra.From or view.Goal
	base = from:Lerp(view.Goal, math.min(1, (now - view.GoalAt) / (span * glide)))
	local aim = view.Goal.Position + view.Velocity * math.min(now - view.GoalAt, span)
	local drift: Vector3 = view.Extra.Drift or Vector3.zero
	local position: Vector3? = view.Extra.Position
	local offset = if position then position - aim else Vector3.zero
	if offset.Magnitude > teleport then
		offset, drift = Vector3.zero, Vector3.zero
	else
		local decay = math.exp(-stiffness * dt)
		local push = (drift + offset * stiffness) * dt
		drift = (drift - push * stiffness) * decay
		offset = (offset + push) * decay
	end
	view.Extra.Drift, view.Extra.Position = drift, aim + offset
	base = CFrame.new(aim + offset) * base.Rotation
	view.Extra.Base = base
	local smooth, rotation = base.Position, base.Rotation
	local victim = view.Victim
	local torso = victim and victim:FindFirstChild("UpperTorso")
	local correct: Vector3 = view.Extra.Correct or Vector3.zero
	if holding[view.State] and torso and torso:IsA("BasePart") then
		local mouth = CFrame.new(smooth) * rotation * (spec.Mouth * spec.Scale)
		local miss = (torso.Position - mouth) * Vector3.new(1, 0, 1)
		if miss.Magnitude > 3 then
			miss = miss.Unit * 3
		end
		correct = correct:Lerp(miss, math.min(1, dt * 4))
	else
		correct = correct:Lerp(Vector3.zero, math.min(1, dt * 3))
	end
	view.Extra.Correct = correct
	view.Root = CFrame.new(smooth + correct) * rotation
	local horizontal = Vector3.new(view.Velocity.X, 0, view.Velocity.Z).Magnitude
	view.Speed += (horizontal - view.Speed) * math.min(1, dt * 6)
	view.Climb += (view.Velocity.Y - view.Climb) * math.min(1, dt * 5)
end

local function visible(view: View, distance: number): boolean
	local cull = (culls[view.Rig.Kind] or 300) * (if lowMode then 0.65 else 1)
	if view.Shown then
		return distance < cull * 1.1
	end
	return distance < cull
end

local function onScreen(view: View, camera: Camera): boolean
	local _, inside = camera:WorldToViewportPoint(view.Root.Position)
	if inside then
		return true
	end
	local reach = view.Rig.Parts[1].Size.Magnitude
	local relative = camera.CFrame:PointToObjectSpace(view.Root.Position)
	return relative.Z < reach and relative.Magnitude < reach * 2
end

local function show(view: View, on: boolean)
	if view.Shown == on then
		return
	end
	view.Shown = on
	view.Rig.Model.Parent = if on then folder else nil
	if on then
		view.Extra.Fresh = true
	end
end

local function step(view: View, dt: number, now: number, camera: Camera, server: number, scale: number)
	if not view.Puppet then
		follow(view, dt, now)
	end
	local distance = (camera.CFrame.Position - view.Root.Position).Magnitude
	show(view, visible(view, distance))
	if not view.Shown then
		return
	end
	local collider: BasePart? = view.Extra.Collider
	if collider then
		local spec = view.Spec
		table.insert(parts, collider)
		table.insert(frames, view.Root * CFrame.new(spec.ColliderAt * spec.Scale))
	end
	local fade = view.Fade
	local wanted = if view.Leaving then 0 else 1
	if fade ~= wanted then
		view.Fade = math.clamp(fade + (if wanted > fade then dt else -dt) / Animals.Fade, 0, 1)
		Views.Fade(view, view.Fade)
	end
	local kind = view.Rig.Kind
	local tier = if distance < 70 or (distance < 160 and everyFrame[kind])
		then 1
		elseif distance < 160 then 2
		else 4
	local seen = onScreen(view, camera)
	if not seen then
		tier = 8
	end
	view.Tier = tier
	if (frameCount + view.Frame) % tier ~= 0 then
		if seen and kind ~= "Bee" then
			Solve.Place(view, parts, frames)
		end
		return
	end
	local last: number = view.Extra.PosedAt or now
	local posedDt = math.min(now - last, 0.25) * scale
	view.Extra.PosedAt = now
	local beforeElapsed, beforePhase = view.Elapsed, view.Phase
	if not view.Puppet then
		view.Elapsed = math.max(0, server - view.At)
	end
	view.Extra.PoseDt = posedDt
	if not view.Puppet then
		Gaze.Update(view, now, me)
	end
	local pose = poses[view.Rig.Kind]
	if pose then
		pose(view, posedDt, now)
	end
	Expression.Apply(view, now)
	Solve.Write(view, parts, frames)
	if view.Rig.Kind == "Spider" then
		Silk.Update(view, findNpc)
	end
	if not view.Puppet and distance < 160 then
		Cues.Tick(controllers, view, beforeElapsed, beforePhase, distance)
	end
end

local function render(dt: number)
	local camera = workspace.CurrentCamera
	if not camera or #list == 0 then
		return
	end
	debug.profilebegin("Sandbox Animals Render")
	frameCount += 1
	local now = os.clock()
	local server = workspace:GetServerTimeNow()
	local step_ = math.min(dt, 0.1)
	local timeScale = workspace:GetAttribute("TimeScale")
	local scale = if type(timeScale) == "number" then math.clamp(timeScale, 0, 1) else 1
	local character = Players.LocalPlayer.Character
	me = character and character.PrimaryPart
	for _, view in list do
		step(view, step_, now, camera, server, scale)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
	if session and not Petting.Step(session) then
		Petting.Stop(session)
		session = nil
	end
	debug.profileend()
end

local function adopt(model: Instance)
	if not model:IsA("Model") then
		return
	end
	library = Rigs.Library(model)
	for _, view in list do
		local prompts: { Instance }? = view.Extra.Prompts
		if prompts then
			for _, prompt in prompts do
				prompt:Destroy()
			end
		end
		local cleanup = view.Extra.Cleanup
		view.Extra = { Cleanup = cleanup }
		build(view)
		sync(view, nil)
		Views.Fade(view, view.Fade)
	end
end

local function watch()
	local sandbox = workspace:WaitForChild("Sandbox", 120)
	local holder = sandbox and sandbox:WaitForChild("Animals", 300)
	if not holder or not alive then
		return
	end
	table.insert(connections, holder.ChildAdded:Connect(add))
	table.insert(connections, holder.ChildRemoved:Connect(remove))
	for _, child in holder:GetChildren() do
		add(child)
	end
end

local function loadModels()
	local store = ReplicatedStorage:WaitForChild("AnimalModels", 120)
	local model = store and store:WaitForChild("Animals", 30)
	if not model or not alive then
		return
	end
	local stamp = 0
	local function refresh()
		stamp += 1
		local mine = stamp
		task.delay(0.3, function()
			if alive and mine == stamp then
				adopt(model)
			end
		end)
	end
	table.insert(connections, model.DescendantAdded:Connect(refresh))
	refresh()
end

function AnimalController.Init(_self: any, registry: { [string]: any })
	controllers = registry
end

function AnimalController.Start(_self: any)
	alive = true
	local made = Instance.new("Folder")
	made.Name = "AnimalViews"
	made.Parent = workspace
	folder = made
	table.insert(connections, RunService.PreRender:Connect(render))
	for _, connection in Startle.Connect(list) do
		table.insert(connections, connection)
	end
	task.spawn(watch)
	task.spawn(loadModels)
	data = controllers.DataController
	if data then
		table.insert(
			connections,
			data:Observe({ "Settings" }, function(settings: any)
				lowMode = type(settings) == "table" and settings.LowMode == true
			end) :: any
		)
	end
end

function AnimalController.Destroy(_self: any)
	alive = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, view in table.clone(list) do
		free(view)
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function AnimalController.Puppet(_self: any, kind: string, scale: number?): Types.Puppet?
	local view = Views.New(kind, nil, true)
	if not view then
		return nil
	end
	if scale and scale ~= 1 then
		local spec = table.clone(view.Spec) :: any
		spec.Scale = spec.Scale * scale
		view.Spec = spec
	end
	build(view)
	view.Shown = false
	table.insert(list, view)
	local puppet = {} :: any
	local lastRoot: CFrame? = nil
	local lastAt = os.clock()
	function puppet.Pose(_puppet: any, root: CFrame, _stride: number, action: number, rear: number?)
		local now = os.clock()
		if lastRoot then
			local gap = math.max(now - lastAt, 1 / 240)
			local velocity = (root.Position - lastRoot.Position) / gap
			view.Velocity = if velocity.Magnitude < 120 then velocity else Vector3.zero
			view.Speed += (Vector3.new(view.Velocity.X, 0, view.Velocity.Z).Magnitude - view.Speed) * 0.3
			view.Climb = view.Velocity.Y
		end
		lastRoot, lastAt = root, now
		view.Root = root
		local wanted = if (rear or 0) > 0.3 then "Rear" elseif action > 0.3 then "Snap" else "Walk"
		if wanted ~= view.State then
			view.State = wanted
			view.Extra.PuppetAt = now
		end
		view.Elapsed = now - (view.Extra.PuppetAt or now)
		view.Params.Rear = rear or 0
	end
	function puppet.Hide(_puppet: any)
		lastRoot = nil
		view.Root = CFrame.new(0, -1e5, 0)
	end
	function puppet.Free(_puppet: any)
		free(view)
	end
	return puppet :: Types.Puppet
end

function AnimalController.GetPet(_self: any): string?
	local view = petView()
	return if view then (if view.Kind == "Cat" then "Cat" else "Dog") else nil
end

function AnimalController.Command(_self: any, key: number)
	local view = Vide.untrack(petView)
	local anchor = view and view.Anchor
	if not view or not anchor then
		return
	end
	Packets.AnimalCommand:Fire(anchor, key, anchor)
	if key == Animals.Commands.Pet then
		startPetting(view)
	end
end

local function myDog(): View?
	local id = Players.LocalPlayer.UserId
	for _, view in list do
		local anchor = view.Anchor
		if view.Kind == "Dog" and anchor and anchor:GetAttribute("Owner") == id then
			return view
		end
	end
	return nil
end

function AnimalController.DogOut(_self: any): boolean
	return myDog() ~= nil
end

function AnimalController.SendDog(_self: any, target: Instance): boolean
	local view = myDog()
	local anchor = view and view.Anchor
	if not anchor then
		return false
	end
	Packets.AnimalCommand:Fire(anchor, Animals.Commands.Send, target)
	return true
end

function AnimalController.RecallDog(_self: any): boolean
	local view = myDog()
	local anchor = view and view.Anchor
	if not anchor then
		return false
	end
	Packets.AnimalCommand:Fire(anchor, Animals.Commands.Recall, anchor)
	return true
end

return AnimalController
