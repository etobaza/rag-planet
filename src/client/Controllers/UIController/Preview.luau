--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Vide = require(ReplicatedStorage.Packages.Vide)
local Types = require(script.Parent.Types)

local create = Vide.create
local requireModule = require :: (ModuleScript) -> any

export type Options = {
	Size: Vector2?,
	Data: { [string]: any }?,
	Controllers: { [string]: any }?,
	Device: ("Keyboard" | "Gamepad" | "Touch")?,
}

local Preview = {}
local unmount: (() -> ())? = nil

local function read(data: any, path: { string | number }): any
	local value = data
	for _, key in path do
		if type(value) ~= "table" then
			return nil
		end
		value = value[key]
	end
	return value
end

function Preview.Clear()
	if unmount then
		unmount()
		unmount = nil
	end
end

function Preview.Show(name: string, options: Options?): string
	Preview.Clear()
	local settings: Options = options or {}
	local modules = script.Parent:Clone()
	modules:SetAttribute("PreviewDevice", settings.Device)
	local screens = modules:FindFirstChild("Screens")
	local screenModule = if screens then screens:FindFirstChild(name) else nil
	if not (screenModule and screenModule:IsA("ModuleScript")) then
		modules:Destroy()
		error(`[UIPreview] No ModuleScript at UIController.Screens.{name}`, 2)
	end
	local screen: Types.Screen = requireModule(screenModule)
	local Theme = requireModule(modules:FindFirstChild("Theme") :: ModuleScript)
	local fixedSize = settings.Size

	local destroy, shown = Vide.root(function(): Vector2
		Vide.cleanup(modules)
		local gui = create("ScreenGui")({
			Name = "UIPreview",
			Archivable = false,
			DisplayOrder = 1000,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			Parent = StarterGui,
		})
		Vide.cleanup(gui)
		local device = create("Frame")({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = if fixedSize then UDim2.fromOffset(fixedSize.X, fixedSize.Y) else UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Parent = gui,
			[1] = {
				create("UIStroke")({
					Enabled = fixedSize ~= nil,
					Color = Color3.new(1, 0, 1),
					Thickness = 1,
				}),
			},
		})
		local size = Vide.source(fixedSize or device.AbsoluteSize)
		Vide.cleanup(device:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			size(device.AbsoluteSize)
		end))
		local context: Types.Context = {
			Name = name,
			Controllers = settings.Controllers or {},
			IsOpen = function()
				return true
			end,
			Progress = function()
				return 1
			end,
			Size = function()
				return size()
			end,
			Scale = function()
				return Theme.ContentScale(size())
			end,
			Open = function(_name: string) end,
			Close = function(_name: string) end,
			Data = function(path: { string | number }): () -> any
				local value = read(settings.Data, path)
				return function()
					return value
				end
			end,
			Modal = function(): string?
				return nil
			end,
		}
		screen.Render(context).Parent = device
		return size()
	end)
	unmount = destroy
	return `[UIPreview] {name} at {shown.X}x{shown.Y}`
end

return Preview
