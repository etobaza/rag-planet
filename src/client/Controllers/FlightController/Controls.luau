--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local Trove = require(ReplicatedStorage.Packages.Trove)
local actions = ReplicatedStorage.FlightInputs
export type Mode = "Walk" | "Air" | "High"
export type Input = {
	Mode: Mode,
	Focused: boolean,
	Gear: number,
	Facing: number,
	Refresh: () -> (),
}
local Controls = {}
local allowed: { [Mode]: { [string]: boolean } } = {
	Walk = { Flight = true, Shock = true, Boost = true },
	Air = { Flight = true, Shock = true, Boost = true, Move = true, Lift = true },
}
local padBoost = actions.Boost:FindFirstChild("Gamepad")
local padLift = actions.Lift:FindFirstChild("Gamepad")

local function listen(enabled: boolean, mode: Mode)
	local only = allowed[mode]
	for _, action in actions:GetChildren() do
		if action:IsA("InputAction") then
			action.Enabled = enabled and (only == nil or only[action.Name] == true)
		end
	end
	if padBoost then
		padBoost.Parent = if mode == "High" then actions.Boost else nil
	end
	if padLift then
		padLift.Parent = if mode == "High" then actions.Lift else nil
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
		Mode = "Walk",
		Focused = true,
		Gear = 0,
		Facing = 0,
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
		if input.Mode == "Walk" and ProximityPromptService.Enabled then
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
	local function refresh()
		listen(input.Focused, input.Mode)
	end
	trove:Add(UserInputService.WindowFocusReleased:Connect(function()
		input.Focused = false
		input.Gear = 0
		refresh()
	end))
	trove:Add(UserInputService.WindowFocused:Connect(function()
		input.Focused = true
		refresh()
	end))
	trove:Add(function()
		listen(true, "High")
	end)
	input.Refresh = refresh
	refresh()
	return input
end

function Controls.Steer(humanoid: Humanoid?): (Vector3, number)
	local camera = workspace.CurrentCamera
	if not camera then
		return Vector3.zero, 0
	end
	local view = camera.CFrame
	local move = actions.Move:GetState() :: Vector2
	if move.Magnitude < 0.05 and humanoid then
		local walk = humanoid.MoveDirection
		local flat = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
		if walk.Magnitude > 0.05 and flat.Magnitude > 1e-3 then
			flat = flat.Unit
			local side = Vector3.new(-flat.Z, 0, flat.X)
			move = Vector2.new(walk:Dot(side), walk:Dot(flat))
		end
	end
	local lift = actions.Lift:GetState() :: number
	local direction = view.LookVector * move.Y + view.RightVector * move.X + Vector3.yAxis * lift
	return direction / math.max(1, direction.Magnitude), lift
end

function Controls.Dashing(input: Input): (boolean, number)
	if actions.Boost:GetState() == true then
		return true, 0
	end
	return input.Gear > 0, input.Gear
end

return Controls
