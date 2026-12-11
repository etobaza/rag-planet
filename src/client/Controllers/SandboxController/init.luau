--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Packets = require(ReplicatedStorage.Packets)
local Progress = require(ReplicatedStorage.Config.Progress)
local Sandbox = require(ReplicatedStorage.Config.Sandbox)
local Ragdoll = require(ReplicatedStorage.Sandbox.Ragdoll)
local Site = require(ReplicatedStorage.Sandbox.Site)
local Stance = require(ReplicatedStorage.Sandbox.Stance)
local Tools = require(ReplicatedStorage.Sandbox.Tools)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Aim = require(script.Aim)
local Assist = require(script.Assist)
local Avatar = require(script.Avatar)
local Camera = require(script.Camera)
local Feedback = require(script.Feedback)
local Footing = require(script.Footing)
local FreeCam = require(script.FreeCam)
local Hand = require(script.Hand)
local Hints = require(script.Hints)
local Hotbar = require(script.Hotbar)
local Posture = require(script.Posture)
local Sight = require(script.Sight)
local Swim = require(script.Swim)
local Types = require(script.Types)
local Viewmodel = require(script.Viewmodel)
local HandFamily = require(script.Families.Hand)

export type Toast = { Text: string, Stamp: number }
export type Flash = { Side: number, Stamp: number }

local SandboxController = { Name = "SandboxController" }
local player = Players.LocalPlayer
local inputs = ReplicatedStorage.SandboxInputs
local freeInputs = ReplicatedStorage.Sandbox.FreeCamInputs
local boost = ReplicatedStorage.FlightInputs.Boost
local handTool = Tools.ByKey.Hand
local actions = Sandbox.Actions
local shock = ReplicatedStorage.FlightInputs.Shock
local stepName, undoName = "SandboxController", "SandboxControllerUndo"
local viewName = "SandboxViewmodel"
local pressSeconds = 1

local function starter(): { number }
	local ids = table.create(#Tools.Starter)
	for index, key in Tools.Starter do
		ids[index] = Tools.ByKey[key].Id
	end
	local loadout = Hotbar.Starter(ids, Tools.Slots)
	loadout[Hotbar.Hands] = handTool.Id
	return table.freeze(loadout)
end

local slot = Vide.source(Hotbar.Hands)
local loadout = Vide.source(starter())
local holding = Vide.source(false)
local holdDistance = Vide.source(0)
local downed = Vide.source(false)
local hint = Vide.source("")
local toast = Vide.source(table.freeze({ Text = "", Stamp = 0 }) :: Toast)
local fade = Vide.source(0)
local fadeSeconds = Vide.source(0.22)
local hurt = Vide.source(0)
local flash = Vide.source(table.freeze({ Side = 0, Stamp = 0 }) :: Flash)
local scanned = Vide.source(nil :: Model?)
local firstPerson = Vide.source(false)
local freeCam = Vide.source(false)
local clean = Vide.source(false)
local sprinting = Vide.source(false)
local centered = Vide.source(false)
local sighting = Vide.source(false)
local reticle = Vide.source("None")
local tearing = Vide.source(0)
local walkingNow = Vide.source(false)
local pointing = Vide.source(false)
local pointerAt = Vide.source(Vector2.zero)

local controllers: { [string]: any } = {}
local trove: typeof(Trove.new())? = nil
local characterTrove: typeof(Trove.new())? = nil
local cameraState = Camera.New()
local aimState = Aim.New()
local assistState = Assist.New()
local sightState = Sight.New()
local freeState = FreeCam.New()
local postureState = Posture.New()
local viewState = Viewmodel.New()
local aimSentAt, aimSent = 0, Vector2.new(1000, 1000)
local zoomedIn = false
local walking, blocked, bound, locked, aiming, using, homing = false, false, false, false, false, false, false
local freed = false
local previousAt, equipSentAt, equipPending = 0, 0, false
local pressedAt: { [string]: number } = {}
local stopHeart: (() -> ())? = nil
local breathAt, swimSince, slowAt, speedScale = 0, 0, 0, 1
local hurtLevel = 0
local vibration, alwaysRevive, marker = true, false, true
local bulletForce = 2
local defaults: { [string]: any } = {}
for _, setting in Progress.Settings do
	defaults[setting.Name] = setting.Default
end

local function sound(category: string, key: string, at: Vector3?, volume: number?)
	local audio = controllers.AudioController
	if audio then
		audio:Play(category, key, at, if volume then { Volume = volume } else nil)
	end
end

local function notice(text: string)
	toast(table.freeze({ Text = text, Stamp = os.clock() }) :: Toast)
end

local fadeAt = 0

local function fadeTo(alpha: number, seconds: number)
	fadeAt = if alpha > 0 then os.clock() else 0
	fadeSeconds(seconds)
	fade(alpha)
end

local function ready(name: string): boolean
	local now = os.clock()
	if now - (pressedAt[name] or 0) < pressSeconds then
		notice("Wait a moment")
		return false
	end
	pressedAt[name] = now
	return true
end

local wake: () -> ()
local refreshHint: () -> ()
local aimMode: () -> ()
local release: () -> ()
local speed: () -> ()
local feedbackState: Feedback.State
local footingState: Footing.State
local context: Types.Context
local handState: Hand.State
local avatarState: Avatar.State
local families: { [string]: Types.Family } = {}

local function pitch(degrees: number)
	Camera.Pitch(cameraState, degrees)
	wake()
end

local function slam(at: Vector3)
	local now = os.clock()
	if now - (pressedAt.Slam or 0) < 1.5 then
		return
	end
	pressedAt.Slam = now
	Packets.SandboxAction:Fire(actions.Slam, at)
end

local function act(kind: Stance.Kind, side: number?, rate: number?, held: boolean?)
	local mine = postureState.Mine
	if mine then
		Posture.Act(mine, kind, side, rate, held)
	end
end

local function build()
	feedbackState = Feedback.New(cameraState, function()
		wake()
	end, function(seconds: number)
		local mine = postureState.Mine
		if mine then
			Posture.Freeze(mine, seconds)
		end
	end)
	context = {
		Controllers = controllers,
		Aim = function()
			local origin, direction = Aim.Ray(aimState)
			return origin, Assist.Bend(assistState, origin, direction)
		end,
		Target = function(range: number)
			return Aim.Target(aimState, range)
		end,
		Muzzle = function()
			return Viewmodel.Muzzle(viewState) or Aim.Muzzle(aimState)
		end,
		Character = function()
			return aimState.Character
		end,
		Feedback = Feedback.Build(feedbackState),
		Act = act,
		Hold = function(held: boolean)
			local mine = postureState.Mine
			if mine then
				Posture.Hold(mine, held)
			end
		end,
		Rebound = function()
			local mine = postureState.Mine
			if mine then
				Posture.Rebound(mine)
			end
		end,
		BulletForce = function()
			return bulletForce
		end,
	}
	handState = Hand.New({
		Changed = function(held: boolean)
			holding(held)
			refreshHint()
		end,
		Sound = sound,
		Pitch = pitch,
		Notice = notice,
		Throw = function()
			act("Throw", 1, 1.4)
		end,
		Shove = function()
			act("Shove", 1)
		end,
	})
	avatarState = Avatar.New({
		Feedback = context.Feedback,
		Pitch = pitch,
		Sound = sound,
		Down = function()
			local mine = postureState.Mine
			if mine then
				Posture.Pause(mine, math.huge)
			end
			Hand.Drop(handState, aimState)
			cameraState.ForceThird = true
			downed(true)
			refreshHint()
			aimMode()
		end,
		Up = function()
			local mine = postureState.Mine
			if mine then
				Posture.Pause(mine, Avatar.RiseSeconds)
			end
			downed(false)
			refreshHint()
			task.delay(Avatar.RiseSeconds, function()
				if not avatarState.Ragdolled then
					cameraState.ForceThird = false
					aimMode()
				end
			end)
		end,
		Aloft = function()
			local flight = controllers.FlightController
			return flight ~= nil and flight:IsFlying() == true
		end,
		Flash = function(side: number)
			flash(table.freeze({ Side = side, Stamp = os.clock() }) :: Flash)
		end,
		Slam = slam,
	})
	footingState = Footing.New({
		Sound = sound,
		Changed = function()
			speed()
		end,
	})
	families = {
		Hand = HandFamily(handState, aimState),
		Melee = require(script.Families.Melee) :: any,
		Gun = require(script.Families.Gun) :: any,
		Throw = require(script.Families.Throw) :: any,
		Launcher = require(script.Families.Launcher) :: any,
		Explosive = require(script.Families.Explosive) :: any,
		Beam = require(script.Families.Beam) :: any,
		Gadget = require(script.Families.Gadget) :: any,
		Medic = require(script.Families.Medic) :: any,
	}
end

local function current(): Tools.Tool?
	return Tools.Get(loadout()[slot()] or 0)
end

local function family(): (Types.Family?, Tools.Tool?)
	local tool = current()
	return if tool then families[tool.Family] else nil, tool
end

local function device(): Hints.Device
	local preferred = UserInputService.PreferredInput
	return if preferred == Enum.PreferredInput.Gamepad
		then "Pad"
		elseif preferred == Enum.PreferredInput.Touch then "Touch"
		else "Keys"
end

refreshHint = function()
	local tool = current()
	local vehicles = controllers.VehicleController
	local seat: Hints.Seat = if vehicles == nil or not vehicles:IsRiding()
		then ""
		elseif not vehicles:IsDriving() then "Passenger"
		elseif vehicles:Kind() == "Tank" then "Gunner"
		else "Driver"
	hint(Hints.For(device(), {
		Seat = seat,
		Down = avatarState.Ragdolled,
		Holding = Hand.Holding(handState),
		FreeCam = freeState.Active,
		Hands = tool ~= nil and tool.Family == "Hand",
		Walking = walking,
	}))
end

local function face()
	local tool = current()
	local hands = tool == nil or tool.Family == "Hand"
	cameraState.Facing = cameraState.Locked
		or (aiming and not hands)
		or (using and not hands and aimState.Centered)
	wake()
end

local function pointer()
	local vehicles = controllers.VehicleController
	local seated = vehicles ~= nil and vehicles:IsRiding()
	local shown = walking
		and marker
		and not blocked
		and not seated
		and not freeState.Active
		and not GuiService.MenuIsOpen
	pointing(shown)
	if shown and not centered() then
		pointerAt(UserInputService:GetMouseLocation())
	end
	if UserInputService.MouseIconEnabled == shown then
		UserInputService.MouseIconEnabled = not shown
	end
end

local function riding(): boolean
	local vehicles = controllers.VehicleController
	local character = avatarState.Character
	return (character ~= nil and character:GetAttribute("RocketRiding") == true)
		or (vehicles ~= nil and vehicles:IsRiding())
end

local function sights(): Tools.Tool?
	local tool = current()
	local able = aiming
		and walking
		and Sight.Fits(tool)
		and not (blocked or freed or freeState.Active or avatarState.Ragdolled or riding())
	return if able then tool else nil
end

local function raise(tool: Tools.Tool?)
	if not tool then
		Sight.Lower(sightState)
	elseif not sightState.On then
		local goal: Vector3? = nil
		if not aimState.Centered then
			local origin, direction = Aim.Ray(aimState)
			goal = origin + direction * math.max(aimState.FocusDistance, Camera.Zoom() + Sight.SwingAhead)
		end
		Sight.Raise(sightState, tool, goal, os.clock())
	end
	cameraState.Sighted = tool ~= nil
	cameraState.MagnifyGoal = if tool and tool.Zoom < 3 then tool.Zoom else 1
	sighting(tool ~= nil)
end

aimMode = function()
	local mode = device()
	local first = (cameraState.FirstPerson or zoomedIn) and not cameraState.ForceThird
	local tool = sights()
	local held = (locked or (tool ~= nil and mode == "Keys")) and not blocked and not freed
	local fixed = held or mode ~= "Keys" or (first and not freed)
	if cameraState.Locked and not held then
		Camera.Unlock()
	end
	raise(tool)
	aimState.Centered, aimState.Touch = fixed, mode == "Touch"
	cameraState.Centered, cameraState.Locked = fixed, held
	centered(fixed)
	face()
	pointer()
end

local function assist(dt: number, now: number): boolean
	local camera = workspace.CurrentCamera
	local humanoid = avatarState.Humanoid
	local span = Assist.Span(current())
	local live = span > 0
		and camera ~= nil
		and assistState.Strength > 0
		and aimState.Centered
		and device() ~= "Keys"
		and not blocked
		and not avatarState.Ragdolled
		and not Hand.Busy(handState)
		and not riding()
	if not live or not camera then
		if assistState.Live then
			Assist.Idle(assistState)
		end
		return false
	end
	assistState.Live, assistState.Range, assistState.Touch = true, span, aimState.Touch
	local moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	Assist.Step(
		assistState,
		camera,
		cameraState.Offset,
		avatarState.Character,
		using or aiming,
		moving,
		math.min(dt, 0.1),
		now
	)
	return true
end

local function step(dt: number)
	debug.profilebegin("Sandbox Controller step")
	local now = os.clock()
	local assisted = false
	if freeState.Active then
		FreeCam.Step(freeState, dt, avatarState.Humanoid)
		Assist.Idle(assistState)
	else
		local camera = workspace.CurrentCamera
		if camera then
			Sight.Step(sightState, camera, cameraState.Offset, math.min(dt, 0.1), now)
		end
		assisted = assist(dt, now)
		if camera then
			Sight.Mark(sightState, camera)
		end
		Camera.Step(cameraState, dt, now)
	end
	local equipped, tool = family()
	if equipped and tool and equipped.Step then
		equipped.Step(context, tool, dt)
	end
	if Hand.Active(handState) then
		Hand.Step(handState, context, aimState, dt, now)
		holdDistance(math.round(handState.Distance * 2) / 2)
		tearing(math.round(Hand.Meter(handState) * 20) / 20)
	end
	Feedback.Step(feedbackState, now)
	local active = freeState.Active
		or assisted
		or Camera.Active(cameraState)
		or Feedback.Active(feedbackState)
		or Hand.Active(handState)
		or (equipped ~= nil and equipped.Step ~= nil)
	if not active then
		bound = false
		RunService:UnbindFromRenderStep(stepName)
		RunService:UnbindFromRenderStep(undoName)
		Camera.Rest(cameraState)
	end
	debug.profileend()
end

wake = function()
	if bound or not walking then
		return
	end
	bound = true
	RunService:BindToRenderStep(undoName, Enum.RenderPriority.Camera.Value - 1, function()
		Camera.Undo(cameraState)
	end)
	RunService:BindToRenderStep(stepName, Enum.RenderPriority.Camera.Value + 3, step)
end

local function unbind()
	if not bound then
		return
	end
	bound = false
	RunService:UnbindFromRenderStep(stepName)
	RunService:UnbindFromRenderStep(undoName)
	Camera.Rest(cameraState)
end

local function sendEquip(force: boolean)
	local now = os.clock()
	if not force and now - equipSentAt < 0.1 then
		equipPending = true
		return
	end
	equipSentAt, equipPending = now, false
	Packets.ToolEquip:Fire(if walking then slot() else 0)
end

local function equip(nextSlot: number)
	if nextSlot ~= Hotbar.Hands and Hand.Busy(handState) then
		notice("Let go first")
		return
	end
	local old, oldTool = family()
	if old and oldTool and old.Unequip then
		old.Unequip(context, oldTool)
	end
	using, aiming = false, false
	slot(nextSlot)
	sendEquip(false)
	local mine = postureState.Mine
	if mine then
		Posture.Equip(mine, current())
	end
	local new, tool = family()
	if new and tool and new.Equip then
		new.Equip(context, tool)
	end
	Aim.Refresh(aimState)
	aimMode()
	refreshHint()
	sound("UI", "Equip", nil)
end

speed = function()
	local humanoid = avatarState.Humanoid
	local swimming = swimSince > 0
	local scale = (if hurtLevel > 0 then 0.72 else 1)
		* (if swimming then 0.74 else 1)
		* (if freeState.Active then 0 else 1)
		* Footing.Slow(footingState)
	if humanoid and scale ~= speedScale then
		speedScale = scale
		humanoid:SetAttribute("SpeedScale", scale)
	end
end

local function exitFree()
	if not freeState.Active then
		return
	end
	FreeCam.Exit(freeState)
	freeCam(false)
	clean(false)
	feedbackState.Muted = not vibration
	local humanoid = avatarState.Humanoid
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
	inputs.Enabled = walking and not blocked
	speed()
	refreshHint()
	pointer()
end

local function enterFree()
	if freeState.Active or not walking then
		return
	end
	release()
	Hand.Drop(handState, aimState)
	FreeCam.Enter(freeState, cameraState.BaseFov)
	freeCam(true)
	feedbackState.Muted = true
	Feedback.Clear(feedbackState)
	local humanoid = avatarState.Humanoid
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
	inputs.Enabled = false
	speed()
	notice("Free camera")
	refreshHint()
	pointer()
	wake()
end

local function setWalking(on: boolean)
	walking = on
	walkingNow(on)
	if on then
		inputs.Enabled = not blocked
		sendEquip(true)
		local active, tool = family()
		if active and tool and active.Equip then
			active.Equip(context, tool)
		end
		aimMode()
		wake()
	else
		exitFree()
		Hand.Drop(handState, aimState)
		local active, tool = family()
		if active and tool and active.Unequip then
			active.Unequip(context, tool)
		end
		using, aiming = false, false
		if avatarState.Ragdolled then
			Avatar.Up(avatarState, true)
		end
		inputs.Enabled = false
		locked = false
		aimMode()
		if boost:GetState() == true then
			boost:Fire(false)
		end
		unbind()
		sendEquip(true)
		pointer()
	end
	refreshHint()
end

local function rocketRiding(): boolean
	local character = avatarState.Character
	return character ~= nil and character:GetAttribute("RocketRiding") == true
end

local function use(down: boolean)
	if not walking or freeState.Active or (down and (avatarState.Ragdolled or riding())) then
		return
	end
	using = down
	if down then
		Assist.Snap(assistState, os.clock())
	end
	local active, tool = family()
	if active and tool and active.Use then
		active.Use(context, tool, down)
	end
	face()
end

local function alt(down: boolean)
	if not walking or freeState.Active or (down and (avatarState.Ragdolled or riding())) then
		return
	end
	aiming = down
	if down then
		Assist.Snap(assistState, os.clock())
	end
	local active, tool = family()
	if active and tool and active.Alt then
		active.Alt(context, tool, down)
	end
	aimMode()
end

release = function()
	use(false)
	alt(false)
end

local function cycle(direction: number)
	equip(Hotbar.Cycle(loadout(), slot(), direction, Tools.Slots))
end

local function selectSlot(requested: number)
	local chosen = Hotbar.Choose(loadout(), slot(), requested, Tools.Slots)
	if chosen then
		equip(chosen)
	end
end

local function fall()
	if not walking or rocketRiding() then
		return
	end
	Avatar.Toggle(avatarState)
	sound("Body", "Whoosh", nil)
end

local function revive()
	if not walking or not ready("Revive") then
		return
	end
	Packets.SandboxAction:Fire(actions.Revive, Vector3.zero)
	if avatarState.Ragdolled then
		Avatar.Up(avatarState, true)
	end
	notice("Reviving dummies")
	sound("UI", "Revive", nil)
end

local function ahead(): Vector3
	local root = aimState.Root
	if not root then
		return Aim.Point(aimState, 86)
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local spot = root.Position + (if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis) * 7
	Aim.Filter(aimState)
	local ground = workspace:Raycast(spot + Vector3.yAxis * 4, Vector3.yAxis * -24, aimState.Params)
	return if ground then ground.Position else spot
end

local function summon(front: boolean?)
	if not walking then
		notice("Land first to spawn dummies")
		return
	end
	if avatarState.Ragdolled or not ready("Summon") then
		return
	end
	Packets.SandboxAction:Fire(actions.Spawn, if front then ahead() else Aim.Point(aimState, 86))
	context.Feedback.Haptic("Light")
	sound("UI", "Spawn", nil)
end

local function home()
	if not walking or homing or rocketRiding() or not ready("Home") then
		return
	end
	homing = true
	fadeTo(1, 0.12)
	task.delay(0.12, function()
		homing = false
		local character = avatarState.Character
		if not walking or not character or rocketRiding() then
			fadeTo(0, 0.2)
			return
		end
		Hand.Drop(handState, aimState)
		if avatarState.Ragdolled then
			Avatar.Up(avatarState, true)
		end
		character:PivotTo(Site.Spawn())
		for _, part in character:GetChildren() do
			if part:IsA("BasePart") then
				part.AssemblyLinearVelocity = Vector3.zero
			end
		end
		Packets.SandboxAction:Fire(actions.Home, Vector3.zero)
		fadeTo(0, 0.2)
		notice("Back at spawn")
	end)
end

local function scan()
	if not walking then
		return
	end
	local hit = Aim.Target(aimState, 60)
	local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("Npc") == nil then
		model = nil
	end
	local target = if model == scanned() then nil else model
	scanned(target)
	if target then
		Packets.NpcScan:Fire(target)
	end
	sound("UI", "Scan", nil)
end

local function autoRevive()
	if not walking or not ready("AutoRevive") then
		return
	end
	for index, setting in Progress.Settings do
		if setting.Name == "AlwaysRevive" then
			alwaysRevive = not alwaysRevive
			Packets.ProgressSetting:Fire(index, if alwaysRevive then 1 else 0)
			notice(if alwaysRevive then "Always revive on" else "Always revive off")
			return
		end
	end
end

local function applySettings(values: any)
	local function read(name: string): any
		local value = if type(values) == "table" then values[name] else nil
		return if value == nil then defaults[name] else value
	end
	local shake = read("Shake")
	cameraState.Strength = if type(shake) == "number" then math.clamp(shake / 100, 0, 1) else 1
	cameraState.SprintZoom = read("SprintZoom") ~= false
	cameraState.ShoulderOn = read("ShoulderCam") ~= false
	local fov = read("Fov")
	cameraState.BaseFov = if type(fov) == "number" then math.clamp(fov, 70, 90) else 70
	vibration = read("Vibration") ~= false
	alwaysRevive = read("AlwaysRevive") == true
	local force = read("BulletForce")
	bulletForce = if type(force) == "number" then force else 2
	feedbackState.Muted = freeState.Active or not vibration
	marker = read("Marker") ~= false
	local help = read("AimAssist")
	assistState.Strength = Assist.Levels[if type(help) == "number" then help else 3] or 1
	pointer()
	wake()
end

local function view()
	if not walking or avatarState.Ragdolled then
		return
	end
	if zoomedIn and not cameraState.FirstPerson then
		player.CameraMinZoomDistance = Camera.DefaultZoom
		cameraState.PushOut = 2
		wake()
		return
	end
	cameraState.FirstPerson = not cameraState.FirstPerson
	firstPerson(cameraState.FirstPerson)
	aimMode()
end

local function toggleSprint()
	boost:Fire(not (boost:GetState() == true))
end

local function toggleLock()
	if device() ~= "Keys" then
		return
	end
	locked = not locked
	aimMode()
end

local function reticleStep(now: number)
	if now - slowAt < 0.1 then
		return
	end
	slowAt = now
	local tool = current()
	local hands = tool == nil or tool.Family == "Hand"
	local hit = if Hand.Busy(handState) or freeState.Active
		then nil
		else Aim.Target(aimState, if hands then 60 elseif tool then tool.Range else 60)
	local model = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	reticle(
		if not hit
			then "None"
			elseif model and model:GetAttribute("Npc") ~= nil then "Npc"
			elseif not hit.Instance.Anchored then "Grab"
			else "Surface"
	)
	local root = avatarState.Root
	if hurtLevel > 0 and root and now - breathAt >= 3.2 then
		breathAt = now
		sound("Body", "Breath", root.Position)
	end
	if swimSince > 0 and now - swimSince >= 15 then
		swimSince = now
		notice("Swim to a ladder or a low edge to climb out")
	end
end

local function heartbeat(dt: number)
	local flight = controllers.FlightController
	local walk = flight ~= nil and flight:IsWalking() == true and avatarState.Rig ~= nil
	if walk ~= walking then
		setWalking(walk)
	end
	local now = os.clock()
	if equipPending then
		sendEquip(false)
	end
	if fadeAt > 0 and now - fadeAt > 40 then
		fadeTo(0, 0.4)
	end
	if not walking then
		return
	end
	debug.profilebegin("Sandbox Avatar step")
	if not rocketRiding() then
		Avatar.Step(avatarState, math.min(dt, 0.1), now)
		Avatar.Limp(avatarState, hurtLevel > 0)
		if not Footing.Steps(footingState, dt) then
			Avatar.Steps(avatarState, dt)
		end
	end
	if previousAt > 0 and now - previousAt >= Hotbar.PutAwayHold then
		previousAt = 0
		selectSlot(Hotbar.Hands)
	end
	reticleStep(now)
	debug.profileend()
end

local function health(value: number)
	Avatar.Hurt(avatarState, value)
	local humanoid = avatarState.Humanoid
	local ratio = if humanoid and humanoid.MaxHealth > 0 then value / humanoid.MaxHealth else 1
	local level = if ratio < 0.6 and value > 0 then math.clamp((0.6 - ratio) / 0.6, 0.05, 1) else 0
	hurtLevel = level
	hurt(math.round(level * 20) / 20)
	if level > 0 and not stopHeart then
		local audio = controllers.AudioController
		local root = avatarState.Root
		stopHeart = if audio then audio:Loop("Body/Heartbeat", root, 0.8) else nil
	elseif level == 0 and stopHeart then
		stopHeart()
		stopHeart = nil
	end
	speed()
end

local function swimming()
	local humanoid, character = avatarState.Humanoid, avatarState.Character
	local swims = humanoid ~= nil
		and character ~= nil
		and (
			humanoid:GetState() == Enum.HumanoidStateType.Swimming
			or type(character:GetAttribute("PlaygroundWaterSurface")) == "number"
		)
	if swims ~= (swimSince > 0) then
		swimSince = if swims then os.clock() else 0
		speed()
	end
end

local function died()
	Hand.Drop(handState, aimState)
	scanned(nil)
	task.delay(1.7, function()
		if not avatarState.Humanoid or avatarState.Humanoid.Health <= 0 then
			fadeTo(1, 0.22)
			task.delay(9, function()
				if fade() > 0 and not avatarState.Humanoid then
					fadeTo(0, 0.4)
				end
			end)
		end
	end)
end

local function settled()
	for _ = 1, 2 do
		RunService.Heartbeat:Wait()
	end
	if fade() > 0 and not homing then
		fadeTo(0, 0.4)
	end
end

local function jointed(character: Model): boolean
	for _, path in Posture.Joints do
		local holder = character:WaitForChild(path[1], 10)
		if not holder or not holder:WaitForChild(path[2], 10) then
			return false
		end
	end
	return character.Parent ~= nil
end

local function adopt(character: Model)
	local own = characterTrove
	if not own or not Avatar.Bind(avatarState, character) then
		return
	end
	jointed(character)
	if player.Character ~= character or characterTrove ~= own then
		return
	end
	local humanoid = avatarState.Humanoid :: Humanoid
	Aim.Bind(aimState, character)
	Hand.Bind(handState, character)
	cameraState.Character, cameraState.Humanoid, cameraState.Root = character, humanoid, avatarState.Root
	local mine = Posture.Bind(postureState, character, true)
	if mine then
		Posture.Equip(mine, current())
	end
	speedScale = -1
	hurtLevel = 0
	Footing.Bind(footingState, character, humanoid, avatarState.Root :: BasePart)
	speed()
	own:Add(humanoid.HealthChanged:Connect(health))
	own:Add(humanoid:GetPropertyChangedSignal("MoveDirection"):Connect(wake))
	own:Add(character:GetAttributeChangedSignal("RocketRiding"):Connect(function()
		if rocketRiding() then
			Hand.Drop(handState, aimState)
			Avatar.Limp(avatarState, false)
		end
		aimMode()
	end))
	own:Add(humanoid.StateChanged:Connect(swimming))
	own:Add(character:GetAttributeChangedSignal("PlaygroundWaterSurface"):Connect(swimming))
	own:Add(Swim.Bind(character, humanoid, avatarState.Root :: BasePart, function()
		return walking and not freeState.Active and not rocketRiding()
	end))
	swimming()
	own:Add(humanoid.Died:Connect(died))
	local audio = controllers.AudioController
	local root = avatarState.Root
	if audio and root and audio:Find("Body", "StepConcrete") then
		local function quiet(item: Instance)
			if item.Name == "Running" and item:IsA("Sound") then
				item.Volume = 0
			end
		end
		for _, item in root:GetChildren() do
			quiet(item)
		end
		own:Add(root.ChildAdded:Connect(quiet))
	end
	own:Add(character:GetAttributeChangedSignal("Ragdoll"):Connect(function()
		Avatar.Adopt(avatarState, character:GetAttribute("Ragdoll") == true)
	end))
	own:Add(character.DescendantAdded:Connect(function(item: Instance)
		if item.Name == "Muzzle" then
			Aim.Refresh(aimState)
		end
	end))
	own:Add(character.DescendantRemoving:Connect(function(item: Instance)
		if item == aimState.Muzzle then
			aimState.Muzzle = nil
		end
	end))
	settled()
end

local function bindCharacter(character: Model)
	if characterTrove then
		characterTrove:Destroy()
	end
	characterTrove = Trove.new()
	if stopHeart then
		stopHeart()
		stopHeart = nil
	end
	Footing.Unbind(footingState)
	Avatar.Unbind(avatarState)
	Hand.Drop(handState, aimState)
	swimSince, hurtLevel = 0, 0
	hurt(0)
	task.spawn(adopt, character)
end

local function adoptLoadout(keys: any)
	if type(keys) ~= "table" then
		return
	end
	local ids = table.create(Tools.Slots, 0)
	ids[Hotbar.Hands] = handTool.Id
	for index = Hotbar.Hands + 1, Tools.Slots do
		local key = keys[index]
		local tool = if type(key) == "string" then Tools.ByKey[key] else nil
		ids[index] = if tool then tool.Id else 0
	end
	loadout(table.freeze(ids))
	if not Hotbar.Filled(ids, slot()) then
		equip(Hotbar.Hands)
	end
end

local function pushed(part: Instance?, impulse: Vector3)
	if not part or not part:IsA("BasePart") or part.Anchored or typeof(impulse) ~= "Vector3" then
		return
	end
	local character = avatarState.Character
	if character and part:IsDescendantOf(character) then
		Avatar.Pushed(avatarState, part, impulse)
		return
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("Npc") ~= nil then
		Ragdoll.Shove(model, part, impulse)
	else
		part:ApplyImpulse(impulse)
	end
end

local function connect(cleanup: typeof(Trove.new()))
	local function press(name: string, callback: () -> ())
		local action = inputs:FindFirstChild(name)
		if action and action:IsA("InputAction") then
			cleanup:Add(action.Pressed:Connect(callback))
		end
	end
	local function hold(name: string, callback: (down: boolean) -> ())
		local action = inputs:FindFirstChild(name)
		if action and action:IsA("InputAction") then
			cleanup:Add(action.Pressed:Connect(function()
				callback(true)
			end))
			cleanup:Add(action.Released:Connect(function()
				callback(false)
			end))
		end
	end
	hold("Use", use)
	hold("Alt", alt)
	press("Fall", fall)
	press("Revive", revive)
	press("Home", home)
	press("Scan", scan)
	press("Summon", summon)
	press("AutoRevive", autoRevive)
	press("View", view)
	press("Next", function()
		cycle(1)
	end)
	hold("Previous", function(down: boolean)
		if down then
			previousAt = os.clock()
		elseif previousAt > 0 then
			previousAt = 0
			cycle(-1)
		end
	end)
	press("Cursor", toggleLock)
	press("Sprint", toggleSprint)
	press("FreeCam", enterFree)
	for index = 1, 10 do
		press("Slot" .. index, function()
			selectSlot(index)
		end)
	end
	cleanup:Add(freeInputs.Exit.Pressed:Connect(exitFree))
	for _, name in { "Faster", "Slower", "Reset", "Clean" } do
		local action = freeInputs:FindFirstChild(name)
		if action and action:IsA("InputAction") then
			cleanup:Add(action.Pressed:Connect(function()
				FreeCam.Press(freeState, name)
				clean(freeState.Clean)
				if name == "Clean" and freeState.Clean then
					notice("Press H or Y to show the interface")
				end
			end))
		end
	end
	cleanup:Add(shock.Pressed:Connect(function()
		local root = avatarState.Root
		if walking and root and not avatarState.Ragdolled and not freeState.Active then
			slam(root.Position)
			context.Feedback.Shake(0.35)
			context.Feedback.Punch(4)
			context.Feedback.Haptic("Heavy")
		end
	end))
	cleanup:Add(boost.StateChanged:Connect(function(state: any)
		local on = state == true
		sprinting(on)
		cameraState.Sprinting = on
		wake()
	end))
	cleanup:Add(UserInputService.JumpRequest:Connect(function()
		if walking and avatarState.Ragdolled then
			Avatar.Ask(avatarState)
		end
	end))
	cleanup:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if device() ~= "Keys" then
			locked = false
		end
		aimMode()
		refreshHint()
	end))
	cleanup:Add(GuiService:GetPropertyChangedSignal("MenuIsOpen"):Connect(pointer))
	cleanup:Add(UserInputService.WindowFocused:Connect(pointer))
	cleanup:Add(UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement and pointing() and not centered() then
			pointerAt(UserInputService:GetMouseLocation())
		end
	end))
	cleanup:Add(UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if freeState.Active and not processed and input.UserInputType == Enum.UserInputType.Touch then
			FreeCam.Turn(freeState, Vector2.new(input.Delta.X, input.Delta.Y))
		end
	end))
end

local function pose(dt: number)
	local flight = controllers.FlightController
	if flight then
		flight:Pose(math.min(dt, 0.1))
	end
	local mine = postureState.Mine
	if mine and walking and not rocketRiding() then
		local direction = Aim.Focus(aimState, Posture.Chest(mine), mine.Root.CFrame.LookVector, os.clock())
		local tool = current()
		Posture.Aim(mine, direction, sightState.On and tool ~= nil and tool.Family ~= "Throw")
		local part = handState.Part
		Posture.Reach(mine, if part then part.Position else nil)
		local now = os.clock()
		local up, yaw = Posture.Angles(mine)
		local sample = Vector2.new(math.round(math.deg(up)), math.round(math.deg(yaw) / 2))
		if now - aimSentAt >= 0.1 and (sample - aimSent).Magnitude >= 1 then
			aimSentAt, aimSent = now, sample
			Packets.AvatarAim:Fire(math.clamp(sample.X, -89, 89), math.clamp(sample.Y, -90, 90))
		end
	end
	Posture.Step(postureState, math.min(dt, 0.1))
end

local function viewmodel(dt: number)
	local zoomed = Camera.IsFirstPerson()
	local scoped = player:GetAttribute("Scoped") == true
	cameraState.Scope = scoped and (cameraState.Scope or not zoomed)
	if cameraState.FirstPerson and cameraState.ViewApplied and cameraState.Glide >= 1 and not zoomed then
		cameraState.Remember = Camera.Zoom()
		cameraState.FirstPerson = false
		firstPerson(false)
		aimMode()
	end
	if zoomed ~= zoomedIn then
		zoomedIn = zoomed
		firstPerson(cameraState.FirstPerson or zoomed)
		aimMode()
	end
	local shown = walking
		and zoomed
		and not cameraState.ForceThird
		and not freeState.Active
		and not riding()
		and not scoped
	Viewmodel.Step(viewState, postureState.Mine, shown, sprinting(), math.min(dt, 0.1))
end

local function watch(cleanup: typeof(Trove.new()), other: Player)
	if other == player then
		return
	end
	local function added(character: Model)
		task.spawn(function()
			if jointed(character) then
				Posture.Bind(postureState, character, false)
			end
		end)
	end
	cleanup:Add(other.CharacterAdded:Connect(added))
	cleanup:Add(other.CharacterRemoving:Connect(function(character: Model)
		Posture.Unbind(postureState, character)
	end))
	if other.Character then
		added(other.Character)
	end
end

function SandboxController.Init(_self: any, registry: { [string]: any })
	for name, system in registry do
		controllers[name] = system
	end
	trove = Trove.new()
	build()
end

function SandboxController.Start(_self: any)
	local cleanup = assert(trove, "SandboxController.Init must run first")
	connect(cleanup)
	cleanup:Add(Packets.SandboxPush.OnClientEvent:Connect(pushed))
	cleanup:Add(
		Packets.SandboxKnock.OnClientEvent:Connect(
			function(velocity: Vector3, downAt: number, stumbleAt: number, shake: number, lag: number)
				if walking and not riding() then
					SandboxController:Knock(velocity, downAt, stumbleAt, shake, lag)
				end
			end
		)
	)
	local fx = controllers.FxController
	if fx and fx.Jolted then
		cleanup:Add(fx.Jolted:Connect(function(trauma: number, fov: number)
			context.Feedback.Shake(trauma)
			context.Feedback.Punch(fov)
		end))
	end
	local data = controllers.DataController
	if data then
		cleanup:Add(data:Observe({ "Tools", "Loadout" }, adoptLoadout), "Disconnect")
		cleanup:Add(data:Observe({ "Settings" }, applySettings), "Disconnect")
	end
	cleanup:Add(RunService.Heartbeat:Connect(heartbeat))
	cleanup:Add(player.CharacterAdded:Connect(bindCharacter))
	cleanup:Add(player.CharacterRemoving:Connect(function(character: Model)
		Posture.Unbind(postureState, character)
		Viewmodel.Clear(viewState)
		Footing.Unbind(footingState)
		Avatar.Unbind(avatarState)
	end))
	if player.Character then
		bindCharacter(player.Character)
	end
	cleanup:Add(RunService.PreSimulation:Connect(pose))
	RunService:BindToRenderStep(viewName, Enum.RenderPriority.Camera.Value + 10, viewmodel)
	cleanup:Add(function()
		RunService:UnbindFromRenderStep(viewName)
		Viewmodel.Clear(viewState)
	end)
	for _, other in Players:GetPlayers() do
		watch(cleanup, other)
	end
	cleanup:Add(Players.PlayerAdded:Connect(function(other: Player)
		watch(cleanup, other)
	end))
	player.CameraMinZoomDistance = Camera.MinZoom
	player.CameraMaxZoomDistance = Camera.MaxZoom
	aimMode()
end

function SandboxController.Destroy(_self: any)
	if not handState or not avatarState or not feedbackState then
		return
	end
	if walking then
		setWalking(false)
	end
	unbind()
	if trove then
		trove:Destroy()
		trove = nil
	end
	if characterTrove then
		characterTrove:Destroy()
		characterTrove = nil
	end
	if stopHeart then
		stopHeart()
		stopHeart = nil
	end
	Footing.Unbind(footingState)
	Hand.Destroy(handState)
	FreeCam.Destroy(freeState)
	Feedback.Clear(feedbackState)
	inputs.Enabled = false
end

function SandboxController.GetSlot(_self: any): number
	return slot()
end

function SandboxController.GetLoadout(_self: any): { number }
	return loadout()
end

function SandboxController.GetTool(_self: any): Tools.Tool?
	return Tools.Get(loadout()[slot()] or 0)
end

function SandboxController.IsWalking(_self: any): boolean
	return walkingNow()
end

function SandboxController.IsHolding(_self: any): boolean
	return holding()
end

function SandboxController.GetHoldDistance(_self: any): number
	return holdDistance()
end

function SandboxController.GetTear(_self: any): number
	return tearing()
end

function SandboxController.IsRagdolled(_self: any): boolean
	return downed()
end

function SandboxController.GetHint(_self: any): string
	return hint()
end

function SandboxController.GetToast(_self: any): Toast
	return toast()
end

function SandboxController.GetMarker(_self: any): Feedback.Marker
	return feedbackState.Marker()
end

function SandboxController.GetReticle(_self: any): string
	return reticle()
end

function SandboxController.CanSight(_self: any): boolean
	return Sight.Fits(Tools.Get(loadout()[slot()] or 0))
end

function SandboxController.IsSighted(_self: any): boolean
	return sighting()
end

function SandboxController.IsCentered(_self: any): boolean
	return centered()
end

function SandboxController.IsBlocked(_self: any): boolean
	return blocked
end

function SandboxController.IsPointing(_self: any): boolean
	return pointing()
end

function SandboxController.GetPointer(_self: any): Vector2
	return pointerAt()
end

function SandboxController.GetFade(_self: any): (number, number)
	return fade(), fadeSeconds()
end

function SandboxController.GetHurt(_self: any): number
	return hurt()
end

function SandboxController.GetFlash(_self: any): Flash
	return flash()
end

function SandboxController.GetScan(_self: any): Model?
	return scanned()
end

function SandboxController.IsFirstPerson(_self: any): boolean
	return firstPerson()
end

function SandboxController.IsFreeCam(_self: any): boolean
	return freeCam()
end

function SandboxController.IsClean(_self: any): boolean
	return clean()
end

function SandboxController.IsSprinting(_self: any): boolean
	return sprinting()
end

function SandboxController.GetContext(_self: any): Types.Context
	return context
end

function SandboxController.Select(_self: any, index: number)
	selectSlot(index)
end

function SandboxController.Next(_self: any)
	cycle(1)
end

function SandboxController.Previous(_self: any)
	cycle(-1)
end

function SandboxController.PutAway(_self: any)
	selectSlot(Hotbar.Hands)
end

function SandboxController.SetLoadout(_self: any, index: number, id: number)
	if index <= Hotbar.Hands or index > Tools.Slots or index % 1 ~= 0 or (id ~= 0 and not Tools.Get(id)) then
		return
	end
	local updated = table.clone(loadout())
	updated[index] = id
	loadout(table.freeze(updated))
	Packets.ToolLoadout:Fire(index, id)
	if slot() == index then
		equip(if id ~= 0 then index else Hotbar.Hands)
	end
end

function SandboxController.Use(_self: any, down: boolean)
	use(down)
end

function SandboxController.Alt(_self: any, down: boolean)
	alt(down)
end

function SandboxController.Fall(_self: any)
	fall()
end

function SandboxController.Revive(_self: any)
	revive()
end

function SandboxController.Home(_self: any)
	home()
end

function SandboxController.Summon(_self: any, front: boolean?)
	summon(front)
end

function SandboxController.Scan(_self: any)
	scan()
end

function SandboxController.View(_self: any)
	view()
end

function SandboxController.Sprint(_self: any)
	toggleSprint()
end

function SandboxController.FreeCam(_self: any)
	if freeState.Active then
		exitFree()
	else
		enterFree()
	end
end

function SandboxController.Nearer(_self: any, down: boolean)
	Hand.Nudge(handState, if down then -1 else 0)
end

function SandboxController.Farther(_self: any, down: boolean)
	Hand.Nudge(handState, if down then 1 else 0)
end

function SandboxController.Turn(_self: any, direction: number)
	Hand.Spin(handState, direction)
end

function SandboxController.AutoRevive(_self: any)
	autoRevive()
end

function SandboxController.RefreshRiding(_self: any)
	local vehicles = controllers.VehicleController
	Camera.Ride(cameraState, vehicles ~= nil and vehicles:IsDriving())
	aimMode()
	refreshHint()
end

function SandboxController.BaseFov(_self: any): number
	return cameraState.BaseFov
end

function SandboxController.SetBlocked(_self: any, on: boolean)
	blocked = on
	aimMode()
	inputs.Enabled = walking and not on and not freeState.Active
	if on then
		release()
	end
end

function SandboxController.SetFreed(_self: any, on: boolean)
	freed = on
	aimMode()
end

function SandboxController.IsFacing(_self: any): boolean
	return cameraState.Facing
end

function SandboxController.SetRush(_self: any, degrees: number, snap: boolean)
	if degrees == cameraState.RushGoal and not snap then
		return
	end
	Camera.Rush(cameraState, degrees, snap)
	wake()
end

function SandboxController.SetFov(_self: any, degrees: number)
	cameraState.BaseFov = math.clamp(degrees, 70, 90)
	wake()
end

function SandboxController.Knock(
	_self: any,
	velocity: Vector3,
	downAt: number?,
	stumbleAt: number?,
	shake: number?,
	lag: number?
)
	Avatar.Knock(
		avatarState,
		velocity,
		downAt or Avatar.DownAt,
		stumbleAt or Avatar.StumbleAt,
		shake or 0.2,
		lag or 0
	)
end

function SandboxController.Shake(_self: any, trauma: number)
	context.Feedback.Shake(trauma)
end

return SandboxController
