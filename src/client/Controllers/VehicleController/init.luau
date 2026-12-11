--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Ladder = require(ReplicatedStorage.Progress.Ladder)
local Packets = require(ReplicatedStorage.Packets)
local Vehicles = require(ReplicatedStorage.Config.Vehicles)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.UIController.Theme)
local Crumple = require(script.Crumple)
local Driver = require(script.Driver)
local Helm = require(script.Helm)
local Pad = require(script.Pad)
local Shake = require(script.Shake)
local Views = require(script.Views)

local VehicleController = { Name = "VehicleController" }

local Cue =
	table.freeze({ Shot = 1, Horn = 2, Bell = 3, Crash = 4, Wreck = 5, Knock = 6, Exit = 7, Deck = 8 })

local pushWait = 0.6
local registry: { [string]: any } = {}
local connections: { any } = {}
local driving = Vide.source(false)
local riding = Vide.source(false)
local kind = Vide.source("")
local scoped = Vide.source(false)
local touch = Vide.source(false)
local scale = Vide.source(1)
local sight = Vide.source(nil :: Vector2?)
local aiming = false
local state: Driver.State? = nil
local current: Model? = nil
local awaited: VehicleSeat? = nil
local awaitClock = 0
local unmount: (() -> ())? = nil
local inputs: InputContext? = nil
local humanoidConnection: RBXScriptConnection? = nil
local exitSpot: CFrame? = nil
local exitOn: BasePart? = nil
local exitAt = 0

local function action(name: string): InputAction?
	local context = inputs
	local found = context and context:FindFirstChild(name)
	return if found and found:IsA("InputAction") then found else nil
end

local function audio(): any
	return registry.AudioController
end

local function repoint()
	local sandbox = registry.SandboxController
	if sandbox then
		sandbox:RefreshRiding()
	end
end

local function leaveSeat(humanoid: Humanoid?)
	if state then
		Driver.End(state)
		state = nil
	end
	current, awaited = nil, nil
	driving(false)
	riding(false)
	scoped(false)
	kind("")
	if inputs then
		inputs.Enabled = false
	end
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
	ProximityPromptService.Enabled = true
	repoint()
end

local function applyExit()
	local spot = exitSpot
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not spot or not character or not humanoid or humanoid.SeatPart ~= nil then
		return
	end
	local on = exitOn
	exitSpot, exitOn = nil, nil
	if os.clock() - exitAt > 2 or (on and not on.Parent) then
		return
	end
	character:PivotTo(if on then on.CFrame * spot else spot)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = if on then on.AssemblyLinearVelocity else Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

local function begin(model: Model, seat: VehicleSeat)
	state = Driver.Begin(model, seat, registry.SandboxController:BaseFov())
	driving(state ~= nil)
	awaited = if state then nil else seat
end

local function arrive(dt: number)
	local seat, model = awaited, current
	if not seat or not model then
		return
	end
	awaitClock += dt
	if awaitClock < 0.1 then
		return
	end
	awaitClock = 0
	begin(model, seat)
	if state then
		repoint()
	end
end

local function seated(humanoid: Humanoid)
	local seat = humanoid.SeatPart
	local model = seat and seat.Parent
	if model ~= nil and model == current and (state ~= nil) == (seat ~= nil and seat:IsA("VehicleSeat")) then
		return
	end
	if state or current then
		leaveSeat(humanoid)
	end
	if not seat or not model or not model:IsA("Model") then
		applyExit()
		return
	end
	local vehicleKind = model:GetAttribute("Kind")
	if type(vehicleKind) ~= "string" then
		return
	end
	current = model
	kind(vehicleKind)
	riding(true)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	ProximityPromptService.Enabled = false
	if inputs then
		inputs.Enabled = true
	end
	if seat:IsA("VehicleSeat") then
		begin(model, seat)
	end
	repoint()
end

local function character(model: Model)
	if humanoidConnection then
		humanoidConnection:Disconnect()
		humanoidConnection = nil
	end
	leaveSeat(nil)
	local humanoid = model:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoidConnection = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		seated(humanoid)
	end)
end

local function cue(code: number, model: Instance?, a: Vector3, b: Vector3)
	local vehicle = if model and model:IsA("Model") then model else nil
	local camera = workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - a).Magnitude else 0
	local sounds = audio()
	if code == Cue.Shot then
		if vehicle and state and state.Model == vehicle and os.clock() - state.Fired < 0.8 then
			return
		end
		if vehicle then
			Views.Shot(vehicle, a, b)
		end
		if distance < 80 then
			Shake.Add(0.12)
		end
	elseif code == Cue.Horn or code == Cue.Bell then
		local chassis = vehicle and vehicle.PrimaryPart
		if sounds then
			sounds:Play(if code == Cue.Horn then "Vehicle/Horn" else "Vehicle/Bell", chassis or a, 1, 1)
		end
	elseif code == Cue.Crash then
		if sounds then
			sounds:Play("Vehicle/Crash", a, math.clamp(b.X / 80, 0.3, 1), 1)
		end
		if vehicle and vehicle == current then
			Shake.Add(math.clamp(b.X / 120, 0.1, 0.6))
		end
	elseif code == Cue.Wreck then
		Shake.Add(math.clamp(0.7 - distance / 200, 0, 0.6))
	elseif code == Cue.Knock then
		Shake.Add(b.X)
	elseif code == Cue.Exit and b.Magnitude > 0.5 then
		exitSpot, exitOn, exitAt = CFrame.lookAlong(a, b), nil, os.clock()
		applyExit()
	elseif code == Cue.Deck and b.Magnitude > 0.5 and vehicle then
		local chassis = vehicle:FindFirstChild("Chassis")
		if chassis and chassis:IsA("BasePart") then
			exitSpot, exitOn, exitAt = CFrame.lookAlong(a, b), chassis, os.clock()
			applyExit()
		end
	end
end

local function pushed(part: Instance?, impulse: Vector3, offset: Vector3)
	if not part or not part:IsA("BasePart") then
		return
	end
	local deadline = os.clock() + pushWait
	while part.Parent and (part:IsGrounded() or part.ReceiveAge ~= 0) do
		if os.clock() > deadline then
			return
		end
		RunService.Heartbeat:Wait()
	end
	part:ApplyImpulseAtPosition(impulse, part.CFrame * offset)
end

local function track(folder: Instance)
	local function added(model: Instance)
		if not model:IsA("Model") then
			return
		end
		Views.Add(model)
		Views.Stage(model)
		Helm.Add(model)
		table.insert(
			connections,
			model:GetAttributeChangedSignal("Stage"):Connect(function()
				Views.Stage(model)
			end)
		)
		table.insert(
			connections,
			model:GetAttributeChangedSignal("Dressed"):Connect(function()
				Views.Refresh(model)
			end)
		)
	end
	table.insert(connections, folder.ChildAdded:Connect(added))
	table.insert(
		connections,
		folder.ChildRemoved:Connect(function(model: Instance)
			if model:IsA("Model") then
				Views.Remove(model)
				Helm.Remove(model)
			end
		end)
	)
	for _, model in folder:GetChildren() do
		added(model)
	end
end

local function aimLock(on: boolean)
	if on then
		if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
		if UserInputService.MouseIconEnabled then
			UserInputService.MouseIconEnabled = false
		end
	elseif aiming then
		if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		UserInputService.MouseIconEnabled = true
	end
	aiming = on
end

local function armed(): boolean
	local active = state
	if not active or not active.Row.Turret or GuiService.MenuIsOpen then
		return false
	end
	local sandbox = registry.SandboxController
	return not (sandbox and sandbox:IsBlocked())
end

local function axis(name: string): number
	local found = action(name)
	local value = found and found:GetState()
	return if type(value) == "number" then value else 0
end

local function heartbeat(dt: number)
	local step = math.min(dt, 0.1)
	arrive(dt)
	if state then
		debug.profilebegin("Sandbox Vehicles Drive")
		local brake = action("Handbrake")
		local stick = action("Stick")
		local pad = stick and stick:GetState()
		local tilt = if typeof(pad) == "Vector2" then pad else Vector2.zero
		Driver.Step(state, {
			Throttle = math.clamp(axis("Throttle") + axis("Gas") - axis("Reverse") + tilt.Y, -1, 1),
			Steer = math.clamp(axis("Steer") + tilt.X, -1, 1),
			Brake = brake ~= nil and brake:GetState() == true,
		}, step, audio())
		debug.profileend()
	end
	local active = state
	sight(if active then active.Sight else nil)
	aimLock(armed())
	local camera = workspace.CurrentCamera
	if camera then
		Views.Step(step, camera.CFrame.Position)
		Helm.Step(camera.CFrame.Position, if active then active.Model else nil)
	end
end

local function intercept(from: Vector3, to: Vector3): Vector3?
	local traffic = registry.TrafficController
	return if traffic then traffic:Intercept(from, to) else nil
end

local function press(name: string)
	if name == "Leave" then
		Driver.Leave()
	elseif not state then
		return
	elseif name == "View" then
		Driver.ToggleView(state)
	elseif name == "Sight" then
		Driver.ToggleSight(state)
		scoped(state.Scoped)
	elseif name == "Fire" then
		Driver.Fire(state, intercept)
	elseif name == "Horn" then
		Driver.Horn()
	end
end

local function bindActions()
	for _, name in { "Leave", "View", "Sight", "Fire", "Horn" } do
		local found = action(name)
		if found then
			table.insert(
				connections,
				found.Pressed:Connect(function()
					press(name)
				end)
			)
		end
	end
end

local function quality(): number
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	return if ok and type(level) == "number" and level > 0 then level / 10 else 1
end

local function refreshScale()
	local camera = workspace.CurrentCamera
	if camera then
		scale(Theme.ContentScale(camera.ViewportSize))
	end
	touch(UserInputService.PreferredInput == Enum.PreferredInput.Touch)
end

local function passRow(prompt: ProximityPrompt): Vehicles.Row?
	local item: Instance? = prompt
	while item and item ~= workspace do
		local name = item:GetAttribute("Kind")
		local row = if type(name) == "string" then Vehicles.Rows[name] else nil
		if row then
			return if row.Pass then row else nil
		end
		item = item.Parent
	end
	return nil
end

local function promptShown(prompt: ProximityPrompt)
	local row = if prompt.Name == "Drive" then passRow(prompt) else nil
	local pass = row and row.Pass
	if not row or not pass then
		return
	end
	local mask = Players.LocalPlayer:GetAttribute("Passes")
	local perks = Ladder.Perks(Ladder.Unmask(if type(mask) == "number" then mask else 0))
	prompt.ActionText = if perks[pass] then "Drive" else "Unlock"
	prompt.ObjectText = if perks[pass] then row.Label else `{row.Label} pass`
end

function VehicleController.Init(_self: any, controllers: { [string]: any })
	registry = controllers
end

function VehicleController.Start(_self: any)
	local found = script:FindFirstChild("Inputs")
	inputs = if found and found:IsA("InputContext") then found else nil
	Views.Configure(audio(), quality())
	Helm.Start({ Fx = registry.FxController, Audio = audio(), Ui = registry.UIController })
	Crumple.Start({
		Fx = registry.FxController,
		Audio = audio(),
		Shake = Shake.Add,
		Current = function()
			return current
		end,
	})
	bindActions()
	local player = Players.LocalPlayer
	table.insert(connections, player.CharacterAdded:Connect(character))
	if player.Character then
		task.spawn(character, player.Character)
	end
	table.insert(connections, Packets.VehicleCue.OnClientEvent:Connect(cue))
	table.insert(connections, Packets.VehiclePush.OnClientEvent:Connect(pushed))
	table.insert(connections, ProximityPromptService.PromptShown:Connect(promptShown))
	table.insert(connections, RunService.Heartbeat:Connect(heartbeat))
	table.insert(
		connections,
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshScale)
	)
	local camera = workspace.CurrentCamera
	if camera then
		table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshScale))
	end
	refreshScale()
	local playerGui = player:WaitForChild("PlayerGui")
	unmount = Pad.Mount({
		Driving = driving,
		Riding = riding,
		Touch = touch,
		Armed = function()
			return kind() == "Tank"
		end,
		Scoped = scoped,
		Sight = sight,
		Scale = scale,
		Bind = function(name: string, button: GuiButton)
			local target = action(name)
			if target then
				local binding = Instance.new("InputBinding")
				binding.Name = "Touch"
				binding.UIButton = button
				binding.Parent = target
			end
		end,
	}, playerGui)
	task.spawn(function()
		local sandbox = workspace:WaitForChild("Sandbox", 60)
		local folder = sandbox and sandbox:WaitForChild("Vehicles", 60)
		if folder then
			track(folder)
		end
	end)
end

function VehicleController.Destroy(_self: any)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if humanoidConnection then
		humanoidConnection:Disconnect()
		humanoidConnection = nil
	end
	leaveSeat(nil)
	aimLock(false)
	if unmount then
		unmount()
		unmount = nil
	end
	Views.Clear()
	Helm.Clear()
	Shake.Clear()
	Crumple.Stop()
end

function VehicleController.IsDriving(_self: any): boolean
	return driving()
end

function VehicleController.IsRiding(_self: any): boolean
	return riding()
end

function VehicleController.Kind(_self: any): string
	return kind()
end

function VehicleController.Scoped(_self: any): boolean
	return scoped()
end

function VehicleController.Vehicle(_self: any): Model?
	return current
end

function VehicleController.Press(_self: any, name: string)
	press(name)
end

return VehicleController
