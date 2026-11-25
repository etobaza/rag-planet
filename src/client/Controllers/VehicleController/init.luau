--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Packets = require(ReplicatedStorage.Packets)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.UIController.Theme)
local Driver = require(script.Driver)
local Pad = require(script.Pad)
local Shake = require(script.Shake)
local Views = require(script.Views)

local VehicleController = { Name = "VehicleController" }

local Cue = table.freeze({ Shot = 1, Horn = 2, Bell = 3, Crash = 4, Wreck = 5, Knock = 6 })

local registry: { [string]: any } = {}
local connections: { any } = {}
local driving = Vide.source(false)
local riding = Vide.source(false)
local kind = Vide.source("")
local scoped = Vide.source(false)
local touch = Vide.source(false)
local scale = Vide.source(1)
local state: Driver.State? = nil
local current: Model? = nil
local unmount: (() -> ())? = nil
local inputs: InputContext? = nil
local humanoidConnection: RBXScriptConnection? = nil

local function action(name: string): InputAction?
	local context = inputs
	local found = context and context:FindFirstChild(name)
	return if found and found:IsA("InputAction") then found else nil
end

local function audio(): any
	return registry.AudioController
end

local function leaveSeat(humanoid: Humanoid?)
	if state then
		Driver.End(state)
		state = nil
	end
	current = nil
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
end

local function seated(humanoid: Humanoid, active: boolean, seat: BasePart?)
	if state or current then
		leaveSeat(humanoid)
	end
	local model = seat and seat.Parent
	if not active or not seat or not model or not model:IsA("Model") then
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
		state = Driver.Begin(model, seat)
		driving(state ~= nil)
	end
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
	humanoidConnection = humanoid.Seated:Connect(function(active: boolean, seat: BasePart?)
		seated(humanoid, active, seat)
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
	end
end

local function track(folder: Instance)
	local function added(model: Instance)
		if not model:IsA("Model") then
			return
		end
		Views.Add(model)
		Views.Stage(model)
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
			end
		end)
	)
	for _, model in folder:GetChildren() do
		added(model)
	end
end

local function heartbeat(dt: number)
	local step = math.min(dt, 0.1)
	if state then
		debug.profilebegin("Sandbox Vehicles Drive")
		local brake = action("Handbrake")
		Driver.Step(state, brake ~= nil and brake:GetState() == true, step, audio())
		debug.profileend()
	end
	local camera = workspace.CurrentCamera
	if camera then
		Views.Step(step, camera.CFrame.Position)
	end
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
		Driver.Fire(state)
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

function VehicleController.Init(_self: any, controllers: { [string]: any })
	registry = controllers
end

function VehicleController.Start(_self: any)
	local found = script:FindFirstChild("Inputs")
	inputs = if found and found:IsA("InputContext") then found else nil
	Views.Configure(audio(), quality())
	bindActions()
	local player = Players.LocalPlayer
	table.insert(connections, player.CharacterAdded:Connect(character))
	if player.Character then
		task.spawn(character, player.Character)
	end
	table.insert(connections, Packets.VehicleCue.OnClientEvent:Connect(cue))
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
	if unmount then
		unmount()
		unmount = nil
	end
	Views.Clear()
	Shake.Clear()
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
