--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local actions = ReplicatedStorage.FlightInputs
export type Input = {
	Yaw: number,
	Pitch: number,
	Cruise: boolean,
	Fast: boolean,
	ManualLook: boolean,
	Focused: boolean,
	Walking: boolean,
	Refresh: () -> (),
}
local Controls = {}
local afoot = { Flight = true, Shock = true, Boost = true }
local padBoost = actions.Boost:FindFirstChild("Gamepad")

local function listen(enabled: boolean, walking: boolean)
	for _, action in actions:GetChildren() do
		if action:IsA("InputAction") then
			action.Enabled = enabled and (not walking or afoot[action.Name] == true)
		end
	end
	if padBoost then
		padBoost.Parent = if walking then nil else actions.Boost
	end
end

function Controls.Create(
	trove: typeof(Trove.new()),
	route: () -> (),
	cycle: () -> (),
	tumble: () -> (),
	switch: () -> ()
): Input
	local input: Input = {
		Yaw = 1.02,
		Pitch = math.rad(-9),
		Cruise = false,
		Fast = false,
		ManualLook = false,
		Focused = true,
		Walking = false,
		Refresh = function() end,
	}
	local shown: { [ProximityPrompt]: boolean } = {}
	trove:Add(ProximityPromptService.PromptShown:Connect(function(prompt)
		shown[prompt] = true
	end))
	trove:Add(ProximityPromptService.PromptHidden:Connect(function(prompt)
		shown[prompt] = nil
	end))
	trove:Add(actions.Flight.Pressed:Connect(function()
		if input.Walking and ProximityPromptService.Enabled then
			local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
			local binding = actions.Flight:FindFirstChild(if gamepad then "Gamepad" else "Keyboard")
			if binding and binding:IsA("InputBinding") and binding.KeyCode ~= Enum.KeyCode.None then
				for prompt in shown do
					local key = if gamepad then prompt.GamepadKeyCode else prompt.KeyboardKeyCode
					if key == binding.KeyCode and prompt.Enabled and prompt:IsDescendantOf(workspace) then
						return
					end
				end
			end
		end
		switch()
	end))
	trove:Add(actions.Plot.Pressed:Connect(route))
	trove:Add(actions.SelectCity.Pressed:Connect(cycle))
	trove:Add(actions.Tumble.Pressed:Connect(tumble))
	local originalBehavior = UserInputService.MouseBehavior
	local originalIcon = UserInputService.MouseIconEnabled
	local free, captured, strolling = false, false, false
	local function refresh()
		local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		listen(input.Focused, input.Walking)
		captured = keyboard
			and input.Focused
			and not input.Walking
			and not free
			and not GuiService.MenuIsOpen
			and UserInputService:GetFocusedTextBox() == nil
		local stays = strolling and input.Walking
		strolling = input.Walking
		if stays then
			return
		end
		UserInputService.MouseBehavior = if captured
			then Enum.MouseBehavior.LockCenter
			else Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = not captured
	end
	trove:Add(actions.Cursor.Pressed:Connect(function()
		if not GuiService.MenuIsOpen and not UserInputService:GetFocusedTextBox() then
			free = not free
			refresh()
		end
	end))
	trove:Add(UserInputService.WindowFocusReleased:Connect(function()
		input.Focused = false
		refresh()
	end))
	trove:Add(UserInputService.WindowFocused:Connect(function()
		input.Focused = true
		refresh()
	end))
	trove:Add(UserInputService.TextBoxFocused:Connect(refresh))
	trove:Add(UserInputService.TextBoxFocusReleased:Connect(refresh))
	trove:Add(GuiService:GetPropertyChangedSignal("MenuIsOpen"):Connect(refresh))
	trove:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh))
	trove:Add(function()
		UserInputService.MouseBehavior = originalBehavior
		UserInputService.MouseIconEnabled = originalIcon
		listen(true, false)
	end)
	input.Refresh = refresh
	refresh()
	local function turn(delta: Vector2)
		if delta == Vector2.zero then
			return
		end
		input.Yaw -= delta.X * 0.004
		input.Pitch = math.clamp(input.Pitch - delta.Y * 0.004, -1.53, 1.53)
		input.ManualLook = true
	end
	trove:Add(UserInputService.InputChanged:Connect(function(event: InputObject, handled: boolean)
		local mouse = event.UserInputType == Enum.UserInputType.MouseMovement and captured
		local touch = event.UserInputType == Enum.UserInputType.Touch and not handled and not input.Walking
		if mouse or touch then
			turn(Vector2.new(event.Delta.X, event.Delta.Y))
		end
	end))
	return input
end

function Controls.Read(input: Input, dt: number): (CFrame, Vector3, boolean, boolean)
	local stick = actions.Look:GetState() :: Vector2
	if stick.Magnitude > 0.08 then
		input.Yaw -= stick.X * dt * 2.8
		input.Pitch = math.clamp(input.Pitch + stick.Y * dt * 2.5, -1.53, 1.53)
		input.ManualLook = true
	end
	local view = CFrame.fromOrientation(input.Pitch, input.Yaw, 0)
	local move = actions.Move:GetState() :: Vector2
	local forward = if input.Cruise then 1 else move.Y
	local lift = actions.Lift:GetState() :: number
	local dir = view.LookVector * forward + view.RightVector * move.X + Vector3.yAxis * lift
	return view, dir / math.max(1, dir.Magnitude), input.Fast or actions.Boost:GetState() == true, lift > 0
end

return Controls
