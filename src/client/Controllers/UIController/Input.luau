--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Vide = require(ReplicatedStorage.Packages.Vide)

export type Device = "Keyboard" | "Gamepad" | "Touch"
export type Glyph = { Text: string?, Image: string? }

local Input = {}

local names: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.MouseLeftButton] = "LMB",
	[Enum.KeyCode.MouseRightButton] = "RMB",
	[Enum.KeyCode.MouseMiddleButton] = "MMB",
	[Enum.KeyCode.LeftShift] = "Shift",
	[Enum.KeyCode.LeftControl] = "Ctrl",
	[Enum.KeyCode.LeftAlt] = "Alt",
	[Enum.KeyCode.Space] = "Space",
	[Enum.KeyCode.Equals] = "=",
	[Enum.KeyCode.Minus] = "-",
}

local function device(preferred: Enum.PreferredInput): Device
	return if preferred == Enum.PreferredInput.Gamepad
		then "Gamepad"
		elseif preferred == Enum.PreferredInput.Touch then "Touch"
		else "Keyboard"
end

function Input.UseDevice(): () -> Device
	local forced = script.Parent:GetAttribute("PreviewDevice")
	if forced == "Keyboard" or forced == "Gamepad" or forced == "Touch" then
		return function(): Device
			return forced
		end
	end
	local current = Vide.source(device(UserInputService.PreferredInput) :: Device)
	Vide.cleanup(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		current(device(UserInputService.PreferredInput))
	end))
	return function(): Device
		return current() :: Device
	end
end

function Input.KeyGlyph(key: Enum.KeyCode): Glyph
	if key.Name:sub(1, 6) == "Button" or key.Name:sub(1, 4) == "DPad" or key.Name:sub(1, 5) == "Thumb" then
		return { Image = UserInputService:GetImageForKeyCode(key) }
	end
	local name = names[key]
	if name then
		return { Text = name }
	end
	local text = UserInputService:GetStringForKeyCode(key)
	return { Text = if text ~= "" then text else key.Name }
end

function Input.ActionKey(action: string, kind: Device): Enum.KeyCode?
	local inputs = ReplicatedStorage:FindFirstChild("SandboxInputs")
	local target = inputs and inputs:FindFirstChild(action)
	local binding = target and target:FindFirstChild(if kind == "Gamepad" then "Gamepad" else "Keyboard")
	if not binding then
		return nil
	end
	return (binding :: any).KeyCode :: Enum.KeyCode
end

function Input.ActionGlyph(action: string, kind: Device): Glyph?
	if kind == "Touch" then
		return nil
	end
	local key = Input.ActionKey(action, kind)
	return if key then Input.KeyGlyph(key) else nil
end

return Input
