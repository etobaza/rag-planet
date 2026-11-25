--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Vide = require(ReplicatedStorage.Packages.Vide)
local Theme = require(script.Parent.Parent.Controllers.UIController.Theme)
local Label = require(script.Parent.Parent.Controllers.UIController.Widgets.Label)
local Plaque = require(script.Parent.Parent.Controllers.UIController.Widgets.Plaque)
local Markers = require(script.Parent.Markers)

type Headstone = {
	Instance: Instance,
	_stop: (() -> ())?,
	_connection: RBXScriptConnection?,
}

local create = Vide.create
local inkFade = 0.3
local shineFade = 0.7

local function engraved(name: string, text: () -> string, size: number, font: Font, order: number): Instance
	return create("Frame")({
		Name = name,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Visible = function()
			return text() ~= ""
		end,
		[1] = {
			Label({
				Name = "Shine",
				Text = text,
				Position = UDim2.fromOffset(0, 1),
				TextSize = size,
				Font = font,
				Color = Theme.Colors.TextSoft,
				Transparency = shineFade,
				XAlignment = Enum.TextXAlignment.Center,
			}),
			Label({
				Name = "Ink",
				Text = text,
				TextSize = size,
				Font = font,
				Color = Theme.Colors.Border,
				Transparency = inkFade,
				XAlignment = Enum.TextXAlignment.Center,
				ZIndex = 2,
			}),
		},
	})
end

local function face(name: () -> string, epitaph: () -> string): { Instance }
	return {
		create("Frame")({
			Name = "Engraving",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			[1] = {
				create("UIListLayout")({
					Padding = UDim.new(0, 2),
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				engraved("Above", function()
					return "HERE LIES"
				end, Theme.TextSize.Caption, Theme.Fonts.Bold, 1),
				engraved("Name", name, Theme.TextSize.Heading, Theme.Fonts.Heavy, 2),
				engraved("Epitaph", function()
					local line = epitaph()
					return if line == name() then "" else line
				end, Theme.TextSize.Caption, Theme.Fonts.Body, 3),
			},
		}),
	}
end

local function text(model: Model, attribute: string): string
	local value = model:GetAttribute(attribute)
	return if type(value) == "string" then value else ""
end

return function(_controllers: { [string]: any })
	local SandboxHeadstone = Component.new({ Tag = "SandboxHeadstone" }) :: any

	function SandboxHeadstone.Start(self: Headstone)
		local model = self.Instance
		if not model:IsA("Model") then
			return
		end
		local name = Vide.source(text(model, "Name"))
		local epitaph = Vide.source(text(model, "Epitaph"))
		self._connection = model.AttributeChanged:Connect(function(attribute: string)
			if attribute == "Name" then
				name(text(model, "Name"))
			elseif attribute == "Epitaph" then
				epitaph(text(model, "Epitaph"))
			end
		end)
		local stone = Markers.Part(model, "Stone")
		local width = if stone then stone.Size.X * 0.72 else 2.4
		self._stop = Plaque({
			Name = "Engraving",
			Parent = model,
			CFrame = Markers.At(model, "Name"),
			Size = Vector2.new(width, 1.9),
			PixelsPerStud = 50,
			LightInfluence = 1,
			MaxDistance = 90,
			Render = function()
				return face(name, epitaph)
			end,
		})
	end

	function SandboxHeadstone.Stop(self: Headstone)
		if self._connection then
			self._connection:Disconnect()
			self._connection = nil
		end
		if self._stop then
			self._stop()
			self._stop = nil
		end
	end

	return SandboxHeadstone
end
