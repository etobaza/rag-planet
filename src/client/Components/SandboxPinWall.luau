--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)
local Theme = require(script.Parent.Parent.Controllers.UIController.Theme)
local Label = require(script.Parent.Parent.Controllers.UIController.Widgets.Label)
local Plaque = require(script.Parent.Parent.Controllers.UIController.Widgets.Plaque)
local Markers = require(script.Parent.Markers)

type PinWall = {
	Instance: Instance,
	_stop: (() -> ())?,
}

local bandHeight = 6

return function(_controllers: { [string]: any })
	local SandboxPinWall = Component.new({ Tag = "SandboxPinWall" }) :: any

	function SandboxPinWall.Start(self: PinWall)
		local model = self.Instance
		if not model:IsA("Model") then
			return
		end
		local panel = Markers.Part(model, "Panel")
		local width = if panel then panel.Size.X else 120
		local height = if panel then panel.Size.Y else 40
		self._stop = Plaque({
			Name = "Title",
			Parent = model,
			CFrame = Markers.At(model, "Face") * CFrame.new(0, height / 2 - bandHeight / 2 - 1, 0),
			Size = Vector2.new(math.min(width * 0.6, 72), bandHeight),
			PixelsPerStud = 8,
			LightInfluence = 1,
			MaxDistance = 400,
			Render = function()
				return {
					Label({
						Name = "Stencil",
						Text = "PIN BOARD",
						Size = UDim2.fromScale(1, 1),
						AutomaticSize = Enum.AutomaticSize.None,
						TextSize = Theme.TextSize.Display,
						Font = Theme.Fonts.Heavy,
						Color = Theme.Colors.Text,
						Transparency = 0.12,
						XAlignment = Enum.TextXAlignment.Center,
						Outlined = true,
					}),
				}
			end,
		})
	end

	function SandboxPinWall.Stop(self: PinWall)
		if self._stop then
			self._stop()
			self._stop = nil
		end
	end

	return SandboxPinWall
end
